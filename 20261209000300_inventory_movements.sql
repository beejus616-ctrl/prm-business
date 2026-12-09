-- =============================================================================
-- PRM Business · Migration 3 · Inventory movements
--
-- inventory_movements is an append-only ledger. The ONLY way to change stock is
-- public.record_movement(), which locks the product row, validates, inserts the
-- movement and updates products.current_stock in a single transaction.
--
-- NOTE: record_movement() is the minimal, secure write path needed to make the
-- ledger usable and testable now. The movement UI, history screens and
-- concurrency stress tests belong to Phase 4.
-- =============================================================================

create table public.inventory_movements (
  id           uuid primary key default gen_random_uuid(),
  company_id   uuid not null references public.companies (id) on delete restrict,
  product_id   uuid not null,
  type         public.movement_type not null,
  -- Signed delta: entries/returns > 0, exits < 0, adjustments either sign.
  quantity     numeric(14, 3) not null,
  stock_before numeric(14, 3) not null,
  stock_after  numeric(14, 3) not null,
  reason       text,
  supplier_id  uuid,
  unit_cost    numeric(14, 4),
  reference    text,
  created_by   uuid not null references public.profiles (id) on delete restrict,
  created_at   timestamptz not null default now(),

  constraint inventory_movements_product_fk
    foreign key (product_id, company_id)
    references public.products (id, company_id) on delete restrict,
  constraint inventory_movements_supplier_fk
    foreign key (supplier_id, company_id)
    references public.suppliers (id, company_id) on delete restrict,

  constraint inventory_movements_quantity_nonzero check (quantity <> 0),
  constraint inventory_movements_sign_matches_type check (
    (type in ('entry', 'return') and quantity > 0)
    or (type = 'exit' and quantity < 0)
    or type = 'adjustment'
  ),
  constraint inventory_movements_stock_before_valid check (stock_before >= 0),
  constraint inventory_movements_stock_after_valid  check (stock_after >= 0),
  constraint inventory_movements_balance_consistent check (stock_after = stock_before + quantity),
  constraint inventory_movements_adjustment_needs_reason
    check (type <> 'adjustment' or char_length(btrim(coalesce(reason, ''))) > 0),
  constraint inventory_movements_supplier_only_on_entry
    check (supplier_id is null or type = 'entry'),
  constraint inventory_movements_unit_cost_valid check (unit_cost is null or unit_cost >= 0),
  constraint inventory_movements_reason_valid    check (reason is null or char_length(reason) <= 500),
  constraint inventory_movements_reference_valid check (reference is null or char_length(reference) <= 120)
);

create index inventory_movements_company_created_idx
  on public.inventory_movements (company_id, created_at desc);
create index inventory_movements_product_created_idx
  on public.inventory_movements (product_id, created_at desc);
create index inventory_movements_company_type_idx
  on public.inventory_movements (company_id, type, created_at desc);
create index inventory_movements_supplier_idx
  on public.inventory_movements (supplier_id) where supplier_id is not null;
create index inventory_movements_created_by_idx
  on public.inventory_movements (created_by);

-- ---------------------------------------------------------------------------
-- Append-only: reject UPDATE, DELETE and TRUNCATE for every role.
-- (Table owners/superusers can still disable triggers deliberately; that is an
-- infrastructure-level action, not reachable from the application.)
-- ---------------------------------------------------------------------------
create function private.forbid_movement_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'inventory_movements is append-only: % is not allowed', tg_op
    using errcode = '42501';
end;
$$;
revoke all on function private.forbid_movement_change() from public;

create trigger inventory_movements_no_update_delete
  before update or delete on public.inventory_movements
  for each row execute function private.forbid_movement_change();

create trigger inventory_movements_no_truncate
  before truncate on public.inventory_movements
  for each statement execute function private.forbid_movement_change();

-- ---------------------------------------------------------------------------
-- RLS + privileges: members can READ their company's ledger. Nobody can write
-- to it directly; there is intentionally no INSERT/UPDATE/DELETE policy.
-- ---------------------------------------------------------------------------
alter table public.inventory_movements enable row level security;

create policy inventory_movements_select on public.inventory_movements
  for select to authenticated
  using (private.is_company_member(company_id));

revoke all on public.inventory_movements from anon, authenticated;
grant select on public.inventory_movements to authenticated;
grant all on public.inventory_movements to service_role;

-- ---------------------------------------------------------------------------
-- record_movement(): the single write path for stock.
--
-- Input conventions
--   entry / return : p_quantity > 0   (adds stock)
--   exit           : p_quantity > 0   (removes that amount)
--   adjustment     : p_quantity signed, <> 0; reason required; owner/admin only
--
-- Authorization derives from auth.uid() (the caller's JWT), never from a
-- parameter. created_by is always the caller. The product row is locked
-- (FOR UPDATE) so concurrent movements on the same product serialise and can
-- never drive stock negative; CHECK constraints are the last line of defence.
-- ---------------------------------------------------------------------------
create function public.record_movement(
  p_company_id  uuid,
  p_product_id  uuid,
  p_type        public.movement_type,
  p_quantity    numeric,
  p_reason      text    default null,
  p_supplier_id uuid    default null,
  p_unit_cost   numeric default null,
  p_reference   text    default null
)
returns public.inventory_movements
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user      uuid := (select auth.uid());
  v_role      public.company_role;
  v_product   public.products%rowtype;
  v_delta     numeric(14, 3);
  v_new_stock numeric(14, 3);
  v_movement  public.inventory_movements%rowtype;
begin
  if v_user is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  select m.role into v_role
  from public.company_members m
  where m.company_id = p_company_id
    and m.user_id = v_user;

  if v_role is null then
    raise exception 'Not a member of this company' using errcode = '42501';
  end if;

  if p_type = 'adjustment' and v_role not in ('owner', 'admin') then
    raise exception 'Only owners and administrators can record adjustments'
      using errcode = '42501';
  end if;

  if p_quantity is null or p_quantity = 0 then
    raise exception 'Quantity must be a non-zero number' using errcode = '23514';
  end if;

  if p_quantity <> round(p_quantity, 3) then
    raise exception 'Quantity supports at most 3 decimal places' using errcode = '23514';
  end if;

  if p_type <> 'adjustment' and p_quantity < 0 then
    raise exception 'Quantity must be positive for entries, exits and returns'
      using errcode = '23514';
  end if;

  v_delta := case when p_type = 'exit' then -p_quantity else p_quantity end;

  -- Serialise concurrent movements on the same product.
  select * into v_product
  from public.products p
  where p.id = p_product_id
    and p.company_id = p_company_id
  for update;

  if not found then
    raise exception 'Product not found' using errcode = 'P0002';
  end if;

  if not v_product.is_active then
    raise exception 'Inactive products cannot receive movements' using errcode = '55000';
  end if;

  if p_supplier_id is not null then
    if p_type <> 'entry' then
      raise exception 'A supplier can only be recorded on stock entries'
        using errcode = '23514';
    end if;
    if not exists (
      select 1 from public.suppliers s
      where s.id = p_supplier_id and s.company_id = p_company_id
    ) then
      raise exception 'Supplier not found' using errcode = 'P0002';
    end if;
  end if;

  v_new_stock := v_product.current_stock + v_delta;
  if v_new_stock < 0 then
    raise exception 'Insufficient stock: available %, requested change %',
      v_product.current_stock, v_delta
      using errcode = '23514';
  end if;

  -- Raise the transaction-local flag only around the stock write.
  perform set_config('prm.allow_stock_write', 'on', true);
  update public.products
     set current_stock = v_new_stock
   where id = v_product.id;
  perform set_config('prm.allow_stock_write', 'off', true);

  insert into public.inventory_movements (
    company_id, product_id, type, quantity, stock_before, stock_after,
    reason, supplier_id, unit_cost, reference, created_by
  )
  values (
    p_company_id, p_product_id, p_type, v_delta, v_product.current_stock, v_new_stock,
    nullif(btrim(p_reason), ''), p_supplier_id, p_unit_cost, nullif(btrim(p_reference), ''), v_user
  )
  returning * into v_movement;

  return v_movement;
end;
$$;

revoke all on function public.record_movement(
  uuid, uuid, public.movement_type, numeric, text, uuid, numeric, text
) from public, anon;
grant execute on function public.record_movement(
  uuid, uuid, public.movement_type, numeric, text, uuid, numeric, text
) to authenticated;
