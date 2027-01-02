-- ============================================================================
-- Hotel Requests · Ficha 05
-- 011 · Ampliación del dominio de catálogos, servicios y menús
--
-- Se apoya en las tablas de Ficha 02 (catalogs, articles, catalog_articles) y
-- añade de forma incremental:
--   - Moneda por propiedad (BRL por defecto, configurable).
--   - Nombres visibles para huésped, descripciones internas/de staff, textos
--     traducibles (pt-BR, es, en), unidades, cantidades mín/máx, precio
--     decimal opcional, tiempo de preparación e información extra.
--   - Categorías de catálogo (p. ej. menú de Room Service) con override por
--     propiedad mediante la misma clave estable.
--   - Grupos de variantes y addons con opciones, ajustes de precio, límites de
--     selección, obligatoriedad y ámbito organización/propiedad.
--   - Estado activo (pertenece al catálogo) vs. disponible (se puede pedir
--     ahora), con historial append-only de cambios de disponibilidad.
--   - Resolvers efectivos ricos que conservan intacto el contrato de
--     `resolve_property_catalog()` de Ficha 02.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- Helpers internos
-- ---------------------------------------------------------------------------

create or replace function app.is_valid_i18n_map(p_value jsonb, p_max_len integer)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_value is not null
    and jsonb_typeof(p_value) = 'object'
    and octet_length(p_value::text) <= 4096
    and not exists (
      select 1
      from jsonb_each(p_value) as entry(key, value)
      where entry.key not in ('pt-BR', 'es', 'en')
         or jsonb_typeof(entry.value) <> 'string'
         or length(btrim(entry.value #>> '{}')) not between 1 and p_max_len
    );
$$;

comment on function app.is_valid_i18n_map(jsonb, integer) is
  'Valida mapas de traducción acotados a pt-BR/es/en con textos no vacíos y longitud máxima.';

-- ---------------------------------------------------------------------------
-- Propiedades: moneda de la propiedad (no global)
-- ---------------------------------------------------------------------------

alter table public.properties
  add column currency text not null default 'BRL';

alter table public.properties
  add constraint properties_currency_format
  check (currency ~ '^[A-Z]{3}$');

comment on column public.properties.currency is
  'Moneda ISO 4217 de la propiedad para mostrar precios (BRL por defecto; configurable por propiedad).';

-- ---------------------------------------------------------------------------
-- Categorías de catálogo (p. ej. categorías del menú de Room Service)
-- ---------------------------------------------------------------------------

create table public.catalog_categories (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid,
  department_id uuid not null,
  key text not null,
  internal_name text not null,
  name text not null,
  name_translations jsonb not null default '{}'::jsonb,
  description text,
  description_translations jsonb not null default '{}'::jsonb,
  image_url text,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_catalog_categories_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_catalog_categories_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_catalog_categories_department
    foreign key (department_id) references public.departments (id)
    on update restrict on delete restrict,
  constraint uq_catalog_categories_scope_key
    unique nulls not distinct (organization_id, property_id, department_id, key),
  constraint catalog_categories_key_format
    check (key = btrim(key) and key ~ '^[a-z][a-z0-9_]{1,59}$'),
  constraint catalog_categories_internal_name_size
    check (length(btrim(internal_name)) between 1 and 160),
  constraint catalog_categories_name_size
    check (length(btrim(name)) between 1 and 160),
  constraint catalog_categories_name_translations_check
    check (app.is_valid_i18n_map(name_translations, 160)),
  constraint catalog_categories_description_size
    check (description is null or length(description) <= 500),
  constraint catalog_categories_description_translations_check
    check (app.is_valid_i18n_map(description_translations, 500)),
  constraint catalog_categories_image_url_check
    check (
      image_url is null
      or (
        length(image_url) <= 500
        and length(btrim(image_url)) >= 1
        and image_url !~* '^data:'
      )
    ),
  constraint catalog_categories_sort_order_range
    check (sort_order between 0 and 10000),
  constraint catalog_categories_metadata_check
    check (
      jsonb_typeof(metadata) = 'object'
      and octet_length(metadata::text) <= 2048
    )
);

comment on table public.catalog_categories is
  'Categorías de catálogo (organización o propiedad). La propiedad puede sobrescribir una categoría de organización con la misma key.';
comment on column public.catalog_categories.property_id is
  'NULL = categoría de plantilla de organización; NOT NULL = categoría local de la propiedad.';

create index idx_catalog_categories_organization_id on public.catalog_categories (organization_id);
create index idx_catalog_categories_department_id on public.catalog_categories (department_id);
create index idx_catalog_categories_property_tenant
  on public.catalog_categories (property_id, organization_id)
  where property_id is not null;

create trigger trg_catalog_categories_set_updated_at
  before update on public.catalog_categories
  for each row execute function app.set_updated_at();

create trigger trg_catalog_categories_immutable_scope
  before update on public.catalog_categories
  for each row execute function app.enforce_immutable_columns(
    'organization_id', 'property_id', 'department_id', 'key'
  );

-- ---------------------------------------------------------------------------
-- catálogos: nombre visible, traducciones, idiomas, orden, settings y ámbito
-- ---------------------------------------------------------------------------

alter table public.catalogs
  add column guest_name text,
  add column name_translations jsonb not null default '{}'::jsonb,
  add column guest_name_translations jsonb not null default '{}'::jsonb,
  add column description_translations jsonb not null default '{}'::jsonb,
  add column supported_locales text[] not null default array['pt-BR', 'es', 'en']::text[],
  add column sort_order integer not null default 0,
  add column settings jsonb not null default '{}'::jsonb,
  add column scope text generated always as (
    case when property_id is null then 'organization' else 'property' end
  ) stored;

alter table public.catalogs
  add constraint catalogs_guest_name_size
    check (guest_name is null or length(btrim(guest_name)) between 1 and 160),
  add constraint catalogs_name_translations_check
    check (app.is_valid_i18n_map(name_translations, 160)),
  add constraint catalogs_guest_name_translations_check
    check (app.is_valid_i18n_map(guest_name_translations, 160)),
  add constraint catalogs_description_translations_check
    check (app.is_valid_i18n_map(description_translations, 500)),
  add constraint catalogs_supported_locales_check
    check (
      cardinality(supported_locales) between 1 and 3
      and supported_locales <@ array['pt-BR', 'es', 'en']::text[]
      and array_position(supported_locales, null) is null
    ),
  add constraint catalogs_sort_order_range
    check (sort_order between 0 and 10000),
  add constraint catalogs_settings_check
    check (
      jsonb_typeof(settings) = 'object'
      and octet_length(settings::text) <= 4096
    );

comment on column public.catalogs.guest_name is
  'Nombre visible para huéspedes (NULL = usar name interno).';
comment on column public.catalogs.scope is
  'Ámbito derivado: organization (plantilla) o property (catálogo local).';
comment on column public.catalogs.supported_locales is
  'Idiomas habilitados del catálogo (subconjunto de pt-BR, es, en).';

-- ---------------------------------------------------------------------------
-- artículos: modelo ampliado de servicios/productos
-- ---------------------------------------------------------------------------

alter table public.articles
  add column guest_name text,
  add column name_translations jsonb not null default '{}'::jsonb,
  add column guest_name_translations jsonb not null default '{}'::jsonb,
  add column description_translations jsonb not null default '{}'::jsonb,
  add column staff_description text,
  add column item_type text not null default 'service',
  add column unit text not null default 'unit',
  add column min_quantity integer not null default 1,
  add column max_quantity integer not null default 10,
  add column price_amount numeric(12,2),
  add column prep_minutes integer,
  add column guest_info text,
  add column is_available boolean not null default true,
  add column unavailable_reason text,
  add column unavailable_until timestamptz,
  add column category_id uuid;

alter table public.articles
  add constraint fk_articles_category
    foreign key (category_id) references public.catalog_categories (id)
    on update restrict on delete set null,
  add constraint articles_guest_name_size
    check (guest_name is null or length(btrim(guest_name)) between 1 and 160),
  add constraint articles_name_translations_check
    check (app.is_valid_i18n_map(name_translations, 160)),
  add constraint articles_guest_name_translations_check
    check (app.is_valid_i18n_map(guest_name_translations, 160)),
  add constraint articles_description_translations_check
    check (app.is_valid_i18n_map(description_translations, 500)),
  add constraint articles_staff_description_size
    check (staff_description is null or length(staff_description) <= 500),
  add constraint articles_item_type_check
    check (item_type in ('service', 'maintenance')),
  add constraint articles_unit_check
    check (unit in ('unit', 'serving', 'bottle', 'person', 'kit')),
  add constraint articles_min_quantity_range
    check (min_quantity between 1 and 999),
  add constraint articles_max_quantity_range
    check (max_quantity between 1 and 999),
  add constraint articles_quantity_order
    check (max_quantity >= min_quantity),
  add constraint articles_price_amount_range
    check (price_amount is null or (price_amount >= 0 and price_amount <= 9999999.99)),
  add constraint articles_prep_minutes_range
    check (prep_minutes is null or prep_minutes between 0 and 1440),
  add constraint articles_guest_info_size
    check (guest_info is null or length(guest_info) <= 500),
  add constraint articles_unavailable_reason_size
    check (unavailable_reason is null or length(unavailable_reason) <= 200),
  add constraint articles_image_url_not_data_uri
    check (image_url is null or image_url !~* '^data:');

comment on column public.articles.guest_name is
  'Nombre visible para huéspedes (NULL = usar name interno).';
comment on column public.articles.item_type is
  'service (solicitud de servicio) o maintenance (reporte de mantenimiento).';
comment on column public.articles.unit is
  'Unidad estable: unit, serving, bottle, person, kit.';
comment on column public.articles.price_amount is
  'Precio decimal opcional (numeric(12,2)), en la moneda de la propiedad. Nunca float.';
comment on column public.articles.is_available is
  'Disponibilidad operativa: false = no pedible temporalmente sin borrar el artículo.';
comment on column public.articles.unavailable_until is
  'Fin opcional de la indisponibilidad temporal (NULL = sin fecha de fin).';

create index idx_articles_category_id on public.articles (category_id);

-- ---------------------------------------------------------------------------
-- catalog_articles: overrides ampliados de la propiedad
-- ---------------------------------------------------------------------------

alter table public.catalog_articles
  add column guest_name_override text,
  add column name_translations_override jsonb,
  add column guest_name_translations_override jsonb,
  add column description_translations_override jsonb,
  add column staff_description_override text,
  add column min_quantity_override integer,
  add column max_quantity_override integer,
  add column unit_override text,
  add column price_override_amount numeric(12,2),
  add column category_id_override uuid,
  add column prep_minutes_override integer,
  add column guest_info_override text,
  add column is_available_override boolean,
  add column unavailable_reason_override text,
  add column unavailable_until_override timestamptz;

alter table public.catalog_articles
  add constraint fk_catalog_articles_category_override
    foreign key (category_id_override) references public.catalog_categories (id)
    on update restrict on delete set null,
  add constraint catalog_articles_guest_name_override_size
    check (guest_name_override is null or length(btrim(guest_name_override)) between 1 and 160),
  add constraint catalog_articles_name_translations_override_check
    check (name_translations_override is null or app.is_valid_i18n_map(name_translations_override, 160)),
  add constraint catalog_articles_guest_name_translations_override_check
    check (guest_name_translations_override is null or app.is_valid_i18n_map(guest_name_translations_override, 160)),
  add constraint catalog_articles_description_translations_override_check
    check (description_translations_override is null or app.is_valid_i18n_map(description_translations_override, 500)),
  add constraint catalog_articles_staff_description_override_size
    check (staff_description_override is null or length(staff_description_override) <= 500),
  add constraint catalog_articles_min_quantity_override_range
    check (min_quantity_override is null or min_quantity_override between 1 and 999),
  add constraint catalog_articles_max_quantity_override_range
    check (max_quantity_override is null or max_quantity_override between 1 and 999),
  add constraint catalog_articles_quantity_override_pair
    check ((min_quantity_override is null) = (max_quantity_override is null)),
  add constraint catalog_articles_quantity_override_order
    check (
      min_quantity_override is null
      or max_quantity_override is null
      or max_quantity_override >= min_quantity_override
    ),
  add constraint catalog_articles_unit_override_check
    check (unit_override is null or unit_override in ('unit', 'serving', 'bottle', 'person', 'kit')),
  add constraint catalog_articles_price_override_range
    check (
      price_override_amount is null
      or (price_override_amount >= 0 and price_override_amount <= 9999999.99)
    ),
  add constraint catalog_articles_prep_minutes_override_range
    check (prep_minutes_override is null or prep_minutes_override between 0 and 1440),
  add constraint catalog_articles_guest_info_override_size
    check (guest_info_override is null or length(guest_info_override) <= 500),
  add constraint catalog_articles_unavailable_reason_override_size
    check (unavailable_reason_override is null or length(unavailable_reason_override) <= 200),
  add constraint catalog_articles_image_url_override_not_data_uri
    check (image_url_override is null or image_url_override !~* '^data:');

comment on column public.catalog_articles.is_available_override is
  'Disponibilidad local: NULL = heredar del artículo; false = no pedible en esta propiedad sin alterar la plantilla.';

-- ---------------------------------------------------------------------------
-- Validaciones de alcance ampliadas
-- ---------------------------------------------------------------------------

create or replace function app.enforce_article_catalog_rules()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_category_org uuid;
  v_category_property uuid;
  v_category_department uuid;
begin
  if new.category_id is not null then
    select cc.organization_id, cc.property_id, cc.department_id
      into v_category_org, v_category_property, v_category_department
      from public.catalog_categories cc
     where cc.id = new.category_id;

    if not found then
      raise exception using
        errcode = '23503',
        message = 'article category does not exist',
        constraint = 'fk_articles_category';
    end if;

    if v_category_org <> new.organization_id or v_category_department <> new.department_id then
      raise exception using
        errcode = '23514',
        message = 'article category must belong to the same organization and department',
        constraint = 'articles_category_scope';
    end if;

    if v_category_property is not null
       and (new.property_id is null or v_category_property <> new.property_id) then
      raise exception using
        errcode = '23514',
        message = 'article cannot reference a category owned by another property',
        constraint = 'articles_category_scope';
    end if;
  end if;

  return new;
end;
$$;

create trigger trg_articles_enforce_catalog_rules
  before insert or update on public.articles
  for each row execute function app.enforce_article_catalog_rules();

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
  v_category_org uuid;
  v_category_property uuid;
  v_category_department uuid;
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

  if new.category_id_override is not null then
    select cc.organization_id, cc.property_id, cc.department_id
      into v_category_org, v_category_property, v_category_department
      from public.catalog_categories cc
     where cc.id = new.category_id_override;

    if not found then
      raise exception using
        errcode = '23503',
        message = 'category override does not exist',
        constraint = 'fk_catalog_articles_category_override';
    end if;

    if v_category_org <> v_catalog_org or v_category_department <> v_catalog_department then
      raise exception using
        errcode = '23514',
        message = 'category override must belong to the same organization and department',
        constraint = 'catalog_articles_category_override_scope';
    end if;

    if v_category_property is not null and v_category_property <> v_catalog_property then
      raise exception using
        errcode = '23514',
        message = 'category override cannot belong to another property',
        constraint = 'catalog_articles_category_override_scope';
    end if;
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
       or new.guest_name_override is not null
       or new.description_override is not null
       or new.image_url_override is not null
       or new.sort_order_override is not null
       or new.is_active_override is not null
       or new.availability_override is not null
       or new.name_translations_override is not null
       or new.guest_name_translations_override is not null
       or new.description_translations_override is not null
       or new.staff_description_override is not null
       or new.min_quantity_override is not null
       or new.max_quantity_override is not null
       or new.unit_override is not null
       or new.price_override_amount is not null
       or new.category_id_override is not null
       or new.prep_minutes_override is not null
       or new.guest_info_override is not null
       or new.is_available_override is not null
       or new.unavailable_reason_override is not null
       or new.unavailable_until_override is not null then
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

-- ---------------------------------------------------------------------------
-- Disponibilidad: historial append-only de cambios de configuración
-- ---------------------------------------------------------------------------

create table public.catalog_availability_history (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid,
  article_id uuid not null,
  catalog_id uuid,
  scope text not null,
  is_available boolean not null,
  reason text,
  unavailable_until timestamptz,
  changed_by uuid,
  created_at timestamptz not null default now(),

  constraint fk_catalog_availability_history_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_catalog_availability_history_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_catalog_availability_history_article
    foreign key (article_id) references public.articles (id)
    on update restrict on delete cascade,
  constraint fk_catalog_availability_history_catalog
    foreign key (catalog_id) references public.catalogs (id)
    on update restrict on delete set null,
  constraint fk_catalog_availability_history_changed_by
    foreign key (changed_by) references auth.users (id)
    on update restrict on delete set null,
  constraint catalog_availability_history_scope_check
    check (scope in ('organization', 'property')),
  constraint catalog_availability_history_reason_size
    check (reason is null or length(reason) <= 200)
);

comment on table public.catalog_availability_history is
  'Historial append-only de cambios de disponibilidad (activo vs. disponible) de artículos y overrides de propiedad.';

create index idx_catalog_availability_history_article
  on public.catalog_availability_history (article_id, created_at desc);
create index idx_catalog_availability_history_org
  on public.catalog_availability_history (organization_id, created_at desc);
create index idx_catalog_availability_history_property
  on public.catalog_availability_history (property_id, created_at desc)
  where property_id is not null;

create or replace function app.log_catalog_availability_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_catalog_org uuid;
  v_catalog_property uuid;
  v_catalog_id uuid;
  v_available boolean;
  v_reason text;
  v_until timestamptz;
begin
  if tg_table_name = 'articles' then
    if tg_op = 'INSERT' then
      insert into public.catalog_availability_history (
        organization_id, property_id, article_id, catalog_id, scope,
        is_available, reason, unavailable_until, changed_by
      ) values (
        new.organization_id, new.property_id, new.id, null,
        case when new.property_id is null then 'organization' else 'property' end,
        new.is_available, new.unavailable_reason, new.unavailable_until, auth.uid()
      );
    elsif new.is_available is distinct from old.is_available
       or new.unavailable_reason is distinct from old.unavailable_reason
       or new.unavailable_until is distinct from old.unavailable_until then
      insert into public.catalog_availability_history (
        organization_id, property_id, article_id, catalog_id, scope,
        is_available, reason, unavailable_until, changed_by
      ) values (
        new.organization_id, new.property_id, new.id, null,
        case when new.property_id is null then 'organization' else 'property' end,
        new.is_available, new.unavailable_reason, new.unavailable_until, auth.uid()
      );
    end if;
  elsif tg_table_name = 'catalog_articles' then
    select c.organization_id, c.property_id, c.id
      into v_catalog_org, v_catalog_property, v_catalog_id
      from public.catalogs c
     where c.id = new.catalog_id;

    if tg_op = 'INSERT' then
      if new.is_available_override is not null
         or new.unavailable_reason_override is not null
         or new.unavailable_until_override is not null then
        insert into public.catalog_availability_history (
          organization_id, property_id, article_id, catalog_id, scope,
          is_available, reason, unavailable_until, changed_by
        ) values (
          v_catalog_org, v_catalog_property, new.article_id, v_catalog_id,
          case when v_catalog_property is null then 'organization' else 'property' end,
          coalesce(new.is_available_override, true),
          new.unavailable_reason_override, new.unavailable_until_override, auth.uid()
        );
      end if;
    elsif new.is_available_override is distinct from old.is_available_override
       or new.unavailable_reason_override is distinct from old.unavailable_reason_override
       or new.unavailable_until_override is distinct from old.unavailable_until_override then
      if new.is_available_override is null then
        select a.is_available into v_available
          from public.articles a where a.id = new.article_id;
        v_reason := null;
        v_until := null;
      else
        v_available := new.is_available_override;
        v_reason := new.unavailable_reason_override;
        v_until := new.unavailable_until_override;
      end if;

      insert into public.catalog_availability_history (
        organization_id, property_id, article_id, catalog_id, scope,
        is_available, reason, unavailable_until, changed_by
      ) values (
        v_catalog_org, v_catalog_property, new.article_id, v_catalog_id,
        case when v_catalog_property is null then 'organization' else 'property' end,
        coalesce(v_available, true), v_reason, v_until, auth.uid()
      );
    end if;
  end if;

  return new;
end;
$$;

create trigger trg_articles_log_availability
  after insert or update of is_available, unavailable_reason, unavailable_until
  on public.articles
  for each row execute function app.log_catalog_availability_change();

create trigger trg_catalog_articles_log_availability
  after insert or update of is_available_override, unavailable_reason_override, unavailable_until_override
  on public.catalog_articles
  for each row execute function app.log_catalog_availability_change();

-- ---------------------------------------------------------------------------
-- Variantes y addons (configurables por organización y por propiedad)
-- ---------------------------------------------------------------------------

create table public.article_variant_groups (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid,
  article_id uuid not null,
  key text not null,
  name text not null,
  name_translations jsonb not null default '{}'::jsonb,
  description text,
  is_required boolean not null default false,
  min_selections integer not null default 0,
  max_selections integer not null default 1,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_article_variant_groups_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_article_variant_groups_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_article_variant_groups_article
    foreign key (article_id) references public.articles (id)
    on update restrict on delete cascade,
  constraint uq_article_variant_groups_scope_key
    unique nulls not distinct (organization_id, property_id, article_id, key),
  constraint article_variant_groups_key_format
    check (key = btrim(key) and key ~ '^[a-z][a-z0-9_]{1,59}$'),
  constraint article_variant_groups_name_size
    check (length(btrim(name)) between 1 and 160),
  constraint article_variant_groups_name_translations_check
    check (app.is_valid_i18n_map(name_translations, 160)),
  constraint article_variant_groups_description_size
    check (description is null or length(description) <= 500),
  constraint article_variant_groups_min_range
    check (min_selections between 0 and 50),
  constraint article_variant_groups_max_range
    check (max_selections between 1 and 50),
  constraint article_variant_groups_selection_order
    check (max_selections >= min_selections),
  constraint article_variant_groups_required_check
    check (
      (is_required and min_selections >= 1)
      or (not is_required and min_selections = 0)
    ),
  constraint article_variant_groups_sort_order_range
    check (sort_order between 0 and 10000)
);

comment on table public.article_variant_groups is
  'Grupos de variantes de un artículo (p. ej. tamaño, pan, leche, punto de carne). property_id NULL = plantilla; NOT NULL = override de propiedad por key.';

create unique index uq_article_variant_groups_article_id_key
  on public.article_variant_groups (article_id, organization_id, property_id, key);

create index idx_article_variant_groups_article_id on public.article_variant_groups (article_id);
create index idx_article_variant_groups_property
  on public.article_variant_groups (property_id, organization_id)
  where property_id is not null;

create table public.article_variants (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null,
  key text not null,
  name text not null,
  name_translations jsonb not null default '{}'::jsonb,
  description text,
  price_adjustment numeric(12,2) not null default 0,
  is_available boolean not null default true,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_article_variants_group
    foreign key (group_id) references public.article_variant_groups (id)
    on update restrict on delete cascade,
  constraint uq_article_variants_group_key
    unique (group_id, key),
  constraint article_variants_key_format
    check (key = btrim(key) and key ~ '^[a-z][a-z0-9_]{1,59}$'),
  constraint article_variants_name_size
    check (length(btrim(name)) between 1 and 160),
  constraint article_variants_name_translations_check
    check (app.is_valid_i18n_map(name_translations, 160)),
  constraint article_variants_description_size
    check (description is null or length(description) <= 500),
  constraint article_variants_price_adjustment_range
    check (price_adjustment between -9999999.99 and 9999999.99),
  constraint article_variants_sort_order_range
    check (sort_order between 0 and 10000)
);

comment on column public.article_variants.price_adjustment is
  'Ajuste decimal opcional al precio base (0 = sin ajuste).';

create index idx_article_variants_group_id on public.article_variants (group_id);

create table public.article_addon_groups (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid,
  article_id uuid not null,
  key text not null,
  name text not null,
  name_translations jsonb not null default '{}'::jsonb,
  description text,
  is_required boolean not null default false,
  min_selections integer not null default 0,
  max_selections integer not null default 1,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_article_addon_groups_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_article_addon_groups_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_article_addon_groups_article
    foreign key (article_id) references public.articles (id)
    on update restrict on delete cascade,
  constraint uq_article_addon_groups_scope_key
    unique nulls not distinct (organization_id, property_id, article_id, key),
  constraint article_addon_groups_key_format
    check (key = btrim(key) and key ~ '^[a-z][a-z0-9_]{1,59}$'),
  constraint article_addon_groups_name_size
    check (length(btrim(name)) between 1 and 160),
  constraint article_addon_groups_name_translations_check
    check (app.is_valid_i18n_map(name_translations, 160)),
  constraint article_addon_groups_description_size
    check (description is null or length(description) <= 500),
  constraint article_addon_groups_min_range
    check (min_selections between 0 and 50),
  constraint article_addon_groups_max_range
    check (max_selections between 1 and 50),
  constraint article_addon_groups_selection_order
    check (max_selections >= min_selections),
  constraint article_addon_groups_required_check
    check (
      (is_required and min_selections >= 1)
      or (not is_required and min_selections = 0)
    ),
  constraint article_addon_groups_sort_order_range
    check (sort_order between 0 and 10000)
);

comment on table public.article_addon_groups is
  'Grupos de addons de un artículo (p. ej. extras opcionales). property_id NULL = plantilla; NOT NULL = override de propiedad por key.';

create unique index uq_article_addon_groups_article_id_key
  on public.article_addon_groups (article_id, organization_id, property_id, key);
create index idx_article_addon_groups_article_id on public.article_addon_groups (article_id);
create index idx_article_addon_groups_property
  on public.article_addon_groups (property_id, organization_id)
  where property_id is not null;

create table public.article_addons (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null,
  key text not null,
  name text not null,
  name_translations jsonb not null default '{}'::jsonb,
  description text,
  price_amount numeric(12,2),
  is_available boolean not null default true,
  sort_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_article_addons_group
    foreign key (group_id) references public.article_addon_groups (id)
    on update restrict on delete cascade,
  constraint uq_article_addons_group_key
    unique (group_id, key),
  constraint article_addons_key_format
    check (key = btrim(key) and key ~ '^[a-z][a-z0-9_]{1,59}$'),
  constraint article_addons_name_size
    check (length(btrim(name)) between 1 and 160),
  constraint article_addons_name_translations_check
    check (app.is_valid_i18n_map(name_translations, 160)),
  constraint article_addons_description_size
    check (description is null or length(description) <= 500),
  constraint article_addons_price_amount_range
    check (price_amount is null or (price_amount >= 0 and price_amount <= 9999999.99)),
  constraint article_addons_sort_order_range
    check (sort_order between 0 and 10000)
);

comment on column public.article_addons.price_amount is
  'Precio extra decimal opcional (NULL = sin costo adicional).';

create index idx_article_addons_group_id on public.article_addons (group_id);

create or replace function app.enforce_article_option_group_rules()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_article_org uuid;
  v_article_property uuid;
  v_article_department uuid;
begin
  select a.organization_id, a.property_id, a.department_id
    into v_article_org, v_article_property, v_article_department
    from public.articles a
   where a.id = new.article_id;

  if not found then
    raise exception using
      errcode = '23503',
      message = 'option group article does not exist',
      constraint = 'fk_article_option_groups_article';
  end if;

  if new.organization_id <> v_article_org then
    raise exception using
      errcode = '23514',
      message = 'option group must belong to the same organization as its article',
      constraint = 'article_option_groups_tenant_mismatch';
  end if;

  if new.property_id is null then
    if v_article_property is not null then
      raise exception using
        errcode = '23514',
        message = 'organization option groups require an organization-shared article',
        constraint = 'article_option_groups_scope';
    end if;
  else
    if v_article_property is not null and v_article_property <> new.property_id then
      raise exception using
        errcode = '23514',
        message = 'property option group cannot target another property article',
        constraint = 'article_option_groups_scope';
    end if;
  end if;

  return new;
end;
$$;

create trigger trg_article_variant_groups_updated_at
  before update on public.article_variant_groups
  for each row execute function app.set_updated_at();
create trigger trg_article_variant_groups_rules
  before insert or update on public.article_variant_groups
  for each row execute function app.enforce_article_option_group_rules();
create trigger trg_article_variant_groups_immutable
  before update on public.article_variant_groups
  for each row execute function app.enforce_immutable_columns(
    'organization_id', 'property_id', 'article_id', 'key'
  );

create trigger trg_article_variants_updated_at
  before update on public.article_variants
  for each row execute function app.set_updated_at();
create trigger trg_article_variants_immutable
  before update on public.article_variants
  for each row execute function app.enforce_immutable_columns('group_id', 'key');

create trigger trg_article_addon_groups_updated_at
  before update on public.article_addon_groups
  for each row execute function app.set_updated_at();
create trigger trg_article_addon_groups_rules
  before insert or update on public.article_addon_groups
  for each row execute function app.enforce_article_option_group_rules();
create trigger trg_article_addon_groups_immutable
  before update on public.article_addon_groups
  for each row execute function app.enforce_immutable_columns(
    'organization_id', 'property_id', 'article_id', 'key'
  );

create trigger trg_article_addons_updated_at
  before update on public.article_addons
  for each row execute function app.set_updated_at();
create trigger trg_article_addons_immutable
  before update on public.article_addons
  for each row execute function app.enforce_immutable_columns('group_id', 'key');

-- ---------------------------------------------------------------------------
-- Resolución efectiva de categorías por propiedad
-- ---------------------------------------------------------------------------

create or replace function public.resolve_property_categories(
  p_property_id uuid,
  p_department_key text default null
)
returns table (
  department_key text,
  category_id uuid,
  category_key text,
  internal_name text,
  name text,
  name_translations jsonb,
  description text,
  description_translations jsonb,
  image_url text,
  sort_order integer,
  is_active boolean,
  origin text
)
language sql
stable
security invoker
set search_path = ''
as $$
  with ctx as (
    select p.id as property_id, p.organization_id
    from public.properties p
    where p.id = p_property_id
  ),
  org_categories as (
    select d.key as department_key, cc.*, 'organization'::text as origin, 1 as src
    from ctx
    join public.catalog_categories cc
      on cc.organization_id = ctx.organization_id
     and cc.property_id is null
    join public.departments d on d.id = cc.department_id
  ),
  property_categories as (
    select d.key as department_key, cc.*, 'property'::text as origin, 2 as src
    from ctx
    join public.catalog_categories cc
      on cc.organization_id = ctx.organization_id
     and cc.property_id = ctx.property_id
    join public.departments d on d.id = cc.department_id
  ),
  all_categories as (
    select * from org_categories
    union all
    select * from property_categories
  ),
  effective as (
    select distinct on (department_key, key) *
    from all_categories
    order by department_key, key, src desc
  )
  select
    e.department_key,
    e.id,
    e.key,
    e.internal_name,
    e.name,
    e.name_translations,
    e.description,
    e.description_translations,
    e.image_url,
    e.sort_order,
    e.is_active,
    e.origin
  from effective e
  where e.is_active
    and (p_department_key is null or e.department_key = p_department_key)
  order by e.department_key, e.sort_order, e.name, e.key;
$$;

comment on function public.resolve_property_categories(uuid, text) is
  'Categorías efectivas de una propiedad: categoría de propiedad con la misma key reemplaza la de organización; excluye inactivas.';

-- ---------------------------------------------------------------------------
-- Resolución efectiva de variantes/addons de un artículo
-- ---------------------------------------------------------------------------

create or replace function public.resolve_article_options(
  p_property_id uuid,
  p_article_id uuid
)
returns jsonb
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_variant_groups jsonb;
  v_addon_groups jsonb;
begin
  with groups as (
    select g.*, 1 as src
    from public.article_variant_groups g
    where g.article_id = p_article_id
      and g.property_id is null
    union all
    select g.*, 2 as src
    from public.article_variant_groups g
    where g.article_id = p_article_id
      and g.property_id = p_property_id
  ),
  effective_groups as (
    select distinct on (g.key) g.*
    from groups g
    order by g.key, g.src desc
  )
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', eg.id,
        'key', eg.key,
        'name', eg.name,
        'name_translations', eg.name_translations,
        'description', eg.description,
        'is_required', eg.is_required,
        'min_selections', eg.min_selections,
        'max_selections', eg.max_selections,
        'sort_order', eg.sort_order,
        'is_active', eg.is_active,
        'origin', case when eg.property_id is null then 'organization' else 'property' end,
        'options', coalesce((
          select jsonb_agg(
            jsonb_build_object(
              'id', v.id,
              'key', v.key,
              'name', v.name,
              'name_translations', v.name_translations,
              'description', v.description,
              'price_adjustment', v.price_adjustment,
              'is_available', v.is_available,
              'sort_order', v.sort_order,
              'is_active', v.is_active
            ) order by v.sort_order, v.name, v.key
          )
          from public.article_variants v
          where v.group_id = eg.id
            and v.is_active
        ), '[]'::jsonb)
      ) order by eg.sort_order, eg.name, eg.key
    ),
    '[]'::jsonb
  )
  into v_variant_groups
  from effective_groups eg
  where eg.is_active;

  with groups as (
    select g.*, 1 as src
    from public.article_addon_groups g
    where g.article_id = p_article_id
      and g.property_id is null
    union all
    select g.*, 2 as src
    from public.article_addon_groups g
    where g.article_id = p_article_id
      and g.property_id = p_property_id
  ),
  effective_groups as (
    select distinct on (g.key) g.*
    from groups g
    order by g.key, g.src desc
  )
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', eg.id,
        'key', eg.key,
        'name', eg.name,
        'name_translations', eg.name_translations,
        'description', eg.description,
        'is_required', eg.is_required,
        'min_selections', eg.min_selections,
        'max_selections', eg.max_selections,
        'sort_order', eg.sort_order,
        'is_active', eg.is_active,
        'origin', case when eg.property_id is null then 'organization' else 'property' end,
        'options', coalesce((
          select jsonb_agg(
            jsonb_build_object(
              'id', a.id,
              'key', a.key,
              'name', a.name,
              'name_translations', a.name_translations,
              'description', a.description,
              'price_amount', a.price_amount,
              'is_available', a.is_available,
              'sort_order', a.sort_order,
              'is_active', a.is_active
            ) order by a.sort_order, a.name, a.key
          )
          from public.article_addons a
          where a.group_id = eg.id
            and a.is_active
        ), '[]'::jsonb)
      ) order by eg.sort_order, eg.name, eg.key
    ),
    '[]'::jsonb
  )
  into v_addon_groups
  from effective_groups eg
  where eg.is_active;

  return jsonb_build_object(
    'variant_groups', v_variant_groups,
    'addon_groups', v_addon_groups
  );
end;
$$;

comment on function public.resolve_article_options(uuid, uuid) is
  'Variantes y addons efectivos de un artículo para una propiedad: grupos de propiedad reemplazan a los de organización por key; excluye inactivos.';

-- ---------------------------------------------------------------------------
-- Resolver efectivo rico (categorías, precios, disponibilidad, opciones)
-- Conserva sin cambios resolve_property_catalog(uuid, text) de Ficha 02.
-- ---------------------------------------------------------------------------

create or replace function public.resolve_property_catalog_full(
  p_property_id uuid,
  p_department_key text default null
)
returns table (
  department_key text,
  catalog_id uuid,
  article_id uuid,
  article_key text,
  article_name text,
  guest_name text,
  name_translations jsonb,
  guest_name_translations jsonb,
  description text,
  description_translations jsonb,
  staff_description text,
  image_url text,
  category_id uuid,
  category_key text,
  category_name text,
  category_name_translations jsonb,
  category_image_url text,
  item_type text,
  unit text,
  min_quantity integer,
  max_quantity integer,
  price_amount numeric(12,2),
  currency text,
  availability jsonb,
  is_active boolean,
  is_available boolean,
  unavailable_reason text,
  unavailable_until timestamptz,
  sort_order integer,
  origin text,
  is_customized boolean,
  prep_minutes integer,
  guest_info text,
  options jsonb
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
      p.currency,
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
      c.id as catalog_id,
      a.id as article_id,
      a.property_id as article_property_id,
      a.key as article_key,
      a.name as base_name,
      a.guest_name as base_guest_name,
      a.name_translations as base_name_translations,
      a.guest_name_translations as base_guest_name_translations,
      a.description as base_description,
      a.description_translations as base_description_translations,
      a.staff_description as base_staff_description,
      a.image_url as base_image_url,
      a.category_id as base_category_id,
      a.item_type as base_item_type,
      a.unit as base_unit,
      a.min_quantity as base_min_quantity,
      a.max_quantity as base_max_quantity,
      a.price_amount as base_price_amount,
      a.availability as base_availability,
      a.is_available as base_is_available,
      a.unavailable_reason as base_unavailable_reason,
      a.unavailable_until as base_unavailable_until,
      a.prep_minutes as base_prep_minutes,
      a.guest_info as base_guest_info,
      a.sort_order as base_sort_order,
      null::text as name_override,
      null::text as guest_name_override,
      null::jsonb as name_translations_override,
      null::jsonb as guest_name_translations_override,
      null::text as description_override,
      null::jsonb as description_translations_override,
      null::text as staff_description_override,
      null::text as image_url_override,
      null::uuid as category_id_override,
      null::text as unit_override,
      null::integer as min_quantity_override,
      null::integer as max_quantity_override,
      null::numeric(12,2) as price_override_amount,
      null::jsonb as availability_override,
      null::boolean as is_available_override,
      null::text as unavailable_reason_override,
      null::timestamptz as unavailable_until_override,
      null::integer as prep_minutes_override,
      null::text as guest_info_override,
      null::integer as sort_order_override,
      null::boolean as is_active_override,
      true as local_active,
      false as has_overrides,
      false as from_property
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
      c.id as catalog_id,
      a.id as article_id,
      a.property_id as article_property_id,
      a.key as article_key,
      a.name as base_name,
      a.guest_name as base_guest_name,
      a.name_translations as base_name_translations,
      a.guest_name_translations as base_guest_name_translations,
      a.description as base_description,
      a.description_translations as base_description_translations,
      a.staff_description as base_staff_description,
      a.image_url as base_image_url,
      a.category_id as base_category_id,
      a.item_type as base_item_type,
      a.unit as base_unit,
      a.min_quantity as base_min_quantity,
      a.max_quantity as base_max_quantity,
      a.price_amount as base_price_amount,
      a.availability as base_availability,
      a.is_available as base_is_available,
      a.unavailable_reason as base_unavailable_reason,
      a.unavailable_until as base_unavailable_until,
      a.prep_minutes as base_prep_minutes,
      a.guest_info as base_guest_info,
      a.sort_order as base_sort_order,
      ca.name_override,
      ca.guest_name_override,
      ca.name_translations_override,
      ca.guest_name_translations_override,
      ca.description_override,
      ca.description_translations_override,
      ca.staff_description_override,
      ca.image_url_override,
      ca.category_id_override,
      ca.unit_override,
      ca.min_quantity_override,
      ca.max_quantity_override,
      ca.price_override_amount,
      ca.availability_override,
      ca.is_available_override,
      ca.unavailable_reason_override,
      ca.unavailable_until_override,
      ca.prep_minutes_override,
      ca.guest_info_override,
      ca.sort_order_override,
      ca.is_active_override,
      coalesce(ca.is_active_override, true) as local_active,
      (
        ca.name_override is not null
        or ca.guest_name_override is not null
        or ca.name_translations_override is not null
        or ca.guest_name_translations_override is not null
        or ca.description_override is not null
        or ca.description_translations_override is not null
        or ca.staff_description_override is not null
        or ca.image_url_override is not null
        or ca.category_id_override is not null
        or ca.unit_override is not null
        or ca.min_quantity_override is not null
        or ca.max_quantity_override is not null
        or ca.price_override_amount is not null
        or ca.availability_override is not null
        or ca.is_available_override is not null
        or ca.unavailable_reason_override is not null
        or ca.unavailable_until_override is not null
        or ca.prep_minutes_override is not null
        or ca.guest_info_override is not null
        or ca.sort_order_override is not null
        or ca.is_active_override is not null
      ) as has_overrides,
      true as from_property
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
      coalesce(pi.catalog_id, oi.catalog_id) as catalog_id,
      coalesce(pi.article_id, oi.article_id) as article_id,
      coalesce(pi.article_key, oi.article_key) as article_key,
      coalesce(pi.from_property, false) as from_property,
      case when pi.article_id is not null then pi.local_active else oi.local_active end as local_active,
      coalesce(pi.article_property_id, oi.article_property_id) as article_property_id,
      case when pi.from_property then coalesce(pi.name_override, pi.base_name) else oi.base_name end as article_name,
      case
        when pi.from_property then coalesce(pi.guest_name_override, pi.base_guest_name, pi.name_override, pi.base_name)
        else coalesce(oi.base_guest_name, oi.base_name)
      end as guest_name,
      case when pi.from_property then coalesce(pi.name_translations_override, pi.base_name_translations) else oi.base_name_translations end as name_translations,
      case
        when pi.from_property then coalesce(pi.guest_name_translations_override, pi.base_guest_name_translations, pi.name_translations_override, pi.base_name_translations)
        else coalesce(oi.base_guest_name_translations, oi.base_name_translations)
      end as guest_name_translations,
      case
        when pi.from_property then
          case when pi.description_override is not null then nullif(pi.description_override, '') else pi.base_description end
        else oi.base_description
      end as description,
      case when pi.from_property then coalesce(pi.description_translations_override, pi.base_description_translations) else oi.base_description_translations end as description_translations,
      case
        when pi.from_property then
          case when pi.staff_description_override is not null then nullif(pi.staff_description_override, '') else pi.base_staff_description end
        else oi.base_staff_description
      end as staff_description,
      case
        when pi.from_property then
          case when pi.image_url_override is not null then nullif(pi.image_url_override, '') else pi.base_image_url end
        else oi.base_image_url
      end as image_url,
      case when pi.from_property then coalesce(pi.category_id_override, pi.base_category_id) else oi.base_category_id end as raw_category_id,
      case when pi.from_property then pi.base_item_type else oi.base_item_type end as item_type,
      case when pi.from_property then coalesce(pi.unit_override, pi.base_unit) else oi.base_unit end as unit,
      case when pi.from_property then coalesce(pi.min_quantity_override, pi.base_min_quantity) else oi.base_min_quantity end as min_quantity,
      case when pi.from_property then coalesce(pi.max_quantity_override, pi.base_max_quantity) else oi.base_max_quantity end as max_quantity,
      case when pi.from_property then coalesce(pi.price_override_amount, pi.base_price_amount) else oi.base_price_amount end as price_amount,
      case when pi.from_property then coalesce(pi.availability_override, pi.base_availability) else oi.base_availability end as availability,
      case when pi.from_property then coalesce(pi.is_available_override, pi.base_is_available) else oi.base_is_available end as available_flag,
      case when pi.from_property then coalesce(pi.unavailable_reason_override, pi.base_unavailable_reason) else oi.base_unavailable_reason end as unavailable_reason,
      case when pi.from_property then coalesce(pi.unavailable_until_override, pi.base_unavailable_until) else oi.base_unavailable_until end as unavailable_until,
      case when pi.from_property then coalesce(pi.prep_minutes_override, pi.base_prep_minutes) else oi.base_prep_minutes end as prep_minutes,
      case
        when pi.from_property then
          case when pi.guest_info_override is not null then nullif(pi.guest_info_override, '') else pi.base_guest_info end
        else oi.base_guest_info
      end as guest_info,
      case when pi.from_property then coalesce(pi.sort_order_override, pi.base_sort_order) else oi.base_sort_order end as sort_order,
      case
        when pi.from_property then
          case
            when pi.article_property_id is not null then 'property'
            when pi.has_overrides then 'property_customized'
            when oi.article_id is not null then 'organization'
            else 'property'
          end
        else 'organization'
      end as origin
    from org_items oi
    full outer join prop_items pi on pi.article_id = oi.article_id
  ),
  enriched as (
    select
      m.*,
      public.resolve_article_options(ctx.property_id, m.article_id) as options,
      case
        when cat.id is null then null
        else cat.id
      end as effective_category_id,
      cat.key as category_key,
      cat.name as category_name,
      cat.name_translations as category_name_translations,
      cat.image_url as category_image_url
    from merged m
    cross join ctx
    left join lateral (
      select
        coalesce(pc.id, c.id) as id,
        coalesce(pc.key, c.key) as key,
        coalesce(pc.name, c.name) as name,
        coalesce(pc.name_translations, c.name_translations) as name_translations,
        coalesce(pc.image_url, c.image_url) as image_url
      from public.catalog_categories c
      left join public.catalog_categories pc
        on c.property_id is null
       and pc.organization_id = c.organization_id
       and pc.property_id = ctx.property_id
       and pc.department_id = c.department_id
       and pc.key = c.key
       and pc.is_active
      where c.id = m.raw_category_id
        and (
          (c.property_id is null and (c.is_active or pc.id is not null))
          or (c.property_id = ctx.property_id and c.is_active)
        )
      limit 1
    ) cat on true
  )
  select
    e.department_key,
    e.catalog_id,
    e.article_id,
    e.article_key,
    e.article_name,
    e.guest_name,
    e.name_translations,
    e.guest_name_translations,
    e.description,
    e.description_translations,
    e.staff_description,
    e.image_url,
    e.effective_category_id,
    e.category_key,
    e.category_name,
    e.category_name_translations,
    e.category_image_url,
    e.item_type,
    e.unit,
    e.min_quantity,
    e.max_quantity,
    e.price_amount,
    ctx.currency,
    e.availability,
    true,
    e.available_flag and (e.unavailable_until is null or e.unavailable_until <= now()),
    e.unavailable_reason,
    e.unavailable_until,
    e.sort_order,
    e.origin,
    e.origin = 'property_customized',
    e.prep_minutes,
    e.guest_info,
    e.options
  from enriched e
  cross join ctx
  where e.local_active
    and (p_department_key is null or e.department_key = p_department_key)
  order by e.department_key, e.sort_order, e.guest_name, e.article_key;
$$;

comment on function public.resolve_property_catalog_full(uuid, text) is
  'Catálogo efectivo enriquecido (precios, categorías, disponibilidad, opciones, origen) para administración y futuro consumo de huéspedes.';
