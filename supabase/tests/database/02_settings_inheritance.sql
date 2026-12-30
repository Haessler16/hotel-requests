-- ============================================================================
-- Ficha 02 · Pruebas 02: configuración heredable y precedencia
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select plan(39);

-- Fixtures -------------------------------------------------------------------
select lives_ok($$
  insert into public.organizations (id, name, slug, default_locale, supported_locales, timezone)
  values (
    '02000000-0000-4000-8000-000000000001',
    'Rede Config',
    'rede-config',
    'pt-BR',
    array['pt-BR', 'es', 'en']::text[],
    'UTC'
  )
$$, 'crea organización A');

select lives_ok($$
  insert into public.organizations (id, name, slug)
  values ('02000000-0000-4000-8000-000000000002', 'Hotel Config B', 'hotel-config-b')
$$, 'crea organización B');

select lives_ok($$
  insert into public.properties (id, organization_id, name, slug)
  values (
    '02100000-0000-4000-8000-000000000001',
    '02000000-0000-4000-8000-000000000001',
    'Hotel Config A1', 'a1'
  )
$$, 'crea propiedad A1');

select lives_ok($$
  insert into public.properties (id, organization_id, name, slug)
  values (
    '02100000-0000-4000-8000-000000000002',
    '02000000-0000-4000-8000-000000000001',
    'Hotel Config A2', 'a2'
  )
$$, 'crea propiedad A2 en la misma organización');

select lives_ok($$
  insert into public.properties (id, organization_id, name, slug)
  values (
    '02100000-0000-4000-8000-000000000003',
    '02000000-0000-4000-8000-000000000002',
    'Hotel Config B1', 'b1'
  )
$$, 'crea propiedad B1 en otra organización');

-- Definiciones de configuración de prueba ------------------------------------
select lives_ok($$
  insert into public.setting_definitions (key, value_type, default_value)
  values ('test02.flag', 'boolean', 'false'::jsonb)
$$, 'crea definición boolean');

select lives_ok($$
  insert into public.setting_definitions (key, value_type, default_value)
  values ('test02.limit', 'integer', '10'::jsonb)
$$, 'crea definición integer');

select lives_ok($$
  insert into public.setting_definitions (key, value_type, default_value)
  values ('test02.label', 'text', '"system"'::jsonb)
$$, 'crea definición text');

-- Precedencia system_default -> organization -> property ---------------------
select is(
  public.get_effective_setting('02100000-0000-4000-8000-000000000001', 'test02.flag')::text,
  'false',
  'sin overrides, el valor efectivo es el default del sistema'
);

select is(
  (select source from public.property_effective_settings
    where property_id = '02100000-0000-4000-8000-000000000001'
      and setting_key = 'test02.flag'),
  'system_default',
  'la vista marca el origen system_default'
);

select lives_ok($$
  insert into public.organization_settings (organization_id, key, value)
  values ('02000000-0000-4000-8000-000000000001', 'test02.flag', 'true'::jsonb)
$$, 'define override de organización');

select is(
  public.get_effective_setting('02100000-0000-4000-8000-000000000001', 'test02.flag')::text,
  'true',
  'la propiedad hereda el valor de la organización'
);

select is(
  (select source from public.property_effective_settings
    where property_id = '02100000-0000-4000-8000-000000000001'
      and setting_key = 'test02.flag'),
  'organization',
  'la vista marca el origen organization'
);

select is(
  public.get_effective_setting('02100000-0000-4000-8000-000000000002', 'test02.flag')::text,
  'true',
  'todas las propiedades de la organización heredan el mismo valor'
);

select is(
  (select count(*)::int from public.property_settings
    where property_id = '02100000-0000-4000-8000-000000000002'
      and key = 'test02.flag'),
  0,
  'el valor de organización no se copia a property_settings'
);

select lives_ok($$
  insert into public.property_settings (property_id, organization_id, key, value)
  values (
    '02100000-0000-4000-8000-000000000001',
    '02000000-0000-4000-8000-000000000001',
    'test02.flag',
    'false'::jsonb
  )
$$, 'define override de propiedad');

select is(
  public.get_effective_setting('02100000-0000-4000-8000-000000000001', 'test02.flag')::text,
  'false',
  'el override de propiedad tiene prioridad sobre la organización'
);

select is(
  (select source from public.property_effective_settings
    where property_id = '02100000-0000-4000-8000-000000000001'
      and setting_key = 'test02.flag'),
  'property',
  'la vista marca el origen property'
);

select is(
  public.get_effective_setting('02100000-0000-4000-8000-000000000002', 'test02.flag')::text,
  'true',
  'el override de A1 no afecta a la propiedad hermana A2'
);

select is(
  public.get_effective_setting('02100000-0000-4000-8000-000000000003', 'test02.flag')::text,
  'false',
  'otra organización no ve el override de la organización A'
);

select is(
  (select value::text from public.property_effective_settings
    where property_id = '02100000-0000-4000-8000-000000000001'
      and setting_key = 'test02.limit'),
  '10',
  'las claves sin override conservan el default del sistema'
);

-- Validación de tipos y claves -----------------------------------------------
select throws_ok($$
  insert into public.property_settings (property_id, organization_id, key, value)
  values (
    '02100000-0000-4000-8000-000000000001',
    '02000000-0000-4000-8000-000000000001',
    'test02.flag',
    '"yes"'::jsonb
  )
$$, '23514', null, 'rechaza valor con tipo incorrecto para la definición');

select throws_ok($$
  insert into public.organization_settings (organization_id, key, value)
  values ('02000000-0000-4000-8000-000000000001', 'test02.limit', '"diez"'::jsonb)
$$, '23514', null, 'rechaza texto donde la definición espera integer');

select throws_ok($$
  insert into public.organization_settings (organization_id, key, value)
  values ('02000000-0000-4000-8000-000000000001', 'test02.label', '42'::jsonb)
$$, '23514', null, 'rechaza número donde la definición espera text');

select throws_ok($$
  insert into public.property_settings (property_id, organization_id, key, value)
  values (
    '02100000-0000-4000-8000-000000000001',
    '02000000-0000-4000-8000-000000000001',
    'test02.missing',
    'true'::jsonb
  )
$$, '23503', null, 'rechaza clave de configuración desconocida');

select throws_ok($$
  insert into public.property_settings (property_id, organization_id, key, value)
  values (
    '02100000-0000-4000-8000-000000000001',
    '02000000-0000-4000-8000-000000000002',
    'test02.limit',
    '5'::jsonb
  )
$$, '23503', null, 'rechaza property_settings con organización que no coincide con la propiedad');

select throws_ok($$
  update public.setting_definitions
     set value_type = 'text'
   where key = 'test02.flag'
$$, '23514', null, 'impide cambiar el tipo de una definición existente');

-- Las definiciones pueden actualizar su default (afecta a quien no tiene override)
update public.setting_definitions
   set default_value = 'true'::jsonb
 where key = 'test02.flag';

select is(
  public.get_effective_setting('02100000-0000-4000-8000-000000000003', 'test02.flag')::text,
  'true',
  'al cambiar el default del sistema, las propiedades sin override lo reflejan'
);

-- Los overrides existentes siguen ganando al nuevo default
select is(
  public.get_effective_setting('02100000-0000-4000-8000-000000000001', 'test02.flag')::text,
  'false',
  'el override de propiedad sigue teniendo prioridad tras cambiar el default'
);

-- Herencia de locale/timezone ------------------------------------------------
select is(
  (select default_locale from public.property_effective_config
    where property_id = '02100000-0000-4000-8000-000000000001'),
  'pt-BR',
  'default_locale se hereda de la organización'
);

select is(
  (select default_locale_source from public.property_effective_config
    where property_id = '02100000-0000-4000-8000-000000000001'),
  'organization',
  'el origen de default_locale heredado es organization'
);

select is(
  (select timezone from public.property_effective_config
    where property_id = '02100000-0000-4000-8000-000000000001'),
  'UTC',
  'timezone se hereda de la organización'
);

select lives_ok($$
  update public.properties
     set timezone = 'America/Sao_Paulo'
   where id = '02100000-0000-4000-8000-000000000001'
$$, 'permite sobrescribir timezone en una propiedad');

select is(
  (select timezone || '|' || timezone_source from public.property_effective_config
    where property_id = '02100000-0000-4000-8000-000000000001'),
  'America/Sao_Paulo|property',
  'timezone local sobrescribe el heredado con origen property'
);

select is(
  (select timezone from public.property_effective_config
    where property_id = '02100000-0000-4000-8000-000000000002'),
  'UTC',
  'la propiedad hermana conserva el timezone de la organización'
);

select throws_ok($$
  update public.properties
     set timezone = 'Marte/Olimpo'
   where id = '02100000-0000-4000-8000-000000000001'
$$, '23514', null, 'rechaza timezone IANA inválido en propiedad');

select throws_ok($$
  insert into public.properties (organization_id, name, slug, default_locale, supported_locales)
  values (
    '02000000-0000-4000-8000-000000000001',
    'Hotel Inconsistente', 'inconsistente', 'pt-BR', array['es', 'en']::text[]
  )
$$, '23514', null, 'rechaza locale efectivo por defecto fuera de los locales soportados');

-- Organización cambia supported_locales y deja inconsistente una propiedad
-- que hereda supported_locales pero sobrescribe default_locale.
select lives_ok($$
  update public.properties
     set default_locale = 'es'
   where id = '02100000-0000-4000-8000-000000000002'
$$, 'A2 sobrescribe default_locale y hereda supported_locales');

select throws_ok($$
  update public.organizations
     set supported_locales = array['pt-BR']::text[]
   where id = '02000000-0000-4000-8000-000000000001'
$$, '23514', null, 'impide un cambio de locales de organización que deje una propiedad heredada inconsistente');

select * from finish();
rollback;
