-- =============================================================================
-- PRM Business · Migration 1 · Foundation
-- Tenancy core: companies, profiles, company_members, roles, security helpers.
--
-- Security model (summary; details in docs/DATABASE.md):
--   * Every table in `public` has RLS enabled and deny-by-default grants.
--   * Authorization helpers live in the non-API `private` schema and are
--     SECURITY DEFINER with an empty search_path (everything schema-qualified).
--   * Client roles get only the table/column privileges they need.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Private schema (not exposed through the Supabase API / PostgREST)
-- ---------------------------------------------------------------------------
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Enumerated types
-- ---------------------------------------------------------------------------
create type public.company_role as enum ('owner', 'admin', 'employee');

create type public.business_type as enum (
  'hardware_store', 'coffee_shop', 'restaurant', 'retail_store', 'other'
);

create type public.movement_type as enum ('entry', 'exit', 'adjustment', 'return');

-- ---------------------------------------------------------------------------
-- Generic updated_at trigger
-- ---------------------------------------------------------------------------
create function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;
revoke all on function private.set_updated_at() from public;

-- ---------------------------------------------------------------------------
-- companies (one row per tenant)
-- ---------------------------------------------------------------------------
create table public.companies (
  id            uuid primary key default gen_random_uuid(),
  name          text not null,
  business_type public.business_type not null default 'hardware_store',
  currency      char(3) not null default 'MXN',
  locale        text not null default 'es-MX',
  settings      jsonb not null default '{}'::jsonb,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  constraint companies_name_valid     check (char_length(btrim(name)) between 1 and 120),
  constraint companies_currency_valid check (currency ~ '^[A-Z]{3}$'),
  constraint companies_locale_valid   check (char_length(locale) between 2 and 16),
  constraint companies_settings_object check (jsonb_typeof(settings) = 'object')
);

create trigger companies_set_updated_at
  before update on public.companies
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------------
-- profiles (1:1 with auth.users; created automatically)
-- ---------------------------------------------------------------------------
create table public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  full_name  text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_full_name_valid check (full_name is null or char_length(full_name) <= 120)
);

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function private.set_updated_at();

-- Creates the profile when a user is created in Supabase Auth.
-- Only `full_name` is read from user metadata (user-controlled, so length-capped).
create function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (
    new.id,
    nullif(left(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', '')), 120), '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke all on function private.handle_new_user() from public;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- ---------------------------------------------------------------------------
-- company_members (user <-> company, with role)
-- ---------------------------------------------------------------------------
create table public.company_members (
  id         uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  role       public.company_role not null default 'employee',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint company_members_unique_user unique (company_id, user_id)
);

create index company_members_user_id_idx on public.company_members (user_id);

create trigger company_members_set_updated_at
  before update on public.company_members
  for each row execute function private.set_updated_at();

-- A company must always keep at least one owner.
-- SECURITY DEFINER so the check sees all members regardless of the caller's RLS.
-- The company row is locked to serialise concurrent owner changes.
create function private.protect_last_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.role = 'owner' and (tg_op = 'DELETE' or new.role <> 'owner') then
    perform 1 from public.companies c where c.id = old.company_id for update;

    -- Company itself is being deleted (cascade): nothing to protect.
    if found then
      if not exists (
        select 1
        from public.company_members m
        where m.company_id = old.company_id
          and m.role = 'owner'
          and m.id <> old.id
      ) then
        raise exception 'A company must keep at least one owner'
          using errcode = '23514';
      end if;
    end if;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;
revoke all on function private.protect_last_owner() from public;

create trigger company_members_protect_last_owner
  before update or delete on public.company_members
  for each row execute function private.protect_last_owner();

-- ---------------------------------------------------------------------------
-- Authorization helpers (used by RLS policies and RPC functions)
-- SECURITY DEFINER: they read company_members without being subject to its RLS
-- (which would otherwise recurse). search_path is empty; auth.uid() is
-- evaluated as the *caller's* JWT subject, never a parameter.
-- ---------------------------------------------------------------------------
create function private.is_company_member(p_company_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.company_members m
    where m.company_id = p_company_id
      and m.user_id = (select auth.uid())
  );
$$;

create function private.has_company_role(p_company_id uuid, p_roles public.company_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.company_members m
    where m.company_id = p_company_id
      and m.user_id = (select auth.uid())
      and m.role = any (p_roles)
  );
$$;

-- Owner or administrator: may manage catalog data (products, suppliers, ...).
create function private.can_manage_company(p_company_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.has_company_role(p_company_id, array['owner', 'admin']::public.company_role[]);
$$;

-- True when the caller shares at least one company with `p_user_id`.
create function private.shares_company_with(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.company_members mine
    join public.company_members theirs on theirs.company_id = mine.company_id
    where mine.user_id = (select auth.uid())
      and theirs.user_id = p_user_id
  );
$$;

revoke all on function private.is_company_member(uuid)                         from public, anon;
revoke all on function private.has_company_role(uuid, public.company_role[])   from public, anon;
revoke all on function private.can_manage_company(uuid)                        from public, anon;
revoke all on function private.shares_company_with(uuid)                       from public, anon;
grant execute on function private.is_company_member(uuid)                       to authenticated, service_role;
grant execute on function private.has_company_role(uuid, public.company_role[]) to authenticated, service_role;
grant execute on function private.can_manage_company(uuid)                      to authenticated, service_role;
grant execute on function private.shares_company_with(uuid)                     to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.companies       enable row level security;
alter table public.profiles        enable row level security;
alter table public.company_members enable row level security;

-- companies: members read; only owners update. No client INSERT/DELETE
-- (companies are provisioned by PRM through admin_create_company()).
create policy companies_select on public.companies
  for select to authenticated
  using (private.is_company_member(id));

create policy companies_update on public.companies
  for update to authenticated
  using (private.has_company_role(id, array['owner']::public.company_role[]))
  with check (private.has_company_role(id, array['owner']::public.company_role[]));

-- profiles: read yourself and people you share a company with; edit only yourself.
create policy profiles_select on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or private.shares_company_with(id));

create policy profiles_update on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- company_members: every member can see the team.
-- Owners manage everyone. Administrators manage non-owners only and can never
-- grant or keep the owner role (checked on both the old and the new row).
-- No client INSERT policy: members are added by admin_create_company() now and
-- by the invitation flow (Phase 2).
create policy company_members_select on public.company_members
  for select to authenticated
  using (private.is_company_member(company_id));

create policy company_members_update on public.company_members
  for update to authenticated
  using (
    private.has_company_role(company_id, array['owner']::public.company_role[])
    or (
      private.has_company_role(company_id, array['admin']::public.company_role[])
      and company_members.role <> 'owner'
    )
  )
  with check (
    private.has_company_role(company_id, array['owner']::public.company_role[])
    or (
      private.has_company_role(company_id, array['admin']::public.company_role[])
      and company_members.role <> 'owner'
    )
  );

create policy company_members_delete on public.company_members
  for delete to authenticated
  using (
    private.has_company_role(company_id, array['owner']::public.company_role[])
    or (
      private.has_company_role(company_id, array['admin']::public.company_role[])
      and company_members.role <> 'owner'
    )
  );

-- ---------------------------------------------------------------------------
-- Table / column privileges (deny by default, grant the minimum)
-- ---------------------------------------------------------------------------
revoke all on public.companies, public.profiles, public.company_members from anon, authenticated;

grant select on public.companies, public.profiles, public.company_members to authenticated;
grant update (name, settings) on public.companies       to authenticated;
grant update (full_name)      on public.profiles        to authenticated;
grant update (role)           on public.company_members to authenticated;
grant delete                  on public.company_members to authenticated;

grant all on public.companies, public.profiles, public.company_members to service_role;

-- ---------------------------------------------------------------------------
-- Provisioning (invite-only pilot): create a company + its first owner.
-- Callable ONLY by service_role (PRM back office / server-side code).
-- ---------------------------------------------------------------------------
create function public.admin_create_company(
  p_name          text,
  p_business_type public.business_type,
  p_owner_id      uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_company_id uuid;
begin
  if not exists (select 1 from public.profiles p where p.id = p_owner_id) then
    raise exception 'Owner profile not found' using errcode = 'P0002';
  end if;

  insert into public.companies (name, business_type)
  values (p_name, p_business_type)
  returning id into v_company_id;

  insert into public.company_members (company_id, user_id, role)
  values (v_company_id, p_owner_id, 'owner');

  return v_company_id;
end;
$$;

revoke all on function public.admin_create_company(text, public.business_type, uuid)
  from public, anon, authenticated;
grant execute on function public.admin_create_company(text, public.business_type, uuid)
  to service_role;
