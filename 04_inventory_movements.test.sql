-- Inventory engine invariants: atomic stock, append-only ledger, invalid values.
begin;
create extension if not exists pgtap with schema extensions;
select * from no_plan();

-- ---------------------------------------------------------------------------
-- Fixture (runs as the postgres superuser; everything is rolled back at the end)
--   Company A: owner_a, admin_a, emp_a   | Company B: owner_b | outsider: no company
-- ---------------------------------------------------------------------------
insert into auth.users (id, instance_id, aud, role, email, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select u.id, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
       u.email, '{}'::jsonb, jsonb_build_object('full_name', u.email), now(), now()
from (values
  ('a1a1a1a1-0000-0000-0000-000000000001'::uuid,  'owner.a@test.local'),
  ('a1a1a1a1-0000-0000-0000-000000000002'::uuid,  'admin.a@test.local'),
  ('a1a1a1a1-0000-0000-0000-000000000003'::uuid,    'emp.a@test.local'),
  ('b1b1b1b1-0000-0000-0000-000000000001'::uuid,  'owner.b@test.local'),
  ('c1c1c1c1-0000-0000-0000-000000000001'::uuid, 'outsider@test.local')
) as u(id, email);

insert into public.companies (id, name) values
  ('a0a0a0a0-0000-0000-0000-000000000000', 'Ferreteria A'),
  ('b0b0b0b0-0000-0000-0000-000000000000', 'Ferreteria B');

insert into public.company_members (company_id, user_id, role) values
  ('a0a0a0a0-0000-0000-0000-000000000000', 'a1a1a1a1-0000-0000-0000-000000000001', 'owner'),
  ('a0a0a0a0-0000-0000-0000-000000000000', 'a1a1a1a1-0000-0000-0000-000000000002', 'admin'),
  ('a0a0a0a0-0000-0000-0000-000000000000', 'a1a1a1a1-0000-0000-0000-000000000003',   'employee'),
  ('b0b0b0b0-0000-0000-0000-000000000000', 'b1b1b1b1-0000-0000-0000-000000000001', 'owner');

insert into public.categories (id, company_id, name) values
  ('c0a00000-0000-0000-0000-000000000001', 'a0a0a0a0-0000-0000-0000-000000000000', 'Herramientas A'),
  ('c0b00000-0000-0000-0000-000000000001', 'b0b0b0b0-0000-0000-0000-000000000000', 'Herramientas B');

insert into public.suppliers (id, company_id, name) values
  ('50a00000-0000-0000-0000-000000000001', 'a0a0a0a0-0000-0000-0000-000000000000', 'Proveedor A'),
  ('50b00000-0000-0000-0000-000000000001', 'b0b0b0b0-0000-0000-0000-000000000000', 'Proveedor B');

insert into public.products (id, company_id, name, sku, category_id, purchase_price, sale_price, min_stock) values
  ('d0a00000-0000-0000-0000-000000000001', 'a0a0a0a0-0000-0000-0000-000000000000', 'Producto A1', 'A-001', 'c0a00000-0000-0000-0000-000000000001', 10, 20, 5),
  ('d0a00000-0000-0000-0000-000000000002', 'a0a0a0a0-0000-0000-0000-000000000000', 'Producto A2', 'A-002', null,        1,  2, 0),
  ('d0b00000-0000-0000-0000-000000000001', 'b0b0b0b0-0000-0000-0000-000000000000', 'Producto B1', 'B-001', 'c0b00000-0000-0000-0000-000000000001', 10, 20, 5);


reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"a1a1a1a1-0000-0000-0000-000000000001","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select is((select stock_after from public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 10, 'Compra', '50a00000-0000-0000-0000-000000000001', 5.5, 'FAC-1')),
  10::numeric, 'entry of 10 gives stock_after = 10');
select is((select current_stock from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 10::numeric, 'product stock updated to 10');

select is((select quantity from public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'exit', 4, 'Venta')),
  -4::numeric, 'exit is stored as a negative quantity');
select is((select current_stock from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 6::numeric, 'stock is 6 after exiting 4');

select is((select stock_after from public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'adjustment', -1.5, 'Merma')),
  4.5::numeric, 'decimal adjustment works (4.5)');
select is((select stock_after from public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'return', 2, 'Devolucion cliente')),
  6.5::numeric, 'return adds stock (6.5)');
select is((select stock_before from public.inventory_movements where reference = 'FAC-1'), 0::numeric, 'movement records stock_before');
select is((select supplier_id from public.inventory_movements where reference = 'FAC-1'), '50a00000-0000-0000-0000-000000000001'::uuid, 'entry records the optional supplier');
select is((select created_by from public.inventory_movements where reference = 'FAC-1'), 'a1a1a1a1-0000-0000-0000-000000000001'::uuid, 'created_by is the authenticated caller');
select is((select count(*)::int from public.inventory_movements where product_id = 'd0a00000-0000-0000-0000-000000000001'), 4, 'four ledger rows were written');

-- Invalid operations are rejected and leave NO trace (statement is atomic).
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'exit', 100, 'Venta')$$,        '23514', null, 'cannot exit more than available (no negative stock)');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'adjustment', -7, 'Merma')$$,     '23514', null, 'adjustment cannot drive stock negative');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 0)$$,                     '23514', null, 'zero quantity is rejected');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', -5)$$,                    '23514', null, 'negative entry quantity is rejected');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'exit', -5)$$,                     '23514', null, 'negative exit quantity is rejected');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1.2345)$$,                '23514', null, 'more than 3 decimals is rejected');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', null)$$,                  '23514', null, 'null quantity is rejected');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'adjustment', 1)$$,                '23514', null, 'adjustment without a reason is rejected');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'exit', 1, 'x', '50a00000-0000-0000-0000-000000000001')$$,    '23514', null, 'a supplier is only allowed on entries');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1, 'x', '50b00000-0000-0000-0000-000000000001')$$,   'P0002', null, 'a supplier of another company is rejected');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1, 'x', null, -1)$$,      '23514', null, 'negative unit cost is rejected');
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', '00000000-0000-0000-0000-00000000dead', 'entry', 1)$$, 'P0002', null, 'unknown product is rejected');

select is((select current_stock from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 6.5::numeric, 'rejected operations did not change stock');
select is((select count(*)::int from public.inventory_movements where product_id = 'd0a00000-0000-0000-0000-000000000001'), 4, 'rejected operations wrote no ledger rows');

-- Inactive products cannot receive movements.
reset role;
update public.products set is_active = false where id = 'd0a00000-0000-0000-0000-000000000002';
reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"a1a1a1a1-0000-0000-0000-000000000001","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select throws_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000002', 'entry', 1)$$, '55000', null, 'inactive products reject movements');

-- Stock cannot be written directly.
select throws_ok($$update public.products set current_stock = 999 where id = 'd0a00000-0000-0000-0000-000000000001'$$, '42501', null, 'client cannot UPDATE current_stock');
select throws_ok($$insert into public.products (company_id, name, sku, current_stock) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Fraude', 'F-1', 50)$$, '42501', null, 'client cannot INSERT with initial stock');

-- Ledger is append-only for clients.
select throws_ok($$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, created_by)
  values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1, 6.5, 7.5, 'a1a1a1a1-0000-0000-0000-000000000001')$$, '42501', null, 'client cannot INSERT movements directly');
select throws_ok($$update public.inventory_movements set quantity = 1$$,   '42501', null, 'client cannot UPDATE movements');
select throws_ok($$delete from public.inventory_movements$$,               '42501', null, 'client cannot DELETE movements');
select throws_ok($$truncate public.inventory_movements$$,                  '42501', null, 'client cannot TRUNCATE movements');

-- Even privileged roles hit the immutability triggers.
reset role;
select throws_ok($$update public.inventory_movements set quantity = 1$$,   '42501', null, 'postgres cannot UPDATE movements (trigger)');
select throws_ok($$delete from public.inventory_movements$$,               '42501', null, 'postgres cannot DELETE movements (trigger)');
select throws_ok($$truncate public.inventory_movements$$,                  '42501', null, 'postgres cannot TRUNCATE movements (trigger)');
reset role;
do $$ begin perform set_config('role', 'service_role', true); end $$;
select throws_ok($$update public.inventory_movements set reason = 'editado'$$, '42501', null, 'service_role cannot UPDATE movements (trigger)');
select throws_ok($$delete from public.inventory_movements$$,                   '42501', null, 'service_role cannot DELETE movements (trigger)');

reset role;
select throws_ok($$update public.products set current_stock = 999 where id = 'd0a00000-0000-0000-0000-000000000001'$$, '42501', null, 'postgres cannot UPDATE current_stock outside record_movement (trigger)');
select throws_ok($$insert into public.products (company_id, name, sku, current_stock) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Fraude', 'F-2', 5)$$, '42501', null, 'postgres cannot INSERT non-zero stock (trigger)');

-- Table CHECK constraints are the last line of defence (direct inserts as postgres).
select throws_ok($$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, created_by)
  values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1, 6.5, 99, 'a1a1a1a1-0000-0000-0000-000000000001')$$,  '23514', null, 'balance must equal before + quantity');
select throws_ok($$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, created_by)
  values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'exit', 1, 6.5, 7.5, 'a1a1a1a1-0000-0000-0000-000000000001')$$,  '23514', null, 'an exit must have a negative quantity');
select throws_ok($$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, created_by)
  values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', -1, 6.5, 5.5, 'a1a1a1a1-0000-0000-0000-000000000001')$$, '23514', null, 'an entry must have a positive quantity');
select throws_ok($$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, created_by)
  values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'exit', -10, 6.5, -3.5, 'a1a1a1a1-0000-0000-0000-000000000001')$$, '23514', null, 'a movement cannot leave negative stock');
select throws_ok($$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, created_by)
  values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 0, 6.5, 6.5, 'a1a1a1a1-0000-0000-0000-000000000001')$$, '23514', null, 'zero-quantity movements are rejected');
select throws_ok($$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, created_by)
  values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'adjustment', 1, 6.5, 7.5, 'a1a1a1a1-0000-0000-0000-000000000001')$$, '23514', null, 'adjustments require a reason (table constraint)');
select throws_ok($$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, supplier_id, created_by)
  values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'exit', -1, 6.5, 5.5, '50a00000-0000-0000-0000-000000000001', 'a1a1a1a1-0000-0000-0000-000000000001')$$, '23514', null, 'suppliers only on entries (table constraint)');

-- Ledger and stock always agree.
select is(
  (select count(*)::int from public.products p
   where p.current_stock <> coalesce((select sum(m.quantity) from public.inventory_movements m where m.product_id = p.id), 0)),
  0, 'for every product, SUM(movements) = current_stock');

select * from finish();
rollback;
