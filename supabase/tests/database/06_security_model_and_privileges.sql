-- ============================================================================
-- Ficha 03 · Pruebas 06: modelo de seguridad, restricciones, auditoría y
-- privilegios base (RLS/SECURITY DEFINER/anon/guest prep)
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- ---------------------------------------------------------------------------
-- Perfil automático desde auth.users
-- ---------------------------------------------------------------------------
insert into auth.users (id, email, raw_user_meta_data)
values (
  'd6000000-0000-4000-8000-000000000001',
  'alice@example.com',
  '{"display_name": "Alice Test", "locale": "es"}'::jsonb
);

select is(
  (
    select display_name || '|' || locale || '|' || status
    from public.user_profiles
    where id = 'd6000000-0000-4000-8000-000000000001'
  ),
  'Alice Test|es|active',
  'un usuario nuevo de Auth obtiene user_profiles activo con metadatos permitidos'
);

insert into auth.users (id, email)
values ('d6000000-0000-4000-8000-000000000002', 'bob@example.com');

select is(
  (
    select display_name || '|' || locale || '|' || status
    from public.user_profiles
    where id = 'd6000000-0000-4000-8000-000000000002'
  ),
  'bob|pt-BR|active',
  'sin metadatos, el perfil usa el prefijo del email y locale por defecto'
);

select is(
  (
    select count(*)::int
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'user_profiles'
      and column_name in ('password', 'encrypted_password', 'password_hash', 'token', 'access_code', 'secret')
  ),
  0,
  'user_profiles no almacena contraseñas, tokens, secretos ni códigos'
);

-- ---------------------------------------------------------------------------
-- Restricciones del modelo de asignaciones
-- ---------------------------------------------------------------------------
insert into public.organizations (id, name, slug)
values ('d6100000-0000-4000-8000-000000000001', 'Org Constraints', 'org-constraints');
insert into public.properties (id, organization_id, name, slug)
values ('d6200000-0000-4000-8000-000000000001', 'd6100000-0000-4000-8000-000000000001', 'Prop Constraints', 'prop-constraints');

select lives_ok($$
  insert into public.organization_memberships (organization_id, user_id)
  values ('d6100000-0000-4000-8000-000000000001', 'd6000000-0000-4000-8000-000000000001')
$$, 'crea membresía de organización activa');

select throws_ok($$
  insert into public.organization_memberships (organization_id, user_id)
  values ('d6100000-0000-4000-8000-000000000001', 'd6000000-0000-4000-8000-000000000001')
$$, '23505', null, 'impide dos membresías activas del mismo usuario en la misma organización');

select lives_ok($$
  update public.organization_memberships
     set status = 'revoked'
   where organization_id = 'd6100000-0000-4000-8000-000000000001'
     and user_id = 'd6000000-0000-4000-8000-000000000001'
$$, 'revoca la membresía de organización (transición active→revoked)');

select lives_ok($$
  insert into public.organization_memberships (organization_id, user_id)
  values ('d6100000-0000-4000-8000-000000000001', 'd6000000-0000-4000-8000-000000000001')
$$, 'permite una nueva membresía activa conservando la revocada como historial');

insert into public.organizations (id, name, slug)
values ('d6100000-0000-4000-8000-000000000002', 'Org Constraints 2', 'org-constraints-2');
insert into public.organization_memberships (organization_id, user_id)
values ('d6100000-0000-4000-8000-000000000002', 'd6000000-0000-4000-8000-000000000001');

select throws_ok($$
  insert into public.property_memberships (organization_id, property_id, user_id)
  values (
    'd6100000-0000-4000-8000-000000000002',
    'd6200000-0000-4000-8000-000000000001',
    'd6000000-0000-4000-8000-000000000001'
  )
$$, '23503', null, 'impide property_membership con organización que no corresponde a la propiedad');

select lives_ok($$
  insert into public.property_memberships (organization_id, property_id, user_id)
  values (
    'd6100000-0000-4000-8000-000000000001',
    'd6200000-0000-4000-8000-000000000001',
    'd6000000-0000-4000-8000-000000000001'
  )
$$, 'crea membresía de propiedad válida');

select throws_ok($$
  insert into public.role_assignments (user_id, role_key, scope_type, organization_id, granted_by)
  values (
    'd6000000-0000-4000-8000-000000000001',
    'organization_admin',
    'organization',
    'd6100000-0000-4000-8000-000000000001',
    'd6000000-0000-4000-8000-000000000001'
  )
$$, '23514', null, 'impide auto-concesión (granted_by = user_id)');

select throws_ok($$
  insert into public.role_assignments (
    user_id, role_key, scope_type, organization_id, property_id, property_department_id, granted_by
  )
  values (
    'd6000000-0000-4000-8000-000000000001',
    'organization_admin',
    'organization',
    'd6100000-0000-4000-8000-000000000001',
    'd6200000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000000',
    'd6000000-0000-4000-8000-000000000002'
  )
$$, '23514', null, 'rechaza combinaciones ambiguas de alcance para organization_admin');

select throws_ok($$
  insert into public.role_assignments (
    user_id, role_key, scope_type, organization_id, property_id, property_department_id, granted_by
  )
  values (
    'd6000000-0000-4000-8000-000000000001',
    'operations_admin',
    'property',
    'd6100000-0000-4000-8000-000000000001',
    'd6200000-0000-4000-8000-000000000001',
    '00000000-0000-4000-8000-000000000000',
    'd6000000-0000-4000-8000-000000000002'
  )
$$, '23514', null, 'rechaza operations_admin con property_department_id (combinación ambigua)');

select throws_ok($$
  insert into public.role_assignments (
    user_id, role_key, scope_type, organization_id, property_id, granted_by
  )
  values (
    'd6000000-0000-4000-8000-000000000001',
    'platform_owner',
    'platform',
    null,
    null,
    'd6000000-0000-4000-8000-000000000002'
  )
$$, '23514', null, 'rechaza platform_owner insertado con granted_by normal');

select lives_ok($$
  insert into public.organization_memberships (organization_id, user_id)
  values ('d6100000-0000-4000-8000-000000000001', 'd6000000-0000-4000-8000-000000000002')
$$, 'crea membresía de organización para el objetivo del rol');

select lives_ok($$
  insert into public.role_assignments (
    user_id, role_key, scope_type, organization_id, granted_by
  )
  values (
    'd6000000-0000-4000-8000-000000000002',
    'organization_admin',
    'organization',
    'd6100000-0000-4000-8000-000000000001',
    'd6000000-0000-4000-8000-000000000001'
  )
$$, 'crea asignación organization_admin válida');

select throws_ok($$
  delete from public.role_assignments
   where user_id = 'd6000000-0000-4000-8000-000000000002'
$$, '42501', null, 'impide borrar asignaciones de rol (solo revocación lógica)');

select throws_ok($$
  update public.role_assignments
     set role_key = 'platform_owner',
         scope_type = 'platform',
         organization_id = null
   where user_id = 'd6000000-0000-4000-8000-000000000002'
$$, '42501', null, 'impide mutar identidad/alcance de una asignación');

select lives_ok($$
  update public.role_assignments
     set revoked_at = now(),
         revocation_reason = 'fin de prueba'
   where user_id = 'd6000000-0000-4000-8000-000000000002'
$$, 'permite revocar una asignación activa');

select throws_ok($$
  update public.role_assignments
     set revocation_reason = 'cambio posterior'
   where user_id = 'd6000000-0000-4000-8000-000000000002'
     and revoked_at is not null
$$, '23514', null, 'impide modificar una asignación ya revocada');

select throws_ok($$
  delete from public.organization_memberships
   where organization_id = 'd6100000-0000-4000-8000-000000000001'
$$, '42501', null, 'impide borrar membresías de organización');

-- ---------------------------------------------------------------------------
-- Auditoría y perfil: protección de estado / append-only
-- ---------------------------------------------------------------------------
select public.platform_assign_owner('d6000000-0000-4000-8000-000000000002', 'bootstrap de prueba');

select ok(
  exists (
    select 1
    from public.security_audit_log
    where event_type = 'role.assigned'
      and target_user_id = 'd6000000-0000-4000-8000-000000000002'
      and new_data ->> 'role_key' = 'platform_owner'
      and reason = 'bootstrap de prueba'
  ),
  'platform_assign_owner registra auditoría con alcance y motivo'
);

select is(
  (
    select new_data ?| array['password', 'encrypted_password', 'token', 'access_code', 'secret']
    from public.security_audit_log
    where event_type = 'role.assigned'
      and target_user_id = 'd6000000-0000-4000-8000-000000000002'
    order by occurred_at desc
    limit 1
  ),
  false,
  'la auditoría de rol no almacena secretos ni credenciales'
);

select throws_ok($$
  update public.security_audit_log
     set reason = 'manipulado'
   where id = (select min(id) from public.security_audit_log)
$$, '42501', null, 'security_audit_log bloquea UPDATE incluso para conexiones administrativas');

select throws_ok($$
  delete from public.security_audit_log
   where id = (select min(id) from public.security_audit_log)
$$, '42501', null, 'security_audit_log bloquea DELETE');

select throws_ok($$
  truncate public.security_audit_log
$$, '42501', null, 'security_audit_log bloquea TRUNCATE');

select throws_ok($$
  update public.user_profiles
     set status = 'disabled'
   where id = 'd6000000-0000-4000-8000-000000000001'
$$, '42501', null, 'un UPDATE directo no autorizado no puede cambiar el status del perfil');

select throws_ok($$
  delete from public.user_profiles
   where id = 'd6000000-0000-4000-8000-000000000001'
$$, '42501', null, 'los perfiles no se borran (desactivación lógica)');

-- ---------------------------------------------------------------------------
-- RLS, políticas y privilegios de cliente
-- ---------------------------------------------------------------------------
select is(
  (
    select count(*)::int
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'p')
      and c.relrowsecurity
  ),
  23,
  'RLS está habilitado en las 23 tablas de public (incluye 6 tablas de catálogos F05)'
);

select cmp_ok(
  (select count(*)::int from pg_policies where schemaname = 'public'),
  '>=',
  50,
  'existen políticas RLS explícitas para las tablas de negocio y seguridad'
);

select is(
  (
    select count(*)::int
    from pg_policies
    where schemaname = 'public'
      and (roles && array['anon', 'public']::name[])
  ),
  0,
  'ninguna política RLS aplica a anon o PUBLIC'
);

select is(
  (
    select count(*)::int
    from pg_policies
    where schemaname = 'public'
      and (btrim(coalesce(qual, '')) = 'true' or btrim(coalesce(with_check, '')) = 'true')
  ),
  0,
  'ninguna política usa USING(true) ni WITH CHECK(true)'
);

select is(has_schema_privilege('anon', 'public', 'USAGE'), false,
  'anon no tiene USAGE sobre el esquema public');
select is(has_schema_privilege('authenticated', 'public', 'USAGE'), true,
  'authenticated conserva USAGE sobre public');
select is(has_table_privilege('anon', 'public.properties', 'SELECT'), false,
  'anon no puede leer properties');
select is(has_table_privilege('anon', 'public.rooms', 'SELECT'), false,
  'anon no puede leer rooms');
select is(has_table_privilege('anon', 'public.user_profiles', 'SELECT'), false,
  'anon no puede leer user_profiles');
select is(has_table_privilege('authenticated', 'public.organizations', 'SELECT'), true,
  'authenticated recibe SELECT sobre organizations (filtrado por RLS)');
select is(has_table_privilege('authenticated', 'public.role_assignments', 'SELECT'), true,
  'authenticated puede leer asignaciones autorizadas (SELECT bajo RLS)');
select is(has_table_privilege('authenticated', 'public.role_assignments', 'INSERT'), false,
  'authenticated no puede insertar directamente en role_assignments');
select is(has_table_privilege('authenticated', 'public.role_assignments', 'UPDATE'), false,
  'authenticated no puede actualizar directamente role_assignments');
select is(has_table_privilege('authenticated', 'public.role_assignments', 'DELETE'), false,
  'authenticated no puede borrar directamente role_assignments');
select is(has_table_privilege('authenticated', 'public.organization_memberships', 'INSERT'), false,
  'authenticated no puede insertar directamente membresías de organización');
select is(has_table_privilege('authenticated', 'public.property_memberships', 'UPDATE'), false,
  'authenticated no puede actualizar directamente membresías de propiedad');
select is(has_table_privilege('authenticated', 'public.security_audit_log', 'INSERT'), false,
  'authenticated no puede insertar directamente en auditoría');
select is(has_table_privilege('authenticated', 'public.security_audit_log', 'UPDATE'), false,
  'authenticated no puede actualizar auditoría');
select is(has_table_privilege('authenticated', 'public.security_audit_log', 'DELETE'), false,
  'authenticated no puede borrar auditoría');
select is(has_table_privilege('authenticated', 'public.user_profiles', 'INSERT'), false,
  'authenticated no puede crear perfiles directamente');
select is(has_table_privilege('authenticated', 'public.user_profiles', 'DELETE'), false,
  'authenticated no puede borrar perfiles');
select is(has_table_privilege('authenticated', 'public.user_profiles', 'UPDATE'), true,
  'authenticated puede actualizar su perfil (campos no privilegiados)');

select is(
  has_function_privilege('authenticated', 'public.platform_assign_owner(uuid,text)', 'EXECUTE'),
  false,
  'authenticated no puede ejecutar platform_assign_owner'
);
select is(
  has_function_privilege('authenticated', 'public.platform_revoke_owner(uuid,text)', 'EXECUTE'),
  false,
  'authenticated no puede ejecutar platform_revoke_owner'
);
select is(
  has_function_privilege('anon', 'public.assign_role(uuid,text,uuid,uuid,uuid,boolean,boolean,text)', 'EXECUTE'),
  false,
  'anon no puede ejecutar RPCs de administración de roles'
);
select is(
  has_function_privilege('authenticated', 'public.assign_role(uuid,text,uuid,uuid,uuid,boolean,boolean,text)', 'EXECUTE'),
  true,
  'authenticated puede invocar assign_role (autoridad y auditoría dentro de la RPC)'
);
select is(
  has_function_privilege('authenticated', 'public.is_platform_owner()', 'EXECUTE'),
  true,
  'authenticated puede consultar helpers de autorización'
);
select is(
  has_function_privilege('anon', 'public.is_platform_owner()', 'EXECUTE'),
  false,
  'anon no puede ejecutar helpers de autorización'
);

select is(
  has_function_privilege('authenticated', 'app.write_audit_log(text,text,uuid,uuid,text,uuid,uuid,uuid,uuid,jsonb,jsonb,text)', 'EXECUTE'),
  false,
  'authenticated no puede ejecutar la escritura interna de auditoría'
);
select is(
  has_function_privilege('authenticated', 'app.handle_new_auth_user()', 'EXECUTE'),
  false,
  'authenticated no puede ejecutar el trigger de alta de perfiles'
);
select is(
  has_function_privilege('supabase_auth_admin', 'app.handle_new_auth_user()', 'EXECUTE'),
  true,
  'supabase_auth_admin sí puede disparar el alta automática de perfiles'
);

select is(
  (
    select count(*)::int
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.prosecdef
      and coalesce(array_to_string(p.proconfig, ','), '') not like '%search_path=%'
  ),
  0,
  'todas las funciones SECURITY DEFINER de public fijan search_path'
);

select is(
  (
    select count(*)::int
    from information_schema.tables
    where table_schema = 'public'
      and table_name in ('stays', 'access_codes', 'guest_access_codes', 'requests', 'check_ins', 'notifications')
  ),
  0,
  'Ficha 03 no crea todavía estancias, códigos de acceso, solicitudes ni notificaciones'
);

select * from finish();
rollback;
