-- Cross-company data isolation.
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


-- Company B records a movement so there is B ledger data to (fail to) read.
reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"b1b1b1b1-0000-0000-0000-000000000001","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select lives_ok(
  $$select public.record_movement('b0b0b0b0-0000-0000-0000-000000000000', 'd0b00000-0000-0000-0000-000000000001', 'entry', 5, 'Stock inicial B')$$,
  'owner B can record a movement in company B');

reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"a1a1a1a1-0000-0000-0000-000000000001","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select is((select count(*)::int from public.companies), 1, 'owner A sees exactly one company');
select is((select id from public.companies), 'a0a0a0a0-0000-0000-0000-000000000000'::uuid, '... and it is company A');
select is((select count(*)::int from public.products), 2, 'owner A sees only company A products');
select is((select count(*)::int from public.products where company_id = 'b0b0b0b0-0000-0000-0000-000000000000'), 0, 'owner A cannot read company B products');
select is((select count(*)::int from public.categories), 1, 'owner A sees only company A categories');
select is((select count(*)::int from public.suppliers), 1, 'owner A sees only company A suppliers');
select is((select count(*)::int from public.company_members), 3, 'owner A sees only company A members');
select is((select count(*)::int from public.profiles), 3, 'owner A sees only profiles of colleagues (3, none from B)');
select is((select count(*)::int from public.inventory_movements), 0, 'owner A sees none of company B''s movements');

select throws_ok(
  $$insert into public.products (company_id, name, sku) values ('b0b0b0b0-0000-0000-0000-000000000000', 'Intruso', 'X-1')$$,
  '42501', null, 'owner A cannot insert a product into company B');
select throws_ok(
  $$insert into public.categories (company_id, name) values ('b0b0b0b0-0000-0000-0000-000000000000', 'Intruso')$$,
  '42501', null, 'owner A cannot insert a category into company B');
select throws_ok(
  $$insert into public.company_members (company_id, user_id, role) values ('b0b0b0b0-0000-0000-0000-000000000000', 'a1a1a1a1-0000-0000-0000-000000000001', 'owner')$$,
  '42501', null, 'owner A cannot add itself to company B');
select lives_ok(
  $$update public.products set name = 'Hackeado' where id = 'd0b00000-0000-0000-0000-000000000001'$$,
  'update of a company B product is silently filtered by RLS (0 rows)');
select lives_ok(
  $$delete from public.products where id = 'd0b00000-0000-0000-0000-000000000001'$$,
  'delete of a company B product is silently filtered by RLS (0 rows)');
select lives_ok(
  $$update public.companies set name = 'Hackeada' where id = 'b0b0b0b0-0000-0000-0000-000000000000'$$,
  'update of company B is silently filtered by RLS (0 rows)');
select throws_ok(
  $$select public.record_movement('b0b0b0b0-0000-0000-0000-000000000000', 'd0b00000-0000-0000-0000-000000000001', 'entry', 1)$$,
  '42501', null, 'owner A cannot record a movement in company B');
select throws_ok(
  $$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0b00000-0000-0000-0000-000000000001', 'entry', 1)$$,
  'P0002', null, 'passing company A with a company B product id finds no product');
select throws_ok(
  $$update public.products set company_id = 'b0b0b0b0-0000-0000-0000-000000000000' where id = 'd0a00000-0000-0000-0000-000000000001'$$,
  '42501', null, 'a product cannot be re-assigned to another company');

reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"c1c1c1c1-0000-0000-0000-000000000001","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select is((select count(*)::int from public.companies), 0,         'outsider sees no companies');
select is((select count(*)::int from public.products), 0,          'outsider sees no products');
select is((select count(*)::int from public.company_members), 0,   'outsider sees no memberships');
select is((select count(*)::int from public.inventory_movements), 0,'outsider sees no movements');
select is((select count(*)::int from public.profiles), 1,          'outsider sees only its own profile');
select throws_ok(
  $$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1)$$,
  '42501', null, 'outsider cannot record movements');

reset role;
do $$ begin perform set_config('request.jwt.claims', '', true); perform set_config('role', 'anon', true); end $$;
select throws_ok($$select * from public.products$$,            '42501', null, 'anon cannot read products');
select throws_ok($$select * from public.inventory_movements$$, '42501', null, 'anon cannot read movements');
select throws_ok($$select * from public.companies$$,           '42501', null, 'anon cannot read companies');
select throws_ok(
  $$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1)$$,
  '42501', null, 'anon cannot execute record_movement');

-- Unauthenticated JWT with the authenticated role (no sub claim).
reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select throws_ok(
  $$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1)$$,
  '28000', null, 'record_movement requires an authenticated user (auth.uid() not null)');

reset role;
select is((select name from public.products where id = 'd0b00000-0000-0000-0000-000000000001'), 'Producto B1', 'company B product untouched');
select is((select name from public.companies where id = 'b0b0b0b0-0000-0000-0000-000000000000'), 'Ferreteria B', 'company B name untouched');
select is((select company_id from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 'a0a0a0a0-0000-0000-0000-000000000000'::uuid, 'company A product still belongs to A');

-- Composite foreign keys block cross-tenant references even without RLS (postgres bypasses RLS).
select throws_ok(
  $$insert into public.products (company_id, name, sku, category_id) values ('a0a0a0a0-0000-0000-0000-000000000000', 'X', 'X-9', 'c0b00000-0000-0000-0000-000000000001')$$,
  '23503', null, 'product of A cannot reference a category of B');
select throws_ok(
  $$insert into public.product_suppliers (company_id, product_id, supplier_id) values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', '50b00000-0000-0000-0000-000000000001')$$,
  '23503', null, 'product_suppliers cannot link A product to B supplier');
select throws_ok(
  $$insert into public.product_suppliers (company_id, product_id, supplier_id) values ('b0b0b0b0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', '50b00000-0000-0000-0000-000000000001')$$,
  '23503', null, 'product_suppliers cannot link B company row to A product');
select throws_ok(
  $$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, created_by)
    values ('b0b0b0b0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1, 0, 1, 'b1b1b1b1-0000-0000-0000-000000000001')$$,
  '23503', null, 'a movement of B cannot reference a product of A');
select throws_ok(
  $$insert into public.inventory_movements (company_id, product_id, type, quantity, stock_before, stock_after, supplier_id, created_by)
    values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 1, 0, 1, '50b00000-0000-0000-0000-000000000001', 'a1a1a1a1-0000-0000-0000-000000000001')$$,
  '23503', null, 'a movement of A cannot reference a supplier of B');

select * from finish();
rollback;
