-- ============================================================================
-- Hotel Requests · Ficha 05
-- 012 · Helpers de autorización, RPCs transaccionales, RLS, privilegios e
--       imágenes de catálogo en Supabase Storage
--
-- - Las escrituras compuestas (customización de artículo heredado,
--   disponibilidad, variantes/addons) se exponen como RPCs SECURITY DEFINER
--   que verifican autoridad con los helpers de Ficha 03 y validan límites.
-- - Las tablas nuevas tienen RLS explícita por operación solo para
--   authenticated; el historial de disponibilidad es append-only y solo se
--   escribe desde el trigger interno.
-- - Las imágenes viven en el bucket privado de escritura `catalog-images`;
--   la ruta codifica organización/propiedad/departamento y las políticas de
--   escritura reutilizan `can_manage_catalog`. Nunca se aceptan data URIs en
--   PostgreSQL (restricciones CHECK en las columnas de imagen).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- Helpers de autorización para el nuevo dominio
-- ---------------------------------------------------------------------------

create or replace function public.can_access_catalog_article_scope(
  p_article_id uuid,
  p_property_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.articles a
      where a.id = p_article_id
        and (
          p_property_id is null
          or a.property_id is null
          or a.property_id = p_property_id
        )
        and public.can_access_catalog(
          a.organization_id,
          coalesce(p_property_id, a.property_id),
          a.department_id
        )
    );
$$;

create or replace function public.can_manage_catalog_article_scope(
  p_article_id uuid,
  p_property_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.articles a
      where a.id = p_article_id
        and (
          (p_property_id is null and a.property_id is null)
          or (
            p_property_id is not null
            and (a.property_id is null or a.property_id = p_property_id)
          )
        )
        and public.can_manage_catalog(
          a.organization_id,
          p_property_id,
          a.department_id
        )
    );
$$;

create or replace function public.can_access_variant_group(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.article_variant_groups g
    where g.id = p_group_id
      and public.can_access_catalog_article_scope(g.article_id, g.property_id)
  );
$$;

create or replace function public.can_manage_variant_group(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.article_variant_groups g
    where g.id = p_group_id
      and public.can_manage_catalog_article_scope(g.article_id, g.property_id)
  );
$$;

create or replace function public.can_access_addon_group(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.article_addon_groups g
    where g.id = p_group_id
      and public.can_access_catalog_article_scope(g.article_id, g.property_id)
  );
$$;

create or replace function public.can_manage_addon_group(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.article_addon_groups g
    where g.id = p_group_id
      and public.can_manage_catalog_article_scope(g.article_id, g.property_id)
  );
$$;

create or replace function public.can_access_availability_history(
  p_article_id uuid,
  p_property_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.articles a
      where a.id = p_article_id
        and (
          p_property_id is null
          or a.property_id is null
          or a.property_id = p_property_id
        )
        and public.can_access_catalog(
          a.organization_id,
          coalesce(p_property_id, a.property_id),
          a.department_id
        )
    );
$$;

create or replace function public.can_manage_catalog_image_path(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  with parsed as (
    select
      split_part(p_name, '/', 1) as root,
      split_part(p_name, '/', 2) as org_part,
      split_part(p_name, '/', 3) as property_segment,
      split_part(p_name, '/', 4) as property_part,
      split_part(p_name, '/', 5) as department_segment,
      split_part(p_name, '/', 6) as department_key
  )
  select public.is_active_user()
    and exists (
      select 1
      from parsed p
      join public.organizations o
        on p.root = 'org'
       and p.property_segment = 'property'
       and p.department_segment = 'department'
       and p.org_part ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       and o.id = p.org_part::uuid
      join public.departments d
        on d.key = p.department_key
      left join public.properties prop
        on p.property_part <> 'shared'
       and prop.id = case
             when p.property_part ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
               then p.property_part::uuid
             else null
           end
       and prop.organization_id = o.id
      where (
        p.property_part = 'shared'
        or prop.id is not null
      )
      and public.can_manage_catalog(
        o.id,
        case when p.property_part = 'shared' then null else prop.id end,
        d.id
      )
    );
$$;

comment on function public.can_manage_catalog_image_path(text) is
  'Valida rutas org/{org}/property/{property|shared}/department/{key}/... contra can_manage_catalog para Storage.';

-- ---------------------------------------------------------------------------
-- RPC: guardar customización de un artículo en catálogo de propiedad
-- ---------------------------------------------------------------------------

create or replace function public.save_catalog_article_customization(
  p_catalog_id uuid,
  p_article_id uuid,
  p_name_override text default null,
  p_guest_name_override text default null,
  p_description_override text default null,
  p_staff_description_override text default null,
  p_image_url_override text default null,
  p_sort_order_override integer default null,
  p_is_active_override boolean default null,
  p_is_available_override boolean default null,
  p_unavailable_reason_override text default null,
  p_unavailable_until_override timestamptz default null,
  p_availability_override jsonb default null,
  p_min_quantity_override integer default null,
  p_max_quantity_override integer default null,
  p_unit_override text default null,
  p_price_override_amount numeric default null,
  p_category_id_override uuid default null,
  p_prep_minutes_override integer default null,
  p_guest_info_override text default null,
  p_name_translations_override jsonb default null,
  p_guest_name_translations_override jsonb default null,
  p_description_translations_override jsonb default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_catalog public.catalogs%rowtype;
  v_article public.articles%rowtype;
  v_category public.catalog_categories%rowtype;
begin
  if auth.uid() is null or not public.is_active_user() then
    raise exception using
      errcode = '42501',
      message = 'active authenticated user is required';
  end if;

  select * into v_catalog from public.catalogs c where c.id = p_catalog_id;
  if not found then
    raise exception using errcode = '22023', message = 'catalog not found';
  end if;

  if v_catalog.property_id is null then
    raise exception using
      errcode = '22023',
      message = 'organization catalogs do not accept property customizations';
  end if;

  if not public.can_manage_catalog(
    v_catalog.organization_id,
    v_catalog.property_id,
    v_catalog.department_id
  ) then
    raise exception using
      errcode = '42501',
      message = 'actor is not authorized to manage this catalog';
  end if;

  select * into v_article from public.articles a where a.id = p_article_id;
  if not found then
    raise exception using errcode = '22023', message = 'article not found';
  end if;

  if v_article.organization_id <> v_catalog.organization_id
     or v_article.department_id <> v_catalog.department_id then
    raise exception using
      errcode = '22023',
      message = 'article and catalog must share organization and department';
  end if;

  if v_article.property_id is not null and v_article.property_id <> v_catalog.property_id then
    raise exception using
      errcode = '22023',
      message = 'property catalog cannot include articles owned by another property';
  end if;

  if p_category_id_override is not null then
    select * into v_category
      from public.catalog_categories cc
     where cc.id = p_category_id_override;
    if not found then
      raise exception using errcode = '22023', message = 'category override not found';
    end if;
    if v_category.organization_id <> v_catalog.organization_id
       or v_category.department_id <> v_catalog.department_id
       or (
         v_category.property_id is not null
         and v_category.property_id <> v_catalog.property_id
       ) then
      raise exception using
        errcode = '22023',
        message = 'category override must belong to the same organization, department and property scope';
    end if;
  end if;

  if (p_min_quantity_override is null) <> (p_max_quantity_override is null) then
    raise exception using
      errcode = '22023',
      message = 'min and max quantity overrides must be provided together';
  end if;

  if p_min_quantity_override is not null
     and p_max_quantity_override is not null
     and p_max_quantity_override < p_min_quantity_override then
    raise exception using
      errcode = '22023',
      message = 'max quantity override must be greater than or equal to min quantity override';
  end if;

  if p_unavailable_until_override is not null
     and p_unavailable_until_override <= now() then
    raise exception using
      errcode = '22023',
      message = 'unavailable_until_override must be in the future';
  end if;

  insert into public.catalog_articles (
    catalog_id,
    article_id,
    name_override,
    guest_name_override,
    description_override,
    description_translations_override,
    staff_description_override,
    image_url_override,
    sort_order_override,
    is_active_override,
    is_available_override,
    unavailable_reason_override,
    unavailable_until_override,
    availability_override,
    min_quantity_override,
    max_quantity_override,
    unit_override,
    price_override_amount,
    category_id_override,
    prep_minutes_override,
    guest_info_override,
    name_translations_override,
    guest_name_translations_override
  )
  values (
    p_catalog_id,
    p_article_id,
    p_name_override,
    p_guest_name_override,
    p_description_override,
    p_description_translations_override,
    p_staff_description_override,
    p_image_url_override,
    p_sort_order_override,
    p_is_active_override,
    p_is_available_override,
    p_unavailable_reason_override,
    p_unavailable_until_override,
    p_availability_override,
    p_min_quantity_override,
    p_max_quantity_override,
    p_unit_override,
    p_price_override_amount,
    p_category_id_override,
    p_prep_minutes_override,
    p_guest_info_override,
    p_name_translations_override,
    p_guest_name_translations_override
  )
  on conflict (catalog_id, article_id) do update set
    name_override = excluded.name_override,
    guest_name_override = excluded.guest_name_override,
    description_override = excluded.description_override,
    description_translations_override = excluded.description_translations_override,
    staff_description_override = excluded.staff_description_override,
    image_url_override = excluded.image_url_override,
    sort_order_override = excluded.sort_order_override,
    is_active_override = excluded.is_active_override,
    is_available_override = excluded.is_available_override,
    unavailable_reason_override = excluded.unavailable_reason_override,
    unavailable_until_override = excluded.unavailable_until_override,
    availability_override = excluded.availability_override,
    min_quantity_override = excluded.min_quantity_override,
    max_quantity_override = excluded.max_quantity_override,
    unit_override = excluded.unit_override,
    price_override_amount = excluded.price_override_amount,
    category_id_override = excluded.category_id_override,
    prep_minutes_override = excluded.prep_minutes_override,
    guest_info_override = excluded.guest_info_override,
    name_translations_override = excluded.name_translations_override,
    guest_name_translations_override = excluded.guest_name_translations_override;
end;
$$;

comment on function public.save_catalog_article_customization(
  uuid, uuid, text, text, text, text, text, integer, boolean, boolean,
  text, timestamptz, jsonb, integer, integer, text, numeric, uuid, integer,
  text, jsonb, jsonb, jsonb
) is
  'RPC transaccional: crea/actualiza la membresía y overrides de un artículo en un catálogo de propiedad; nunca modifica la plantilla de organización.';

-- ---------------------------------------------------------------------------
-- RPC: disponibilidad (activo vs. disponible) con historial
-- ---------------------------------------------------------------------------

create or replace function public.set_catalog_article_availability(
  p_catalog_id uuid,
  p_article_id uuid,
  p_is_available boolean,
  p_reason text default null,
  p_unavailable_until timestamptz default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_catalog public.catalogs%rowtype;
  v_article public.articles%rowtype;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_until timestamptz := p_unavailable_until;
begin
  if auth.uid() is null or not public.is_active_user() then
    raise exception using
      errcode = '42501',
      message = 'active authenticated user is required';
  end if;

  select * into v_catalog from public.catalogs c where c.id = p_catalog_id;
  if not found then
    raise exception using errcode = '22023', message = 'catalog not found';
  end if;

  if not public.can_manage_catalog(
    v_catalog.organization_id,
    v_catalog.property_id,
    v_catalog.department_id
  ) then
    raise exception using
      errcode = '42501',
      message = 'actor is not authorized to manage this catalog';
  end if;

  select * into v_article from public.articles a where a.id = p_article_id;
  if not found then
    raise exception using errcode = '22023', message = 'article not found';
  end if;

  if v_article.organization_id <> v_catalog.organization_id
     or v_article.department_id <> v_catalog.department_id then
    raise exception using
      errcode = '22023',
      message = 'article and catalog must share organization and department';
  end if;

  if v_article.property_id is not null and v_article.property_id <> v_catalog.property_id then
    raise exception using
      errcode = '22023',
      message = 'article is owned by another property';
  end if;

  if p_is_available then
    v_reason := null;
    v_until := null;
  else
    if v_until is not null and v_until <= now() then
      raise exception using
        errcode = '22023',
        message = 'unavailable_until must be in the future';
    end if;
  end if;

  if v_catalog.property_id is null then
    if v_article.property_id is not null then
      raise exception using
        errcode = '22023',
        message = 'organization catalog can only toggle shared articles';
    end if;

    update public.articles a
       set is_available = p_is_available,
           unavailable_reason = v_reason,
           unavailable_until = v_until
     where a.id = p_article_id;
  elsif v_article.property_id is not null then
    update public.articles a
       set is_available = p_is_available,
           unavailable_reason = v_reason,
           unavailable_until = v_until
     where a.id = p_article_id
       and a.property_id = v_catalog.property_id;
  else
    insert into public.catalog_articles (
      catalog_id,
      article_id,
      is_available_override,
      unavailable_reason_override,
      unavailable_until_override
    )
    values (
      p_catalog_id,
      p_article_id,
      p_is_available,
      v_reason,
      v_until
    )
    on conflict (catalog_id, article_id) do update set
      is_available_override = excluded.is_available_override,
      unavailable_reason_override = excluded.unavailable_reason_override,
      unavailable_until_override = excluded.unavailable_until_override;
  end if;
end;
$$;

comment on function public.set_catalog_article_availability(uuid, uuid, boolean, text, timestamptz) is
  'RPC de disponibilidad: escribe override local si el catálogo es de propiedad o el artículo compartido si es catálogo de organización; el trigger registra historial.';

-- ---------------------------------------------------------------------------
-- RPC: guardar grupos de variantes y addons (reemplazo transaccional por ámbito)
-- ---------------------------------------------------------------------------

create or replace function public.save_article_option_groups(
  p_article_id uuid,
  p_property_id uuid default null,
  p_variant_groups jsonb default '[]'::jsonb,
  p_addon_groups jsonb default '[]'::jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_article public.articles%rowtype;
  v_variants jsonb := coalesce(p_variant_groups, '[]'::jsonb);
  v_addons jsonb := coalesce(p_addon_groups, '[]'::jsonb);
  v_group jsonb;
  v_option jsonb;
  v_key text;
  v_name text;
  v_required boolean;
  v_min integer;
  v_max integer;
  v_active boolean;
  v_group_id uuid;
  v_options jsonb;
  v_option_count integer;
  v_option_key text;
  v_option_name text;
  v_price numeric;
  v_option_keys text[];
begin
  if auth.uid() is null or not public.is_active_user() then
    raise exception using
      errcode = '42501',
      message = 'active authenticated user is required';
  end if;

  select * into v_article from public.articles a where a.id = p_article_id;
  if not found then
    raise exception using errcode = '22023', message = 'article not found';
  end if;

  if p_property_id is null then
    if v_article.property_id is not null then
      raise exception using
        errcode = '22023',
        message = 'organization option groups require an organization-shared article';
    end if;
    if not public.can_manage_catalog(v_article.organization_id, null, v_article.department_id) then
      raise exception using
        errcode = '42501',
        message = 'actor is not authorized to manage organization article options';
    end if;
  else
    if v_article.property_id is not null and v_article.property_id <> p_property_id then
      raise exception using
        errcode = '22023',
        message = 'option groups property scope does not match the article';
    end if;
    if not public.can_manage_catalog(v_article.organization_id, p_property_id, v_article.department_id) then
      raise exception using
        errcode = '42501',
        message = 'actor is not authorized to manage property article options';
    end if;
  end if;

  if jsonb_typeof(v_variants) <> 'array' or jsonb_typeof(v_addons) <> 'array' then
    raise exception using errcode = '22023', message = 'option groups payload must be JSON arrays';
  end if;

  if (
    select count(*) from jsonb_array_elements(v_variants) e
  ) <> (
    select count(distinct e.value ->> 'key') from jsonb_array_elements(v_variants) e
  ) then
    raise exception using errcode = '22023', message = 'duplicate variant group key';
  end if;

  if (
    select count(*) from jsonb_array_elements(v_addons) e
  ) <> (
    select count(distinct e.value ->> 'key') from jsonb_array_elements(v_addons) e
  ) then
    raise exception using errcode = '22023', message = 'duplicate addon group key';
  end if;

  delete from public.article_variant_groups g
   where g.organization_id = v_article.organization_id
     and g.property_id is not distinct from p_property_id
     and g.article_id = p_article_id;

  delete from public.article_addon_groups g
   where g.organization_id = v_article.organization_id
     and g.property_id is not distinct from p_property_id
     and g.article_id = p_article_id;

  for v_group in select e.value from jsonb_array_elements(v_variants) e loop
    if jsonb_typeof(v_group) <> 'object' then
      raise exception using errcode = '22023', message = 'each variant group must be a JSON object';
    end if;
    v_key := v_group ->> 'key';
    v_name := btrim(coalesce(v_group ->> 'name', ''));
    if v_key is null or v_key !~ '^[a-z][a-z0-9_]{1,59}$' then
      raise exception using errcode = '22023', message = 'invalid variant group key';
    end if;
    if length(v_name) not between 1 and 160 then
      raise exception using errcode = '22023', message = 'variant group name must be 1..160 characters';
    end if;
    v_required := coalesce((v_group ->> 'is_required')::boolean, false);
    v_min := coalesce((v_group ->> 'min_selections')::integer, case when v_required then 1 else 0 end);
    v_max := coalesce((v_group ->> 'max_selections')::integer, 1);
    v_active := coalesce((v_group ->> 'is_active')::boolean, true);
    if v_min < 0 or v_max < 1 or v_min > v_max then
      raise exception using errcode = '22023', message = 'invalid variant group selection limits';
    end if;
    if v_required and v_min < 1 then
      raise exception using errcode = '22023', message = 'required variant group needs min_selections >= 1';
    end if;
    if not v_required and v_min <> 0 then
      raise exception using errcode = '22023', message = 'optional variant group needs min_selections = 0';
    end if;

    v_options := coalesce(v_group -> 'options', '[]'::jsonb);
    if jsonb_typeof(v_options) <> 'array' then
      raise exception using errcode = '22023', message = 'variant options must be a JSON array';
    end if;
    v_option_count := jsonb_array_length(v_options);
    if v_active and v_option_count = 0 then
      raise exception using errcode = '22023', message = 'active variant group requires at least one option';
    end if;
    if v_option_count > 0 and v_max > v_option_count then
      raise exception using errcode = '22023', message = 'max_selections cannot exceed the number of variants';
    end if;

    select coalesce(array_agg(e.value ->> 'key'), array[]::text[])
      into v_option_keys
      from jsonb_array_elements(v_options) e;
    if coalesce(cardinality(v_option_keys), 0) <> coalesce(cardinality(array(select distinct unnest(v_option_keys))), 0) then
      raise exception using errcode = '22023', message = 'duplicate variant key in group';
    end if;

    insert into public.article_variant_groups (
      organization_id, property_id, article_id, key, name, name_translations,
      description, is_required, min_selections, max_selections, sort_order, is_active
    ) values (
      v_article.organization_id,
      p_property_id,
      p_article_id,
      v_key,
      v_name,
      coalesce(v_group -> 'name_translations', '{}'::jsonb),
      nullif(btrim(coalesce(v_group ->> 'description', '')), ''),
      v_required,
      v_min,
      v_max,
      coalesce((v_group ->> 'sort_order')::integer, 0),
      v_active
    ) returning id into v_group_id;

    for v_option in select e.value from jsonb_array_elements(v_options) e loop
      if jsonb_typeof(v_option) <> 'object' then
        raise exception using errcode = '22023', message = 'each variant must be a JSON object';
      end if;
      v_option_key := v_option ->> 'key';
      v_option_name := btrim(coalesce(v_option ->> 'name', ''));
      if v_option_key is null or v_option_key !~ '^[a-z][a-z0-9_]{1,59}$' then
        raise exception using errcode = '22023', message = 'invalid variant key';
      end if;
      if length(v_option_name) not between 1 and 160 then
        raise exception using errcode = '22023', message = 'variant name must be 1..160 characters';
      end if;
      v_price := coalesce((v_option ->> 'price_adjustment')::numeric, 0);
      if v_price < -9999999.99 or v_price > 9999999.99 then
        raise exception using errcode = '22023', message = 'variant price adjustment out of range';
      end if;

      insert into public.article_variants (
        group_id, key, name, name_translations, description, price_adjustment,
        is_available, sort_order, is_active
      ) values (
        v_group_id,
        v_option_key,
        v_option_name,
        coalesce(v_option -> 'name_translations', '{}'::jsonb),
        nullif(btrim(coalesce(v_option ->> 'description', '')), ''),
        round(v_price, 2),
        coalesce((v_option ->> 'is_available')::boolean, true),
        coalesce((v_option ->> 'sort_order')::integer, 0),
        coalesce((v_option ->> 'is_active')::boolean, true)
      );
    end loop;
  end loop;

  for v_group in select e.value from jsonb_array_elements(v_addons) e loop
    if jsonb_typeof(v_group) <> 'object' then
      raise exception using errcode = '22023', message = 'each addon group must be a JSON object';
    end if;
    v_key := v_group ->> 'key';
    v_name := btrim(coalesce(v_group ->> 'name', ''));
    if v_key is null or v_key !~ '^[a-z][a-z0-9_]{1,59}$' then
      raise exception using errcode = '22023', message = 'invalid addon group key';
    end if;
    if length(v_name) not between 1 and 160 then
      raise exception using errcode = '22023', message = 'addon group name must be 1..160 characters';
    end if;
    v_required := coalesce((v_group ->> 'is_required')::boolean, false);
    v_min := coalesce((v_group ->> 'min_selections')::integer, case when v_required then 1 else 0 end);
    v_max := coalesce((v_group ->> 'max_selections')::integer, 1);
    v_active := coalesce((v_group ->> 'is_active')::boolean, true);
    if v_min < 0 or v_max < 1 or v_min > v_max then
      raise exception using errcode = '22023', message = 'invalid addon group selection limits';
    end if;
    if v_required and v_min < 1 then
      raise exception using errcode = '22023', message = 'required addon group needs min_selections >= 1';
    end if;
    if not v_required and v_min <> 0 then
      raise exception using errcode = '22023', message = 'optional addon group needs min_selections = 0';
    end if;

    v_options := coalesce(v_group -> 'options', '[]'::jsonb);
    if jsonb_typeof(v_options) <> 'array' then
      raise exception using errcode = '22023', message = 'addon options must be a JSON array';
    end if;
    v_option_count := jsonb_array_length(v_options);
    if v_active and v_option_count = 0 then
      raise exception using errcode = '22023', message = 'active addon group requires at least one option';
    end if;
    if v_option_count > 0 and v_max > v_option_count then
      raise exception using errcode = '22023', message = 'max_selections cannot exceed the number of addons';
    end if;

    select coalesce(array_agg(e.value ->> 'key'), array[]::text[])
      into v_option_keys
      from jsonb_array_elements(v_options) e;
    if coalesce(cardinality(v_option_keys), 0) <> coalesce(cardinality(array(select distinct unnest(v_option_keys))), 0) then
      raise exception using errcode = '22023', message = 'duplicate addon key in group';
    end if;

    insert into public.article_addon_groups (
      organization_id, property_id, article_id, key, name, name_translations,
      description, is_required, min_selections, max_selections, sort_order, is_active
    ) values (
      v_article.organization_id,
      p_property_id,
      p_article_id,
      v_key,
      v_name,
      coalesce(v_group -> 'name_translations', '{}'::jsonb),
      nullif(btrim(coalesce(v_group ->> 'description', '')), ''),
      v_required,
      v_min,
      v_max,
      coalesce((v_group ->> 'sort_order')::integer, 0),
      v_active
    ) returning id into v_group_id;

    for v_option in select e.value from jsonb_array_elements(v_options) e loop
      if jsonb_typeof(v_option) <> 'object' then
        raise exception using errcode = '22023', message = 'each addon must be a JSON object';
      end if;
      v_option_key := v_option ->> 'key';
      v_option_name := btrim(coalesce(v_option ->> 'name', ''));
      if v_option_key is null or v_option_key !~ '^[a-z][a-z0-9_]{1,59}$' then
        raise exception using errcode = '22023', message = 'invalid addon key';
      end if;
      if length(v_option_name) not between 1 and 160 then
        raise exception using errcode = '22023', message = 'addon name must be 1..160 characters';
      end if;
      if v_option ? 'price_amount' and v_option ->> 'price_amount' is not null then
        v_price := (v_option ->> 'price_amount')::numeric;
        if v_price < 0 or v_price > 9999999.99 then
          raise exception using errcode = '22023', message = 'addon price out of range';
        end if;
      else
        v_price := null;
      end if;

      insert into public.article_addons (
        group_id, key, name, name_translations, description, price_amount,
        is_available, sort_order, is_active
      ) values (
        v_group_id,
        v_option_key,
        v_option_name,
        coalesce(v_option -> 'name_translations', '{}'::jsonb),
        nullif(btrim(coalesce(v_option ->> 'description', '')), ''),
        case when v_price is null then null else round(v_price, 2) end,
        coalesce((v_option ->> 'is_available')::boolean, true),
        coalesce((v_option ->> 'sort_order')::integer, 0),
        coalesce((v_option ->> 'is_active')::boolean, true)
      );
    end loop;
  end loop;
end;
$$;

comment on function public.save_article_option_groups(uuid, uuid, jsonb, jsonb) is
  'RPC transaccional de variantes/addons: valida autoridad, límites de selección y reemplaza los grupos del ámbito indicado.';

-- ---------------------------------------------------------------------------
-- Validación de selección de variantes/addons (backend, reutilizable por UI)
-- ---------------------------------------------------------------------------

create or replace function public.assert_article_selection_valid(
  p_property_id uuid,
  p_article_id uuid,
  p_variant_ids uuid[] default array[]::uuid[],
  p_addon_ids uuid[] default array[]::uuid[]
)
returns boolean
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  v_options jsonb;
  v_groups jsonb;
  v_group jsonb;
  v_option jsonb;
  v_opt_id uuid;
  v_known uuid[];
  v_selected_count integer;
  v_min integer;
  v_max integer;
  v_selection uuid[];
begin
  if p_property_id is not null and not exists (
    select 1
    from public.articles a
    where a.id = p_article_id
      and (a.property_id is null or a.property_id = p_property_id)
  ) then
    raise exception using errcode = '22023', message = 'article is not available in this property scope';
  end if;

  v_options := public.resolve_article_options(p_property_id, p_article_id);

  -- Variantes -------------------------------------------------------------
  v_selection := coalesce(p_variant_ids, array[]::uuid[]);
  if array_position(v_selection, null) is not null then
    raise exception using errcode = '22023', message = 'variant selection cannot contain null';
  end if;
  if cardinality(v_selection) <> (
    select count(distinct x) from unnest(v_selection) x
  ) then
    raise exception using errcode = '22023', message = 'duplicate variant selection';
  end if;

  v_groups := coalesce(v_options -> 'variant_groups', '[]'::jsonb);
  v_known := array[]::uuid[];
  for v_group in select e.value from jsonb_array_elements(v_groups) e loop
    v_min := coalesce((v_group ->> 'min_selections')::integer, 0);
    v_max := coalesce((v_group ->> 'max_selections')::integer, 1);
    v_selected_count := 0;
    for v_option in select e.value from jsonb_array_elements(coalesce(v_group -> 'options', '[]'::jsonb)) e loop
      v_opt_id := (v_option ->> 'id')::uuid;
      v_known := array_append(v_known, v_opt_id);
      if v_opt_id = any(v_selection) then
        if not coalesce((v_option ->> 'is_available')::boolean, true) then
          raise exception using errcode = '22023', message = 'selected variant is not available';
        end if;
        v_selected_count := v_selected_count + 1;
      end if;
    end loop;

    if v_selected_count < v_min or v_selected_count > v_max then
      raise exception using
        errcode = '22023',
        message = format(
          'variant group "%s" requires between %s and %s selections (got %s)',
          v_group ->> 'key', v_min, v_max, v_selected_count
        );
    end if;
  end loop;

  if exists (
    select 1 from unnest(v_selection) x where not (x = any(v_known))
  ) then
    raise exception using errcode = '22023', message = 'selected variant does not belong to the article';
  end if;

  -- Addons ----------------------------------------------------------------
  v_selection := coalesce(p_addon_ids, array[]::uuid[]);
  if array_position(v_selection, null) is not null then
    raise exception using errcode = '22023', message = 'addon selection cannot contain null';
  end if;
  if cardinality(v_selection) <> (
    select count(distinct x) from unnest(v_selection) x
  ) then
    raise exception using errcode = '22023', message = 'duplicate addon selection';
  end if;

  v_groups := coalesce(v_options -> 'addon_groups', '[]'::jsonb);
  v_known := array[]::uuid[];
  for v_group in select e.value from jsonb_array_elements(v_groups) e loop
    v_min := coalesce((v_group ->> 'min_selections')::integer, 0);
    v_max := coalesce((v_group ->> 'max_selections')::integer, 1);
    v_selected_count := 0;
    for v_option in select e.value from jsonb_array_elements(coalesce(v_group -> 'options', '[]'::jsonb)) e loop
      v_opt_id := (v_option ->> 'id')::uuid;
      v_known := array_append(v_known, v_opt_id);
      if v_opt_id = any(v_selection) then
        if not coalesce((v_option ->> 'is_available')::boolean, true) then
          raise exception using errcode = '22023', message = 'selected addon is not available';
        end if;
        v_selected_count := v_selected_count + 1;
      end if;
    end loop;

    if v_selected_count < v_min or v_selected_count > v_max then
      raise exception using
        errcode = '22023',
        message = format(
          'addon group "%s" requires between %s and %s selections (got %s)',
          v_group ->> 'key', v_min, v_max, v_selected_count
        );
    end if;
  end loop;

  if exists (
    select 1 from unnest(v_selection) x where not (x = any(v_known))
  ) then
    raise exception using errcode = '22023', message = 'selected addon does not belong to the article';
  end if;

  return true;
end;
$$;

comment on function public.assert_article_selection_valid(uuid, uuid, uuid[], uuid[]) is
  'Valida en backend que las variantes/addons seleccionados existan, estén disponibles y respeten obligatoriedad y mín/máx por grupo.';

-- ---------------------------------------------------------------------------
-- RLS en las tablas nuevas
-- ---------------------------------------------------------------------------

alter table public.catalog_categories enable row level security;
alter table public.catalog_availability_history enable row level security;
alter table public.article_variant_groups enable row level security;
alter table public.article_variants enable row level security;
alter table public.article_addon_groups enable row level security;
alter table public.article_addons enable row level security;

create policy catalog_categories_select_accessible
  on public.catalog_categories for select to authenticated
  using (public.can_access_catalog(organization_id, property_id, department_id));
create policy catalog_categories_insert_authorized
  on public.catalog_categories for insert to authenticated
  with check (public.can_manage_catalog(organization_id, property_id, department_id));
create policy catalog_categories_update_authorized
  on public.catalog_categories for update to authenticated
  using (public.can_manage_catalog(organization_id, property_id, department_id))
  with check (public.can_manage_catalog(organization_id, property_id, department_id));
create policy catalog_categories_delete_authorized
  on public.catalog_categories for delete to authenticated
  using (public.can_manage_catalog(organization_id, property_id, department_id));

create policy catalog_availability_history_select_accessible
  on public.catalog_availability_history for select to authenticated
  using (public.can_access_availability_history(article_id, property_id));

create policy article_variant_groups_select_accessible
  on public.article_variant_groups for select to authenticated
  using (public.can_access_catalog_article_scope(article_id, property_id));
create policy article_variant_groups_insert_authorized
  on public.article_variant_groups for insert to authenticated
  with check (public.can_manage_catalog_article_scope(article_id, property_id));
create policy article_variant_groups_update_authorized
  on public.article_variant_groups for update to authenticated
  using (public.can_manage_catalog_article_scope(article_id, property_id))
  with check (public.can_manage_catalog_article_scope(article_id, property_id));
create policy article_variant_groups_delete_authorized
  on public.article_variant_groups for delete to authenticated
  using (public.can_manage_catalog_article_scope(article_id, property_id));

create policy article_variants_select_accessible
  on public.article_variants for select to authenticated
  using (public.can_access_variant_group(group_id));
create policy article_variants_insert_authorized
  on public.article_variants for insert to authenticated
  with check (public.can_manage_variant_group(group_id));
create policy article_variants_update_authorized
  on public.article_variants for update to authenticated
  using (public.can_manage_variant_group(group_id))
  with check (public.can_manage_variant_group(group_id));
create policy article_variants_delete_authorized
  on public.article_variants for delete to authenticated
  using (public.can_manage_variant_group(group_id));

create policy article_addon_groups_select_accessible
  on public.article_addon_groups for select to authenticated
  using (public.can_access_catalog_article_scope(article_id, property_id));
create policy article_addon_groups_insert_authorized
  on public.article_addon_groups for insert to authenticated
  with check (public.can_manage_catalog_article_scope(article_id, property_id));
create policy article_addon_groups_update_authorized
  on public.article_addon_groups for update to authenticated
  using (public.can_manage_catalog_article_scope(article_id, property_id))
  with check (public.can_manage_catalog_article_scope(article_id, property_id));
create policy article_addon_groups_delete_authorized
  on public.article_addon_groups for delete to authenticated
  using (public.can_manage_catalog_article_scope(article_id, property_id));

create policy article_addons_select_accessible
  on public.article_addons for select to authenticated
  using (public.can_access_addon_group(group_id));
create policy article_addons_insert_authorized
  on public.article_addons for insert to authenticated
  with check (public.can_manage_addon_group(group_id));
create policy article_addons_update_authorized
  on public.article_addons for update to authenticated
  using (public.can_manage_addon_group(group_id))
  with check (public.can_manage_addon_group(group_id));
create policy article_addons_delete_authorized
  on public.article_addons for delete to authenticated
  using (public.can_manage_addon_group(group_id));

-- ---------------------------------------------------------------------------
-- Privilegios
-- ---------------------------------------------------------------------------

revoke all on public.catalog_categories, public.catalog_availability_history,
  public.article_variant_groups, public.article_variants,
  public.article_addon_groups, public.article_addons
  from public, anon;

grant select, insert, update, delete on public.catalog_categories to authenticated;
grant select, insert, update, delete on public.article_variant_groups to authenticated;
grant select, insert, update, delete on public.article_variants to authenticated;
grant select, insert, update, delete on public.article_addon_groups to authenticated;
grant select, insert, update, delete on public.article_addons to authenticated;
-- Historial append-only: lectura filtrada por RLS, sin DML directo.
grant select on public.catalog_availability_history to authenticated;

grant select on public.catalog_categories to service_role;
grant select on public.catalog_availability_history to service_role;
grant select on public.article_variant_groups to service_role;
grant select on public.article_variants to service_role;
grant select on public.article_addon_groups to service_role;
grant select on public.article_addons to service_role;

-- Funciones nuevas de public
revoke all on function public.resolve_property_categories(uuid, text) from public, anon;
revoke all on function public.resolve_article_options(uuid, uuid) from public, anon;
revoke all on function public.resolve_property_catalog_full(uuid, text) from public, anon;
revoke all on function public.can_access_catalog_article_scope(uuid, uuid) from public, anon;
revoke all on function public.can_manage_catalog_article_scope(uuid, uuid) from public, anon;
revoke all on function public.can_access_variant_group(uuid) from public, anon;
revoke all on function public.can_manage_variant_group(uuid) from public, anon;
revoke all on function public.can_access_addon_group(uuid) from public, anon;
revoke all on function public.can_manage_addon_group(uuid) from public, anon;
revoke all on function public.can_access_availability_history(uuid, uuid) from public, anon;
revoke all on function public.can_manage_catalog_image_path(text) from public, anon;
revoke all on function public.save_catalog_article_customization(
  uuid, uuid, text, text, text, text, text, integer, boolean, boolean,
  text, timestamptz, jsonb, integer, integer, text, numeric, uuid, integer,
  text, jsonb, jsonb, jsonb
) from public, anon;
revoke all on function public.set_catalog_article_availability(uuid, uuid, boolean, text, timestamptz) from public, anon;
revoke all on function public.save_article_option_groups(uuid, uuid, jsonb, jsonb) from public, anon;
revoke all on function public.assert_article_selection_valid(uuid, uuid, uuid[], uuid[]) from public, anon;

grant execute on function public.resolve_property_categories(uuid, text) to authenticated;
grant execute on function public.resolve_article_options(uuid, uuid) to authenticated;
grant execute on function public.resolve_property_catalog_full(uuid, text) to authenticated;
grant execute on function public.can_access_catalog_article_scope(uuid, uuid) to authenticated;
grant execute on function public.can_manage_catalog_article_scope(uuid, uuid) to authenticated;
grant execute on function public.can_access_variant_group(uuid) to authenticated;
grant execute on function public.can_manage_variant_group(uuid) to authenticated;
grant execute on function public.can_access_addon_group(uuid) to authenticated;
grant execute on function public.can_manage_addon_group(uuid) to authenticated;
grant execute on function public.can_access_availability_history(uuid, uuid) to authenticated;
grant execute on function public.can_manage_catalog_image_path(text) to authenticated;
grant execute on function public.save_catalog_article_customization(
  uuid, uuid, text, text, text, text, text, integer, boolean, boolean,
  text, timestamptz, jsonb, integer, integer, text, numeric, uuid, integer,
  text, jsonb, jsonb, jsonb
) to authenticated;
grant execute on function public.set_catalog_article_availability(uuid, uuid, boolean, text, timestamptz) to authenticated;
grant execute on function public.save_article_option_groups(uuid, uuid, jsonb, jsonb) to authenticated;
grant execute on function public.assert_article_selection_valid(uuid, uuid, uuid[], uuid[]) to authenticated;

grant execute on function public.resolve_property_categories(uuid, text) to service_role;
grant execute on function public.resolve_article_options(uuid, uuid) to service_role;
grant execute on function public.resolve_property_catalog_full(uuid, text) to service_role;
grant execute on function public.can_access_catalog_article_scope(uuid, uuid) to service_role;
grant execute on function public.can_manage_catalog_article_scope(uuid, uuid) to service_role;
grant execute on function public.can_access_variant_group(uuid) to service_role;
grant execute on function public.can_manage_variant_group(uuid) to service_role;
grant execute on function public.can_access_addon_group(uuid) to service_role;
grant execute on function public.can_manage_addon_group(uuid) to service_role;
grant execute on function public.can_access_availability_history(uuid, uuid) to service_role;
grant execute on function public.can_manage_catalog_image_path(text) to service_role;
grant execute on function public.save_catalog_article_customization(
  uuid, uuid, text, text, text, text, text, integer, boolean, boolean,
  text, timestamptz, jsonb, integer, integer, text, numeric, uuid, integer,
  text, jsonb, jsonb, jsonb
) to service_role;
grant execute on function public.set_catalog_article_availability(uuid, uuid, boolean, text, timestamptz) to service_role;
grant execute on function public.save_article_option_groups(uuid, uuid, jsonb, jsonb) to service_role;
grant execute on function public.assert_article_selection_valid(uuid, uuid, uuid[], uuid[]) to service_role;

-- Funciones internas nuevas de app
revoke all on function app.is_valid_i18n_map(jsonb, integer) from public, anon;
grant execute on function app.is_valid_i18n_map(jsonb, integer) to authenticated, service_role;
revoke all on function app.enforce_article_catalog_rules() from public, anon;
grant execute on function app.enforce_article_catalog_rules() to authenticated, service_role;
revoke all on function app.enforce_article_option_group_rules() from public, anon;
grant execute on function app.enforce_article_option_group_rules() to authenticated, service_role;
revoke all on function app.log_catalog_availability_change() from public, anon, authenticated;
grant execute on function app.log_catalog_availability_change() to service_role;

-- ---------------------------------------------------------------------------
-- Imágenes de catálogo en Supabase Storage (bucket + políticas por tenant)
-- Ruta: org/{org_id}/property/{property_id|shared}/department/{dept_key}/...
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'catalog-images',
  'catalog-images',
  true,
  2097152,
  array['image/jpeg', 'image/png', 'image/webp', 'image/avif']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create policy catalog_images_select_public
  on storage.objects for select
  using (bucket_id = 'catalog-images');

create policy catalog_images_insert_authorized
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'catalog-images'
    and public.can_manage_catalog_image_path(name)
  );

create policy catalog_images_update_authorized
  on storage.objects for update to authenticated
  using (
    bucket_id = 'catalog-images'
    and public.can_manage_catalog_image_path(name)
  )
  with check (
    bucket_id = 'catalog-images'
    and public.can_manage_catalog_image_path(name)
  );

create policy catalog_images_delete_authorized
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'catalog-images'
    and public.can_manage_catalog_image_path(name)
  );

comment on table public.catalog_categories is
  'Categorías de catálogo (organización/propiedad). RLS activa (Ficha 05) por ámbito de catálogo.';
comment on table public.article_variant_groups is
  'Grupos de variantes configurables por organización o propiedad. RLS activa (Ficha 05).';
comment on table public.article_addon_groups is
  'Grupos de addons configurables por organización o propiedad. RLS activa (Ficha 05).';
comment on table public.catalog_availability_history is
  'Historial append-only de disponibilidad. Solo SELECT filtrado por RLS; escritura vía trigger interno.';
