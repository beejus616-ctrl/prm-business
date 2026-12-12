-- Structural security checks: RLS everywhere, minimal grants, safe SECURITY DEFINER.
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


select has_table('public', t, 'table exists: ' || t)
from unnest(array[
  'companies','profiles','company_members','categories',
  'suppliers','products','product_suppliers','inventory_movements'
]) as t;

select is(
  (select count(*)::int from pg_class c
   join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity),
  0, 'every table in public has row level security enabled');

select is(
  (select count(*)::int from pg_class c
   join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind = 'r'
     and (has_table_privilege('anon', c.oid, 'select') or has_table_privilege('anon', c.oid, 'insert')
       or has_table_privilege('anon', c.oid, 'update') or has_table_privilege('anon', c.oid, 'delete')
       or has_table_privilege('anon', c.oid, 'truncate'))),
  0, 'anon has no privileges on any public table');

select ok(not has_table_privilege('authenticated', 'public.inventory_movements', 'insert'),   'authenticated cannot INSERT into inventory_movements');
select ok(not has_table_privilege('authenticated', 'public.inventory_movements', 'update'),   'authenticated cannot UPDATE inventory_movements');
select ok(not has_table_privilege('authenticated', 'public.inventory_movements', 'delete'),   'authenticated cannot DELETE from inventory_movements');
select ok(not has_table_privilege('authenticated', 'public.inventory_movements', 'truncate'), 'authenticated cannot TRUNCATE inventory_movements');
select ok(has_table_privilege('authenticated', 'public.inventory_movements', 'select'),       'authenticated can SELECT inventory_movements (RLS-filtered)');

select ok(not has_column_privilege('authenticated', 'public.products', 'current_stock', 'update'), 'authenticated cannot UPDATE products.current_stock');
select ok(not has_column_privilege('authenticated', 'public.products', 'current_stock', 'insert'), 'authenticated cannot INSERT products.current_stock');
select ok(not has_column_privilege('authenticated', 'public.products', 'company_id', 'update'),    'authenticated cannot move a product to another company');
select ok(has_column_privilege('authenticated', 'public.products', 'sale_price', 'update'),        'authenticated can UPDATE sale_price (RLS limits who)');
select ok(not has_column_privilege('authenticated', 'public.company_members', 'user_id', 'update'),'authenticated cannot UPDATE company_members.user_id');
select ok(not has_column_privilege('authenticated', 'public.companies', 'business_type', 'update'),'authenticated cannot UPDATE companies.business_type');

select ok(not has_function_privilege('anon', 'public.admin_create_company(text, public.business_type, uuid)', 'execute'),          'anon cannot execute admin_create_company');
select ok(not has_function_privilege('authenticated', 'public.admin_create_company(text, public.business_type, uuid)', 'execute'), 'authenticated cannot execute admin_create_company');
select ok(has_function_privilege('service_role', 'public.admin_create_company(text, public.business_type, uuid)', 'execute'),      'service_role can execute admin_create_company');
select ok(not has_function_privilege('anon', 'public.record_movement(uuid, uuid, public.movement_type, numeric, text, uuid, numeric, text)', 'execute'),      'anon cannot execute record_movement');
select ok(has_function_privilege('authenticated', 'public.record_movement(uuid, uuid, public.movement_type, numeric, text, uuid, numeric, text)', 'execute'), 'authenticated can execute record_movement');

select is(
  (select count(*)::int from pg_proc p
   join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public', 'private') and p.prosecdef
     and not exists (
       select 1 from unnest(coalesce(p.proconfig, '{}'::text[])) cfg
       where cfg like 'search_path=%')),
  0, 'every SECURITY DEFINER function pins search_path');

select is(
  (select count(*)::int from pg_proc p
   join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public', 'private') and p.prosecdef
     and not exists (
       select 1 from unnest(coalesce(p.proconfig, '{}'::text[])) cfg
       where replace(cfg, ' ', '') in ('search_path=""', 'search_path='))),
  0, 'every SECURITY DEFINER function uses an EMPTY search_path');

select is(
  (select count(*)::int from pg_proc p
   join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'private'
     and has_function_privilege('anon', p.oid, 'execute')),
  0, 'anon cannot execute anything in the private schema');

select has_trigger('public', 'inventory_movements', 'inventory_movements_no_update_delete', 'append-only trigger (update/delete) exists');
select has_trigger('public', 'inventory_movements', 'inventory_movements_no_truncate',      'append-only trigger (truncate) exists');
select has_trigger('public', 'products', 'products_guard_stock',                            'stock guard trigger exists');
select has_trigger('public', 'company_members', 'company_members_protect_last_owner',      'last-owner trigger exists');
select has_trigger('auth', 'users', 'on_auth_user_created',                                 'profile bootstrap trigger exists');

select * from finish();
rollback;
