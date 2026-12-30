-- ============================================================================
-- Hotel Requests · Ficha 02
-- 003 · Configuración heredable (organization → property → system default)
--
-- Estrategia:
--   1. `setting_definitions` define cada clave y su valor por defecto del sistema.
--   2. `organization_settings` guarda valores a nivel de organización.
--   3. `property_settings` guarda únicamente overrides de una propiedad.
--   4. El valor efectivo se resuelve en lectura con precedencia:
--        property_settings > organization_settings > setting_definitions.default_value
--      No se copian valores de la organización a las propiedades.
--   5. `get_effective_setting()` y la vista `property_effective_settings`
--      exponen el resultado y su origen (`property` | `organization` | `system_default`).
--
-- Los valores son JSONB tipado y validado contra `setting_definitions.value_type`
-- mediante trigger; no se usa JSONB para relaciones del dominio.
-- ============================================================================

create table public.setting_definitions (
  key text primary key,
  value_type text not null,
  default_value jsonb not null,
  description text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint setting_definitions_key_format
    check (key = btrim(key) and key ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$' and length(key) <= 80),
  constraint setting_definitions_value_type_check
    check (value_type in ('boolean', 'integer', 'text', 'json')),
  constraint setting_definitions_default_matches_type
    check (
      (value_type = 'boolean' and jsonb_typeof(default_value) = 'boolean')
      or (value_type = 'integer' and jsonb_typeof(default_value) = 'number' and (default_value #>> '{}') ~ '^-?[0-9]+$')
      or (value_type = 'text' and jsonb_typeof(default_value) = 'string')
      or (value_type = 'json')
    ),
  constraint setting_definitions_description_size
    check (length(description) <= 500),
  constraint setting_definitions_default_size
    check (octet_length(default_value::text) <= 4096)
);

comment on table public.setting_definitions is
  'Catálogo de claves de configuración y su valor por defecto del sistema.';
comment on column public.setting_definitions.value_type is
  'Tipo esperado del valor JSONB: boolean, integer, text o json.';

create table public.organization_settings (
  organization_id uuid not null,
  key text not null,
  value jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  primary key (organization_id, key),
  constraint fk_organization_settings_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete cascade,
  constraint fk_organization_settings_definition
    foreign key (key) references public.setting_definitions (key)
    on update restrict on delete restrict,
  constraint organization_settings_value_size
    check (octet_length(value::text) <= 4096)
);

comment on table public.organization_settings is
  'Overrides de configuración a nivel de organización.';

create table public.property_settings (
  property_id uuid not null,
  organization_id uuid not null,
  key text not null,
  value jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  primary key (property_id, key),
  constraint fk_property_settings_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete cascade,
  constraint fk_property_settings_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete cascade,
  constraint fk_property_settings_definition
    foreign key (key) references public.setting_definitions (key)
    on update restrict on delete restrict,
  constraint property_settings_value_size
    check (octet_length(value::text) <= 4096)
);

comment on table public.property_settings is
  'Overrides de configuración de una propiedad. Solo se almacenan claves que difieren.';

-- ---------------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------------

create or replace function app.enforce_setting_value()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_type text;
begin
  select sd.value_type
    into v_type
    from public.setting_definitions sd
   where sd.key = new.key;

  if not found then
    raise exception using
      errcode = '23503',
      message = pg_catalog.format('unknown setting key: %s', new.key),
      constraint = 'fk_setting_definition';
  end if;

  if v_type = 'boolean' and jsonb_typeof(new.value) <> 'boolean' then
    raise exception using
      errcode = '23514',
      message = pg_catalog.format('setting "%s" expects a boolean JSON value', new.key),
      constraint = 'setting_value_type';
  elsif v_type = 'integer'
    and (jsonb_typeof(new.value) <> 'number' or (new.value #>> '{}') !~ '^-?[0-9]+$') then
    raise exception using
      errcode = '23514',
      message = pg_catalog.format('setting "%s" expects an integer JSON value', new.key),
      constraint = 'setting_value_type';
  elsif v_type = 'text' and jsonb_typeof(new.value) <> 'string' then
    raise exception using
      errcode = '23514',
      message = pg_catalog.format('setting "%s" expects a string JSON value', new.key),
      constraint = 'setting_value_type';
  end if;

  return new;
end;
$$;

create or replace function app.enforce_setting_definition_rules()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE'
    and (new.key <> old.key or new.value_type <> old.value_type) then
    raise exception using
      errcode = '23514',
      message = 'setting definition key and value_type are immutable',
      constraint = 'setting_definitions_immutable';
  end if;
  return new;
end;
$$;

create trigger trg_setting_definitions_set_updated_at
  before update on public.setting_definitions
  for each row execute function app.set_updated_at();

create trigger trg_setting_definitions_enforce_rules
  before update on public.setting_definitions
  for each row execute function app.enforce_setting_definition_rules();

create trigger trg_organization_settings_set_updated_at
  before update on public.organization_settings
  for each row execute function app.set_updated_at();

create trigger trg_organization_settings_enforce_value
  before insert or update on public.organization_settings
  for each row execute function app.enforce_setting_value();

create trigger trg_property_settings_set_updated_at
  before update on public.property_settings
  for each row execute function app.set_updated_at();

create trigger trg_property_settings_enforce_value
  before insert or update on public.property_settings
  for each row execute function app.enforce_setting_value();

-- ---------------------------------------------------------------------------
-- Resolución de configuración efectiva
-- ---------------------------------------------------------------------------

create or replace function public.get_effective_setting(
  p_property_id uuid,
  p_setting_key text
)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(
    (
      select ps.value
      from public.property_settings ps
      where ps.property_id = p_property_id
        and ps.key = p_setting_key
    ),
    (
      select os.value
      from public.organization_settings os
      join public.properties p on p.organization_id = os.organization_id
      where p.id = p_property_id
        and os.key = p_setting_key
    ),
    (
      select sd.default_value
      from public.setting_definitions sd
      where sd.key = p_setting_key
    )
  );
$$;

comment on function public.get_effective_setting(uuid, text) is
  'Valor efectivo de una clave para una propiedad: property > organization > system default.';

create view public.property_effective_settings
with (security_invoker = true)
as
select
  p.id as property_id,
  p.organization_id,
  sd.key as setting_key,
  coalesce(ps.value, os.value, sd.default_value) as value,
  case
    when ps.value is not null then 'property'
    when os.value is not null then 'organization'
    else 'system_default'
  end as source
from public.properties p
cross join public.setting_definitions sd
left join public.property_settings ps
  on ps.property_id = p.id
 and ps.key = sd.key
left join public.organization_settings os
  on os.organization_id = p.organization_id
 and os.key = sd.key;

comment on view public.property_effective_settings is
  'Configuración efectiva por propiedad y clave, con la precedencia y el origen resueltos en lectura.';

-- Configuración "de núcleo" (locale, locales soportados, zona horaria):
-- las columnas NULL en properties heredan la columna equivalente de organizations
-- (cuyo valor por defecto a su vez es el valor de sistema). No se copian valores.
create view public.property_effective_config
with (security_invoker = true)
as
select
  p.id as property_id,
  p.organization_id,
  coalesce(p.timezone, o.timezone) as timezone,
  case when p.timezone is null then 'organization' else 'property' end as timezone_source,
  coalesce(p.default_locale, o.default_locale) as default_locale,
  case when p.default_locale is null then 'organization' else 'property' end as default_locale_source,
  coalesce(p.supported_locales, o.supported_locales) as supported_locales,
  case when p.supported_locales is null then 'organization' else 'property' end as supported_locales_source
from public.properties p
join public.organizations o on o.id = p.organization_id;

comment on view public.property_effective_config is
  'Configuración efectiva de locale/timezone de cada propiedad con su origen (property | organization).';
