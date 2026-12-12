-- =============================================================================
-- PRM Business · Migration 2 · Catalog
-- categories, suppliers, products, product_suppliers
--
-- Tenant integrity: every child table carries company_id and references its
-- parent through a COMPOSITE foreign key (id, company_id). A row of company A
-- can therefore never point at a row of company B, even if RLS were bypassed.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- categories
-- ---------------------------------------------------------------------------
create table public.categories (
  id         uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies (id) on delete cascade,
  name       text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint categories_name_valid check (char_length(btrim(name)) between 1 and 80),
  constraint categories_id_company_unique unique (id, company_id)
);
create unique index categories_company_name_uidx on public.categories (company_id, lower(name));

create trigger categories_set_updated_at
  before update on public.categories
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------------
-- suppliers
-- ---------------------------------------------------------------------------
create table public.suppliers (
  id           uuid primary key default gen_random_uuid(),
  company_id   uuid not null references public.companies (id) on delete cascade,
  name         text not null,
  contact_name text,
  email        text,
  phone        text,
  address      text,
  notes        text,
  is_active    boolean not null default true,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint suppliers_name_valid         check (char_length(btrim(name)) between 1 and 160),
  constraint suppliers_contact_name_valid check (contact_name is null or char_length(contact_name) <= 160),
  constraint suppliers_email_valid        check (email is null or char_length(email) <= 254),
  constraint suppliers_phone_valid        check (phone is null or char_length(phone) <= 40),
  constraint suppliers_address_valid      check (address is null or char_length(address) <= 400),
  constraint suppliers_notes_valid        check (notes is null or char_length(notes) <= 2000),
  constraint suppliers_id_company_unique  unique (id, company_id)
);
create index suppliers_company_name_idx on public.suppliers (company_id, name);

create trigger suppliers_set_updated_at
  before update on public.suppliers
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------------
-- products
-- current_stock is NEVER written by clients: column privileges are revoked and a
-- trigger rejects any change that does not come from record_movement().
-- ---------------------------------------------------------------------------
create table public.products (
  id             uuid primary key default gen_random_uuid(),
  company_id     uuid not null references public.companies (id) on delete cascade,
  name           text not null,
  sku            text not null,
  description    text,
  category_id    uuid,
  unit           text not null default 'pza',
  purchase_price numeric(14, 4) not null default 0,
  sale_price     numeric(14, 4) not null default 0,
  current_stock  numeric(14, 3) not null default 0,
  min_stock      numeric(14, 3) not null default 0,
  is_active      boolean not null default true,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  constraint products_name_valid           check (char_length(btrim(name)) between 1 and 200),
  constraint products_sku_valid            check (char_length(sku) between 1 and 64 and sku = btrim(sku)),
  constraint products_description_valid    check (description is null or char_length(description) <= 2000),
  constraint products_unit_valid           check (char_length(btrim(unit)) between 1 and 20),
  constraint products_purchase_price_valid check (purchase_price >= 0),
  constraint products_sale_price_valid     check (sale_price >= 0),
  constraint products_current_stock_valid  check (current_stock >= 0),
  constraint products_min_stock_valid      check (min_stock >= 0),
  constraint products_id_company_unique    unique (id, company_id),
  -- ON DELETE SET NULL (column list) requires PostgreSQL 15+.
  constraint products_category_fk
    foreign key (category_id, company_id)
    references public.categories (id, company_id)
    on delete set null (category_id)
);

create unique index products_company_sku_uidx on public.products (company_id, lower(sku));
create index products_company_name_idx     on public.products (company_id, name);
create index products_company_category_idx on public.products (company_id, category_id);
-- Serves the dashboard / low-stock report.
create index products_low_stock_idx on public.products (company_id)
  where is_active and current_stock <= min_stock;

create trigger products_set_updated_at
  before update on public.products
  for each row execute function private.set_updated_at();

-- Defence in depth for "never overwrite stock without an auditable movement".
-- Primary barrier: no client role has INSERT/UPDATE privilege on current_stock.
-- Second barrier (this trigger): even a role that does have table privileges
-- cannot change it unless record_movement() raised the transaction-local flag.
create function private.guard_product_stock()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_allowed boolean :=
    coalesce(current_setting('prm.allow_stock_write', true), 'off') = 'on';
begin
  if tg_op = 'INSERT' then
    if new.current_stock <> 0 and not v_allowed then
      raise exception 'Initial stock must be recorded through an inventory movement'
        using errcode = '42501';
    end if;
  elsif new.current_stock is distinct from old.current_stock and not v_allowed then
    raise exception 'current_stock can only change through record_movement()'
      using errcode = '42501';
  end if;
  return new;
end;
$$;
revoke all on function private.guard_product_stock() from public;

create trigger products_guard_stock
  before insert or update on public.products
  for each row execute function private.guard_product_stock();

-- ---------------------------------------------------------------------------
-- product_suppliers ("products supplied")
-- ---------------------------------------------------------------------------
create table public.product_suppliers (
  id           uuid primary key default gen_random_uuid(),
  company_id   uuid not null references public.companies (id) on delete cascade,
  product_id   uuid not null,
  supplier_id  uuid not null,
  supplier_sku text,
  last_cost    numeric(14, 4),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint product_suppliers_unique_pair unique (product_id, supplier_id),
  constraint product_suppliers_supplier_sku_valid check (supplier_sku is null or char_length(supplier_sku) <= 64),
  constraint product_suppliers_last_cost_valid    check (last_cost is null or last_cost >= 0),
  constraint product_suppliers_product_fk
    foreign key (product_id, company_id)
    references public.products (id, company_id) on delete cascade,
  constraint product_suppliers_supplier_fk
    foreign key (supplier_id, company_id)
    references public.suppliers (id, company_id) on delete cascade
);
create index product_suppliers_company_idx  on public.product_suppliers (company_id);
create index product_suppliers_supplier_idx on public.product_suppliers (supplier_id);

create trigger product_suppliers_set_updated_at
  before update on public.product_suppliers
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------------
-- Row Level Security: members read; owners/administrators write.
-- Employees are read-only on catalog data (cannot edit prices or delete).
-- ---------------------------------------------------------------------------
alter table public.categories        enable row level security;
alter table public.suppliers         enable row level security;
alter table public.products          enable row level security;
alter table public.product_suppliers enable row level security;

-- categories
create policy categories_select on public.categories for select to authenticated
  using (private.is_company_member(company_id));
create policy categories_insert on public.categories for insert to authenticated
  with check (private.can_manage_company(company_id));
create policy categories_update on public.categories for update to authenticated
  using (private.can_manage_company(company_id))
  with check (private.can_manage_company(company_id));
create policy categories_delete on public.categories for delete to authenticated
  using (private.can_manage_company(company_id));

-- suppliers
create policy suppliers_select on public.suppliers for select to authenticated
  using (private.is_company_member(company_id));
create policy suppliers_insert on public.suppliers for insert to authenticated
  with check (private.can_manage_company(company_id));
create policy suppliers_update on public.suppliers for update to authenticated
  using (private.can_manage_company(company_id))
  with check (private.can_manage_company(company_id));
create policy suppliers_delete on public.suppliers for delete to authenticated
  using (private.can_manage_company(company_id));

-- products
create policy products_select on public.products for select to authenticated
  using (private.is_company_member(company_id));
create policy products_insert on public.products for insert to authenticated
  with check (private.can_manage_company(company_id));
create policy products_update on public.products for update to authenticated
  using (private.can_manage_company(company_id))
  with check (private.can_manage_company(company_id));
create policy products_delete on public.products for delete to authenticated
  using (private.can_manage_company(company_id));

-- product_suppliers
create policy product_suppliers_select on public.product_suppliers for select to authenticated
  using (private.is_company_member(company_id));
create policy product_suppliers_insert on public.product_suppliers for insert to authenticated
  with check (private.can_manage_company(company_id));
create policy product_suppliers_update on public.product_suppliers for update to authenticated
  using (private.can_manage_company(company_id))
  with check (private.can_manage_company(company_id));
create policy product_suppliers_delete on public.product_suppliers for delete to authenticated
  using (private.can_manage_company(company_id));

-- ---------------------------------------------------------------------------
-- Privileges. company_id and (for products) current_stock are deliberately
-- excluded from UPDATE; current_stock is also excluded from INSERT.
-- ---------------------------------------------------------------------------
revoke all on public.categories, public.suppliers, public.products, public.product_suppliers
  from anon, authenticated;

grant select, delete on public.categories, public.suppliers, public.products, public.product_suppliers
  to authenticated;

grant insert (company_id, name)                    on public.categories to authenticated;
grant update (name)                                on public.categories to authenticated;

grant insert (company_id, name, contact_name, email, phone, address, notes, is_active)
  on public.suppliers to authenticated;
grant update (name, contact_name, email, phone, address, notes, is_active)
  on public.suppliers to authenticated;

grant insert (company_id, name, sku, description, category_id, unit,
              purchase_price, sale_price, min_stock, is_active)
  on public.products to authenticated;
grant update (name, sku, description, category_id, unit,
              purchase_price, sale_price, min_stock, is_active)
  on public.products to authenticated;

grant insert (company_id, product_id, supplier_id, supplier_sku, last_cost)
  on public.product_suppliers to authenticated;
grant update (supplier_sku, last_cost) on public.product_suppliers to authenticated;

grant all on public.categories, public.suppliers, public.products, public.product_suppliers
  to service_role;
