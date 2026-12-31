-- ============================================================================
-- Ficha 03 · Pruebas 07: RBAC, RPCs controladas, escalamiento de privilegios,
-- asignaciones múltiples, revocaciones, usuarios desactivados y auditoría
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- ---------------------------------------------------------------------------
-- Fixture multi-tenant (dos organizaciones, tres propiedades, tres deptos)
-- ---------------------------------------------------------------------------
insert into auth.users (id, email) values
  ('f0000000-0000-4000-8000-000000000001', 'platform1@example.com'),
  ('f0000000-0000-4000-8000-000000000002', 'orgadmin-a@example.com'),
  ('f0000000-0000-4000-8000-000000000003', 'orgadmin-b@example.com'),
  ('f0000000-0000-4000-8000-000000000004', 'ops-a@example.com'),
  ('f0000000-0000-4000-8000-000000000005', 'reception-a@example.com'),
  ('f0000000-0000-4000-8000-000000000006', 'gov-op-a@example.com'),
  ('f0000000-0000-4000-8000-000000000007', 'maint-op-a@example.com'),
  ('f0000000-0000-4000-8000-000000000008', 'dept-admin-rs@example.com'),
  ('f0000000-0000-4000-8000-000000000009', 'dept-admin-gov@example.com'),
  ('f0000000-0000-4000-8000-00000000000a', 'ops-b@example.com'),
  ('f0000000-0000-4000-8000-00000000000b', 'gov-op-b@example.com'),
  ('f0000000-0000-4000-8000-00000000000c', 'multi-dept@example.com'),
  ('f0000000-0000-4000-8000-00000000000d', 'multi-prop@example.com'),
  ('f0000000-0000-4000-8000-00000000000e', 'new-staff@example.com'),
  ('f0000000-0000-4000-8000-00000000000f', 'disabled-target@example.com'),
  ('f0000000-0000-4000-8000-000000000010', 'revoke-target@example.com'),
  ('f0000000-0000-4000-8000-000000000011', 'platform2@example.com');

insert into public.organizations (id, name, slug) values
  ('aa000000-0000-4000-8000-000000000001', 'Org A Security', 'org-sec-a'),
  ('aa000000-0000-4000-8000-000000000002', 'Org B Security', 'org-sec-b');

insert into public.properties (id, organization_id, name, slug) values
  ('ab000000-0000-4000-8000-000000000001', 'aa000000-0000-4000-8000-000000000001', 'Hotel A1', 'hotel-a1'),
  ('ab000000-0000-4000-8000-000000000002', 'aa000000-0000-4000-8000-000000000001', 'Hotel A2', 'hotel-a2'),
  ('ab000000-0000-4000-8000-000000000003', 'aa000000-0000-4000-8000-000000000002', 'Hotel B1', 'hotel-b1');

insert into public.property_departments (
  id, organization_id, property_id, department_id, display_name, sort_order
) values
  ('ac000000-0000-4000-8000-000000000001', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'Governança A1', 1),
  ('ac000000-0000-4000-8000-000000000002', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000002', 'Manutenção A1', 2),
  ('ac000000-0000-4000-8000-000000000003', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'Serviço de Quarto A1', 3),
  ('ac000000-0000-4000-8000-000000000004', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001', 'Governança A2', 1),
  ('ac000000-0000-4000-8000-000000000005', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000002', 'Manutenção A2', 2),
  ('ac000000-0000-4000-8000-000000000006', 'aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001', 'Governança B1', 1);

insert into public.floors (id, organization_id, property_id, name, floor_number) values
  ('ad000000-0000-4000-8000-000000000001', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'Piso 9 A1', 9),
  ('ad000000-0000-4000-8000-000000000002', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000002', 'Piso 9 A2', 9),
  ('ad000000-0000-4000-8000-000000000003', 'aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003', 'Piso 9 B1', 9);

insert into public.rooms (id, organization_id, property_id, floor_id, room_number) values
  ('ae000000-0000-4000-8000-000000000001', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'ad000000-0000-4000-8000-000000000001', '901'),
  ('ae000000-0000-4000-8000-000000000002', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000002', 'ad000000-0000-4000-8000-000000000002', '902'),
  ('ae000000-0000-4000-8000-000000000003', 'aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003', 'ad000000-0000-4000-8000-000000000003', '903');

select public.platform_assign_owner('f0000000-0000-4000-8000-000000000001', 'fixture bootstrap');

insert into public.organization_memberships (organization_id, user_id) values
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000002'),
  ('aa000000-0000-4000-8000-000000000002', 'f0000000-0000-4000-8000-000000000003'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000004'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000005'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000006'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000007'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000008'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000009'),
  ('aa000000-0000-4000-8000-000000000002', 'f0000000-0000-4000-8000-00000000000a'),
  ('aa000000-0000-4000-8000-000000000002', 'f0000000-0000-4000-8000-00000000000b'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-00000000000c'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-00000000000d'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-00000000000e'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-00000000000f'),
  ('aa000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000010');

insert into public.property_memberships (organization_id, property_id, user_id) values
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000004'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000005'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000006'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000007'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000008'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000009'),
  ('aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003', 'f0000000-0000-4000-8000-00000000000a'),
  ('aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003', 'f0000000-0000-4000-8000-00000000000b'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-00000000000c'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-00000000000d'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000002', 'f0000000-0000-4000-8000-00000000000d'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-00000000000e'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-00000000000f'),
  ('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000010');

insert into public.role_assignments (
  user_id, role_key, scope_type, organization_id, property_id, property_department_id,
  can_manage_operators, can_change_priority, granted_by
) values
  ('f0000000-0000-4000-8000-000000000002', 'organization_admin', 'organization', 'aa000000-0000-4000-8000-000000000001', null, null, false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000003', 'organization_admin', 'organization', 'aa000000-0000-4000-8000-000000000002', null, null, false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000004', 'operations_admin', 'property', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', null, false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000005', 'reception', 'property', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', null, false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000006', 'operator', 'department', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'ac000000-0000-4000-8000-000000000001', false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000007', 'operator', 'department', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'ac000000-0000-4000-8000-000000000002', false, true, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000008', 'department_admin', 'department', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'ac000000-0000-4000-8000-000000000003', true, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000009', 'department_admin', 'department', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'ac000000-0000-4000-8000-000000000001', false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-00000000000a', 'operations_admin', 'property', 'aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003', null, false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-00000000000b', 'operator', 'department', 'aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003', 'ac000000-0000-4000-8000-000000000006', false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-00000000000c', 'operator', 'department', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'ac000000-0000-4000-8000-000000000001', false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-00000000000c', 'operator', 'department', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'ac000000-0000-4000-8000-000000000002', false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-00000000000d', 'operator', 'department', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'ac000000-0000-4000-8000-000000000001', false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-00000000000d', 'operator', 'department', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000002', 'ac000000-0000-4000-8000-000000000004', false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-00000000000f', 'reception', 'property', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', null, false, false, 'f0000000-0000-4000-8000-000000000001'),
  ('f0000000-0000-4000-8000-000000000010', 'reception', 'property', 'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', null, false, false, 'f0000000-0000-4000-8000-000000000001');

-- ---------------------------------------------------------------------------
-- Helpers de autorización por identidad autenticada
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000001","role":"authenticated"}', true);
set local role authenticated;
select is(public.is_platform_owner(), true, 'platform_owner activo es reconocido');
select is(public.can_manage_organization('aa000000-0000-4000-8000-000000000001'), true, 'platform_owner administra cualquier organización');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000006'), true, 'platform_owner accede a departamentos de cualquier propiedad');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
set local role authenticated;
select is(public.is_platform_owner(), false, 'organization_admin no es platform_owner');
select is(public.is_organization_member('aa000000-0000-4000-8000-000000000001'), true, 'organization_admin es miembro de su organización');
select is(public.is_organization_member('aa000000-0000-4000-8000-000000000002'), false, 'organization_admin no es miembro de la organización B');
select is(public.has_organization_role('aa000000-0000-4000-8000-000000000001', 'organization_admin'), true, 'has_organization_role devuelve true en su organización');
select is(public.has_organization_role('aa000000-0000-4000-8000-000000000002', 'organization_admin'), false, 'has_organization_role devuelve false en organización ajena');
select is(public.can_manage_property('ab000000-0000-4000-8000-000000000001'), true, 'organization_admin administra propiedades de su organización');
select is(public.can_manage_property('ab000000-0000-4000-8000-000000000003'), false, 'organization_admin no administra propiedades de otra organización');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000002'), true, 'organization_admin accede a departamentos de su organización');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000006'), false, 'organization_admin no accede a departamentos de otra organización');
select is(public.can_view_user_profile('f0000000-0000-4000-8000-000000000006'), true, 'organization_admin ve perfiles de miembros de su organización');
select is(public.can_view_user_profile('f0000000-0000-4000-8000-000000000003'), false, 'organization_admin no ve perfiles de otra organización');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select is(public.has_property_role('ab000000-0000-4000-8000-000000000001', 'operations_admin'), true, 'operations_admin tiene su rol en su propiedad');
select is(public.has_property_role('ab000000-0000-4000-8000-000000000002', 'operations_admin'), false, 'operations_admin no tiene rol en otra propiedad de su organización');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), true, 'operations_admin accede a Governança de su propiedad');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000002'), true, 'operations_admin accede a Manutenção de su propiedad');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000003'), true, 'operations_admin accede a Room Service de su propiedad');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000004'), false, 'operations_admin no accede a departamentos de otra propiedad');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000006'), false, 'operations_admin no accede a departamentos de otra organización');
select is(public.can_manage_department_operators('ac000000-0000-4000-8000-000000000003'), true, 'operations_admin puede gestionar operadores de su propiedad');
select is(public.can_manage_property('ab000000-0000-4000-8000-000000000001'), false, 'operations_admin no administra los datos base de la propiedad');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000005","role":"authenticated"}', true);
set local role authenticated;
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), true, 'reception accede a Governança de su propiedad');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000002'), true, 'reception accede a Manutenção de su propiedad');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000003'), true, 'reception accede a Room Service de su propiedad');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000004'), false, 'reception no accede a otra propiedad');
select is(public.can_manage_department('ac000000-0000-4000-8000-000000000001'), false, 'reception no administra departamentos');
select is(public.can_manage_department_operators('ac000000-0000-4000-8000-000000000003'), false, 'reception no gestiona operadores');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select is(public.has_department_role('ac000000-0000-4000-8000-000000000001', 'operator'), true, 'operator tiene rol en Governança');
select is(public.has_department_role('ac000000-0000-4000-8000-000000000002', 'operator'), false, 'operator de Governança no tiene rol en Manutenção');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), true, 'operator de Governança accede a Governança');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000002'), false, 'operator de Governança no accede a Manutenção');
select is(public.can_manage_department('ac000000-0000-4000-8000-000000000001'), false, 'operator no administra su departamento');
select is(public.can_change_department_priority('ac000000-0000-4000-8000-000000000001'), false, 'operator sin permiso explícito no modifica prioridad');
select is(public.is_property_member('ab000000-0000-4000-8000-000000000001'), true, 'operator es miembro de su propiedad');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000007","role":"authenticated"}', true);
set local role authenticated;
select is(public.can_change_department_priority('ac000000-0000-4000-8000-000000000002'), true, 'operator con permiso explícito modifica prioridad en su departamento');
select is(public.can_change_department_priority('ac000000-0000-4000-8000-000000000001'), false, 'operator no modifica prioridad en departamento ajeno');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), false, 'operator de Manutenção no accede a Governança');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
set local role authenticated;
select is(public.has_department_role('ac000000-0000-4000-8000-000000000003', 'department_admin'), true, 'department_admin tiene rol en Room Service');
select is(public.can_manage_department('ac000000-0000-4000-8000-000000000003'), true, 'department_admin administra su departamento');
select is(public.can_manage_department('ac000000-0000-4000-8000-000000000001'), false, 'department_admin de Room Service no administra Governança');
select is(public.can_manage_department_operators('ac000000-0000-4000-8000-000000000003'), true, 'department_admin con autorización explícita gestiona operadores de su departamento');
select is(public.can_manage_department_operators('ac000000-0000-4000-8000-000000000001'), false, 'department_admin no gestiona operadores de otro departamento');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), false, 'department_admin de Room Service no accede a Governança');
select is(public.can_manage_catalog('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003'), true, 'department_admin administra catálogo de su departamento');
select is(public.can_manage_catalog('aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001'), false, 'department_admin no administra catálogo de otro departamento');
select is(public.can_manage_catalog('aa000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003'), false, 'department_admin no administra plantilla de organización');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000009","role":"authenticated"}', true);
set local role authenticated;
select is(public.can_manage_department('ac000000-0000-4000-8000-000000000001'), true, 'department_admin sin flag administra su departamento');
select is(public.can_manage_department_operators('ac000000-0000-4000-8000-000000000001'), false, 'department_admin sin autorización explícita no gestiona operadores');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-00000000000c","role":"authenticated"}', true);
set local role authenticated;
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), true, 'usuario con dos departamentos accede a Governança');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000002'), true, 'usuario con dos departamentos accede a Manutenção');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000003'), false, 'usuario con dos departamentos no accede a Room Service');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-00000000000d","role":"authenticated"}', true);
set local role authenticated;
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), true, 'usuario multi-propiedad accede a su departamento en la propiedad A1');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000004'), true, 'usuario multi-propiedad accede a su departamento en la propiedad A2');
select is(public.is_property_member('ab000000-0000-4000-8000-000000000002'), true, 'usuario multi-propiedad es miembro de la segunda propiedad');
select is(public.is_property_member('ab000000-0000-4000-8000-000000000003'), false, 'usuario multi-propiedad no es miembro de la propiedad B1');
reset role;

-- ---------------------------------------------------------------------------
-- RPC assign_role: autoridad, ámbitos, autoasignación y platform_owner
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000001","role":"authenticated"}', true);
select throws_ok($$
  select public.platform_assign_owner('f0000000-0000-4000-8000-00000000000e', 'intento')
$$, '42501', null, 'authenticated no puede usar platform_assign_owner aunque tenga claims de platform_owner');
select throws_ok($$
  select public.assign_role('f0000000-0000-4000-8000-00000000000e', 'platform_owner')
$$, '42501', null, 'ni el platform_owner puede asignar platform_owner por la RPC normal');
select lives_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'organization_admin',
    'aa000000-0000-4000-8000-000000000001', null, null, false, false,
    'platform owner designa organization_admin'
  )
$$, 'platform_owner puede designar organization_admin en una organización');
select lives_ok($$
  select public.revoke_role(
    (
      select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-00000000000e'
        and role_key = 'organization_admin'
        and revoked_at is null
    ),
    'platform owner revoca organization_admin'
  )
$$, 'platform_owner puede revocar organization_admin');

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'organization_admin',
    'aa000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'organization_admin no puede asignar organization_admin');
select lives_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'reception',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    null, false, false, 'org admin asigna reception'
  )
$$, 'organization_admin asigna reception en propiedad de su organización');
select lives_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operator',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000001', false, false, 'org admin asigna operator'
  )
$$, 'organization_admin asigna operator en departamento de su organización');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'reception',
    'aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003'
  )
$$, '42501', null, 'organization_admin no asigna roles en otra organización');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-000000000002', 'operations_admin',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'organization_admin no puede autoasignarse operations_admin');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'organization_admin',
    'aa000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'operations_admin no puede asignar organization_admin');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operations_admin',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'operations_admin no puede asignar otro operations_admin');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'reception',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000002'
  )
$$, '42501', null, 'operations_admin no puede asignar roles en otra propiedad');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'reception',
    'aa000000-0000-4000-8000-000000000002', 'ab000000-0000-4000-8000-000000000003'
  )
$$, '42501', null, 'operations_admin no puede asignar roles en otra organización');
select lives_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'department_admin',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000003', true, false, 'ops admin asigna department_admin'
  )
$$, 'operations_admin asigna department_admin en su propiedad');
select lives_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operator',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000002', false, true, 'ops admin asigna operator con prioridad'
  )
$$, 'operations_admin asigna operator con permiso explícito de prioridad');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operator',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000003', true, false
  )
$$, '22023', null, 'can_manage_operators no es válido para operator');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
select lives_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operator',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000003', false, false, 'dept admin autorizado asigna operator'
  )
$$, 'department_admin con autorización explícita asigna operator en su departamento');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operator',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'department_admin no asigna operator en otro departamento');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'department_admin',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000003'
  )
$$, '42501', null, 'department_admin no asigna department_admin');
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operations_admin',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'department_admin no asigna operations_admin');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000009","role":"authenticated"}', true);
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operator',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'department_admin sin autorización explícita no asigna operators');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-000000000006', 'department_admin',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'operator no puede autoasignarse department_admin');
reset role;

-- ---------------------------------------------------------------------------
-- list_role_assignments con alcance por actor
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000001","role":"authenticated"}', true);
select ok(
  exists (select 1 from public.list_role_assignments() where role_key = 'platform_owner'),
  'platform_owner lista asignaciones incluida la suya'
);
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
select is(
  (select count(*)::int from public.list_role_assignments() where organization_id = 'aa000000-0000-4000-8000-000000000002'),
  0,
  'organization_admin no lista asignaciones de otra organización'
);
select is(
  (select count(*)::int from public.list_role_assignments() where role_key = 'platform_owner'),
  0,
  'organization_admin no ve la asignación de platform_owner'
);
select cmp_ok(
  (select count(*)::int from public.list_role_assignments() where organization_id = 'aa000000-0000-4000-8000-000000000001'),
  '>',
  0,
  'organization_admin sí lista asignaciones de su organización'
);
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
select is(
  (select count(*)::int from public.list_role_assignments() where property_id is distinct from 'ab000000-0000-4000-8000-000000000001'),
  0,
  'operations_admin solo lista asignaciones de su propiedad'
);
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
select is(
  (select count(*)::int from public.list_role_assignments() where property_department_id = 'ac000000-0000-4000-8000-000000000001'),
  0,
  'department_admin autorizado no lista asignaciones de otro departamento'
);
select ok(
  (select count(*)::int from public.list_role_assignments() where property_department_id = 'ac000000-0000-4000-8000-000000000003') > 0,
  'department_admin autorizado lista asignaciones de su departamento'
);

-- ---------------------------------------------------------------------------
-- Revocaciones y auto-revocación
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
select throws_ok($$
  select public.revoke_role(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-000000000002'
        and role_key = 'organization_admin' and revoked_at is null)
  )
$$, '42501', null, 'organization_admin no puede auto-revocarse su propio rol');
select lives_ok($$
  select public.revoke_role(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-00000000000e'
        and property_department_id = 'ac000000-0000-4000-8000-000000000002'
        and role_key = 'operator' and revoked_at is null),
    'org admin revoca operator de Manutenção'
  )
$$, 'organization_admin revoca un rol operativo de su organización');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
select throws_ok($$
  select public.revoke_role(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-000000000002'
        and role_key = 'organization_admin' and revoked_at is null)
  )
$$, '42501', null, 'operations_admin no puede revocar organization_admin');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000008","role":"authenticated"}', true);
select lives_ok($$
  select public.revoke_role(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-00000000000e'
        and property_department_id = 'ac000000-0000-4000-8000-000000000003'
        and role_key = 'operator' and revoked_at is null),
    'dept admin revoca operator de su depto'
  )
$$, 'department_admin autorizado revoca operator de su departamento');
select throws_ok($$
  select public.revoke_role(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-00000000000e'
        and property_department_id = 'ac000000-0000-4000-8000-000000000001'
        and role_key = 'operator' and revoked_at is null)
  )
$$, '42501', null, 'department_admin no revoca operator de otro departamento');
reset role;

-- ---------------------------------------------------------------------------
-- Escrituras directas de authenticated y perfil propio
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select throws_ok($$
  update public.role_assignments
     set role_key = 'department_admin'
   where user_id = 'f0000000-0000-4000-8000-000000000006'
$$, '42501', null, 'operator no puede modificar directamente role_assignments');
select throws_ok($$
  insert into public.role_assignments (
    user_id, role_key, scope_type, organization_id, property_id, property_department_id, granted_by
  ) values (
    'f0000000-0000-4000-8000-000000000006', 'department_admin', 'department',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000001', 'f0000000-0000-4000-8000-000000000002'
  )
$$, '42501', null, 'operator no puede insertar directamente en role_assignments');
select throws_ok($$
  insert into public.organization_memberships (organization_id, user_id)
  values ('aa000000-0000-4000-8000-000000000002', 'f0000000-0000-4000-8000-000000000006')
$$, '42501', null, 'operator no puede insertar directamente membresías de organización');
select throws_ok($$
  insert into public.security_audit_log (event_type, resource_type)
  values ('fake.event', 'fake_resource')
$$, '42501', null, 'operator no puede insertar directamente en la auditoría');
select throws_ok($$
  update public.user_profiles
     set status = 'disabled'
   where id = 'f0000000-0000-4000-8000-000000000006'
$$, '42501', null, 'un usuario no puede desactivar su propio perfil');
select lives_ok($$
  update public.user_profiles
     set display_name = 'Gov Op Updated'
   where id = 'f0000000-0000-4000-8000-000000000006'
$$, 'un usuario activo puede actualizar campos no privilegiados de su perfil');
reset role;
select is(
  (select display_name from public.user_profiles where id = 'f0000000-0000-4000-8000-000000000006'),
  'Gov Op Updated',
  'el cambio de display_name del perfil propio se persiste'
);

-- ---------------------------------------------------------------------------
-- Usuario desactivado
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000001","role":"authenticated"}', true);
select lives_ok($$
  select public.set_user_status('f0000000-0000-4000-8000-00000000000f', 'disabled', 'desactivación de prueba')
$$, 'platform_owner desactiva un usuario mediante RPC auditada');
select is(
  (select status from public.user_profiles where id = 'f0000000-0000-4000-8000-00000000000f'),
  'disabled',
  'el perfil queda disabled'
);
select ok(
  exists (
    select 1 from public.security_audit_log
    where event_type = 'user.status_changed'
      and target_user_id = 'f0000000-0000-4000-8000-00000000000f'
      and actor_user_id = 'f0000000-0000-4000-8000-000000000001'
      and old_data ->> 'status' = 'active'
      and new_data ->> 'status' = 'disabled'
      and reason = 'desactivación de prueba'
  ),
  'la desactivación queda auditada con actor, estado anterior/nuevo y motivo'
);

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}', true);
set local role authenticated;
select is(public.is_active_user(), false, 'usuario desactivado no es active user');
select is(public.is_platform_owner(), false, 'usuario desactivado no conserva privilegios');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), false, 'usuario desactivado pierde acceso a su departamento');
select is((select count(*)::int from public.properties), 0, 'usuario desactivado no ve propiedades');
select is((select count(*)::int from public.rooms), 0, 'usuario desactivado no ve habitaciones');
select is((select count(*)::int from public.organizations), 0, 'usuario desactivado no ve organizaciones');
reset role;
select throws_ok($$
  select public.assign_role(
    'f0000000-0000-4000-8000-00000000000e', 'operator',
    'aa000000-0000-4000-8000-000000000001', 'ab000000-0000-4000-8000-000000000001',
    'ac000000-0000-4000-8000-000000000001'
  )
$$, '42501', null, 'usuario desactivado no puede ejecutar RPCs protegidas');

-- ---------------------------------------------------------------------------
-- Revocación de membresías (propiedad y organización)
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
select lives_ok($$
  select public.revoke_property_membership(
    (select id from public.property_memberships
      where user_id = 'f0000000-0000-4000-8000-000000000010'
        and property_id = 'ab000000-0000-4000-8000-000000000001'
        and status = 'active'),
    'revocación de membresía de propiedad'
  )
$$, 'organization_admin revoca membresía de propiedad de un usuario de su organización');

select ok(
  exists (
    select 1 from public.role_assignments
    where user_id = 'f0000000-0000-4000-8000-000000000010'
      and role_key = 'reception'
      and revoked_at is not null
  ),
  'revocar membresía de propiedad revoca en cascada las asignaciones de rol de la propiedad'
);
select ok(
  exists (
    select 1 from public.security_audit_log
    where event_type = 'membership.revoked'
      and resource_type = 'property_membership'
      and target_user_id = 'f0000000-0000-4000-8000-000000000010'
      and reason = 'revocación de membresía de propiedad'
  ),
  'la revocación de membresía de propiedad queda auditada'
);
select ok(
  exists (
    select 1 from public.security_audit_log
    where event_type = 'role.revoked'
      and target_user_id = 'f0000000-0000-4000-8000-000000000010'
  ),
  'la revocación en cascada del rol queda auditada'
);

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000010","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.properties), 0, 'usuario sin membresía de propiedad ya no ve la propiedad');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), false, 'usuario sin membresía de propiedad ya no accede al departamento');
select is(public.is_property_member('ab000000-0000-4000-8000-000000000001'), false, 'is_property_member deja de ser true');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
select lives_ok($$
  select public.revoke_organization_membership(
    (select id from public.organization_memberships
      where user_id = 'f0000000-0000-4000-8000-000000000010'
        and organization_id = 'aa000000-0000-4000-8000-000000000001'
        and status = 'active'),
    'revocación de membresía de organización'
  )
$$, 'organization_admin revoca membresía de organización de un usuario');
reset role;
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000010","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.organizations), 0, 'usuario con membresía de organización revocada ya no ve la organización');
select is(public.is_organization_member('aa000000-0000-4000-8000-000000000001'), false, 'is_organization_member deja de ser true tras revocar');
reset role;

-- ---------------------------------------------------------------------------
-- Asignaciones múltiples + revocación selectiva
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
select lives_ok($$
  select public.revoke_role(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-00000000000c'
        and property_department_id = 'ac000000-0000-4000-8000-000000000002'
        and role_key = 'operator' and revoked_at is null),
    'revocar solo Manutenção'
  )
$$, 'revoca selectivamente una de las dos asignaciones departamentales');
select lives_ok($$
  select public.revoke_role(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-00000000000d'
        and property_id = 'ab000000-0000-4000-8000-000000000002'
        and role_key = 'operator' and revoked_at is null),
    'revocar solo role A2'
  )
$$, 'revoca selectivamente la asignación de la segunda propiedad');
select lives_ok($$
  select public.revoke_property_membership(
    (select id from public.property_memberships
      where user_id = 'f0000000-0000-4000-8000-00000000000d'
        and property_id = 'ab000000-0000-4000-8000-000000000002'
        and status = 'active'),
    'revocar membresía A2'
  )
$$, 'revoca la membresía de la segunda propiedad de un usuario multi-propiedad');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-00000000000c","role":"authenticated"}', true);
set local role authenticated;
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), true, 'revocar una asignación mantiene el acceso a la otra (Governança)');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000002'), false, 'revocar la asignación elimina el acceso a Manutenção');
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-00000000000d","role":"authenticated"}', true);
set local role authenticated;
select is(public.can_access_department('ac000000-0000-4000-8000-000000000001'), true, 'usuario multi-propiedad conserva acceso a la propiedad A1');
select is(public.can_access_department('ac000000-0000-4000-8000-000000000004'), false, 'revocar asignación/membresía elimina el acceso a la propiedad A2');
select is(public.is_property_member('ab000000-0000-4000-8000-000000000002'), false, 'is_property_member A2 es false tras la revocación');
reset role;

-- ---------------------------------------------------------------------------
-- Procedimiento privilegiado de platform_owner y protección del último owner
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '', true);
select lives_ok($$
  select public.platform_assign_owner('f0000000-0000-4000-8000-000000000011', 'segundo owner privilegiado')
$$, 'procedimiento privilegiado (postgres/service_role) asigna un segundo platform_owner');
select ok(
  exists (
    select 1 from public.role_assignments
    where user_id = 'f0000000-0000-4000-8000-000000000011'
      and role_key = 'platform_owner' and revoked_at is null
  ),
  'el segundo platform_owner queda activo'
);
select lives_ok($$
  select public.platform_revoke_owner(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-000000000011'
        and role_key = 'platform_owner' and revoked_at is null),
    'revocar segundo owner'
  )
$$, 'procedimiento privilegiado revoca un platform_owner cuando hay más de uno');
select throws_ok($$
  select public.platform_revoke_owner(
    (select id from public.role_assignments
      where user_id = 'f0000000-0000-4000-8000-000000000001'
        and role_key = 'platform_owner' and revoked_at is null),
    'intentar revocar el último'
  )
$$, '23514', null, 'impide revocar el último platform_owner activo');

-- ---------------------------------------------------------------------------
-- Auditoría: visibilidad acotada por rol y trazabilidad de RPCs
-- ---------------------------------------------------------------------------
select ok(
  exists (
    select 1 from public.security_audit_log
    where event_type = 'role.assigned'
      and target_user_id = 'f0000000-0000-4000-8000-00000000000e'
      and actor_user_id = 'f0000000-0000-4000-8000-000000000002'
      and new_data ->> 'role_key' = 'operator'
      and reason = 'org admin asigna operator'
  ),
  'la asignación vía RPC queda auditada con actor, objetivo, alcance y motivo'
);
select is(
  (
    select count(*)::int from public.security_audit_log
    where new_data::text ~* '(password|encrypted_password|access_code|secret|token)'
  ),
  0,
  'la auditoría no contiene contraseñas, tokens, secretos ni códigos de acceso'
);

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}', true);
set local role authenticated;
select cmp_ok(
  (select count(*)::int from public.security_audit_log),
  '>',
  0,
  'organization_admin ve eventos de auditoría de su organización'
);
select is(
  (select count(*)::int from public.security_audit_log where organization_id = 'aa000000-0000-4000-8000-000000000002'),
  0,
  'organization_admin no ve auditoría de otra organización'
);
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select is(
  (select count(*)::int from public.security_audit_log),
  0,
  'operator no ve registros de auditoría'
);
reset role;

select set_config('request.jwt.claims', '{"sub":"f0000000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select cmp_ok(
  (select count(*)::int from public.security_audit_log where property_id = 'ab000000-0000-4000-8000-000000000001'),
  '>',
  0,
  'operations_admin ve auditoría de su propiedad'
);
select is(
  (select count(*)::int from public.security_audit_log where property_id is distinct from 'ab000000-0000-4000-8000-000000000001'),
  0,
  'operations_admin no ve auditoría de otras propiedades ni de alcance organización'
);
reset role;

select set_config('request.jwt.claims', '', true);
select * from finish();
rollback;
