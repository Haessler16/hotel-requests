-- ============================================================================
-- Hotel Requests · Ficha 05
-- 013 · Resolvers de administración y acciones atómicas de catálogo
--
-- Complementa los resolvers efectivos de Ficha 05 con variantes de
-- administración que:
--   - Incluyen artículos inactivos/deshabilitados para poder reactivarlos.
--   - Conservan el origen (organización, personalizado por propiedad,
--     propiedad, deshabilitado en propiedad) sin duplicar herencia en UI.
--   - Exponen categorías y opciones efectivas incluso cuando están inactivas.
--
-- Añade RPCs atómicas para activar/desactivar y ordenar artículos sin
-- sobrescribir el resto de personalizaciones de la propiedad.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- Resolver de administración: opciones de artículo (incluye inactivas)
-- ---------------------------------------------------------------------------

create or replace function public.resolve_article_options_admin(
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
        ), '[]'::jsonb)
      ) order by eg.sort_order, eg.name, eg.key
    ),
    '[]'::jsonb
  )
  into v_variant_groups
  from effective_groups eg;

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
        ), '[]'::jsonb)
      ) order by eg.sort_order, eg.name, eg.key
    ),
    '[]'::jsonb
  )
  into v_addon_groups
  from effective_groups eg;

  return jsonb_build_object(
    'variant_groups', v_variant_groups,
    'addon_groups', v_addon_groups
  );
end;
$$;

comment on function public.resolve_article_options_admin(uuid, uuid) is
  'Variantes y addons efectivos para administración, incluyendo grupos/opciones inactivas y su origen.';

-- ---------------------------------------------------------------------------
-- Resolver de administración: catálogo efectivo de propiedad (incluye
-- deshabilitados y artículos propios).
-- ---------------------------------------------------------------------------

create or replace function public.resolve_property_catalog_admin(
  p_property_id uuid,
  p_department_key text default null
)
returns table (
  department_key text,
  catalog_id uuid,
  property_catalog_id uuid,
  organization_catalog_id uuid,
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
  is_property_owned boolean,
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
      c.id as organization_catalog_id,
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
      a.is_active as base_is_active,
      a.is_available as base_is_available,
      a.unavailable_reason as base_unavailable_reason,
      a.unavailable_until as base_unavailable_until,
      a.prep_minutes as base_prep_minutes,
      a.guest_info as base_guest_info,
      a.sort_order as base_sort_order
    from ctx
    join public.catalogs c
      on c.organization_id = ctx.organization_id
     and c.property_id is null
     and c.is_active
    join public.departments d on d.id = c.department_id
    join public.catalog_articles ca on ca.catalog_id = c.id
    join public.articles a on a.id = ca.article_id
    where ctx.inherit_enabled
  ),
  prop_items as (
    select
      d.key as department_key,
      c.id as property_catalog_id,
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
      a.is_active as base_is_active,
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
      ) as has_overrides
    from ctx
    join public.catalogs c
      on c.organization_id = ctx.organization_id
     and c.property_id = ctx.property_id
     and c.is_active
    join public.departments d on d.id = c.department_id
    join public.catalog_articles ca on ca.catalog_id = c.id
    join public.articles a on a.id = ca.article_id
  ),
  merged as (
    select
      coalesce(pi.department_key, oi.department_key) as department_key,
      coalesce(pi.property_catalog_id, oi.organization_catalog_id) as catalog_id,
      pi.property_catalog_id,
      oi.organization_catalog_id,
      coalesce(pi.article_id, oi.article_id) as article_id,
      coalesce(pi.article_key, oi.article_key) as article_key,
      coalesce(pi.article_property_id, oi.article_property_id) as article_property_id,
      pi.property_catalog_id is not null as from_property,
      case when pi.article_id is not null then pi.base_name else oi.base_name end as article_name,
      case
        when pi.article_id is not null then coalesce(pi.guest_name_override, pi.base_guest_name, pi.name_override, pi.base_name)
        else coalesce(oi.base_guest_name, oi.base_name)
      end as guest_name,
      case when pi.article_id is not null then coalesce(pi.name_translations_override, pi.base_name_translations) else oi.base_name_translations end as name_translations,
      case
        when pi.article_id is not null then coalesce(pi.guest_name_translations_override, pi.base_guest_name_translations, pi.name_translations_override, pi.base_name_translations)
        else coalesce(oi.base_guest_name_translations, oi.base_name_translations)
      end as guest_name_translations,
      case
        when pi.article_id is not null then
          case when pi.description_override is not null then nullif(pi.description_override, '') else pi.base_description end
        else oi.base_description
      end as description,
      case when pi.article_id is not null then coalesce(pi.description_translations_override, pi.base_description_translations) else oi.base_description_translations end as description_translations,
      case
        when pi.article_id is not null then
          case when pi.staff_description_override is not null then nullif(pi.staff_description_override, '') else pi.base_staff_description end
        else oi.base_staff_description
      end as staff_description,
      case
        when pi.article_id is not null then
          case when pi.image_url_override is not null then nullif(pi.image_url_override, '') else pi.base_image_url end
        else oi.base_image_url
      end as image_url,
      case when pi.article_id is not null then coalesce(pi.category_id_override, pi.base_category_id) else oi.base_category_id end as raw_category_id,
      case when pi.article_id is not null then pi.base_item_type else oi.base_item_type end as item_type,
      case when pi.article_id is not null then coalesce(pi.unit_override, pi.base_unit) else oi.base_unit end as unit,
      case when pi.article_id is not null then coalesce(pi.min_quantity_override, pi.base_min_quantity) else oi.base_min_quantity end as min_quantity,
      case when pi.article_id is not null then coalesce(pi.max_quantity_override, pi.base_max_quantity) else oi.base_max_quantity end as max_quantity,
      case when pi.article_id is not null then coalesce(pi.price_override_amount, pi.base_price_amount) else oi.base_price_amount end as price_amount,
      case when pi.article_id is not null then coalesce(pi.availability_override, pi.base_availability) else oi.base_availability end as availability,
      case
        when pi.article_id is not null then coalesce(pi.is_active_override, pi.base_is_active)
        else oi.base_is_active
      end as effective_active,
      case when pi.article_id is not null then coalesce(pi.is_available_override, pi.base_is_available) else oi.base_is_available end as available_flag,
      case when pi.article_id is not null then coalesce(pi.unavailable_reason_override, pi.base_unavailable_reason) else oi.base_unavailable_reason end as unavailable_reason,
      case when pi.article_id is not null then coalesce(pi.unavailable_until_override, pi.base_unavailable_until) else oi.base_unavailable_until end as unavailable_until,
      case when pi.article_id is not null then coalesce(pi.prep_minutes_override, pi.base_prep_minutes) else oi.base_prep_minutes end as prep_minutes,
      case
        when pi.article_id is not null then
          case when pi.guest_info_override is not null then nullif(pi.guest_info_override, '') else pi.base_guest_info end
        else oi.base_guest_info
      end as guest_info,
      case when pi.article_id is not null then coalesce(pi.sort_order_override, pi.base_sort_order) else oi.base_sort_order end as sort_order,
      case
        when pi.article_id is not null then
          case
            when pi.article_property_id is not null then 'property'
            when not coalesce(pi.is_active_override, true) then 'property_disabled'
            when pi.has_overrides then 'property_customized'
            else 'organization'
          end
        else 'organization'
      end as origin,
      case
        when pi.article_id is not null then
          pi.article_property_id is null
          and coalesce(pi.is_active_override, true)
          and pi.has_overrides
        else false
      end as is_customized
    from org_items oi
    full outer join prop_items pi on pi.article_id = oi.article_id
  ),
  enriched as (
    select
      m.*,
      cat.id as effective_category_id,
      cat.key as category_key,
      cat.name as category_name,
      cat.name_translations as category_name_translations
    from merged m
    cross join ctx
    left join lateral (
      select
        coalesce(pc.id, c.id) as id,
        coalesce(pc.key, c.key) as key,
        coalesce(pc.name, c.name) as name,
        coalesce(pc.name_translations, c.name_translations) as name_translations
      from public.catalog_categories c
      left join public.catalog_categories pc
        on c.property_id is null
       and pc.organization_id = c.organization_id
       and pc.property_id = ctx.property_id
       and pc.department_id = c.department_id
       and pc.key = c.key
      where c.id = m.raw_category_id
      limit 1
    ) cat on true
  )
  select
    e.department_key,
    e.catalog_id,
    e.property_catalog_id,
    e.organization_catalog_id,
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
    e.item_type,
    e.unit,
    e.min_quantity,
    e.max_quantity,
    e.price_amount,
    ctx.currency,
    e.availability,
    e.effective_active,
    e.effective_active and e.available_flag
      and (e.unavailable_until is null or e.unavailable_until <= now()),
    e.unavailable_reason,
    e.unavailable_until,
    e.sort_order,
    e.origin,
    e.is_customized,
    e.article_property_id is not null,
    e.prep_minutes,
    e.guest_info,
    public.resolve_article_options_admin(ctx.property_id, e.article_id)
  from enriched e
  cross join ctx
  where p_department_key is null or e.department_key = p_department_key
  order by e.department_key, e.sort_order, e.guest_name, e.article_key;
$$;

comment on function public.resolve_property_catalog_admin(uuid, text) is
  'Vista de resolución para administración: incluye artículos deshabilitados y origen organization/property_customized/property/property_disabled.';

-- ---------------------------------------------------------------------------
-- Resolver de administración: plantilla de organización de un departamento
-- ---------------------------------------------------------------------------

create or replace function public.resolve_organization_catalog_admin(
  p_organization_id uuid,
  p_department_key text default null
)
returns table (
  department_key text,
  catalog_id uuid,
  catalog_is_active boolean,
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
  item_type text,
  unit text,
  min_quantity integer,
  max_quantity integer,
  price_amount numeric(12,2),
  availability jsonb,
  is_active boolean,
  is_available boolean,
  unavailable_reason text,
  unavailable_until timestamptz,
  sort_order integer,
  prep_minutes integer,
  guest_info text,
  options jsonb
)
language sql
stable
security invoker
set search_path = ''
as $$
  select
    d.key as department_key,
    c.id as catalog_id,
    c.is_active as catalog_is_active,
    a.id as article_id,
    a.key as article_key,
    a.name as article_name,
    coalesce(a.guest_name, a.name) as guest_name,
    a.name_translations,
    coalesce(a.guest_name_translations, a.name_translations) as guest_name_translations,
    a.description,
    a.description_translations,
    a.staff_description,
    a.image_url,
    a.category_id,
    cat.key as category_key,
    cat.name as category_name,
    cat.name_translations as category_name_translations,
    a.item_type,
    a.unit,
    a.min_quantity,
    a.max_quantity,
    a.price_amount,
    a.availability,
    a.is_active,
    a.is_active and a.is_available
      and (a.unavailable_until is null or a.unavailable_until <= now()),
    a.unavailable_reason,
    a.unavailable_until,
    a.sort_order,
    a.prep_minutes,
    a.guest_info,
    public.resolve_article_options_admin(null::uuid, a.id)
  from public.catalogs c
  join public.departments d on d.id = c.department_id
  join public.catalog_articles ca on ca.catalog_id = c.id
  join public.articles a on a.id = ca.article_id
  left join public.catalog_categories cat on cat.id = a.category_id
  where c.organization_id = p_organization_id
    and c.property_id is null
    and (p_department_key is null or d.key = p_department_key)
  order by d.key, c.id, a.sort_order, coalesce(a.guest_name, a.name), a.key;
$$;

comment on function public.resolve_organization_catalog_admin(uuid, text) is
  'Vista de administración de la plantilla de organización por departamento (incluye artículos inactivos).';

-- ---------------------------------------------------------------------------
-- Resolvers de administración: categorías efectivas (org + propiedad)
-- ---------------------------------------------------------------------------

create or replace function public.resolve_property_categories_admin(
  p_property_id uuid,
  p_department_key text default null
)
returns table (
  department_key text,
  category_id uuid,
  organization_category_id uuid,
  property_category_id uuid,
  key text,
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
    select
      d.key as department_key,
      cc.id as organization_category_id,
      null::uuid as property_category_id,
      cc.key,
      cc.internal_name,
      cc.name,
      cc.name_translations,
      cc.description,
      cc.description_translations,
      cc.image_url,
      cc.sort_order,
      cc.is_active,
      'organization'::text as origin
    from ctx
    join public.catalog_categories cc
      on cc.organization_id = ctx.organization_id
     and cc.property_id is null
    join public.departments d on d.id = cc.department_id
  ),
  property_categories as (
    select
      d.key as department_key,
      null::uuid as organization_category_id,
      pc.id as property_category_id,
      pc.key,
      pc.internal_name,
      pc.name,
      pc.name_translations,
      pc.description,
      pc.description_translations,
      pc.image_url,
      pc.sort_order,
      pc.is_active,
      'property'::text as origin
    from ctx
    join public.catalog_categories pc
      on pc.organization_id = ctx.organization_id
     and pc.property_id = ctx.property_id
    join public.departments d on d.id = pc.department_id
  ),
  merged as (
    select
      coalesce(pc.department_key, oc.department_key) as department_key,
      coalesce(pc.property_category_id, oc.organization_category_id) as category_id,
      oc.organization_category_id,
      pc.property_category_id,
      coalesce(pc.key, oc.key) as key,
      coalesce(pc.internal_name, oc.internal_name) as internal_name,
      coalesce(pc.name, oc.name) as name,
      coalesce(pc.name_translations, oc.name_translations) as name_translations,
      case when pc.property_category_id is not null then pc.description else oc.description end as description,
      case when pc.property_category_id is not null then pc.description_translations else oc.description_translations end as description_translations,
      case when pc.property_category_id is not null then pc.image_url else oc.image_url end as image_url,
      coalesce(pc.sort_order, oc.sort_order) as sort_order,
      coalesce(pc.is_active, oc.is_active, true) as is_active,
      case
        when pc.property_category_id is not null and oc.organization_category_id is not null then 'property_customized'
        when pc.property_category_id is not null then 'property'
        else 'organization'
      end as origin
    from org_categories oc
    full outer join property_categories pc
      on pc.key = oc.key and pc.department_key = oc.department_key
  )
  select
    m.department_key,
    m.category_id,
    m.organization_category_id,
    m.property_category_id,
    m.key,
    m.internal_name,
    m.name,
    m.name_translations,
    m.description,
    m.description_translations,
    m.image_url,
    m.sort_order,
    m.is_active,
    m.origin
  from merged m
  where p_department_key is null or m.department_key = p_department_key
  order by m.department_key, m.sort_order, m.name, m.key;
$$;

comment on function public.resolve_property_categories_admin(uuid, text) is
  'Categorías efectivas de administración: incluye override de propiedad aunque esté inactivo para poder reactivarlo.';

create or replace function public.resolve_organization_categories_admin(
  p_organization_id uuid,
  p_department_key text default null
)
returns table (
  department_key text,
  category_id uuid,
  key text,
  internal_name text,
  name text,
  name_translations jsonb,
  description text,
  description_translations jsonb,
  image_url text,
  sort_order integer,
  is_active boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  select
    d.key as department_key,
    cc.id as category_id,
    cc.key,
    cc.internal_name,
    cc.name,
    cc.name_translations,
    cc.description,
    cc.description_translations,
    cc.image_url,
    cc.sort_order,
    cc.is_active
  from public.catalog_categories cc
  join public.departments d on d.id = cc.department_id
  where cc.organization_id = p_organization_id
    and cc.property_id is null
    and (p_department_key is null or d.key = p_department_key)
  order by d.key, cc.sort_order, cc.name, cc.key;
$$;

comment on function public.resolve_organization_categories_admin(uuid, text) is
  'Categorías de plantilla de organización por departamento (incluye inactivas).';

-- ---------------------------------------------------------------------------
-- RPC: activar/desactivar artículo en catálogo propio (sin alterar plantilla)
-- ---------------------------------------------------------------------------

create or replace function public.set_catalog_article_active(
  p_catalog_id uuid,
  p_article_id uuid,
  p_is_active boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_catalog public.catalogs%rowtype;
  v_article public.articles%rowtype;
begin
  if auth.uid() is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user is required';
  end if;
  if p_is_active is null then
    raise exception using errcode = '22023', message = 'is_active is required';
  end if;

  select * into v_catalog from public.catalogs c where c.id = p_catalog_id;
  if not found then
    raise exception using errcode = '22023', message = 'catalog not found';
  end if;

  if not public.can_manage_catalog(v_catalog.organization_id, v_catalog.property_id, v_catalog.department_id) then
    raise exception using errcode = '42501', message = 'actor is not authorized to manage this catalog';
  end if;

  select * into v_article from public.articles a where a.id = p_article_id;
  if not found
     or v_article.organization_id <> v_catalog.organization_id
     or v_article.department_id <> v_catalog.department_id
     or (v_article.property_id is not null and v_article.property_id <> v_catalog.property_id) then
    raise exception using errcode = '22023', message = 'article does not belong to the catalog scope';
  end if;

  if v_catalog.property_id is null then
    if v_article.property_id is not null then
      raise exception using errcode = '22023', message = 'organization catalog only contains shared articles';
    end if;
    update public.articles a set is_active = p_is_active where a.id = p_article_id;
  elsif v_article.property_id is not null then
    update public.articles a set is_active = p_is_active
     where a.id = p_article_id
       and a.property_id = v_catalog.property_id;
  else
    insert into public.catalog_articles (catalog_id, article_id, is_active_override)
    values (p_catalog_id, p_article_id, case when p_is_active then null else false end)
    on conflict (catalog_id, article_id) do update set
      is_active_override = case when p_is_active then null else false end;
  end if;
end;
$$;

comment on function public.set_catalog_article_active(uuid, uuid, boolean) is
  'Activa/desactiva un artículo en el catálogo indicado: plantilla o artículo propio se actualiza en articles; artículo heredado usa is_active_override local.';

-- ---------------------------------------------------------------------------
-- RPC: reordenar artículo en catálogo (override local si es heredado)
-- ---------------------------------------------------------------------------

create or replace function public.set_catalog_article_sort_order(
  p_catalog_id uuid,
  p_article_id uuid,
  p_sort_order integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_catalog public.catalogs%rowtype;
  v_article public.articles%rowtype;
begin
  if auth.uid() is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user is required';
  end if;
  if p_sort_order is null or p_sort_order < 0 or p_sort_order > 10000 then
    raise exception using errcode = '22023', message = 'sort_order must be between 0 and 10000';
  end if;

  select * into v_catalog from public.catalogs c where c.id = p_catalog_id;
  if not found then
    raise exception using errcode = '22023', message = 'catalog not found';
  end if;

  if not public.can_manage_catalog(v_catalog.organization_id, v_catalog.property_id, v_catalog.department_id) then
    raise exception using errcode = '42501', message = 'actor is not authorized to manage this catalog';
  end if;

  select * into v_article from public.articles a where a.id = p_article_id;
  if not found
     or v_article.organization_id <> v_catalog.organization_id
     or v_article.department_id <> v_catalog.department_id
     or (v_article.property_id is not null and v_article.property_id <> v_catalog.property_id) then
    raise exception using errcode = '22023', message = 'article does not belong to the catalog scope';
  end if;

  if v_catalog.property_id is null or v_article.property_id is not null then
    update public.articles a set sort_order = p_sort_order where a.id = p_article_id;
  else
    insert into public.catalog_articles (catalog_id, article_id, sort_order_override)
    values (p_catalog_id, p_article_id, p_sort_order)
    on conflict (catalog_id, article_id) do update set
      sort_order_override = excluded.sort_order_override;
  end if;
end;
$$;

comment on function public.set_catalog_article_sort_order(uuid, uuid, integer) is
  'Actualiza el orden de presentación de un artículo en su catálogo; en artículos heredados escribe sort_order_override local.';

-- ---------------------------------------------------------------------------
-- Privilegios
-- ---------------------------------------------------------------------------

revoke all on function public.resolve_property_catalog_admin(uuid, text) from public, anon;
revoke all on function public.resolve_organization_catalog_admin(uuid, text) from public, anon;
revoke all on function public.resolve_property_categories_admin(uuid, text) from public, anon;
revoke all on function public.resolve_organization_categories_admin(uuid, text) from public, anon;
revoke all on function public.resolve_article_options_admin(uuid, uuid) from public, anon;
revoke all on function public.set_catalog_article_active(uuid, uuid, boolean) from public, anon;
revoke all on function public.set_catalog_article_sort_order(uuid, uuid, integer) from public, anon;

grant execute on function public.resolve_property_catalog_admin(uuid, text) to authenticated, service_role;
grant execute on function public.resolve_organization_catalog_admin(uuid, text) to authenticated, service_role;
grant execute on function public.resolve_property_categories_admin(uuid, text) to authenticated, service_role;
grant execute on function public.resolve_organization_categories_admin(uuid, text) to authenticated, service_role;
grant execute on function public.resolve_article_options_admin(uuid, uuid) to authenticated, service_role;
grant execute on function public.set_catalog_article_active(uuid, uuid, boolean) to authenticated, service_role;
grant execute on function public.set_catalog_article_sort_order(uuid, uuid, integer) to authenticated, service_role;
