-- Value constraints and referential integrity.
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


-- Profile bootstrap from auth.users
select is((select count(*)::int from public.profiles where id in ('a1a1a1a1-0000-0000-0000-000000000001','a1a1a1a1-0000-0000-0000-000000000002','a1a1a1a1-0000-0000-0000-000000000003','b1b1b1b1-0000-0000-0000-000000000001','c1c1c1c1-0000-0000-0000-000000000001')), 5, 'a profile was created for every auth user');
select is((select full_name from public.profiles where id = 'a1a1a1a1-0000-0000-0000-000000000001'), 'owner.a@test.local', 'profile name taken from user metadata');

-- Products: value constraints
select throws_ok($$insert into public.products (company_id, name, sku, purchase_price) values ('a0a0a0a0-0000-0000-0000-000000000000', 'X', 'V-1', -1)$$, '23514', null, 'negative purchase price rejected');
select throws_ok($$insert into public.products (company_id, name, sku, sale_price) values ('a0a0a0a0-0000-0000-0000-000000000000', 'X', 'V-2', -1)$$,     '23514', null, 'negative sale price rejected');
select throws_ok($$insert into public.products (company_id, name, sku, min_stock) values ('a0a0a0a0-0000-0000-0000-000000000000', 'X', 'V-3', -1)$$,      '23514', null, 'negative minimum stock rejected');
select throws_ok($$insert into public.products (company_id, name, sku) values ('a0a0a0a0-0000-0000-0000-000000000000', '   ', 'V-4')$$,                    '23514', null, 'blank product name rejected');
select throws_ok($$insert into public.products (company_id, name, sku) values ('a0a0a0a0-0000-0000-0000-000000000000', 'X', '')$$,                        '23514', null, 'empty SKU rejected');
select throws_ok($$insert into public.products (company_id, name, sku) values ('a0a0a0a0-0000-0000-0000-000000000000', 'X', ' V-5 ')$$,                   '23514', null, 'SKU with surrounding whitespace rejected');
select throws_ok($$insert into public.products (company_id, name, sku, unit) values ('a0a0a0a0-0000-0000-0000-000000000000', 'X', 'V-6', '')$$,           '23514', null, 'empty unit rejected');
select throws_ok($$insert into public.products (company_id, name, sku, min_stock) values ('a0a0a0a0-0000-0000-0000-000000000000', 'X', 'V-7', 1e12)$$,    '22003', null, 'numeric overflow rejected');
select throws_ok($$insert into public.products (company_id, name, sku) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Dup', 'A-001')$$,                 '23505', null, 'duplicate SKU in the same company rejected');
select throws_ok($$insert into public.products (company_id, name, sku) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Dup', 'a-001')$$,                 '23505', null, 'SKU uniqueness is case-insensitive');
select lives_ok($$insert into public.products (company_id, name, sku) values ('b0b0b0b0-0000-0000-0000-000000000000', 'Same SKU, other tenant', 'A-001')$$, 'the same SKU may exist in another company');
select lives_ok($$insert into public.products (company_id, name, sku, current_stock) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Decimal', 'DEC-1', 0)$$,  'zero initial stock is allowed');

-- The CHECK constraint holds even if the stock guard is lifted deliberately.
do $$ begin perform set_config('prm.allow_stock_write', 'on', true); end $$;
select throws_ok($$update public.products set current_stock = -1 where id = 'd0a00000-0000-0000-0000-000000000001'$$, '23514', null, 'negative stock violates the CHECK constraint');
do $$ begin perform set_config('prm.allow_stock_write', 'off', true); end $$;

-- Categories / suppliers / companies / memberships
select throws_ok($$insert into public.categories (company_id, name) values ('a0a0a0a0-0000-0000-0000-000000000000', 'herramientas a')$$, '23505', null, 'category names are unique per company (case-insensitive)');
select lives_ok($$insert into public.categories (company_id, name) values ('b0b0b0b0-0000-0000-0000-000000000000', 'Herramientas A')$$,   'the same category name may exist in another company');
select throws_ok($$insert into public.categories (company_id, name) values ('a0a0a0a0-0000-0000-0000-000000000000', '  ')$$,             '23514', null, 'blank category name rejected');
select throws_ok($$insert into public.suppliers (company_id, name) values ('a0a0a0a0-0000-0000-0000-000000000000', '')$$,               '23514', null, 'blank supplier name rejected');
select throws_ok($$update public.companies set currency = 'mxn' where id = 'a0a0a0a0-0000-0000-0000-000000000000'$$,                       '23514', null, 'currency must be a 3-letter uppercase code');
select throws_ok($$update public.companies set settings = '[]'::jsonb where id = 'a0a0a0a0-0000-0000-0000-000000000000'$$,                  '23514', null, 'company settings must be a JSON object');
select throws_ok($$insert into public.company_members (company_id, user_id, role) values ('a0a0a0a0-0000-0000-0000-000000000000', 'a1a1a1a1-0000-0000-0000-000000000003', 'employee')$$, '23505', null, 'a user can belong to a company only once');
select throws_ok($$insert into public.company_members (company_id, user_id, role) values ('a0a0a0a0-0000-0000-0000-000000000000', '99999999-9999-9999-9999-999999999999', 'employee')$$, '23503', null, 'membership requires an existing profile');
select throws_ok($$insert into public.company_members (company_id, user_id, role) values ('99999999-9999-9999-9999-999999999999', 'c1c1c1c1-0000-0000-0000-000000000001', 'employee')$$, '23503', null, 'membership requires an existing company');

-- product_suppliers
select lives_ok($$insert into public.product_suppliers (company_id, product_id, supplier_id, last_cost) values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000002', '50a00000-0000-0000-0000-000000000001', 3)$$, 'a product can be linked to a supplier of the same company');
select throws_ok($$insert into public.product_suppliers (company_id, product_id, supplier_id) values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000002', '50a00000-0000-0000-0000-000000000001')$$, '23505', null, 'a product/supplier pair is unique');
select throws_ok($$insert into public.product_suppliers (company_id, product_id, supplier_id, last_cost) values ('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', '50a00000-0000-0000-0000-000000000001', -1)$$, '23514', null, 'negative supplier cost rejected');

-- History protects referenced rows (a product/supplier/company with movements cannot be deleted).
reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"a1a1a1a1-0000-0000-0000-000000000001","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select lives_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 3, 'Compra', '50a00000-0000-0000-0000-000000000001')$$, 'seed one movement with a supplier');
reset role;
select throws_ok($$delete from public.products where id = 'd0a00000-0000-0000-0000-000000000001'$$,   '23503', null, 'a product with movements cannot be deleted (deactivate it instead)');
select throws_ok($$delete from public.suppliers where id = '50a00000-0000-0000-0000-000000000001'$$,  '23503', null, 'a supplier referenced by movements cannot be deleted');
select throws_ok($$delete from public.companies where id = 'a0a0a0a0-0000-0000-0000-000000000000'$$,   '23503', null, 'a company with movement history cannot be deleted');

-- Deleting things WITHOUT history behaves as designed.
select lives_ok($$delete from public.categories where id = 'c0a00000-0000-0000-0000-000000000001'$$, 'a category can be deleted');
select is((select category_id from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), null::uuid, 'deleting a category only nulls category_id (company_id kept)');
select is((select company_id from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 'a0a0a0a0-0000-0000-0000-000000000000'::uuid, 'product still belongs to its company');
select lives_ok($$delete from public.products where id = 'd0a00000-0000-0000-0000-000000000002'$$, 'a product without movements can be deleted');
select is((select count(*)::int from public.product_suppliers where product_id = 'd0a00000-0000-0000-0000-000000000002'), 0, 'its supplier links are removed by cascade');

select * from finish();
rollback;
