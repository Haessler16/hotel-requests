-- ============================================================================
-- Hotel Requests · Ficha 02
-- 006 · Catálogos y artículos (estructura base; funcionalidad completa en Ficha 05)
--
-- Estrategia de herencia y personalización sin duplicar artículos:
--
--   articles            Artículos compartidos por la organización (property_id
--                       NULL) o propios de una propiedad (property_id NOT NULL).
--   catalogs            Un catálogo por (organización, departamento) para la
--                       plantilla compartida, o por (propiedad, departamento)
--                       para el catálogo local de una propiedad.
--   catalog_articles    Membresía artículo ↔ catálogo. En catálogos de
--                       organización no admite overrides (afectarían a todas
--                       las propiedades). En catálogos de propiedad admite
--                       overrides de nombre, descripción, imagen, orden,
--                       disponibilidad y activación, además de artículos
--                       propios de esa propiedad.
--
--   resolve_property_catalog(property_id, department_key) resuelve en lectura
--   la unión plantilla de organización + catálogo de propiedad, donde el ítem
--   de propiedad sobrescribe al heredado por article_id. Cambiar un override
--   de una propiedad nunca modifica el artículo compartido ni a otras
--   propiedades. La clave de artículo colisiona entre ámbitos solo dentro de
--   la misma organización+departamento (trigger), evitando duplicados ambiguos.
-- ============================================================================

create table public.catalogs (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid,
  department_id uuid not null,
  name text not null,
  description text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_catalogs_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_catalogs_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_catalogs_department
    foreign key (department_id) references public.departments (id)
    on update restrict on delete restrict,
  -- NULLS NOT DISTINCT: (org, NULL, dept) es único para la plantilla de
  -- organización; (org, property, dept) es único para el catálogo local.
  constraint uq_catalogs_scope_department
    unique nulls not distinct (organization_id, property_id, department_id),
  constraint catalogs_name_not_blank
    check (length(btrim(name)) between 1 and 160),
  constraint catalogs_description_size
    check (description is null or length(description) <= 500)
);

comment on table public.catalogs is
  'Catálogo por departamento: plantilla compartida de organización (property_id NULL) o catálogo local de propiedad.';
comment on column public.catalogs.property_id is
  'NULL = catálogo compartido de la organización; NOT NULL = catálogo de esa propiedad.';

create index idx_catalogs_property_tenant
  on public.catalogs (property_id, organization_id)
  where property_id is not null;
create index idx_catalogs_department_id on public.catalogs (department_id);

create trigger trg_catalogs_set_updated_at
  before update on public.catalogs
  for each row execute function app.set_updated_at();

create trigger trg_catalogs_immutable_scope
  before update on public.catalogs
  for each row execute function app.enforce_immutable_columns(
    'organization_id',
    'property_id',
    'department_id'
  );

-- ---------------------------------------------------------------------------
-- Artículos
-- ---------------------------------------------------------------------------

create table public.articles (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid,
  department_id uuid not null,
  key text not null,
  name text not null,
  description text,
  image_url text,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  availability jsonb not null default '{"mode": "always"}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_articles_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_articles_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_articles_department
    foreign key (department_id) references public.departments (id)
    on update restrict on delete restrict,
  constraint articles_key_format
    check (key = btrim(key) and key ~ '^[a-z][a-z0-9_]{1,59}$'),
  constraint articles_name_not_blank
    check (length(btrim(name)) between 1 and 160),
  constraint articles_description_size
    check (description is null or length(description) <= 500),
  constraint articles_image_url_size
    check (image_url is null or (length(image_url) <= 500 and length(btrim(image_url)) >= 1)),
  constraint articles_sort_order_range
    check (sort_order between 0 and 10000),
  -- Disponibilidad base: objeto JSON acotado con modo explícito. El detalle de
  -- horarios/reglas se desarrollará en la Ficha 05.
  constraint articles_availability_check
    check (
      jsonb_typeof(availability) = 'object'
      and octet_length(availability::text) <= 2048
      and coalesce(availability ->> 'mode', '') in ('always', 'scheduled', 'unavailable')
    )
);

comment on table public.articles is
  'Artículo de catálogo: compartido por la organización (property_id NULL) o propio de una propiedad.';
comment on column public.articles.property_id is
  'NULL = artículo compartido por la organización; NOT NULL = artículo propio de esa propiedad.';
comment on column public.articles.key is
  'Clave estable e inmutable dentro de organización+departamento+ámbito.';
comment on column public.articles.availability is
  'Configuración de disponibilidad (objeto JSON ≤ 2048 bytes, campo mode: always|scheduled|unavailable).';

create unique index uq_articles_org_department_key
  on public.articles (organization_id, department_id, key)
  where property_id is null;
create unique index uq_articles_property_department_key
  on public.articles (property_id, department_id, key)
  where property_id is not null;
create index idx_articles_organization_id on public.articles (organization_id);
create index idx_articles_department_id on public.articles (department_id);

create or replace function app.enforce_article_scope_rules()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if new.organization_id <> old.organization_id
       or new.property_id is distinct from old.property_id
       or new.department_id <> old.department_id
       or new.key <> old.key then
      raise exception using
        errcode = '23514',
        message = 'article organization, property scope, department and key are immutable',
        constraint = 'articles_scope_immutable';
    end if;
  end if;

  if new.property_id is not null and not exists (
    select 1
    from public.properties p
    where p.id = new.property_id
      and p.organization_id = new.organization_id
  ) then
    raise exception using
      errcode = '23503',
      message = 'article property does not belong to the article organization',
      constraint = 'fk_articles_property_tenant';
  end if;

  -- Serializa cambios de la misma clave (organización, departamento, key)
  -- para que la comprobación entre ámbitos no tenga carreras.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(
      new.organization_id::text || ':' || new.department_id::text || ':' || new.key,
      0
    )
  );

  if new.property_id is null then
    if exists (
      select 1
      from public.articles a
      where a.organization_id = new.organization_id
        and a.department_id = new.department_id
        and a.key = new.key
        and a.property_id is not null
        and a.id <> new.id
    ) then
      raise exception using
        errcode = '23514',
        message = pg_catalog.format(
          'article key "%s" already exists as a property-owned article in this organization and department',
          new.key
        ),
        constraint = 'articles_cross_scope_key_unique';
    end if;
  else
    if exists (
      select 1
      from public.articles a
      where a.organization_id = new.organization_id
        and a.department_id = new.department_id
        and a.key = new.key
        and a.property_id is null
        and a.id <> new.id
    ) then
      raise exception using
        errcode = '23514',
        message = pg_catalog.format(
          'article key "%s" already exists as an organization-shared article in this department',
          new.key
        ),
        constraint = 'articles_cross_scope_key_unique';
    end if;
  end if;

  return new;
end;
$$;

create trigger trg_articles_set_updated_at
  before update on public.articles
  for each row execute function app.set_updated_at();

create trigger trg_articles_enforce_scope_rules
  before insert or update on public.articles
  for each row execute function app.enforce_article_scope_rules();

-- ---------------------------------------------------------------------------
-- Artículos por catálogo, con overrides locales
-- ---------------------------------------------------------------------------

create table public.catalog_articles (
  catalog_id uuid not null,
  article_id uuid not null,
  name_override text,
  description_override text,
  image_url_override text,
  sort_order_override integer,
  is_active_override boolean,
  availability_override jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  primary key (catalog_id, article_id),
  constraint fk_catalog_articles_catalog
    foreign key (catalog_id) references public.catalogs (id)
    on update restrict on delete cascade,
  constraint fk_catalog_articles_article
    foreign key (article_id) references public.articles (id)
    on update restrict on delete restrict,
  constraint catalog_articles_name_override_not_blank
    check (name_override is null or length(btrim(name_override)) between 1 and 160),
  -- '' se permite como forma explícita de vaciar un texto heredado; NULL = heredar.
  constraint catalog_articles_description_override_size
    check (description_override is null or length(description_override) <= 500),
  constraint catalog_articles_image_url_override_size
    check (image_url_override is null or length(image_url_override) <= 500),
  constraint catalog_articles_sort_order_override_range
    check (sort_order_override is null or sort_order_override between 0 and 10000),
  constraint catalog_articles_availability_override_check
    check (
      availability_override is null
      or (
        jsonb_typeof(availability_override) = 'object'
        and octet_length(availability_override::text) <= 2048
        and coalesce(availability_override ->> 'mode', '') in ('always', 'scheduled', 'unavailable')
      )
    )
);

comment on table public.catalog_articles is
  'Relación catálogo↔artículo con overrides opcionales solo en catálogos de propiedad (NULL = heredar).';
comment on column public.catalog_articles.is_active_override is
  'false oculta el artículo heredado en esta propiedad sin modificar el artículo compartido.';

create index idx_catalog_articles_article_id on public.catalog_articles (article_id);

create or replace function app.enforce_catalog_article_rules()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_catalog_org uuid;
  v_catalog_property uuid;
  v_catalog_department uuid;
  v_article_org uuid;
  v_article_property uuid;
  v_article_department uuid;
begin
  if tg_op = 'UPDATE' then
    if new.catalog_id <> old.catalog_id or new.article_id <> old.article_id then
      raise exception using
        errcode = '23514',
        message = 'catalog_articles identity (catalog_id, article_id) is immutable',
        constraint = 'catalog_articles_identity_immutable';
    end if;
  end if;

  select c.organization_id, c.property_id, c.department_id
    into v_catalog_org, v_catalog_property, v_catalog_department
    from public.catalogs c
   where c.id = new.catalog_id;

  if not found then
    raise exception using
      errcode = '23503',
      message = 'catalog does not exist',
      constraint = 'fk_catalog_articles_catalog';
  end if;

  select a.organization_id, a.property_id, a.department_id
    into v_article_org, v_article_property, v_article_department
    from public.articles a
   where a.id = new.article_id;

  if not found then
    raise exception using
      errcode = '23503',
      message = 'article does not exist',
      constraint = 'fk_catalog_articles_article';
  end if;

  if v_catalog_org <> v_article_org then
    raise exception using
      errcode = '23514',
      message = 'catalog and article belong to different organizations',
      constraint = 'catalog_articles_tenant_mismatch';
  end if;

  if v_catalog_department <> v_article_department then
    raise exception using
      errcode = '23514',
      message = 'catalog and article belong to different departments',
      constraint = 'catalog_articles_department_mismatch';
  end if;

  if v_catalog_property is null then
    -- Plantilla de organización: solo artículos compartidos y sin overrides.
    if v_article_property is not null then
      raise exception using
        errcode = '23514',
        message = 'organization catalog can only include organization-shared articles',
        constraint = 'catalog_articles_org_catalog_scope';
    end if;

    if new.name_override is not null
       or new.description_override is not null
       or new.image_url_override is not null
       or new.sort_order_override is not null
       or new.is_active_override is not null
       or new.availability_override is not null then
      raise exception using
        errcode = '23514',
        message = 'organization catalog items cannot define property overrides',
        constraint = 'catalog_articles_org_no_overrides';
    end if;
  else
    -- Catálogo de propiedad: artículos compartidos de su organización o
    -- artículos propios de esa misma propiedad. Nunca de otra propiedad.
    if v_article_property is not null and v_article_property <> v_catalog_property then
      raise exception using
        errcode = '23514',
        message = 'property catalog can only include shared or its own property articles',
        constraint = 'catalog_articles_property_scope';
    end if;
  end if;

  return new;
end;
$$;

create trigger trg_catalog_articles_set_updated_at
  before update on public.catalog_articles
  for each row execute function app.set_updated_at();

create trigger trg_catalog_articles_enforce_rules
  before insert or update on public.catalog_articles
  for each row execute function app.enforce_catalog_article_rules();

-- ---------------------------------------------------------------------------
-- Resolución del catálogo efectivo de una propiedad
--
-- Precedencia por artículo (article_id):
--   1. Ítem del catálogo local de la propiedad (con sus overrides).
--   2. Ítem de la plantilla de organización (solo si el ajuste
--      `catalog.inherit_from_organization` de la propiedad es true; por
--      defecto true).
-- Se excluyen artículos inactivos, catálogos inactivos y filas con
-- `is_active_override = false` en la propiedad. Un override local nunca
-- modifica el artículo compartido ni a otras propiedades.
-- ---------------------------------------------------------------------------

create or replace function public.resolve_property_catalog(
  p_property_id uuid,
  p_department_key text default null
)
returns table (
  department_key text,
  article_id uuid,
  article_key text,
  name text,
  description text,
  image_url text,
  availability jsonb,
  sort_order integer,
  origin text
)
language sql
stable
security invoker
set search_path = ''
as $$
  with ctx as (
    select
      p.id as property_id,
      p.organization_id,
      coalesce(
        (
          select ps.value
          from public.property_settings ps
          where ps.property_id = p.id
            and ps.key = 'catalog.inherit_from_organization'
        ),
        (
          select os.value
          from public.organization_settings os
          where os.organization_id = p.organization_id
            and os.key = 'catalog.inherit_from_organization'
        ),
        (
          select sd.default_value
          from public.setting_definitions sd
          where sd.key = 'catalog.inherit_from_organization'
        ),
        'true'::jsonb
      ) = 'true'::jsonb as inherit_enabled
    from public.properties p
    where p.id = p_property_id
  ),
  org_items as (
    select
      d.key as department_key,
      a.id as article_id,
      a.key as article_key,
      a.name as name,
      a.description as description,
      a.image_url as image_url,
      a.availability as availability,
      a.sort_order as sort_order
    from ctx
    join public.catalogs c
      on c.organization_id = ctx.organization_id
     and c.property_id is null
     and c.is_active
    join public.departments d on d.id = c.department_id
    join public.catalog_articles ca on ca.catalog_id = c.id
    join public.articles a on a.id = ca.article_id and a.is_active
    where ctx.inherit_enabled
  ),
  prop_items as (
    select
      d.key as department_key,
      a.id as article_id,
      a.key as article_key,
      coalesce(ca.name_override, a.name) as name,
      case
        when ca.description_override is not null
          then nullif(ca.description_override, '')
        else a.description
      end as description,
      case
        when ca.image_url_override is not null
          then nullif(ca.image_url_override, '')
        else a.image_url
      end as image_url,
      coalesce(ca.availability_override, a.availability) as availability,
      coalesce(ca.sort_order_override, a.sort_order) as sort_order,
      coalesce(ca.is_active_override, true) as is_active
    from ctx
    join public.catalogs c
      on c.organization_id = ctx.organization_id
     and c.property_id = ctx.property_id
     and c.is_active
    join public.departments d on d.id = c.department_id
    join public.catalog_articles ca on ca.catalog_id = c.id
    join public.articles a on a.id = ca.article_id and a.is_active
  ),
  merged as (
    select
      coalesce(pi.department_key, oi.department_key) as department_key,
      coalesce(pi.article_id, oi.article_id) as article_id,
      coalesce(pi.article_key, oi.article_key) as article_key,
      case when pi.article_id is not null then pi.name else oi.name end as name,
      case when pi.article_id is not null then pi.description else oi.description end as description,
      case when pi.article_id is not null then pi.image_url else oi.image_url end as image_url,
      case when pi.article_id is not null then pi.availability else oi.availability end as availability,
      case when pi.article_id is not null then pi.sort_order else oi.sort_order end as sort_order,
      case when pi.article_id is not null then pi.is_active else true end as is_active,
      case when pi.article_id is not null then 'property' else 'organization' end as origin
    from org_items oi
    full outer join prop_items pi on pi.article_id = oi.article_id
  )
  select
    m.department_key,
    m.article_id,
    m.article_key,
    m.name,
    m.description,
    m.image_url,
    m.availability,
    m.sort_order,
    m.origin
  from merged m
  where m.is_active
    and (p_department_key is null or m.department_key = p_department_key)
  order by m.department_key, m.sort_order, m.name, m.article_key;
$$;

comment on function public.resolve_property_catalog(uuid, text) is
  'Catálogo efectivo de una propiedad: unión de plantilla de organización y catálogo local con overrides por article_id; excluye inactivos.';
