-- ============================================================================
-- Ficha 02 · Pruebas 04: RLS restrictiva preliminar y privilegios
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select plan(23);

insert into public.organizations (id, name, slug)
values ('04000000-0000-4000-8000-000000000001', 'Organización RLS', 'org-rls');

-- RLS habilitado y sin políticas ---------------------------------------------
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
  'RLS habilitado en las 12 tablas de negocio'
);

select is(
  (select count(*)::int from pg_policies where schemaname = 'public'),
  0,
  'no hay políticas RLS todavía (denegación por defecto hasta Ficha 03)'
);

-- Sin privilegios para anon/authenticated/PUBLIC ------------------------------
select is(
  (
    select count(*)::int
    from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee in ('anon', 'authenticated', 'PUBLIC')
  ),
  0,
  'anon, authenticated y PUBLIC no tienen privilegios de tabla/vista en public'
);

select is(
  (
    select count(*)::int
    from information_schema.routine_privileges
    where routine_schema = 'public'
      and grantee in ('anon', 'authenticated', 'PUBLIC')
  ),
  0,
  'anon, authenticated y PUBLIC no pueden ejecutar funciones de negocio en public'
);

select is(
  (
    select count(*)::int
    from information_schema.role_table_grants
    where table_schema = 'public'
      and grantee = 'service_role'
      and privilege_type = 'SELECT'
  ),
  15,
  'service_role puede leer las 12 tablas y las 3 vistas de public'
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
      and has_function_privilege('authenticated', p.oid, 'EXECUTE')
  ),
  (
    select count(*)::int
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'app'
  ),
  'authenticated puede ejecutar todas las funciones de trigger de app'
);

select is(
  (
    select count(*)::int
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'app'
      and has_function_privilege('anon', p.oid, 'EXECUTE')
  ),
  0,
  'anon no puede ejecutar funciones de trigger de app'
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
  false,
  'authenticated no ejecuta funciones de negocio hasta que la Ficha 03 lo conceda'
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

-- RLS bloquea incluso si se concediera un privilegio temporal ----------------
grant select, insert, update, delete on public.organizations to authenticated;
set local role authenticated;

select is(
  (select count(*)::int from public.organizations),
  0,
  'con RLS sin políticas, SELECT devuelve 0 filas aunque exista grant temporal'
);

select throws_ok($$
  insert into public.organizations (name, slug)
  values ('Intento RLS', 'intento-rls')
$$, '42501', null, 'con RLS sin políticas, INSERT es rechazado aunque exista grant temporal');

select lives_ok($$
  update public.organizations
     set name = 'Nombre Hackeado'
   where slug = 'org-rls'
$$, 'UPDATE no falla pero no puede ver filas bajo RLS restrictiva');

select is(
  (select count(*)::int from public.organizations),
  0,
  'el UPDATE anterior no afectó ninguna fila visible'
);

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
