-- Role permissions: employee / administrator / owner, and privilege-escalation attempts.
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


-- ===== Employee ============================================================
reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"a1a1a1a1-0000-0000-0000-000000000003","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select is((select count(*)::int from public.products), 2, 'employee can view products');
select is((select count(*)::int from public.company_members), 3, 'employee can view the team');

select throws_ok(
  $$insert into public.products (company_id, name, sku) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Nuevo', 'N-1')$$,
  '42501', null, 'employee cannot create products');
select throws_ok(
  $$insert into public.categories (company_id, name) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Nueva')$$,
  '42501', null, 'employee cannot create categories');
select throws_ok(
  $$insert into public.suppliers (company_id, name) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Nuevo')$$,
  '42501', null, 'employee cannot create suppliers');
select lives_ok($$update public.products set sale_price = 999 where id = 'd0a00000-0000-0000-0000-000000000001'$$, 'employee price update runs but is filtered by RLS');
select lives_ok($$delete from public.products where id = 'd0a00000-0000-0000-0000-000000000001'$$,               'employee delete runs but is filtered by RLS');
select lives_ok($$update public.companies set name = 'Mia' where id = 'a0a0a0a0-0000-0000-0000-000000000000'$$,    'employee company update is filtered by RLS');
select lives_ok($$update public.company_members set role = 'owner' where user_id = 'a1a1a1a1-0000-0000-0000-000000000003'$$, 'employee self-promotion is filtered by RLS');
select lives_ok($$delete from public.company_members where user_id = 'a1a1a1a1-0000-0000-0000-000000000002'$$,  'employee removal of a member is filtered by RLS');

select lives_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'entry', 20, 'Compra')$$, 'employee can record an entry');
select lives_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'exit', 3, 'Venta')$$,    'employee can record an exit');
select lives_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'return', 1, 'Devolucion')$$, 'employee can record a return');
select throws_ok(
  $$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'adjustment', -1, 'Merma')$$,
  '42501', null, 'employee cannot record adjustments');

reset role;
select is((select sale_price from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 20::numeric, 'employee did not change the price');
select ok(exists (select 1 from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 'employee did not delete the product');
select is((select name from public.companies where id = 'a0a0a0a0-0000-0000-0000-000000000000'), 'Ferreteria A', 'employee did not rename the company');
select is((select role::text from public.company_members where user_id = 'a1a1a1a1-0000-0000-0000-000000000003'), 'employee', 'employee is still an employee');
select ok(exists (select 1 from public.company_members where user_id = 'a1a1a1a1-0000-0000-0000-000000000002'), 'employee did not remove the admin');
select is((select current_stock from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 18::numeric, 'stock reflects +20 -3 +1');

-- ===== Administrator =======================================================
reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"a1a1a1a1-0000-0000-0000-000000000002","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select lives_ok(
  $$insert into public.products (company_id, name, sku, sale_price) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Tornillo', 'T-1', 1.5)$$,
  'admin can create products');
select lives_ok($$update public.products set sale_price = 25 where id = 'd0a00000-0000-0000-0000-000000000001'$$, 'admin can update prices');
select lives_ok($$insert into public.categories (company_id, name) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Tornilleria')$$, 'admin can create categories');
select lives_ok($$insert into public.suppliers (company_id, name) values ('a0a0a0a0-0000-0000-0000-000000000000', 'Proveedor Nuevo')$$, 'admin can create suppliers');
select lives_ok($$delete from public.products where sku = 'T-1'$$, 'admin can delete a product without history');
select lives_ok($$select public.record_movement('a0a0a0a0-0000-0000-0000-000000000000', 'd0a00000-0000-0000-0000-000000000001', 'adjustment', -1.5, 'Merma')$$, 'admin can record adjustments');

select lives_ok($$update public.companies set name = 'Admin Rename' where id = 'a0a0a0a0-0000-0000-0000-000000000000'$$, 'admin company update runs but is filtered by RLS');
select throws_ok(
  $$update public.company_members set role = 'owner' where user_id = 'a1a1a1a1-0000-0000-0000-000000000002'$$,
  '42501', null, 'admin cannot promote itself to owner');
select throws_ok(
  $$update public.company_members set role = 'owner' where user_id = 'a1a1a1a1-0000-0000-0000-000000000003'$$,
  '42501', null, 'admin cannot promote an employee to owner');
select lives_ok($$update public.company_members set role = 'employee' where user_id = 'a1a1a1a1-0000-0000-0000-000000000001'$$, 'admin demotion of the owner runs but is filtered by RLS');
select lives_ok($$delete from public.company_members where user_id = 'a1a1a1a1-0000-0000-0000-000000000001'$$,                  'admin removal of the owner runs but is filtered by RLS');
select throws_ok(
  $$update public.company_members set user_id = 'c1c1c1c1-0000-0000-0000-000000000001' where user_id = 'a1a1a1a1-0000-0000-0000-000000000003'$$,
  '42501', null, 'nobody can reassign a membership to another user (column privilege)');
select lives_ok($$update public.company_members set role = 'admin' where user_id = 'a1a1a1a1-0000-0000-0000-000000000003'$$, 'admin can promote an employee to admin');

reset role;
select is((select sale_price from public.products where id = 'd0a00000-0000-0000-0000-000000000001'), 25::numeric, 'admin price change persisted');
select is((select name from public.companies where id = 'a0a0a0a0-0000-0000-0000-000000000000'), 'Ferreteria A', 'admin did not rename the company (owner only)');
select is((select role::text from public.company_members where user_id = 'a1a1a1a1-0000-0000-0000-000000000001'), 'owner', 'owner is still owner');
select is((select role::text from public.company_members where user_id = 'a1a1a1a1-0000-0000-0000-000000000002'), 'admin', 'admin did not escalate');
select is((select role::text from public.company_members where user_id = 'a1a1a1a1-0000-0000-0000-000000000003'), 'admin', 'employee was promoted to admin by an admin');

-- ===== Owner and last-owner protection ======================================
reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"a1a1a1a1-0000-0000-0000-000000000001","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select lives_ok($$update public.companies set name = 'Ferreteria A2' where id = 'a0a0a0a0-0000-0000-0000-000000000000'$$, 'owner can rename the company');
select throws_ok(
  $$update public.companies set business_type = 'coffee_shop' where id = 'a0a0a0a0-0000-0000-0000-000000000000'$$,
  '42501', null, 'owner cannot change business_type from the client');
select throws_ok(
  $$update public.company_members set role = 'admin' where user_id = 'a1a1a1a1-0000-0000-0000-000000000001'$$,
  '23514', null, 'the last owner cannot be demoted');
select throws_ok(
  $$delete from public.company_members where user_id = 'a1a1a1a1-0000-0000-0000-000000000001'$$,
  '23514', null, 'the last owner cannot be removed');
select lives_ok($$update public.company_members set role = 'owner' where user_id = 'a1a1a1a1-0000-0000-0000-000000000002'$$, 'owner can promote an admin to owner');
select lives_ok($$update public.company_members set role = 'admin' where user_id = 'a1a1a1a1-0000-0000-0000-000000000001'$$, 'with a second owner, an owner can step down');
select lives_ok($$update public.profiles set full_name = 'Nombre Nuevo' where id = 'a1a1a1a1-0000-0000-0000-000000000001'$$, 'a user can edit their own profile');
select lives_ok($$update public.profiles set full_name = 'Hackeado' where id = 'a1a1a1a1-0000-0000-0000-000000000003'$$,       'editing another profile runs but is filtered by RLS');

reset role;
select is((select name from public.companies where id = 'a0a0a0a0-0000-0000-0000-000000000000'), 'Ferreteria A2', 'owner rename persisted');
select is((select full_name from public.profiles where id = 'a1a1a1a1-0000-0000-0000-000000000003'), 'emp.a@test.local', 'another user''s profile is untouched');
select is((select full_name from public.profiles where id = 'a1a1a1a1-0000-0000-0000-000000000001'), 'Nombre Nuevo', 'own profile edit persisted');

-- ===== Provisioning is service-role only ====================================
reset role;
do $$ begin
  perform set_config('request.jwt.claims', '{"sub":"a1a1a1a1-0000-0000-0000-000000000001","role":"authenticated"}', true);
  perform set_config('role', 'authenticated', true);
end $$;
select throws_ok(
  $$select public.admin_create_company('Pirata', 'other', 'a1a1a1a1-0000-0000-0000-000000000001')$$,
  '42501', null, 'authenticated users cannot provision companies');

reset role;
select lives_ok(
  $$select public.admin_create_company('Cliente Piloto', 'hardware_store', 'c1c1c1c1-0000-0000-0000-000000000001')$$,
  'provisioning creates a company with its owner');
select is(
  (select m.role::text from public.company_members m
   join public.companies c on c.id = m.company_id
   where c.name = 'Cliente Piloto' and m.user_id = 'c1c1c1c1-0000-0000-0000-000000000001'),
  'owner', 'the provisioned user is the owner');
select throws_ok(
  $$select public.admin_create_company('Huerfana', 'other', '99999999-9999-9999-9999-999999999999')$$,
  'P0002', null, 'provisioning rejects an unknown owner');
select lives_ok(
  $$delete from public.companies where name = 'Cliente Piloto'$$,
  'a company can be deleted (cascade bypasses the last-owner guard) when it has no history');

select * from finish();
rollback;
