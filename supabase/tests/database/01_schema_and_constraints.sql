-- ============================================================================
-- Ficha 02 · Pruebas 01: esquema, restricciones, aislamiento y borrado
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select plan(51);

-- Organizaciones -------------------------------------------------------------
select lives_ok($$
  insert into public.organizations (id, name, slug)
  values ('01000000-0000-4000-8000-000000000001', 'Rede Aurora', 'rede-aurora')
$$, 'crea una organización válida');

select lives_ok($$
  insert into public.organizations (id, name, slug)
  values ('01000000-0000-4000-8000-000000000002', 'Hotel Singular', 'hotel-singular')
$$, 'crea una segunda organización (otro tenant)');

select throws_ok($$
  insert into public.organizations (name, slug)
  values ('Otra', 'rede-aurora')
$$, '23505', null, 'rechaza slug de organización duplicado');

select throws_ok($$
  insert into public.organizations (name, slug)
  values ('Inválida', 'Slug Inválido!')
$$, '23514', null, 'rechaza slug de organización con formato inválido');

select throws_ok($$
  insert into public.organizations (name, slug)
  values ('   ', 'sin-nombre')
$$, '23514', null, 'rechaza organización con nombre vacío');

select throws_ok($$
  insert into public.organizations (name, slug, timezone)
  values ('TZ Mala', 'tz-mala', 'Marte/Olimpo')
$$, '23514', null, 'rechaza timezone IANA inexistente en organización');

-- Propiedades ----------------------------------------------------------------
select lives_ok($$
  insert into public.properties (id, organization_id, name, slug, code, timezone)
  values (
    '01100000-0000-4000-8000-000000000001',
    '01000000-0000-4000-8000-000000000001',
    'Aurora Curitiba', 'curitiba', 'CWB01', 'America/Sao_Paulo'
  )
$$, 'crea una propiedad válida');

select lives_ok($$
  insert into public.properties (id, organization_id, name, slug, code)
  values (
    '01100000-0000-4000-8000-000000000002',
    '01000000-0000-4000-8000-000000000002',
    'Aurora Curitiba', 'curitiba', 'CWB02'
  )
$$, 'permite el mismo slug de propiedad en otra organización');

select throws_ok($$
  insert into public.properties (organization_id, name, slug)
  values ('01000000-0000-4000-8000-000000000001', 'Otra Curitiba', 'curitiba')
$$, '23505', null, 'rechaza slug de propiedad duplicado en la misma organización');

select throws_ok($$
  insert into public.properties (organization_id, name, slug)
  values ('01999999-0000-4000-8000-000000000001', 'Huérfana', 'huerfana')
$$, '23503', null, 'rechaza propiedad sin organización existente');

select throws_ok($$
  insert into public.properties (organization_id, name, slug, timezone)
  values ('01000000-0000-4000-8000-000000000001', 'TZ Mala', 'tz-mala', 'Marte/Olimpo')
$$, '23514', null, 'rechaza timezone inválido en propiedad');

select throws_ok($$
  update public.properties
     set organization_id = '01000000-0000-4000-8000-000000000002'
   where id = '01100000-0000-4000-8000-000000000001'
$$, '23514', null, 'impide cambiar organization_id de una propiedad');

-- Resolución de propiedad por URL --------------------------------------------
select is(
  (select property_id::text from public.resolve_property_by_slugs('rede-aurora', 'curitiba')),
  '01100000-0000-4000-8000-000000000001',
  'resuelve la propiedad por (org_slug, property_slug)'
);

select is(
  (select property_id::text from public.resolve_property_by_slugs('hotel-singular', 'curitiba')),
  '01100000-0000-4000-8000-000000000002',
  'el mismo slug resuelve la propiedad correcta según organización'
);

select is(
  (select count(*)::int from public.resolve_property_by_slugs('rede-aurora', 'centro')),
  0,
  'no devuelve propiedad para una pareja org/slug inexistente'
);

select is(
  (select count(*)::int from public.resolve_property_by_slugs('otra-org', 'curitiba')),
  0,
  'no resuelve propiedades de otra organización'
);

-- Pisos ----------------------------------------------------------------------
select lives_ok($$
  insert into public.floors (id, organization_id, property_id, name, floor_number, sort_order)
  values (
    '01200000-0000-4000-8000-000000000001',
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    '1º andar', 1, 1
  )
$$, 'crea un piso en la propiedad');

select throws_ok($$
  insert into public.floors (organization_id, property_id, name, floor_number)
  values (
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    'Duplicado', 1
  )
$$, '23505', null, 'rechaza piso duplicado (mismo floor_number) en la propiedad');

select lives_ok($$
  insert into public.floors (id, organization_id, property_id, name, floor_number, sort_order)
  values (
    '01200000-0000-4000-8000-000000000002',
    '01000000-0000-4000-8000-000000000002',
    '01100000-0000-4000-8000-000000000002',
    'Planta baja', 1, 1
  )
$$, 'permite otro piso con el mismo número en otra propiedad');

select throws_ok($$
  insert into public.floors (organization_id, property_id, name, floor_number)
  values (
    '01000000-0000-4000-8000-000000000002',
    '01100000-0000-4000-8000-000000000001',
    'Cruzado', 9
  )
$$, '23503', null, 'rechaza piso cuya organización no coincide con la propiedad');

select throws_ok($$
  insert into public.floors (organization_id, property_id, name, floor_number)
  values (
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    'Fuera de rango', 999
  )
$$, '23514', null, 'rechaza floor_number fuera de rango');

-- Habitaciones ---------------------------------------------------------------
select lives_ok($$
  insert into public.rooms (id, organization_id, property_id, floor_id, room_number, room_type)
  values (
    '01300000-0000-4000-8000-000000000101',
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    '01200000-0000-4000-8000-000000000001',
    '101', 'standard'
  )
$$, 'crea una habitación con piso de su misma propiedad');

select throws_ok($$
  insert into public.rooms (organization_id, property_id, floor_id, room_number)
  values (
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    '01200000-0000-4000-8000-000000000001',
    '101'
  )
$$, '23505', null, 'rechaza número de habitación duplicado en la misma propiedad');

select lives_ok($$
  insert into public.rooms (id, organization_id, property_id, floor_id, room_number)
  values (
    '01300000-0000-4000-8000-000000000201',
    '01000000-0000-4000-8000-000000000002',
    '01100000-0000-4000-8000-000000000002',
    '01200000-0000-4000-8000-000000000002',
    '101'
  )
$$, 'permite el mismo número de habitación en otra propiedad');

select throws_ok($$
  insert into public.rooms (organization_id, property_id, floor_id, room_number)
  values (
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    '01200000-0000-4000-8000-000000000002',
    '102'
  )
$$, '23503', null, 'rechaza habitación con piso de otra propiedad');

select throws_ok($$
  insert into public.rooms (organization_id, property_id, room_number)
  values (
    '01000000-0000-4000-8000-000000000002',
    '01100000-0000-4000-8000-000000000001',
    '103'
  )
$$, '23503', null, 'rechaza habitación cuya organización no coincide con la propiedad');

select lives_ok($$
  insert into public.rooms (id, organization_id, property_id, floor_id, room_number)
  values (
    '01300000-0000-4000-8000-000000000202',
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    null, '201'
  )
$$, 'permite habitación sin piso (floor_id opcional)');

select throws_ok($$
  insert into public.rooms (organization_id, property_id, room_number, status)
  values (
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    '202', 'maintenance'
  )
$$, '23514', null, 'rechaza estado de habitación inválido');

select lives_ok($$
  update public.rooms
     set status = 'inactive'
   where id = '01300000-0000-4000-8000-000000000202'
$$, 'permite desactivar lógicamente una habitación');

select is(
  (select status from public.rooms where id = '01300000-0000-4000-8000-000000000202'),
  'inactive',
  'la habitación queda inactiva tras la desactivación'
);

select lives_ok($$
  update public.properties
     set status = 'suspended'
   where id = '01100000-0000-4000-8000-000000000001'
$$, 'permite suspender lógicamente una propiedad');

select is(
  (select property_status from public.resolve_property_by_slugs('rede-aurora', 'curitiba')),
  'suspended',
  'la resolución refleja el estado suspendido de la propiedad'
);

select lives_ok($$
  update public.properties
     set status = 'active'
   where id = '01100000-0000-4000-8000-000000000001'
$$, 'permite reactivar la propiedad');

-- updated_at -----------------------------------------------------------------
insert into public.rooms (id, organization_id, property_id, room_number, updated_at)
values (
  '01300000-0000-4000-8000-000000000301',
  '01000000-0000-4000-8000-000000000001',
  '01100000-0000-4000-8000-000000000001',
  '301',
  '2000-01-01T00:00:00Z'::timestamptz
);

update public.rooms
   set room_type = 'suite'
 where id = '01300000-0000-4000-8000-000000000301';

select ok(
  (select updated_at > '2000-01-01T00:00:00Z'::timestamptz
     from public.rooms
    where id = '01300000-0000-4000-8000-000000000301'),
  'el trigger actualiza updated_at en UPDATE'
);

-- Reglas de borrado ----------------------------------------------------------
select throws_ok($$
  delete from public.organizations
   where id = '01000000-0000-4000-8000-000000000001'
$$, '23503', null, 'no permite eliminar organización con propiedades');

select throws_ok($$
  delete from public.properties
   where id = '01100000-0000-4000-8000-000000000001'
$$, '23503', null, 'no permite eliminar propiedad con pisos/habitaciones');

select throws_ok($$
  delete from public.floors
   where id = '01200000-0000-4000-8000-000000000001'
$$, '23503', null, 'no permite eliminar piso con habitaciones');

-- Departamentos y property_departments ---------------------------------------
select lives_ok($$
  insert into public.departments (id, key, default_name, description)
  values (
    '01400000-0000-4000-8000-000000000001',
    't01_governance',
    'Governança Teste',
    'Descrição padrão'
  )
$$, 'crea un departamento personalizado sin limitar el modelo a los base');

select throws_ok($$
  insert into public.departments (key, default_name)
  values ('t01_governance', 'Duplicado')
$$, '23505', null, 'rechaza key de departamento duplicada');

select throws_ok($$
  insert into public.departments (key, default_name)
  values ('T01 Inválido!', 'Inválido')
$$, '23514', null, 'rechaza key de departamento con formato inválido');

select throws_ok($$
  update public.departments
     set key = 't01_otro'
   where id = '01400000-0000-4000-8000-000000000001'
$$, '23514', null, 'impide cambiar la key estable de un departamento');

select lives_ok($$
  insert into public.departments (id, key, default_name, is_system)
  values ('01400000-0000-4000-8000-000000000002', 't01_system', 'Departamento Sistema', true)
$$, 'crea un departamento de sistema');

select throws_ok($$
  delete from public.departments
   where id = '01400000-0000-4000-8000-000000000002'
$$, '23514', null, 'no permite eliminar un departamento de sistema');

select lives_ok($$
  insert into public.property_departments (id, organization_id, property_id, department_id)
  values (
    '01500000-0000-4000-8000-000000000001',
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    '01400000-0000-4000-8000-000000000001'
  )
$$, 'habilita un departamento en una propiedad con nombre heredado');

select throws_ok($$
  insert into public.property_departments (organization_id, property_id, department_id)
  values (
    '01000000-0000-4000-8000-000000000001',
    '01100000-0000-4000-8000-000000000001',
    '01400000-0000-4000-8000-000000000001'
  )
$$, '23505', null, 'rechaza departamento duplicado dentro de la misma propiedad');

select lives_ok($$
  insert into public.property_departments (id, organization_id, property_id, department_id, is_enabled)
  values (
    '01500000-0000-4000-8000-000000000002',
    '01000000-0000-4000-8000-000000000002',
    '01100000-0000-4000-8000-000000000002',
    '01400000-0000-4000-8000-000000000001',
    false
  )
$$, 'permite el mismo departamento deshabilitado en otra propiedad');

select throws_ok($$
  insert into public.property_departments (organization_id, property_id, department_id)
  values (
    '01000000-0000-4000-8000-000000000002',
    '01100000-0000-4000-8000-000000000001',
    '01400000-0000-4000-8000-000000000002'
  )
$$, '23503', null, 'rechaza property_departments con organización de otra propiedad');

select is(
  (select display_name from public.property_departments_effective
    where id = '01500000-0000-4000-8000-000000000001'),
  'Governança Teste',
  'el nombre efectivo hereda el nombre por defecto del departamento'
);

update public.property_departments
   set display_name = 'Governança Local'
 where id = '01500000-0000-4000-8000-000000000001';

select is(
  (select display_name from public.property_departments_effective
    where id = '01500000-0000-4000-8000-000000000001'),
  'Governança Local',
  'el nombre local de la propiedad sobrescribe el nombre por defecto'
);

select throws_ok($$
  update public.property_departments
     set property_id = '01100000-0000-4000-8000-000000000002'
   where id = '01500000-0000-4000-8000-000000000001'
$$, '23514', null, 'impide mover un departamento de propiedad');

select throws_ok($$
  delete from public.departments
   where id = '01400000-0000-4000-8000-000000000001'
$$, '23503', null, 'no permite eliminar un departamento usado por una propiedad');

select * from finish();
rollback;
