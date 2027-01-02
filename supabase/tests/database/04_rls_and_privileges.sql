-- ============================================================================
-- Ficha 02/03 · Pruebas 04: RLS activa, políticas y privilegios de cliente
--
-- Actualizada en Ficha 05: las aserciones de "0 políticas / 0 grants /
-- authenticated sin funciones" de la Ficha 02 se sustituyen por el estado
-- real tras Fichas 03 y 05 (23 tablas con RLS, 75 políticas explícitas,
-- grants acotados a authenticated y denegación total a anon/PUBLIC).
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select no_plan();

insert into public.organizations (id, name, slug)
values ('04000000-0000-4000-8000-000000000001', 'Organización RLS', 'org-rls');

-- RLS habilitado y con políticas ---------------------------------------------
select is(
  (
    select count(*)::int
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relkind in ('r', 'p')
      and c.relname = any (array[
        'organizations', 'properties', 'setting_definitions',
        'organization_settings', 'property_settings', 'departments',
        'property_departments', 'floors', 'rooms', 'catalogs', 'articles',
        'catalog_articles'
      ])
      and c.relrowsecurity
  ),
  12,
  'RLS habilitado en las 12 tablas de negocio de la Ficha 02'
);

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
  'RLS habilitado en las 23 tablas de public (12 de negocio + 5 de seguridad + 6 de catálogos F05)'
);

select is(
  (select count(*)::int from pg_policies where schemaname = 'public'),
  75,
  'existen 75 políticas RLS explícitas (54 de Ficha 03 + 21 de Ficha 05)'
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

-- Privilegios de cliente: solo authenticated con grants acotados ------------
select is(
  (
    select count(*)::int
    from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee in ('anon', 'PUBLIC')
  ),
  0,
  'anon y PUBLIC no tienen privilegios de tabla/vista en public'
);

select is(
  (
    select count(*)::int
    from information_schema.routine_privileges
    where routine_schema = 'public'
      and grantee in ('anon', 'PUBLIC')
  ),
  0,
  'anon y PUBLIC no pueden ejecutar funciones de public'
);

select cmp_ok(
  (
    select count(*)::int
    from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee = 'authenticated'
  ),
  '>',
  0,
  'authenticated recibe privilegios explícitos sobre tablas/vistas de public'
);

select is(
  (
    select count(*)::int
    from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee = 'authenticated'
      and table_name in ('role_assignments', 'organization_memberships', 'property_memberships')
      and privilege_type in ('INSERT', 'UPDATE', 'DELETE')
  ),
  0,
  'authenticated no tiene escritura directa en membresías ni asignaciones de rol'
);

select is(
  (
    select count(*)::int
    from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee = 'authenticated'
      and table_name = 'security_audit_log'
      and privilege_type in ('INSERT', 'UPDATE', 'DELETE', 'TRUNCATE')
  ),
  0,
  'authenticated no tiene escritura directa en la auditoría'
);

select is(
  (
    select count(*)::int
    from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee = 'service_role'
      and privilege_type = 'SELECT'
  ),
  26,
  'service_role puede leer las 23 tablas y las 3 vistas de public'
);

select is(has_schema_privilege('anon', 'app', 'USAGE'), false,
  'anon no tiene USAGE sobre el esquema interno app');
select is(has_schema_privilege('authenticated', 'app', 'USAGE'), true,
  'authenticated tiene USAGE sobre app para ejecutar triggers cuando se le conceda DML');
select is(has_schema_privilege('service_role', 'app', 'USAGE'), true,
  'service_role tiene USAGE sobre app');

select is(
  (
    select count(*)::int
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'app'
      and has_function_privilege('anon', p.oid, 'EXECUTE')
  ),
  0,
  'anon no puede ejecutar funciones internas de app'
);

select is(
  has_function_privilege(
    'authenticated',
    'app.write_audit_log(text,text,uuid,uuid,text,uuid,uuid,uuid,uuid,jsonb,jsonb,text)',
    'EXECUTE'
  ),
  false,
  'authenticated no puede ejecutar la escritura interna de auditoría'
);

select is(
  has_function_privilege('authenticated', 'app.handle_new_auth_user()', 'EXECUTE'),
  false,
  'authenticated no puede ejecutar el trigger de alta de perfiles'
);

select is(
  has_function_privilege('service_role', 'public.resolve_property_by_slugs(text,text)', 'EXECUTE'),
  true,
  'service_role puede ejecutar resolve_property_by_slugs'
);
select is(
  has_function_privilege('service_role', 'public.get_effective_setting(uuid,text)', 'EXECUTE'),
  true,
  'service_role puede ejecutar get_effective_setting'
);
select is(
  has_function_privilege('service_role', 'public.resolve_property_catalog(uuid,text)', 'EXECUTE'),
  true,
  'service_role puede ejecutar resolve_property_catalog'
);
select is(
  has_function_privilege('authenticated', 'public.resolve_property_by_slugs(text,text)', 'EXECUTE'),
  true,
  'authenticated puede ejecutar resolve_property_by_slugs (RLS sigue aplicando)'
);
select is(
  has_function_privilege('anon', 'public.resolve_property_by_slugs(text,text)', 'EXECUTE'),
  false,
  'anon no ejecuta funciones de negocio'
);

-- Vistas y funciones con contexto del invocador ------------------------------
select is(
  (
    select count(*)::int
    from pg_class
    where relnamespace = 'public'::regnamespace
      and relkind = 'v'
      and relname = any (array[
        'property_effective_settings',
        'property_effective_config',
        'property_departments_effective'
      ])
      and 'security_invoker=true' = any (coalesce(reloptions, array[]::text[]))
  ),
  3,
  'las 3 vistas usan security_invoker=true'
);

select is(
  (
    select count(*)::int
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in (
        'resolve_property_by_slugs', 'get_effective_setting', 'resolve_property_catalog'
      )
      and not p.prosecdef
  ),
  3,
  'las 3 funciones de negocio son SECURITY INVOKER'
);

-- RLS bloquea a authenticated sin identidad JWT ------------------------------
set local role authenticated;

select is(
  (select count(*)::int from public.organizations),
  0,
  'authenticated sin identidad no ve organizaciones (RLS)'
);

select throws_ok($$
  insert into public.organizations (name, slug)
  values ('Intento RLS', 'intento-rls')
$$, '42501', null, 'authenticated sin identidad no puede insertar organizaciones');

select lives_ok($$
  update public.organizations
     set name = 'Nombre Hackeado'
   where slug = 'org-rls'
$$, 'UPDATE no falla pero no puede ver filas bajo RLS');

reset role;

select is(
  (select name from public.organizations where id = '04000000-0000-4000-8000-000000000001'),
  'Organización RLS',
  'la fila de organización permanece intacta tras el intento de UPDATE'
);

select is(
  (select count(*)::int from public.organizations where slug = 'intento-rls'),
  0,
  'la fila del intento de INSERT no existe'
);

select * from finish();
rollback;
