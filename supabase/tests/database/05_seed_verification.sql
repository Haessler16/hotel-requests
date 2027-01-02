-- ============================================================================
-- Ficha 02 · Pruebas 05: verificación del seed local de desarrollo
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select plan(18);

-- Organización y propiedad demo ----------------------------------------------
select is(
  (
    select name || '|' || status || '|' || default_locale || '|'
           || array_to_string(supported_locales, ',') || '|' || timezone
    from public.organizations
    where slug = 'hotel-requests-demo'
  ),
  'Hotel Requests Demo|active|pt-BR|pt-BR,es,en|UTC',
  'existe la organización Hotel Requests Demo con su configuración esperada'
);

select is(
  (select count(*)::int from public.organizations where slug = 'hotel-requests-demo'),
  1,
  'la organización demo es única'
);

select is(
  (
    select name || '|' || code || '|' || status || '|'
           || coalesce(default_locale, '<null>') || '|'
           || coalesce(array_to_string(supported_locales, ','), '<null>') || '|'
           || coalesce(timezone, '<null>')
    from public.properties
    where organization_id = 'a0000000-0000-4000-8000-000000000001'
      and slug = 'curitiba'
  ),
  'Hotel Curitiba Demo|CWB01|active|<null>|<null>|America/Sao_Paulo',
  'existe Hotel Curitiba Demo con timezone propia y locale heredado (NULL)'
);

select is(
  (
    select property_id::text
    from public.resolve_property_by_slugs('hotel-requests-demo', 'curitiba')
  ),
  'a1000000-0000-4000-8000-000000000001',
  'la URL lógica /curitiba se resuelve en el contexto de la organización demo'
);

-- Pisos ----------------------------------------------------------------------
select is(
  (
    select string_agg(floor_number::text || ':' || name, ',' order by floor_number)
    from public.floors
    where property_id = 'a1000000-0000-4000-8000-000000000001'
  ),
  '1:1º andar,2:2º andar,3:3º andar',
  'existen los pisos 1, 2 y 3 con sus nombres'
);

-- Habitaciones ---------------------------------------------------------------
select is(
  (
    select count(*)::int
    from public.rooms
    where property_id = 'a1000000-0000-4000-8000-000000000001'
  ),
  9,
  'existen 9 habitaciones en la propiedad demo'
);

select is(
  (
    select string_agg(room_number, ',' order by room_number)
    from public.rooms
    where property_id = 'a1000000-0000-4000-8000-000000000001'
  ),
  '101,102,103,201,202,203,301,302,303',
  'los números de habitación son los esperados'
);

select is(
  (
    select count(*)::int
    from public.rooms
    where property_id = 'a1000000-0000-4000-8000-000000000001'
      and status = 'active'
  ),
  9,
  'todas las habitaciones demo están activas'
);

select is(
  (
    select string_agg(r.room_number || '@' || f.floor_number, ',' order by r.room_number)
    from public.rooms r
    join public.floors f on f.id = r.floor_id
    where r.property_id = 'a1000000-0000-4000-8000-000000000001'
  ),
  '101@1,102@1,103@1,201@2,202@2,203@2,301@3,302@3,303@3',
  'cada habitación está asignada al piso correcto'
);

-- Departamentos --------------------------------------------------------------
select is(
  (
    select string_agg(key || ':' || default_name, ',' order by key)
    from public.departments
    where key in ('governance', 'maintenance', 'room_service')
  ),
  'governance:Governança,maintenance:Manutenção,room_service:Serviço de Quarto',
  'existen los tres departamentos base con sus nombres predeterminados'
);

select is(
  (
    select count(*)::int
    from public.departments
    where key in ('governance', 'maintenance', 'room_service')
      and is_system
  ),
  3,
  'los tres departamentos base están marcados como system'
);

select is(
  (
    select count(*)::int
    from public.property_departments
    where property_id = 'a1000000-0000-4000-8000-000000000001'
      and is_enabled
  ),
  3,
  'los tres departamentos están habilitados en la propiedad demo'
);

select is(
  (
    select string_agg(
      department_key || ':' || display_name || ':' || is_enabled::text,
      ',' order by sort_order
    )
    from public.property_departments_effective
    where property_id = 'a1000000-0000-4000-8000-000000000001'
  ),
  'governance:Governança:true,maintenance:Manutenção:true,room_service:Serviço de Quarto:true',
  'los departamentos efectivos de la propiedad demo coinciden con el seed'
);

-- Configuración --------------------------------------------------------------
select is(
  (
    select string_agg(key || '=' || value_type || ':' || default_value::text, ',' order by key)
    from public.setting_definitions
    where key in ('catalog.inherit_from_organization', 'catalog.allow_property_overrides')
  ),
  'catalog.allow_property_overrides=boolean:true,catalog.inherit_from_organization=boolean:true',
  'existen las definiciones de configuración de catálogos con default true'
);

select is(
  (
    select timezone || '|' || timezone_source || '|'
           || default_locale || '|' || default_locale_source || '|'
           || array_to_string(supported_locales, ',') || '|' || supported_locales_source
    from public.property_effective_config
    where property_id = 'a1000000-0000-4000-8000-000000000001'
  ),
  'America/Sao_Paulo|property|pt-BR|organization|pt-BR,es,en|organization',
  'la configuración efectiva de la propiedad demo mezcla override propio y herencia'
);

-- Catálogos demo (Ficha 05) ---------------------------------------------------
select is(
  (
    select count(*)::int
    from public.resolve_property_catalog(
      'a1000000-0000-4000-8000-000000000001', null
    )
  ),
  28,
  'el resolver de catálogo demo devuelve los artículos activos heredados y propios'
);

select is(
  (
    select count(*)::int
    from public.catalogs
    where organization_id = 'a0000000-0000-4000-8000-000000000001'
  ),
  6,
  'el seed crea 3 catálogos de organización y 3 de propiedad'
);

select is(
  (
    select count(*)::int
    from public.articles
    where organization_id = 'a0000000-0000-4000-8000-000000000001'
  ),
  29,
  'el seed crea 28 artículos de organización y 1 artículo propio de la propiedad'
);

select * from finish();
rollback;
