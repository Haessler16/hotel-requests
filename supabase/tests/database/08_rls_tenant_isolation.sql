-- ============================================================================
-- Ficha 03 · Pruebas 08: aislamiento RLS directo por organización,
-- propiedad y departamento; visibilidad de perfiles/membresías/roles/auditoría;
-- escrituras permitidas/denegadas y denegación total a anon.
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- Helper de prueba (se elimina con el rollback): ejecuta DML como el rol
-- actual (SECURITY INVOKER) y devuelve filas afectadas para aserciones RLS.
create function public.test_f03_affected(p_sql text)
returns integer
language plpgsql
as $fn$
declare
  v_count integer;
begin
  execute p_sql;
  get diagnostics v_count = row_count;
  return v_count;
end;
$fn$;

-- ---------------------------------------------------------------------------
-- Fixture
-- ---------------------------------------------------------------------------
insert into auth.users (id, email) values
  ('e7000000-0000-4000-8000-000000000001', 'platform@test.local'),
  ('e7000000-0000-4000-8000-000000000002', 'orga-admin@test.local'),
  ('e7000000-0000-4000-8000-000000000003', 'orgb-admin@test.local'),
  ('e7000000-0000-4000-8000-000000000004', 'ops-a1@test.local'),
  ('e7000000-0000-4000-8000-000000000005', 'reception-a1@test.local'),
  ('e7000000-0000-4000-8000-000000000006', 'gov-op-a1@test.local'),
  ('e7000000-0000-4000-8000-000000000007', 'maint-op-a1@test.local'),
  ('e7000000-0000-4000-8000-000000000008', 'rs-dept-admin-a1@test.local'),
  ('e7000000-0000-4000-8000-000000000009', 'gov-dept-admin-a1@test.local'),
  ('e7000000-0000-4000-8000-00000000000a', 'ops-b1@test.local'),
  ('e7000000-0000-4000-8000-00000000000b', 'gov-op-b1@test.local'),
  ('e7000000-0000-4000-8000-00000000000c', 'disabled-rec-a1@test.local'),
  ('e7000000-0000-4000-8000-00000000000d', 'orphan@test.local'),
  ('e7000000-0000-4000-8000-00000000000e', 'rs-op-a1@test.local'),
  ('e7000000-0000-4000-8000-00000000000f', 'gov-op-a2@test.local');

insert into public.organizations (id, name, slug) values
  ('e0000000-0000-4000-8000-000000000001', 'Org A RLS', 'org-a-rls'),
  ('e0000000-0000-4000-8000-000000000002', 'Org B RLS', 'org-b-rls');

insert into public.properties (id, organization_id, name, slug) values
  ('e1000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000001', 'Hotel A1 RLS', 'hotel-a1-rls'),
  ('e1000000-0000-4000-8000-000000000002', 'e0000000-0000-4000-8000-000000000001', 'Hotel A2 RLS', 'hotel-a2-rls'),
  ('e1000000-0000-4000-8000-000000000003', 'e0000000-0000-4000-8000-000000000002', 'Hotel B1 RLS', 'hotel-b1-rls');

insert into public.property_departments (
  id, organization_id, property_id, department_id, display_name, sort_order
) values
  ('e2000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'Governança A1', 1),
  ('e2000000-0000-4000-8000-000000000002', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000002', 'Manutenção A1', 2),
  ('e2000000-0000-4000-8000-000000000003', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'Room Service A1', 3),
  ('e2000000-0000-4000-8000-000000000004', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001', 'Governança A2', 1),
  ('e2000000-0000-4000-8000-000000000005', 'e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001', 'Governança B1', 1);

insert into public.floors (id, organization_id, property_id, name, floor_number) values
  ('e3000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'Piso 1 A1', 1),
  ('e3000000-0000-4000-8000-000000000002', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000002', 'Piso 1 A2', 1),
  ('e3000000-0000-4000-8000-000000000003', 'e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'Piso 1 B1', 1);

insert into public.rooms (id, organization_id, property_id, floor_id, room_number, room_type) values
  ('e4000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e3000000-0000-4000-8000-000000000001', '101', 'standard'),
  ('e4000000-0000-4000-8000-000000000002', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000002', 'e3000000-0000-4000-8000-000000000002', '201', 'standard'),
  ('e4000000-0000-4000-8000-000000000003', 'e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'e3000000-0000-4000-8000-000000000003', '301', 'standard');

insert into public.organization_settings (organization_id, key, value) values
  ('e0000000-0000-4000-8000-000000000001', 'catalog.inherit_from_organization', 'false'::jsonb),
  ('e0000000-0000-4000-8000-000000000002', 'catalog.inherit_from_organization', 'false'::jsonb);

insert into public.property_settings (organization_id, property_id, key, value) values
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'catalog.allow_property_overrides', 'false'::jsonb),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000002', 'catalog.allow_property_overrides', 'true'::jsonb),
  ('e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'catalog.allow_property_overrides', 'false'::jsonb);

insert into public.catalogs (id, organization_id, property_id, department_id, name) values
  ('e5000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'Catálogo plantilla Governança A'),
  ('e5000000-0000-4000-8000-000000000002', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'Catálogo local Governança A1'),
  ('e5000000-0000-4000-8000-000000000003', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'Catálogo local Room Service A1'),
  ('e5000000-0000-4000-8000-000000000004', 'e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001', 'Catálogo local Governança B1');

insert into public.articles (id, organization_id, property_id, department_id, key, name) values
  ('e6000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'gov_shared', 'Toalla extra'),
  ('e6000000-0000-4000-8000-000000000002', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'rs_local', 'Café da manhã'),
  ('e6000000-0000-4000-8000-000000000003', 'e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001', 'gov_b', 'Toalha B');

insert into public.catalog_articles (catalog_id, article_id) values
  ('e5000000-0000-4000-8000-000000000001', 'e6000000-0000-4000-8000-000000000001'),
  ('e5000000-0000-4000-8000-000000000003', 'e6000000-0000-4000-8000-000000000002');

select public.platform_assign_owner('e7000000-0000-4000-8000-000000000001', 'fixture RLS');

insert into public.organization_memberships (organization_id, user_id) values
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000002'),
  ('e0000000-0000-4000-8000-000000000002', 'e7000000-0000-4000-8000-000000000003'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000004'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000005'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000006'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000007'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000008'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000009'),
  ('e0000000-0000-4000-8000-000000000002', 'e7000000-0000-4000-8000-00000000000a'),
  ('e0000000-0000-4000-8000-000000000002', 'e7000000-0000-4000-8000-00000000000b'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-00000000000c'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-00000000000e'),
  ('e0000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-00000000000f');

insert into public.property_memberships (organization_id, property_id, user_id) values
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000004'),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000005'),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000006'),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000007'),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000008'),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-000000000009'),
  ('e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'e7000000-0000-4000-8000-00000000000a'),
  ('e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'e7000000-0000-4000-8000-00000000000b'),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-00000000000c'),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e7000000-0000-4000-8000-00000000000e'),
  ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000002', 'e7000000-0000-4000-8000-00000000000f');

insert into public.role_assignments (
  user_id, role_key, scope_type, organization_id, property_id, property_department_id,
  can_manage_operators, can_change_priority, granted_by
) values
  ('e7000000-0000-4000-8000-000000000002', 'organization_admin', 'organization', 'e0000000-0000-4000-8000-000000000001', null, null, false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-000000000003', 'organization_admin', 'organization', 'e0000000-0000-4000-8000-000000000002', null, null, false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-000000000004', 'operations_admin', 'property', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', null, false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-000000000005', 'reception', 'property', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', null, false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-000000000006', 'operator', 'department', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e2000000-0000-4000-8000-000000000001', false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-000000000007', 'operator', 'department', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e2000000-0000-4000-8000-000000000002', false, true, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-000000000008', 'department_admin', 'department', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e2000000-0000-4000-8000-000000000003', true, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-000000000009', 'department_admin', 'department', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e2000000-0000-4000-8000-000000000001', false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-00000000000a', 'operations_admin', 'property', 'e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', null, false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-00000000000b', 'operator', 'department', 'e0000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000003', 'e2000000-0000-4000-8000-000000000005', false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-00000000000c', 'reception', 'property', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', null, false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-00000000000e', 'operator', 'department', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'e2000000-0000-4000-8000-000000000003', false, false, 'e7000000-0000-4000-8000-000000000001'),
  ('e7000000-0000-4000-8000-00000000000f', 'operator', 'department', 'e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000002', 'e2000000-0000-4000-8000-000000000004', false, false, 'e7000000-0000-4000-8000-000000000001');

-- Desactivar perfil 0c con rol service_role simulado (trigger audita)
select set_config('request.jwt.claims', '{"role":"service_role"}', true);
update public.user_profiles
   set status = 'disabled'
 where id = 'e7000000-0000-4000-8000-00000000000c';
select set_config('request.jwt.claims', '', true);

-- ---------------------------------------------------------------------------
-- 1) Aislamiento por organización
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.organizations), 1, 'organization_admin A solo ve su organización');
select is((select slug from public.organizations limit 1), 'org-a-rls', 'organization_admin A ve exactamente Org A');
select is((select count(*)::int from public.properties), 2, 'organization_admin A ve solo propiedades de Org A (A1 y A2)');
select is((select count(*)::int from public.properties where organization_id = 'e0000000-0000-4000-8000-000000000002'), 0, 'organization_admin A no ve propiedades de Org B');
select is((select count(*)::int from public.floors), 2, 'organization_admin A ve pisos A1/A2 y no B1');
select is((select count(*)::int from public.rooms), 2, 'organization_admin A ve habitaciones A1/A2 y no B1');
select is((select count(*)::int from public.organization_settings), 1, 'organization_admin A solo ve settings de su organización');
select is((select count(*)::int from public.property_settings), 2, 'organization_admin A ve overrides de A1/A2 y no B1');
select is((select count(*)::int from public.property_effective_config where property_id in ('e1000000-0000-4000-8000-000000000001','e1000000-0000-4000-8000-000000000002','e1000000-0000-4000-8000-000000000003')), 2, 'vista property_effective_config filtra propiedades por RLS');
select is((select count(*)::int from public.property_departments where organization_id = 'e0000000-0000-4000-8000-000000000002'), 0, 'organization_admin A no ve property_departments de Org B');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000003","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.organizations), 1, 'organization_admin B solo ve su organización');
select is((select slug from public.organizations limit 1), 'org-b-rls', 'organization_admin B ve exactamente Org B');
select is((select count(*)::int from public.properties), 1, 'organization_admin B solo ve B1');
select is((select count(*)::int from public.floors), 1, 'organization_admin B solo ve piso B1');
select is((select count(*)::int from public.rooms), 1, 'organization_admin B solo ve habitación B1');
select is((select count(*)::int from public.organization_settings), 1, 'organization_admin B solo ve settings de Org B');
select is((select count(*)::int from public.property_settings), 1, 'organization_admin B solo ve override de B1');
select is((select count(*)::int from public.property_departments where organization_id = 'e0000000-0000-4000-8000-000000000001'), 0, 'organization_admin B no ve property_departments de Org A');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.organizations), 1, 'empleado A1 solo ve su organización');
select is((select count(*)::int from public.properties), 1, 'empleado A1 solo ve su propiedad A1');
select is((select count(*)::int from public.rooms), 1, 'empleado A1 solo ve habitaciones de A1');
select is((select count(*)::int from public.floors), 1, 'empleado A1 solo ve pisos de A1');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-00000000000b","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.organizations), 1, 'empleado B1 solo ve su organización');
select is((select slug from public.organizations limit 1), 'org-b-rls', 'empleado B1 ve Org B');
select is((select count(*)::int from public.properties), 1, 'empleado B1 solo ve B1');
select is((select count(*)::int from public.rooms), 1, 'empleado B1 solo ve habitaciones de B1');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-00000000000d","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.organizations), 0, 'usuario sin membresías no ve organizaciones');
select is((select count(*)::int from public.properties), 0, 'usuario sin membresías no ve propiedades');
select is((select count(*)::int from public.rooms), 0, 'usuario sin membresías no ve habitaciones');
select is((select count(*)::int from public.property_departments), 0, 'usuario sin membresías no ve departamentos de propiedad');
select is((select count(*)::int from public.user_profiles), 1, 'usuario sin membresías solo ve su propio perfil');
select is((select count(*)::int from public.role_assignments), 0, 'usuario sin membresías no ve asignaciones');
select is((select count(*)::int from public.security_audit_log), 0, 'usuario sin membresías no ve auditoría');
reset role;

-- ---------------------------------------------------------------------------
-- 2) Aislamiento por propiedad
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.properties), 1, 'operations_admin A1 solo ve su propiedad A1');
select is((select id from public.properties limit 1), 'e1000000-0000-4000-8000-000000000001', 'operations_admin A1 ve exactamente A1');
select is((select count(*)::int from public.floors), 1, 'operations_admin A1 no ve pisos de A2 ni B1');
select is((select count(*)::int from public.rooms), 1, 'operations_admin A1 no ve habitaciones de A2 ni B1');
select is((select count(*)::int from public.rooms where property_id = 'e1000000-0000-4000-8000-000000000002'), 0, 'operations_admin A1 no ve habitaciones de A2');
select is((select count(*)::int from public.property_settings), 1, 'operations_admin A1 no ve overrides de A2 ni B1');
select is((select count(*)::int from public.property_effective_config where property_id in ('e1000000-0000-4000-8000-000000000001','e1000000-0000-4000-8000-000000000002','e1000000-0000-4000-8000-000000000003')), 1, 'operations_admin A1 solo obtiene configuración efectiva de A1');
select is((select count(*)::int from public.property_effective_settings where property_id = 'e1000000-0000-4000-8000-000000000002'), 0, 'operations_admin A1 no obtiene settings efectivos de A2');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000005","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.properties), 1, 'reception A1 solo ve su propiedad A1');
select is((select count(*)::int from public.rooms), 1, 'reception A1 solo ve habitaciones de A1');
select is((select count(*)::int from public.floors), 1, 'reception A1 solo ve pisos de A1');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-00000000000a","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.properties), 1, 'operations_admin B1 solo ve B1');
select is((select id from public.properties limit 1), 'e1000000-0000-4000-8000-000000000003', 'operations_admin B1 ve exactamente B1');
select is((select count(*)::int from public.rooms), 1, 'operations_admin B1 solo ve habitaciones de B1');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-00000000000f","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.properties), 1, 'empleado de A2 solo ve su propiedad A2');
select is((select id from public.properties limit 1), 'e1000000-0000-4000-8000-000000000002', 'empleado de A2 ve exactamente A2');
select is((select count(*)::int from public.rooms where property_id = 'e1000000-0000-4000-8000-000000000001'), 0, 'empleado de A2 no ve habitaciones de A1');
reset role;

-- ---------------------------------------------------------------------------
-- 3) Aislamiento por departamento
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.property_departments), 1, 'operator de Governança A1 solo ve su property_department');
select is((select department_id from public.property_departments limit 1), 'b0000000-0000-4000-8000-000000000001', 'operator de Governança A1 solo ve el departamento governance');
select is((select count(*)::int from public.departments), 1, 'operator de Governança A1 no lee departamentos no asignados');
select is((select key from public.departments limit 1), 'governance', 'operator de Governança A1 solo lee governance');
select is((select count(*)::int from public.property_departments_effective where property_id = 'e1000000-0000-4000-8000-000000000001'), 1, 'vista property_departments_effective solo expone su departamento asignado');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000007","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.property_departments), 1, 'operator de Manutenção solo ve su departamento');
select is((select department_id from public.property_departments limit 1), 'b0000000-0000-4000-8000-000000000002', 'operator de Manutenção ve maintenance');
select is((select count(*)::int from public.departments), 1, 'operator de Manutenção no lee governance ni room_service');
select is((select count(*)::int from public.property_departments where department_id = 'b0000000-0000-4000-8000-000000000001'), 0, 'operator de Manutenção no ve el departamento governance');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.property_departments), 1, 'department_admin de Room Service solo ve su departamento');
select is((select department_id from public.property_departments limit 1), 'b0000000-0000-4000-8000-000000000003', 'department_admin de Room Service ve room_service');
select is((select count(*)::int from public.departments), 1, 'department_admin de Room Service no lee catálogo de otros departamentos');
select is(public.can_manage_department('e2000000-0000-4000-8000-000000000003'), true, 'department_admin administra su propio departamento');
select is(public.can_manage_department('e2000000-0000-4000-8000-000000000001'), false, 'department_admin de Room Service no administra Governança');
select is(public.test_f03_affected($sql$update public.property_departments set display_name = 'Hack' where id = 'e2000000-0000-4000-8000-000000000001'$sql$), 0, 'department_admin de Room Service no puede actualizar Governança');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-00000000000e","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.property_departments), 1, 'operator de Room Service solo ve su departamento');
select is((select count(*)::int from public.departments), 1, 'operator de Room Service no ve otros departamentos');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000005","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.property_departments), 3, 'reception ve los 3 departamentos de su propiedad');
select is((select count(*)::int from public.departments), 3, 'reception ve el catálogo de los 3 departamentos de su propiedad');
select is((select count(*)::int from public.property_departments_effective where property_id = 'e1000000-0000-4000-8000-000000000001'), 3, 'vista property_departments_effective muestra los 3 de A1 a reception');
select is((select count(*)::int from public.property_departments where property_id = 'e1000000-0000-4000-8000-000000000002'), 0, 'reception no ve departamentos de A2');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.property_departments), 3, 'operations_admin ve los 3 departamentos de su propiedad');
select is((select count(*)::int from public.departments), 3, 'operations_admin ve el catálogo de los 3 departamentos de su propiedad');
select is((select count(*)::int from public.property_departments where property_id = 'e1000000-0000-4000-8000-000000000002'), 0, 'operations_admin A1 no ve departamentos de A2');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-00000000000a","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.property_departments), 1, 'operations_admin B1 solo ve departamento de B1');
select is((select count(*)::int from public.property_departments where property_id = 'e1000000-0000-4000-8000-000000000001'), 0, 'operations_admin B1 no ve departamentos de A1');
reset role;

-- ---------------------------------------------------------------------------
-- 4) Catálogos y artículos por departamento/organización
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.catalogs), 2, 'operator de Governança ve plantilla y catálogo local de governance');
select is((select count(*)::int from public.catalogs where department_id <> 'b0000000-0000-4000-8000-000000000001'), 0, 'operator de Governança no ve catálogos de otros departamentos');
select is((select count(*)::int from public.articles), 1, 'operator de Governança solo ve artículos de governance');
select is((select count(*)::int from public.catalog_articles), 1, 'operator de Governança solo ve vínculos de catálogo de governance');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000007","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.catalogs), 0, 'operator de Manutenção no ve catálogos de otros departamentos');
select is((select count(*)::int from public.articles), 0, 'operator de Manutenção no ve artículos de otros departamentos');
select is((select count(*)::int from public.catalog_articles), 0, 'operator de Manutenção no ve vínculos de catálogo ajenos');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.catalogs), 1, 'department_admin de Room Service solo ve catálogo de su departamento');
select is((select count(*)::int from public.articles), 1, 'department_admin de Room Service solo ve artículos de su departamento');
select is((select count(*)::int from public.catalog_articles), 1, 'department_admin de Room Service solo ve vínculos de su departamento');
select is((select count(*)::int from public.catalogs where department_id = 'b0000000-0000-4000-8000-000000000001'), 0, 'department_admin de Room Service no ve catálogo de governance');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000005","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.catalogs), 3, 'reception ve catálogos de los 3 departamentos de su propiedad');
select is((select count(*)::int from public.articles), 2, 'reception ve artículos de su propiedad y plantilla de su organización');
select is((select count(*)::int from public.catalog_articles), 2, 'reception ve vínculos de catálogo de su propiedad');
select is((select count(*)::int from public.catalogs where organization_id = 'e0000000-0000-4000-8000-000000000002'), 0, 'reception no ve catálogos de otra organización');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.catalogs), 3, 'operations_admin A1 ve catálogos de los 3 departamentos de su propiedad');
select is((select count(*)::int from public.articles), 2, 'operations_admin A1 ve artículos accesibles de su propiedad');
select is((select count(*)::int from public.catalog_articles), 2, 'operations_admin A1 ve vínculos de catálogo de su propiedad');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000003","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.catalogs), 1, 'organization_admin B solo ve catálogo de Org B');
select is((select count(*)::int from public.articles), 1, 'organization_admin B solo ve artículos de Org B');
select is((select count(*)::int from public.catalog_articles), 0, 'organization_admin B no ve vínculos de Org A');
reset role;

-- ---------------------------------------------------------------------------
-- 5) Perfiles, membresías, asignaciones y auditoría (visibilidad acotada)
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.user_profiles), 1, 'operator solo ve su propio perfil');
select is((select id from public.user_profiles limit 1), 'e7000000-0000-4000-8000-000000000006', 'operator ve exactamente su perfil');
select is((select count(*)::int from public.organization_memberships), 1, 'operator solo ve su membresía de organización');
select is((select count(*)::int from public.property_memberships), 1, 'operator solo ve su membresía de propiedad');
select is((select count(*)::int from public.role_assignments), 1, 'operator solo ve su asignación de rol');
select is((select count(*)::int from public.security_audit_log), 0, 'operator no ve auditoría');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.user_profiles), 2, 'department_admin autorizado ve su perfil y el operator de su departamento');
select is((select count(*)::int from public.user_profiles where id = 'e7000000-0000-4000-8000-000000000006'), 0, 'department_admin de Room Service no ve operator de Governança');
select is((select count(*)::int from public.role_assignments), 2, 'department_admin autorizado ve su rol y el del operator de su departamento');
select is((select count(*)::int from public.role_assignments where user_id = 'e7000000-0000-4000-8000-000000000006'), 0, 'department_admin de Room Service no ve asignaciones de otro departamento');
select is((select count(*)::int from public.property_memberships), 1, 'department_admin solo ve su propia membresía de propiedad');
select is((select count(*)::int from public.organization_memberships), 1, 'department_admin solo ve su propia membresía de organización');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000009","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.user_profiles), 1, 'department_admin sin flag de operadores solo ve su propio perfil');
select is((select count(*)::int from public.role_assignments), 1, 'department_admin sin flag solo ve su propia asignación');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.user_profiles), 8, 'operations_admin A1 ve perfiles de miembros activos de su propiedad (8)');
select is((select count(*)::int from public.user_profiles where id = 'e7000000-0000-4000-8000-000000000002'), 0, 'operations_admin A1 no ve perfiles fuera de su propiedad');
select is((select count(*)::int from public.organization_memberships), 1, 'operations_admin A1 solo ve su propia membresía de organización');
select is((select count(*)::int from public.property_memberships), 8, 'operations_admin A1 ve las membresías de su propiedad');
select is((select count(*)::int from public.property_memberships where property_id = 'e1000000-0000-4000-8000-000000000002'), 0, 'operations_admin A1 no ve membresías de A2');
select is((select count(*)::int from public.role_assignments), 8, 'operations_admin A1 ve solo asignaciones de su propiedad');
select is((select count(*)::int from public.role_assignments where property_id = 'e1000000-0000-4000-8000-000000000002'), 0, 'operations_admin A1 no ve asignaciones de A2');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.user_profiles), 10, 'organization_admin A ve los 10 perfiles miembros de Org A');
select is((select count(*)::int from public.user_profiles where id = 'e7000000-0000-4000-8000-000000000003'), 0, 'organization_admin A no ve perfil de Org B');
select is((select count(*)::int from public.organization_memberships), 10, 'organization_admin A ve membresías de organización de Org A');
select is((select count(*)::int from public.organization_memberships where organization_id = 'e0000000-0000-4000-8000-000000000002'), 0, 'organization_admin A no ve membresías de Org B');
select is((select count(*)::int from public.property_memberships), 9, 'organization_admin A ve membresías de propiedad de Org A (A1+A2)');
select is((select count(*)::int from public.property_memberships where property_id = 'e1000000-0000-4000-8000-000000000003'), 0, 'organization_admin A no ve membresías de B1');
select is((select count(*)::int from public.role_assignments), 10, 'organization_admin A ve asignaciones de Org A');
select is((select count(*)::int from public.role_assignments where role_key = 'platform_owner'), 0, 'organization_admin A no ve la asignación platform_owner');
select is((select count(*)::int from public.role_assignments where organization_id = 'e0000000-0000-4000-8000-000000000002'), 0, 'organization_admin A no ve asignaciones de Org B');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000003","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.user_profiles), 3, 'organization_admin B ve los 3 perfiles miembros de Org B');
select is((select count(*)::int from public.organization_memberships), 3, 'organization_admin B ve membresías de Org B');
select is((select count(*)::int from public.property_memberships), 2, 'organization_admin B ve membresías de propiedad de Org B');
select is((select count(*)::int from public.role_assignments), 3, 'organization_admin B ve asignaciones de Org B');
select is((select count(*)::int from public.user_profiles where id = 'e7000000-0000-4000-8000-000000000002'), 0, 'organization_admin B no ve perfiles de Org A');
reset role;

-- Auditoría: visibilidad por alcance
select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
set local role authenticated;
select cmp_ok((select count(*)::int from public.security_audit_log), '>', 0, 'organization_admin A ve auditoría de su organización');
select is((select count(*)::int from public.security_audit_log where organization_id = 'e0000000-0000-4000-8000-000000000002'), 0, 'organization_admin A no ve auditoría de Org B');
select is((select count(*)::int from public.security_audit_log where organization_id is null), 0, 'organization_admin A no ve eventos globales de plataforma');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000003","role":"authenticated"}', true);
set local role authenticated;
select cmp_ok((select count(*)::int from public.security_audit_log), '>', 0, 'organization_admin B ve auditoría de su organización');
select is((select count(*)::int from public.security_audit_log where organization_id = 'e0000000-0000-4000-8000-000000000001'), 0, 'organization_admin B no ve auditoría de Org A');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select cmp_ok((select count(*)::int from public.security_audit_log where property_id = 'e1000000-0000-4000-8000-000000000001'), '>', 0, 'operations_admin A1 ve auditoría de su propiedad');
select is((select count(*)::int from public.security_audit_log where property_id is distinct from 'e1000000-0000-4000-8000-000000000001'), 0, 'operations_admin A1 no ve auditoría de otras propiedades ni global');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
set local role authenticated;
select cmp_ok((select count(*)::int from public.security_audit_log where property_department_id = 'e2000000-0000-4000-8000-000000000003'), '>', 0, 'department_admin de Room Service ve auditoría de su departamento');
select is((select count(*)::int from public.security_audit_log where property_department_id is distinct from 'e2000000-0000-4000-8000-000000000003'), 0, 'department_admin de Room Service no ve auditoría de otros departamentos');
reset role;

-- ---------------------------------------------------------------------------
-- 6) Escrituras RLS permitidas y denegadas
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
set local role authenticated;
select is(public.test_f03_affected($sql$update public.organizations set name = 'Org A Renombrada' where id = 'e0000000-0000-4000-8000-000000000001'$sql$), 1, 'organization_admin A puede actualizar el nombre de su organización');
select is(public.test_f03_affected($sql$update public.organizations set name = 'Org B Hackeada' where id = 'e0000000-0000-4000-8000-000000000002'$sql$), 0, 'organization_admin A no puede actualizar Org B');
select throws_ok($$
  update public.organizations set status = 'suspended'
   where id = 'e0000000-0000-4000-8000-000000000001'
$$, '42501', null, 'organization_admin no puede cambiar status de su organización');
select throws_ok($$
  insert into public.organizations (name, slug) values ('Org Pirata', 'org-pirata')
$$, '42501', null, 'organization_admin no puede crear organizaciones');
select is(public.test_f03_affected($sql$insert into public.properties (organization_id, name, slug) values ('e0000000-0000-4000-8000-000000000001', 'Hotel Nuevo A', 'hotel-nuevo-a')$sql$), 1, 'organization_admin A puede crear propiedad en su organización');
select throws_ok($$
  insert into public.properties (organization_id, name, slug)
  values ('e0000000-0000-4000-8000-000000000002', 'Hotel Pirata', 'hotel-pirata')
$$, '23503', null, 'organization_admin A no puede crear propiedad en Org B (tenant invisible + RLS)');
select is(public.test_f03_affected($sql$update public.properties set name = 'Hotel B1 Hackeado' where id = 'e1000000-0000-4000-8000-000000000003'$sql$), 0, 'organization_admin A no puede actualizar propiedades de Org B');
select is(public.test_f03_affected($sql$update public.organization_settings set value = 'true'::jsonb where organization_id = 'e0000000-0000-4000-8000-000000000002'$sql$), 0, 'organization_admin A no puede actualizar settings de Org B');
select is(public.test_f03_affected($sql$update public.user_profiles set status = 'disabled' where id = 'e7000000-0000-4000-8000-000000000006'$sql$), 0, 'organization_admin A no puede desactivar perfiles directamente');
select throws_ok($$
  insert into public.departments (key, default_name) values ('custom_dept', 'Departamento Pirata')
$$, '42501', null, 'organization_admin no puede crear departamentos globales');
select throws_ok($$
  insert into public.setting_definitions (key, value_type, default_value)
  values ('custom.setting', 'boolean', 'true'::jsonb)
$$, '42501', null, 'organization_admin no puede crear definiciones globales');
reset role;

select is((select name from public.organizations where id = 'e0000000-0000-4000-8000-000000000002'), 'Org B RLS', 'Org B permanece intacta tras intentos de organization_admin A');
select is((select name from public.properties where id = 'e1000000-0000-4000-8000-000000000003'), 'Hotel B1 RLS', 'propiedad B1 permanece intacta tras intentos de organization_admin A');
select is((select name from public.organizations where id = 'e0000000-0000-4000-8000-000000000001'), 'Org A Renombrada', 'el cambio legítimo de Org A persiste');

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select is(public.test_f03_affected($sql$update public.rooms set room_type = 'suite' where id = 'e4000000-0000-4000-8000-000000000001'$sql$), 1, 'operations_admin A1 puede actualizar habitaciones de A1');
select is(public.test_f03_affected($sql$update public.rooms set room_type = 'hack' where id = 'e4000000-0000-4000-8000-000000000002'$sql$), 0, 'operations_admin A1 no puede actualizar habitaciones de A2');
select is(public.test_f03_affected($sql$update public.rooms set room_type = 'hack' where id = 'e4000000-0000-4000-8000-000000000003'$sql$), 0, 'operations_admin A1 no puede actualizar habitaciones de B1');
select is(public.test_f03_affected($sql$update public.properties set name = 'Prop Hackeada' where id = 'e1000000-0000-4000-8000-000000000001'$sql$), 0, 'operations_admin no administra el registro base de la propiedad');
select is(public.test_f03_affected($sql$update public.property_settings set value = 'true'::jsonb where property_id = 'e1000000-0000-4000-8000-000000000001'$sql$), 1, 'operations_admin A1 puede actualizar settings de su propiedad');
select is(public.test_f03_affected($sql$update public.property_settings set value = 'false'::jsonb where property_id = 'e1000000-0000-4000-8000-000000000002'$sql$), 0, 'operations_admin A1 no puede actualizar settings de A2');
select is(public.test_f03_affected($sql$update public.user_profiles set display_name = 'Ops A1' where id = 'e7000000-0000-4000-8000-000000000004'$sql$), 1, 'operations_admin puede actualizar su propio perfil');
select is(public.test_f03_affected($sql$update public.user_profiles set display_name = 'Hack' where id = 'e7000000-0000-4000-8000-000000000006'$sql$), 0, 'operations_admin no puede actualizar perfiles ajenos');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000005","role":"authenticated"}', true);
set local role authenticated;
select is(public.test_f03_affected($sql$update public.rooms set room_type = 'hack' where id = 'e4000000-0000-4000-8000-000000000001'$sql$), 0, 'reception no puede actualizar habitaciones');
select throws_ok($$
  insert into public.property_settings (organization_id, property_id, key, value)
  values ('e0000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'catalog.inherit_from_organization', 'true'::jsonb)
$$, '42501', null, 'reception no puede insertar property_settings');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select is(public.test_f03_affected($sql$update public.rooms set room_type = 'hack' where id = 'e4000000-0000-4000-8000-000000000001'$sql$), 0, 'operator no puede actualizar habitaciones');
select is(public.test_f03_affected($sql$update public.property_departments set display_name = 'Hack' where id = 'e2000000-0000-4000-8000-000000000001'$sql$), 0, 'operator no puede actualizar su departamento');
select is(public.test_f03_affected($sql$update public.user_profiles set display_name = 'Gov Op' where id = 'e7000000-0000-4000-8000-000000000006'$sql$), 1, 'operator puede actualizar su propio perfil');
select is(public.test_f03_affected($sql$update public.user_profiles set display_name = 'Hack' where id = 'e7000000-0000-4000-8000-000000000007'$sql$), 0, 'operator no puede actualizar perfiles ajenos');
select is(public.test_f03_affected($sql$update public.property_settings set value = 'true'::jsonb where property_id = 'e1000000-0000-4000-8000-000000000001'$sql$), 0, 'operator no puede actualizar settings de la propiedad');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
set local role authenticated;
select is(public.test_f03_affected($sql$update public.property_departments set display_name = 'Room Service Local' where id = 'e2000000-0000-4000-8000-000000000003'$sql$), 1, 'department_admin puede actualizar datos no privilegiados de su departamento');
select is(public.test_f03_affected($sql$update public.property_departments set display_name = 'Hack' where id = 'e2000000-0000-4000-8000-000000000001'$sql$), 0, 'department_admin no puede actualizar otro departamento');
select throws_ok($$
  update public.property_departments set is_enabled = false
   where id = 'e2000000-0000-4000-8000-000000000003'
$$, '42501', null, 'department_admin no puede activar/desactivar su departamento');
reset role;
select is((select display_name from public.property_departments where id = 'e2000000-0000-4000-8000-000000000003'), 'Room Service Local', 'el cambio legítimo de nombre local persiste');
select is((select is_enabled from public.property_departments where id = 'e2000000-0000-4000-8000-000000000003'), true, 'is_enabled permanece true tras el intento bloqueado');

-- ---------------------------------------------------------------------------
-- 7) Usuario desactivado y platform_owner
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-00000000000c","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.organizations), 0, 'usuario desactivado no ve organizaciones');
select is((select count(*)::int from public.properties), 0, 'usuario desactivado no ve propiedades');
select is((select count(*)::int from public.property_departments), 0, 'usuario desactivado no ve departamentos');
select is((select count(*)::int from public.rooms), 0, 'usuario desactivado no ve habitaciones');
select is((select count(*)::int from public.user_profiles), 0, 'usuario desactivado no ve ni su propio perfil');
select is((select count(*)::int from public.organization_memberships), 0, 'usuario desactivado no ve membresías');
select is((select count(*)::int from public.role_assignments), 0, 'usuario desactivado no ve asignaciones');
select is((select count(*)::int from public.security_audit_log), 0, 'usuario desactivado no ve auditoría');
select is((select count(*)::int from public.property_departments_effective), 0, 'usuario desactivado no ve departamentos efectivos');
reset role;

select set_config('request.jwt.claims', '{"sub":"e7000000-0000-4000-8000-000000000001","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.organizations where id in ('e0000000-0000-4000-8000-000000000001','e0000000-0000-4000-8000-000000000002')), 2, 'platform_owner ve todas las organizaciones');
select is((select count(*)::int from public.properties where id in ('e1000000-0000-4000-8000-000000000001','e1000000-0000-4000-8000-000000000002','e1000000-0000-4000-8000-000000000003')), 3, 'platform_owner ve todas las propiedades');
select is((select count(*)::int from public.property_departments where id in ('e2000000-0000-4000-8000-000000000001','e2000000-0000-4000-8000-000000000002','e2000000-0000-4000-8000-000000000003','e2000000-0000-4000-8000-000000000004','e2000000-0000-4000-8000-000000000005')), 5, 'platform_owner ve todos los property_departments');
select ok(exists(select 1 from public.security_audit_log where organization_id = 'e0000000-0000-4000-8000-000000000002'), 'platform_owner ve auditoría de cualquier organización');
select ok(exists(select 1 from public.security_audit_log where target_user_id = 'e7000000-0000-4000-8000-00000000000c' and event_type = 'user.status_changed'), 'platform_owner ve auditoría de desactivación de usuario');
select is(public.test_f03_affected($sql$insert into public.setting_definitions (key, value_type, default_value) values ('test.platform_setting', 'boolean', 'true'::jsonb)$sql$), 1, 'platform_owner puede crear definiciones globales');
reset role;

-- ---------------------------------------------------------------------------
-- 8) anon sin acceso a datos internos
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '', true);
reset role;
select is(has_schema_privilege('anon', 'public', 'USAGE'), false, 'anon no tiene USAGE sobre public');
select is(has_table_privilege('anon', 'public.organizations', 'SELECT'), false, 'anon no tiene SELECT sobre organizations');
select is(has_table_privilege('anon', 'public.rooms', 'SELECT'), false, 'anon no tiene SELECT sobre rooms');
select is(has_table_privilege('anon', 'public.user_profiles', 'SELECT'), false, 'anon no tiene SELECT sobre user_profiles');
select is(has_table_privilege('anon', 'public.properties', 'SELECT'), false, 'anon no tiene SELECT sobre properties');
select is(
  (
    select count(*)::int
    from pg_policies
    where schemaname = 'public'
      and roles && array['anon', 'public']::name[]
  ),
  0,
  'no existe ninguna política RLS para anon/PUBLIC'
);
set local role anon;
select throws_ok($$
  select count(*) from public.organizations
$$, '42501', null, 'anon no puede consultar organizations directamente');
select throws_ok($$
  select count(*) from public.rooms
$$, '42501', null, 'anon no puede consultar rooms directamente');
select throws_ok($$
  select public.is_platform_owner()
$$, '42501', null, 'anon no puede ejecutar helpers de autorización');
reset role;

select * from finish();
rollback;
