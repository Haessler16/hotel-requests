-- ============================================================================
-- Hotel Requests · Ficha 02
-- 002 · organizations y properties
--
-- - Organización = tenant raíz (cadena hotelera u hotel independiente).
-- - Propiedad = hotel físico; su slug es único DENTRO de la organización.
-- - La configuración de idioma/zona horaria de la propiedad puede heredarse
--   de la organización (columnas NULL = heredar; ver property_effective_config).
-- - Trigger de coherencia: el locale efectivo por defecto debe estar entre los
--   locales efectivos soportados, y los cambios de la organización no pueden
--   dejar a una propiedad heredada en un estado inconsistente.
-- ============================================================================

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null,
  legal_name text,
  status text not null default 'active',
  default_locale text not null default 'pt-BR',
  supported_locales text[] not null default array['pt-BR']::text[],
  timezone text not null default 'UTC',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint uq_organizations_slug unique (slug),
  constraint organizations_name_not_blank
    check (length(btrim(name)) between 1 and 160),
  constraint organizations_slug_format
    check (slug = btrim(slug) and slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and length(slug) between 2 and 63),
  constraint organizations_legal_name_not_blank
    check (legal_name is null or length(btrim(legal_name)) between 1 and 200),
  constraint organizations_status_check
    check (status in ('active', 'suspended')),
  constraint organizations_default_locale_format
    check (default_locale ~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'),
  constraint organizations_supported_locales_check
    check (
      cardinality(supported_locales) between 1 and 10
      and array_position(supported_locales, null::text) is null
      and array_position(supported_locales, default_locale) is not null
    ),
  constraint organizations_timezone_not_blank
    check (length(btrim(timezone)) between 1 and 64)
);

comment on table public.organizations is
  'Tenant raíz del SaaS: cadena hotelera u hotel independiente.';
comment on column public.organizations.default_locale is
  'Locale por defecto de la organización (y valor heredable por sus propiedades).';
comment on column public.organizations.supported_locales is
  'Locales permitidos en la organización; debe contener default_locale.';
comment on column public.organizations.timezone is
  'Zona horaria IANA por defecto de la organización (heredable por propiedades).';

create table public.properties (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  name text not null,
  slug text not null,
  code text,
  timezone text,
  default_locale text,
  supported_locales text[],
  status text not null default 'active',
  address text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_properties_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  -- Objetivo de las FK compuestas hijas (property_id, organization_id).
  constraint uq_properties_id_organization unique (id, organization_id),
  constraint uq_properties_organization_slug unique (organization_id, slug),
  constraint uq_properties_organization_code unique (organization_id, code),
  constraint properties_name_not_blank
    check (length(btrim(name)) between 1 and 160),
  constraint properties_slug_format
    check (slug = btrim(slug) and slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and length(slug) between 2 and 63),
  constraint properties_code_format
    check (code is null or (code = btrim(code) and code ~ '^[A-Za-z0-9][A-Za-z0-9_-]{0,19}$')),
  constraint properties_status_check
    check (status in ('active', 'suspended')),
  constraint properties_default_locale_format
    check (default_locale is null or default_locale ~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'),
  constraint properties_supported_locales_shape
    check (
      supported_locales is null
      or (
        cardinality(supported_locales) between 1 and 10
        and array_position(supported_locales, null::text) is null
      )
    ),
  constraint properties_locale_membership
    check (
      default_locale is null
      or supported_locales is null
      or array_position(supported_locales, default_locale) is not null
    ),
  constraint properties_timezone_not_blank
    check (timezone is null or length(btrim(timezone)) between 1 and 64),
  constraint properties_address_size
    check (address is null or length(address) <= 500)
);

comment on table public.properties is
  'Hotel físico perteneciente a una organización (tenant).';
comment on column public.properties.slug is
  'Identificador URL del hotel, único dentro de la organización (p. ej. "curitiba").';
comment on column public.properties.timezone is
  'Zona horaria IANA de la propiedad. NULL = heredar organizations.timezone.';
comment on column public.properties.default_locale is
  'Locale por defecto de la propiedad. NULL = heredar organizations.default_locale.';
comment on column public.properties.supported_locales is
  'Locales soportados por la propiedad. NULL = heredar organizations.supported_locales.';

-- ---------------------------------------------------------------------------
-- Triggers de organizations y properties
-- ---------------------------------------------------------------------------

create or replace function app.enforce_organization_config()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1
    from pg_catalog.pg_timezone_names tz
    where tz.name = new.timezone
  ) then
    raise exception using
      errcode = '23514',
      message = pg_catalog.format('invalid IANA timezone: %s', new.timezone),
      constraint = 'organizations_timezone_valid';
  end if;

  -- Si cambia la configuración de idiomas de la organización, ninguna
  -- propiedad que herede total o parcialmente puede quedar inconsistente.
  if tg_op = 'UPDATE' and exists (
    select 1
    from public.properties p
    where p.organization_id = new.id
      and pg_catalog.array_position(
            coalesce(p.supported_locales, new.supported_locales),
            coalesce(p.default_locale, new.default_locale)
          ) is null
  ) then
    raise exception using
      errcode = '23514',
      message = 'organization locale change would make an inherited property locale configuration inconsistent',
      constraint = 'organizations_property_locale_consistency';
  end if;

  return new;
end;
$$;

create or replace function app.enforce_property_config()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_org record;
  v_effective_default text;
  v_effective_supported text[];
begin
  if tg_op = 'UPDATE' and new.organization_id <> old.organization_id then
    raise exception using
      errcode = '23514',
      message = 'property organization_id is immutable',
      constraint = 'properties_organization_immutable';
  end if;

  if new.timezone is not null and not exists (
    select 1
    from pg_catalog.pg_timezone_names tz
    where tz.name = new.timezone
  ) then
    raise exception using
      errcode = '23514',
      message = pg_catalog.format('invalid IANA timezone: %s', new.timezone),
      constraint = 'properties_timezone_valid';
  end if;

  select o.default_locale, o.supported_locales
    into v_org
    from public.organizations o
   where o.id = new.organization_id;

  if not found then
    raise exception using
      errcode = '23503',
      message = 'organization does not exist',
      constraint = 'fk_properties_organization';
  end if;

  v_effective_default := coalesce(new.default_locale, v_org.default_locale);
  v_effective_supported := coalesce(new.supported_locales, v_org.supported_locales);

  if pg_catalog.array_position(v_effective_supported, v_effective_default) is null then
    raise exception using
      errcode = '23514',
      message = pg_catalog.format(
        'effective default locale "%s" is not included in effective supported locales',
        v_effective_default
      ),
      constraint = 'properties_effective_locale_consistency';
  end if;

  return new;
end;
$$;

create trigger trg_organizations_set_updated_at
  before update on public.organizations
  for each row execute function app.set_updated_at();

create trigger trg_organizations_enforce_config
  before insert or update on public.organizations
  for each row execute function app.enforce_organization_config();

create trigger trg_properties_set_updated_at
  before update on public.properties
  for each row execute function app.set_updated_at();

create trigger trg_properties_enforce_config
  before insert or update on public.properties
  for each row execute function app.enforce_property_config();

-- ---------------------------------------------------------------------------
-- Resolución de hotel por URL
--
-- El slug de propiedad es único por organización, no globalmente. Un path
-- corto como `/curitiba` se resuelve con el contexto de organización
-- (subdominio/dominio propio o slug de organización en el path); esta función
-- devuelve la propiedad solo cuando organización y propiedad coinciden.
-- ---------------------------------------------------------------------------

create or replace function public.resolve_property_by_slugs(
  p_organization_slug text,
  p_property_slug text
)
returns table (
  property_id uuid,
  organization_id uuid,
  property_name text,
  organization_slug text,
  property_slug text,
  property_status text,
  organization_status text
)
language sql
stable
security invoker
set search_path = ''
as $$
  select
    p.id,
    p.organization_id,
    p.name,
    o.slug,
    p.slug,
    p.status,
    o.status
  from public.properties p
  join public.organizations o on o.id = p.organization_id
  where o.slug = p_organization_slug
    and p.slug = p_property_slug;
$$;

comment on function public.resolve_property_by_slugs(text, text) is
  'Resuelve una propiedad por (organization_slug, property_slug), evitando colisiones entre tenants.';
