-- ============================================================================
-- Ficha 05 · Pruebas 09: dominio de catálogos, herencia, precios, variantes,
-- addons, disponibilidad, imágenes y matriz de seguridad RLS/RPC.
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select no_plan();

-- ---------------------------------------------------------------------------
-- Fixture aislado (se revierte con rollback)
-- ---------------------------------------------------------------------------
insert into auth.users (id, email) values
  ('91700000-0000-4000-8000-000000000001', 'f05-owner@test.local'),
  ('91700000-0000-4000-8000-000000000002', 'f05-orga-admin@test.local'),
  ('91700000-0000-4000-8000-000000000003', 'f05-orgb-admin@test.local'),
  ('91700000-0000-4000-8000-000000000004', 'f05-ops-a1@test.local'),
  ('91700000-0000-4000-8000-000000000005', 'f05-dept-gov-a1@test.local'),
  ('91700000-0000-4000-8000-000000000006', 'f05-operator-gov-a1@test.local'),
  ('91700000-0000-4000-8000-000000000007', 'f05-nomember@test.local');

insert into public.organizations (id, name, slug) values
  ('91000000-0000-4000-8000-000000000001', 'Org F05 A', 'org-f05-a'),
  ('91000000-0000-4000-8000-000000000002', 'Org F05 B', 'org-f05-b');

insert into public.properties (id, organization_id, name, slug) values
  ('91100000-0000-4000-8000-000000000001', '91000000-0000-4000-8000-000000000001', 'Hotel F05 A1', 'hotel-f05-a1'),
  ('91100000-0000-4000-8000-000000000002', '91000000-0000-4000-8000-000000000001', 'Hotel F05 A2', 'hotel-f05-a2'),
  ('91100000-0000-4000-8000-000000000003', '91000000-0000-4000-8000-000000000002', 'Hotel F05 B1', 'hotel-f05-b1');

insert into public.property_departments (
  id, organization_id, property_id, department_id, display_name, sort_order
) values
  ('91200000-0000-4000-8000-000000000001', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'Governança A1', 1),
  ('91200000-0000-4000-8000-000000000002', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000002', 'Manutenção A1', 2),
  ('91200000-0000-4000-8000-000000000003', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'Room Service A1', 3),
  ('91200000-0000-4000-8000-000000000004', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001', 'Governança A2', 1),
  ('91200000-0000-4000-8000-000000000005', '91000000-0000-4000-8000-000000000002', '91100000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001', 'Governança B1', 1);

select public.platform_assign_owner('91700000-0000-4000-8000-000000000001', 'fixture F05');

insert into public.organization_memberships (organization_id, user_id) values
  ('91000000-0000-4000-8000-000000000001', '91700000-0000-4000-8000-000000000002'),
  ('91000000-0000-4000-8000-000000000002', '91700000-0000-4000-8000-000000000003'),
  ('91000000-0000-4000-8000-000000000001', '91700000-0000-4000-8000-000000000004'),
  ('91000000-0000-4000-8000-000000000001', '91700000-0000-4000-8000-000000000005'),
  ('91000000-0000-4000-8000-000000000001', '91700000-0000-4000-8000-000000000006');

insert into public.property_memberships (organization_id, property_id, user_id) values
  ('91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', '91700000-0000-4000-8000-000000000004'),
  ('91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', '91700000-0000-4000-8000-000000000005'),
  ('91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', '91700000-0000-4000-8000-000000000006'),
  ('91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000002', '91700000-0000-4000-8000-000000000006');

insert into public.role_assignments (
  user_id, role_key, scope_type, organization_id, property_id, property_department_id,
  can_manage_operators, can_change_priority, granted_by
) values
  ('91700000-0000-4000-8000-000000000002', 'organization_admin', 'organization', '91000000-0000-4000-8000-000000000001', null, null, false, false, '91700000-0000-4000-8000-000000000001'),
  ('91700000-0000-4000-8000-000000000003', 'organization_admin', 'organization', '91000000-0000-4000-8000-000000000002', null, null, false, false, '91700000-0000-4000-8000-000000000001'),
  ('91700000-0000-4000-8000-000000000004', 'operations_admin', 'property', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', null, false, false, '91700000-0000-4000-8000-000000000001'),
  ('91700000-0000-4000-8000-000000000005', 'department_admin', 'department', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', '91200000-0000-4000-8000-000000000001', false, false, '91700000-0000-4000-8000-000000000001'),
  ('91700000-0000-4000-8000-000000000006', 'operator', 'department', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', '91200000-0000-4000-8000-000000000002', false, false, '91700000-0000-4000-8000-000000000001'),
  ('91700000-0000-4000-8000-000000000006', 'operator', 'department', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000002', '91200000-0000-4000-8000-000000000004', false, false, '91700000-0000-4000-8000-000000000001');

-- Catálogos: organización y propiedad por ámbito
insert into public.catalogs (id, organization_id, property_id, department_id, name) values
  ('91500000-0000-4000-8000-000000000001', '91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'Plantilla Governança F05 A'),
  ('91500000-0000-4000-8000-000000000002', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'Governança local F05 A1'),
  ('91500000-0000-4000-8000-000000000003', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000001', 'Governança local F05 A2'),
  ('91500000-0000-4000-8000-000000000004', '91000000-0000-4000-8000-000000000002', null, 'b0000000-0000-4000-8000-000000000001', 'Plantilla Governança F05 B'),
  ('91500000-0000-4000-8000-000000000005', '91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'Plantilla Room Service F05 A'),
  ('91500000-0000-4000-8000-000000000006', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'Room Service local F05 A1'),
  ('91500000-0000-4000-8000-000000000007', '91000000-0000-4000-8000-000000000002', '91100000-0000-4000-8000-000000000003', 'b0000000-0000-4000-8000-000000000001', 'Governança local F05 B1');

insert into public.catalog_categories (
  id, organization_id, property_id, department_id, key, internal_name, name
) values
  ('91600000-0000-4000-8000-000000000001', '91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'mains', 'Principais', 'Pratos principais'),
  ('91600000-0000-4000-8000-000000000002', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'mains', 'Principais locais', 'Pratos da casa'),
  ('91600000-0000-4000-8000-000000000003', '91000000-0000-4000-8000-000000000002', null, 'b0000000-0000-4000-8000-000000000001', 'extras_b', 'Extras B', 'Extras B');

insert into public.articles (
  id, organization_id, property_id, department_id, key, name, guest_name,
  name_translations, price_amount, min_quantity, max_quantity, unit, sort_order, is_active
) values
  ('91510000-0000-4000-8000-000000000001', '91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'f05_towels', 'Toalhas F05', 'Toalhas extras F05', '{"pt-BR":"Toalhas extras F05","es":"Toallas extra F05","en":"Extra towels F05"}'::jsonb, null, 1, 5, 'unit', 1, true),
  ('91510000-0000-4000-8000-000000000002', '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'f05_local_robes', 'Roupões F05', 'Roupões F05', '{"pt-BR":"Roupões F05","es":"Albornoces F05","en":"Robes F05"}'::jsonb, null, 1, 2, 'unit', 2, true),
  ('91510000-0000-4000-8000-000000000003', '91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'f05_dish', 'Prato F05', 'Prato F05', '{"pt-BR":"Prato F05","es":"Plato F05","en":"Dish F05"}'::jsonb, 12.50, 1, 3, 'serving', 1, true),
  ('91510000-0000-4000-8000-000000000004', '91000000-0000-4000-8000-000000000002', null, 'b0000000-0000-4000-8000-000000000001', 'f05_b_towels', 'Toalhas B', 'Toalhas B', '{"pt-BR":"Toalhas B","es":"Toallas B","en":"Towels B"}'::jsonb, null, 1, 2, 'unit', 1, true),
  ('91510000-0000-4000-8000-000000000005', '91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'f05_towels_2', 'Toalhas F05 2', null, '{}'::jsonb, null, 1, 2, 'unit', 2, true);

update public.articles set category_id = '91600000-0000-4000-8000-000000000001'
 where id = '91510000-0000-4000-8000-000000000003';

insert into public.catalog_articles (catalog_id, article_id) values
  ('91500000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000001'),
  ('91500000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000005'),
  ('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000002'),
  ('91500000-0000-4000-8000-000000000004', '91510000-0000-4000-8000-000000000004'),
  ('91500000-0000-4000-8000-000000000005', '91510000-0000-4000-8000-000000000003'),
  ('91500000-0000-4000-8000-000000000006', '91510000-0000-4000-8000-000000000003');

-- ---------------------------------------------------------------------------
-- 1) Modelo de datos y restricciones
-- ---------------------------------------------------------------------------
select is(
  (select currency from public.properties where id = '91100000-0000-4000-8000-000000000001'),
  'BRL',
  'las propiedades nuevas usan BRL como moneda por defecto'
);

select throws_ok($$
  insert into public.properties (id, organization_id, name, slug, currency)
  values ('91100000-0000-4000-8000-000000000099', '91000000-0000-4000-8000-000000000001', 'Moneda inválida', 'moneda-invalida', 'real')
$$, '23514', null, 'la moneda debe ser un código ISO-4217 de tres letras');

select is(
  (select price_amount::text from public.articles where id = '91510000-0000-4000-8000-000000000003'),
  '12.50',
  'el precio se almacena como numeric(12,2) exacto'
);

select throws_ok($$
  insert into public.articles (organization_id, property_id, department_id, key, name, unit)
  values ('91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'bad_unit', 'Unidad inválida', 'litro')
$$, '23514', null, 'solo se aceptan unidades unit/serving/bottle/person/kit');

select throws_ok($$
  insert into public.articles (organization_id, property_id, department_id, key, name, price_amount)
  values ('91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'bad_price', 'Precio inválido', -1)
$$, '23514', null, 'los precios negativos se rechazan');

select throws_ok($$
  insert into public.articles (organization_id, property_id, department_id, key, name, min_quantity, max_quantity)
  values ('91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'bad_qty', 'Cantidad inválida', 5, 2)
$$, '23514', null, 'max_quantity no puede ser menor que min_quantity');

select throws_ok($$
  insert into public.articles (organization_id, property_id, department_id, key, name, name_translations)
  values ('91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'bad_i18n', 'Idioma inválido', '{"fr":"Francês"}'::jsonb)
$$, '23514', null, 'las traducciones solo admiten pt-BR, es y en');

select throws_ok($$
  insert into public.articles (organization_id, property_id, department_id, key, name, image_url)
  values ('91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'bad_image', 'Imagen base64', 'data:image/png;base64,AAAA')
$$, '23514', null, 'las columnas de imagen rechazan data URIs (nunca Base64 en PostgreSQL)');

select throws_ok($$
  insert into public.catalog_categories (organization_id, property_id, department_id, key, internal_name, name)
  values ('91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'mains', 'Duplicada', 'Duplicada')
$$, '23505', null, 'no se repite la clave de categoría dentro del mismo ámbito y departamento');

select throws_ok($$
  insert into public.articles (organization_id, property_id, department_id, key, name, category_id)
  values ('91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'cross_cat', 'Categoría ajena', '91600000-0000-4000-8000-000000000001')
$$, '23514', null, 'un artículo no puede usar una categoría de otro departamento');

select throws_ok($$
  insert into public.catalog_categories (organization_id, property_id, department_id, key, internal_name, name, image_url)
  values ('91000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'base64_cat', 'Base64', 'Base64', 'data:image/png;base64,AAAA')
$$, '23514', null, 'las categorías rechazan data URIs en image_url');

select is(
  (select scope from public.catalogs where id = '91500000-0000-4000-8000-000000000001'),
  'organization',
  'el catálogo de organización deriva scope=organization'
);

select is(
  (select scope from public.catalogs where id = '91500000-0000-4000-8000-000000000002'),
  'property',
  'el catálogo de propiedad deriva scope=property'
);

select throws_ok($$
  insert into public.article_variant_groups (organization_id, property_id, article_id, key, name, is_required, min_selections, max_selections)
  values ('91000000-0000-4000-8000-000000000001', null, '91510000-0000-4000-8000-000000000003', 'bad_group', 'Grupo inválido', true, 0, 1)
$$, '23514', null, 'un grupo obligatorio exige min_selections >= 1');

select throws_ok($$
  insert into public.article_addon_groups (organization_id, property_id, article_id, key, name, min_selections, max_selections)
  values ('91000000-0000-4000-8000-000000000001', null, '91510000-0000-4000-8000-000000000004', 'cross_group', 'Ajeno', 0, 1)
$$, '23514', null, 'un grupo de opciones no puede apuntar a un artículo de otra organización');

select throws_ok($$
  insert into public.article_variant_groups (organization_id, property_id, article_id, key, name)
  values ('91000000-0000-4000-8000-000000000001', null, '91510000-0000-4000-8000-000000000002', 'size_local_only', 'Tamanho local')
$$, '23514', null, 'un grupo de organización no puede apuntar a un artículo propio de una propiedad');

-- Grupos de variantes/addons de prueba para límites / selección
insert into public.article_variant_groups (id, organization_id, property_id, article_id, key, name, is_required, min_selections, max_selections, sort_order)
values
  ('91800000-0000-4000-8000-000000000001', '91000000-0000-4000-8000-000000000001', null, '91510000-0000-4000-8000-000000000003', 'f05_size', 'Tamanho F05', true, 1, 1, 1);

insert into public.article_addon_groups (id, organization_id, property_id, article_id, key, name, is_required, min_selections, max_selections, sort_order)
values
  ('91800000-0000-4000-8000-000000000002', '91000000-0000-4000-8000-000000000001', null, '91510000-0000-4000-8000-000000000003', 'f05_extras', 'Adicionais F05', false, 0, 2, 2);

insert into public.article_variants (id, group_id, key, name, price_adjustment, is_available, sort_order) values
  ('91810000-0000-4000-8000-000000000001', '91800000-0000-4000-8000-000000000001', 'small', 'Pequeno F05', 0, true, 1),
  ('91810000-0000-4000-8000-000000000002', '91800000-0000-4000-8000-000000000001', 'large', 'Grande F05', 5.25, true, 2),
  ('91810000-0000-4000-8000-000000000003', '91800000-0000-4000-8000-000000000001', 'unavailable', 'Agotado F05', 1, false, 3);

insert into public.article_addons (id, group_id, key, name, price_amount, is_available, sort_order) values
  ('91820000-0000-4000-8000-000000000001', '91800000-0000-4000-8000-000000000002', 'cheese', 'Queijo F05', 3.00, true, 1),
  ('91820000-0000-4000-8000-000000000002', '91800000-0000-4000-8000-000000000002', 'ham', 'Presunto F05', 4.00, true, 2),
  ('91820000-0000-4000-8000-000000000003', '91800000-0000-4000-8000-000000000002', 'egg', 'Ovo F05', 2.00, true, 3);

select throws_ok($$
  insert into public.article_variants (group_id, key, name, price_adjustment)
  values ('91800000-0000-4000-8000-000000000001', 'small', 'Duplicado F05', 0)
$$, '23505', null, 'no se repite la clave de variante en un grupo');

select throws_ok($$
  insert into public.article_variants (group_id, key, name, price_adjustment)
  values ('91800000-0000-4000-8000-000000000001', 'huge', 'Precio inválido F05', 99999999.99)
$$, '23514', null, 'el ajuste de precio de la variante respeta el rango decimal');

select throws_ok($$
  insert into public.article_addons (group_id, key, name, price_amount)
  values ('91800000-0000-4000-8000-000000000002', 'bad_addon', 'Addon inválido', -0.01)
$$, '23514', null, 'el precio adicional de un addon no puede ser negativo');

-- ---------------------------------------------------------------------------
-- 2) Seed F05: herencia, personalización y plantilla intacta
-- ---------------------------------------------------------------------------
select is(
  (select count(*)::int from public.resolve_property_catalog('a1000000-0000-4000-8000-000000000001', null)),
  28,
  'seed: resolver legado F02 devuelve los 28 artículos activos de la propiedad demo'
);

select is(
  (
    select origin || '|' || is_active::text || '|' || is_available::text
    from public.resolve_property_catalog_admin('a1000000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'ironing_board'
  ),
  'property_disabled|false|false',
  'seed: ironing_board está deshabilitado localmente en la propiedad demo'
);

select is(
  (
    select origin || '|' || guest_name || '|' || is_customized::text
    from public.resolve_property_catalog_admin('a1000000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'amenities_kit'
  ),
  'property_customized|Kit de amenities Aurora|true',
  'seed: amenities_kit está personalizado por la propiedad demo'
);

select is(
  (
    select origin || '|' || is_property_owned::text
    from public.resolve_property_catalog_admin('a1000000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'slippers'
  ),
  'property|true',
  'seed: slippers es un artículo propio de la propiedad demo'
);

select is(
  (
    select guest_name || '|' || is_active::text
    from public.resolve_organization_catalog_admin('a0000000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'ironing_board'
  ),
  'Tábua de passar|true',
  'seed: la plantilla de organización conserva ironing_board activo e intacto'
);

select is(
  (
    select guest_name
    from public.resolve_organization_catalog_admin('a0000000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'amenities_kit'
  ),
  'Kit de amenities',
  'seed: la personalización de amenities_kit no alteró el nombre de la plantilla'
);

select is(
  (
    select is_available::text || '|' || unavailable_reason || '|' || price_amount::text
    from public.resolve_property_catalog_full('a1000000-0000-4000-8000-000000000001', 'room_service')
    where article_key = 'fruit_platter'
  ),
  'false|Sem frutas frescas hoje|24.00',
  'seed: fruit_platter está temporalmente no disponible sin perder su precio ni configuración'
);

select is(
  (
    select price_amount::text || '|' || currency || '|' || origin
    from public.resolve_property_catalog_full('a1000000-0000-4000-8000-000000000001', 'room_service')
    where article_key = 'orange_juice'
  ),
  '16.00|BRL|property_customized',
  'seed: orange_juice tiene precio local 16.00 BRL conservando origen personalizado'
);

select is(
  (
    select price_amount::text || '|' || is_available::text || '|' || origin
    from public.resolve_property_catalog_full('a1000000-0000-4000-8000-000000000001', 'room_service')
    where article_key = 'sparkling_water'
  ),
  '9.50|true|organization',
  'seed: sparkling_water hereda precio 9.50 de la plantilla'
);

select is(
  (
    select origin || '|' || article_name || '|' || is_active::text
    from public.resolve_property_catalog_full('a1000000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'ironing_board'
  ),
  null::text,
  'seed: el resolver efectivo de huésped excluye el artículo deshabilitado localmente'
);

select is(
  (
    select name
    from public.resolve_property_categories('a1000000-0000-4000-8000-000000000001', 'room_service')
    where category_key = 'drinks'
  ),
  'Bebidas geladas',
  'seed: la categoría drinks se resuelve con el override de la propiedad'
);

select is(
  (
    select name
    from public.resolve_property_categories_admin('a1000000-0000-4000-8000-000000000001', 'room_service')
    where key = 'drinks'
  ),
  'Bebidas geladas',
  'seed: la categoría local de propiedad se muestra también en el resolver de administración'
);

select is(
  (
    select jsonb_array_length(opts->'variant_groups')::text
           || '|' || jsonb_array_length(opts->'addon_groups')::text
    from (
      select public.resolve_article_options(
        '00000000-0000-0000-0000-000000000000',
        'f3000000-0000-4000-8000-000000000302'
      ) as opts
    ) s
  ),
  '1|1',
  'seed: el sándwich tiene un grupo de variantes y un grupo de complementos'
);

select ok(
  exists (
    select 1 from public.resolve_property_catalog_full('a1000000-0000-4000-8000-000000000000', null)
  ) is false,
  'el resolver devuelve vacío para una propiedad inexistente'
);

-- ---------------------------------------------------------------------------
-- 3) Herencia aislada, customización y deshabilitado local (fixture)
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select lives_ok($$
  select public.save_catalog_article_customization(
    '91500000-0000-4000-8000-000000000002',
    '91510000-0000-4000-8000-000000000001',
    'Toalhas locais A1',
    'Toalhas extras A1',
    'Descrição local A1',
    null,
    null,
    7,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    3.25,
    null,
    null,
    null,
    '{"pt-BR":"Toalhas locais A1"}'::jsonb,
    '{"pt-BR":"Toalhas extras A1","es":"Toallas A1","en":"Towels A1"}'::jsonb,
    null
  )
$$, 'operations_admin A1 personaliza un artículo heredado en su catálogo local');
select lives_ok($$
  select public.set_catalog_article_active(
    '91500000-0000-4000-8000-000000000002',
    '91510000-0000-4000-8000-000000000001',
    false
  )
$$, 'operations_admin A1 desactiva localmente un artículo heredado');
select lives_ok($$
  select public.set_catalog_article_sort_order(
    '91500000-0000-4000-8000-000000000002',
    '91510000-0000-4000-8000-000000000001',
    42
  )
$$, 'operations_admin A1 ordena un artículo heredado mediante override local');
reset role;

select is(
  (
    select name || '|' || is_active::text || '|' || sort_order::text
    from public.articles where id = '91510000-0000-4000-8000-000000000001'
  ),
  'Toalhas F05|true|1',
  'personalizar/desactivar/ordenar en A1 no toca el artículo de la plantilla de organización'
);

select is(
  (
    select guest_name || '|' || price_amount::text || '|' || origin || '|' || is_active::text || '|' || sort_order::text
    from public.resolve_property_catalog_admin('91100000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'f05_towels'
  ),
  'Toalhas extras A1|3.25|property_disabled|false|42',
  'el catálogo administrable de A1 refleja la personalización local y el deshabilitado'
);

select is(
  (
    select count(*)::int
    from public.resolve_property_catalog_admin('91100000-0000-4000-8000-000000000002', 'governance')
    where article_key = 'f05_local_robes'
  ),
  0,
  'la propiedad A2 no hereda automáticamente el artículo propio de la propiedad A1'
);

select is(
  (
    select article_name || '|' || is_active::text
    from public.resolve_organization_catalog_admin('91000000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'f05_towels'
  ),
  'Toalhas F05|true',
  'la plantilla de organización sigue activa y sin cambios tras la personalización de A1'
);

-- A2 sí hereda la plantilla de organización
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000003","role":"authenticated"}', true);
set local role authenticated;
select is(
  (select count(*)::int from public.resolve_property_catalog_admin('91100000-0000-4000-8000-000000000001', 'governance')),
  0,
  'organization_admin B no obtiene filas del catálogo administrable de Org A'
);
reset role;

select is(
  (
    select origin || '|' || guest_name
    from public.resolve_property_catalog_admin('91100000-0000-4000-8000-000000000002', 'governance')
    where article_key = 'f05_towels'
  ),
  'organization|Toalhas extras F05',
  'la propiedad A2 conserva el artículo heredado original de la organización'
);

-- ---------------------------------------------------------------------------
-- 4) Disponibilidad: activo vs disponible, historial y alcance
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000005","role":"authenticated"}', true);
set local role authenticated;
select lives_ok($$
  select public.set_catalog_article_availability(
    '91500000-0000-4000-8000-000000000002',
    '91510000-0000-4000-8000-000000000005',
    false,
    'Sin stock temporal',
    now() + interval '2 hours'
  )
$$, 'department_admin de Governança marca indisponibilidad temporal en su departamento');
reset role;

select is(
  (
    select is_available::text || '|' || unavailable_reason
    from public.resolve_property_catalog_full('91100000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'f05_towels_2'
  ),
  'false|Sin stock temporal',
  'la indisponibilidad local se refleja en el resolver efectivo sin desactivar el artículo'
);

select is(
  (
    select origin || '|' || is_active::text || '|' || is_available::text
    from public.resolve_property_catalog_admin('91100000-0000-4000-8000-000000000001', 'governance')
    where article_key = 'f05_towels_2'
  ),
  'property_customized|true|false',
  'el artículo mantiene su estado activo/configuración y se distingue de disponible'
);

select ok(
  (
    select count(*) >= 1
    from public.catalog_availability_history
    where article_id = '91510000-0000-4000-8000-000000000005'
      and property_id = '91100000-0000-4000-8000-000000000001'
      and is_available = false
      and reason = 'Sin stock temporal'
  ),
  'cada cambio de disponibilidad deja una fila en el historial append-only'
);

select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000001","role":"authenticated"}', true);
set local role authenticated;
select lives_ok($$
  select public.set_catalog_article_availability(
    '91500000-0000-4000-8000-000000000002',
    '91510000-0000-4000-8000-000000000005',
    true
  )
$$, 'platform_owner puede reactivar la disponibilidad local');
reset role;

select is(
  (
    select is_available_override
    from public.catalog_articles
    where catalog_id = '91500000-0000-4000-8000-000000000002'
      and article_id = '91510000-0000-4000-8000-000000000005'
  ),
  true,
  'reactivar disponibilidad conserva la fila local y el historial previo'
);

select ok(
  (
    select count(*) = 2
    from public.catalog_availability_history
    where article_id = '91510000-0000-4000-8000-000000000005'
      and property_id = '91100000-0000-4000-8000-000000000001'
  ),
  'reactivar añade una segunda fila al historial sin borrar la anterior'
);

select ok(
  not has_table_privilege('authenticated', 'public.catalog_availability_history', 'INSERT')
  and not has_table_privilege('authenticated', 'public.catalog_availability_history', 'UPDATE')
  and not has_table_privilege('authenticated', 'public.catalog_availability_history', 'DELETE'),
  'authenticated no puede mutar directamente el historial de disponibilidad'
);

select ok(
  has_table_privilege('authenticated', 'public.catalog_categories', 'INSERT')
  and has_table_privilege('authenticated', 'public.article_variants', 'INSERT')
  and has_table_privilege('authenticated', 'public.article_addons', 'INSERT'),
  'authenticated puede operar categorías/variantes/addons bajo RLS'
);

-- ---------------------------------------------------------------------------
-- 5) Variantes y complementos: RPC, resolución y validación de límites
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select lives_ok($$
  select public.save_article_option_groups(
    '91510000-0000-4000-8000-000000000003',
    '91100000-0000-4000-8000-000000000001',
    '[{"key":"f05_size","name":"Tamanho A1","is_required":true,"min_selections":1,"max_selections":1,"sort_order":1,"options":[{"key":"small","name":"Pequeno A1","price_adjustment":0,"is_available":true},{"key":"large","name":"Grande A1","price_adjustment":7.5,"is_available":true}]}]'::jsonb,
    '[{"key":"f05_extras","name":"Adicionais A1","is_required":false,"min_selections":0,"max_selections":2,"sort_order":1,"options":[{"key":"cheese","name":"Queijo A1","price_amount":3.5},{"key":"ham","name":"Presunto A1","price_amount":4.5},{"key":"egg","name":"Ovo A1","price_amount":2.5}]}]'::jsonb
  )
$$, 'operations_admin A1 guarda variantes y addons propios para un producto de su propiedad');
select throws_ok($$
  select public.save_article_option_groups(
    '91510000-0000-4000-8000-000000000003',
    '91100000-0000-4000-8000-000000000001',
    '[{"key":"dup","name":"Uno","min_selections":0,"max_selections":1,"options":[]},{"key":"dup","name":"Dos","min_selections":0,"max_selections":1,"options":[]}]'::jsonb,
    '[]'::jsonb
  )
$$, '22023', null, 'el RPC rechaza claves de grupo duplicadas');
select throws_ok($$
  select public.save_article_option_groups(
    '91510000-0000-4000-8000-000000000003',
    '91100000-0000-4000-8000-000000000001',
    '[{"key":"bad_req","name":"Obligatorio","is_required":true,"min_selections":0,"max_selections":1,"options":[{"key":"a","name":"A"}]}]'::jsonb,
    '[]'::jsonb
  )
$$, '22023', null, 'el RPC rechaza grupo obligatorio con min_selections 0');
select throws_ok($$
  select public.save_article_option_groups(
    '91510000-0000-4000-8000-000000000003',
    '91100000-0000-4000-8000-000000000001',
    '[{"key":"too_many","name":"Excede","min_selections":0,"max_selections":3,"options":[{"key":"a","name":"A"},{"key":"b","name":"B"}]}]'::jsonb,
    '[]'::jsonb
  )
$$, '22023', null, 'el RPC rechaza max_selections mayor que el número de opciones');
select throws_ok($$
  select public.save_article_option_groups(
    '91510000-0000-4000-8000-000000000003',
    '91100000-0000-4000-8000-000000000001',
    '[]'::jsonb,
    '[{"key":"bad_addon","name":"Addon","min_selections":0,"max_selections":1,"options":[{"key":"x","name":"X","price_amount":-2}]}]'::jsonb
  )
$$, '22023', null, 'el RPC rechaza precio adicional negativo en addons');
reset role;

select is(
  (
    select jsonb_array_length(opts->'variant_groups')::text
           || '|' || (opts->'variant_groups'->0->>'name')
    from (
      select public.resolve_article_options(
        '91100000-0000-4000-8000-000000000001',
        '91510000-0000-4000-8000-000000000003'
      ) as opts
    ) s
  ),
  '1|Tamanho A1',
  'el override local de variantes de A1 reemplaza al grupo de organización'
);

select is(
  (
    select jsonb_array_length(opts->'variant_groups')::text
           || '|' || (opts->'variant_groups'->0->>'name')
    from (
      select public.resolve_article_options(
        null,
        '91510000-0000-4000-8000-000000000003'
      ) as opts
    ) s
  ),
  '1|Tamanho F05',
  'el grupo de variantes de organización permanece intacto tras guardar el override de A1'
);

-- Selección válida / inválida (backend)
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select lives_ok($$
  select public.assert_article_selection_valid(
    '91100000-0000-4000-8000-000000000001',
    '91510000-0000-4000-8000-000000000003',
    (
      select array_agg((v.opt->>'id')::uuid)
      from (select public.resolve_article_options('91100000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000003') as opts) s,
           jsonb_array_elements(s.opts->'variant_groups'->0->'options') as v(opt)
      where v.opt->>'key' = 'small'
    ),
    array[
      (
        select (v.opt->>'id')::uuid
        from (select public.resolve_article_options('91100000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000003') as opts) s,
           jsonb_array_elements(s.opts->'addon_groups'->0->'options') as v(opt)
        where v.opt->>'key' = 'cheese'
      ),
      (
        select (v.opt->>'id')::uuid
        from (select public.resolve_article_options('91100000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000003') as opts) s,
           jsonb_array_elements(s.opts->'addon_groups'->0->'options') as v(opt)
        where v.opt->>'key' = 'ham'
      )
    ]::uuid[]
  )
$$, 'una selección válida de variante y dos addons respeta los límites');
select throws_ok($$
  select public.assert_article_selection_valid(
    '91100000-0000-4000-8000-000000000001',
    '91510000-0000-4000-8000-000000000003',
    array[]::uuid[],
    array[]::uuid[]
  )
$$, '22023', null, 'el backend rechaza una selección vacía cuando el grupo es obligatorio');
select throws_ok($$
  select public.assert_article_selection_valid(
    '91100000-0000-4000-8000-000000000001',
    '91510000-0000-4000-8000-000000000003',
    (
      select array_agg((v.opt->>'id')::uuid)
      from (select public.resolve_article_options('91100000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000003') as opts) s,
           jsonb_array_elements(s.opts->'variant_groups'->0->'options') as v(opt)
    ),
    array[]::uuid[]
  )
$$, '22023', null, 'el backend rechaza seleccionar dos variantes cuando el máximo es 1');
select throws_ok($$
  select public.assert_article_selection_valid(
    '91100000-0000-4000-8000-000000000001',
    '91510000-0000-4000-8000-000000000003',
    array['91810000-0000-4000-8000-000000000099'::uuid],
    array[]::uuid[]
  )
$$, '22023', null, 'el backend rechaza una variante que no pertenece al artículo');
select throws_ok($$
  select public.assert_article_selection_valid(
    '91100000-0000-4000-8000-000000000001',
    '91510000-0000-4000-8000-000000000003',
    (
      select array_agg((v.opt->>'id')::uuid)
      from (select public.resolve_article_options('91100000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000003') as opts) s,
           jsonb_array_elements(s.opts->'variant_groups'->0->'options') as v(opt)
      where v.opt->>'key' = 'small'
    ),
    (
      select array_agg((v.opt->>'id')::uuid)
      from (select public.resolve_article_options('91100000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000003') as opts) s,
           jsonb_array_elements(s.opts->'addon_groups'->0->'options') as v(opt)
    )
  )
$$, '22023', null, 'el backend rechaza seleccionar más addons que max_selections');
reset role;

-- Variante no disponible
update public.article_variants set is_available = false
 where id = '91810000-0000-4000-8000-000000000001';
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select lives_ok($$
  select public.assert_article_selection_valid(
    null,
    '91510000-0000-4000-8000-000000000003',
    array['91810000-0000-4000-8000-000000000002'::uuid],
    array[]::uuid[]
  )
$$, 'una selección con variante disponible sigue siendo válida');
reset role;

-- ---------------------------------------------------------------------------
-- 6) Seguridad RLS/RPC: organización, propiedad, departamento, operador
-- ---------------------------------------------------------------------------
-- operator de Governanza A1 (no gestiona catálogos)
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000006","role":"authenticated"}', true);
set local role authenticated;
select throws_ok($$
  select public.set_catalog_article_active('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000001', true)
$$, '42501', null, 'un operator no puede activar/desactivar artículos');
select throws_ok($$
  select public.set_catalog_article_sort_order('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000001', 1)
$$, '42501', null, 'un operator no puede reordenar artículos');
select throws_ok($$
  select public.set_catalog_article_availability('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000001', false)
$$, '42501', null, 'un operator no puede cambiar disponibilidad');
select throws_ok($$
  select public.save_catalog_article_customization('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000001', 'X')
$$, '42501', null, 'un operator no puede guardar personalizaciones');
select throws_ok($$
  insert into public.catalog_categories (organization_id, property_id, department_id, key, internal_name, name)
  values ('91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000002', 'operator_cat', 'Operator', 'Operator')
$$, '42501', null, 'RLS bloquea que un operator cree categorías en su departamento');
select is(
  (select count(*)::int from public.catalog_categories where organization_id = '91000000-0000-4000-8000-000000000001'),
  0,
  'el operator no ve categorías de un departamento al que no tiene acceso (Room Service)'
);
reset role;

-- department_admin de Governança no administra Room Service
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000005","role":"authenticated"}', true);
set local role authenticated;
select throws_ok($$
  select public.set_catalog_article_active('91500000-0000-4000-8000-000000000006', '91510000-0000-4000-8000-000000000003', false)
$$, '42501', null, 'department_admin de Governança no administra el catálogo de Room Service');
select throws_ok($$
  select public.save_catalog_article_customization('91500000-0000-4000-8000-000000000006', '91510000-0000-4000-8000-000000000003', 'X')
$$, '42501', null, 'department_admin no personaliza artículos de otro departamento');
reset role;

-- organization_admin A no puede escribir en catálogo de otra organización
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000002","role":"authenticated"}', true);
set local role authenticated;
select throws_ok($$
  select public.save_catalog_article_customization('91500000-0000-4000-8000-000000000007', '91510000-0000-4000-8000-000000000004', 'Hack Org B')
$$, '42501', null, 'organization_admin A no puede escribir en el catálogo de otra organización');
select is(
  (select count(*)::int from public.articles where organization_id = '91000000-0000-4000-8000-000000000002'),
  0,
  'RLS impide leer artículos de otra organización'
);
select throws_ok($$
  insert into public.catalog_categories (organization_id, property_id, department_id, key, internal_name, name)
  values ('91000000-0000-4000-8000-000000000002', null, 'b0000000-0000-4000-8000-000000000001', 'cross_org_cat', 'Cross', 'Cross')
$$, '42501', null, 'RLS bloquea insertar categorías en otra organización');
reset role;

select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000003","role":"authenticated"}', true);
set local role authenticated;
select throws_ok($$
  select public.set_catalog_article_active('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000001', false)
$$, '42501', null, 'organization_admin B no puede modificar catálogo de Org A');
select throws_ok($$
  select public.save_article_option_groups('91510000-0000-4000-8000-000000000003', '91100000-0000-4000-8000-000000000001', '[]'::jsonb, '[]'::jsonb)
$$, '42501', null, 'organization_admin B no puede guardar variantes/addons de un artículo de Org A');
reset role;

-- operations_admin A1 no puede tocar propiedad B ni artículos de B
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select throws_ok($$
  select public.set_catalog_article_active('91500000-0000-4000-8000-000000000004', '91510000-0000-4000-8000-000000000004', false)
$$, '42501', null, 'operations_admin A1 no puede modificar catálogo de Org B');
select throws_ok($$
  select public.set_catalog_article_active('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000004', false)
$$, '22023', null, 'el RPC rechaza un artículo de otra organización aunque se envíe un catálogo propio');
select throws_ok($$
  select public.save_catalog_article_customization('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000003', 'Producto local en catálogo de Governança')
$$, '22023', null, 'el RPC rechaza personalizar un artículo de otro departamento');
select throws_ok($$
  select public.save_catalog_article_customization('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000001', 'Toalhas', 'Toalhas', null, null, null, null, null, null, null, null, null, null, null, null, null, '91600000-0000-4000-8000-000000000003')
$$, '22023', null, 'el RPC rechaza categoría de override de otra organización');
select throws_ok($$
  select public.save_catalog_article_customization('91500000-0000-4000-8000-000000000001', '91510000-0000-4000-8000-000000000001', 'No aplica')
$$, '22023', null, 'los catálogos de organización no aceptan personalizaciones de propiedad');
select throws_ok($$
  insert into public.catalog_categories (organization_id, property_id, department_id, key, internal_name, name)
  values ('91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000002', 'b0000000-0000-4000-8000-000000000003', 'other_prop_cat', 'A2', 'A2')
$$, '42501', null, 'RLS bloquea crear categorías en la propiedad A2 no autorizada');
reset role;

-- usuario sin membresía no puede operar
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000007","role":"authenticated"}', true);
set local role authenticated;
select throws_ok($$
  select public.set_catalog_article_active('91500000-0000-4000-8000-000000000002', '91510000-0000-4000-8000-000000000001', false)
$$, '42501', null, 'un usuario sin membresía activa no puede operar catálogos');
select is(
  (select count(*)::int from public.catalogs),
  0,
  'un usuario sin membresía no ve catálogos por RLS'
);
reset role;

-- ---------------------------------------------------------------------------
-- 7) Categorías/productos por RLS y creación de producto local
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select lives_ok($$
  insert into public.catalog_categories (organization_id, property_id, department_id, key, internal_name, name, sort_order)
  values ('91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'f05_desserts', 'Sobremesas F05', 'Sobremesas F05', 9)
$$, 'operations_admin A1 crea una categoría local en su catálogo de Room Service');
select lives_ok($$
  insert into public.articles (
    organization_id, property_id, department_id, key, name, guest_name,
    item_type, unit, min_quantity, max_quantity, price_amount, category_id,
    prep_minutes, guest_info, is_active, sort_order
  ) values (
    '91000000-0000-4000-8000-000000000001', '91100000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003',
    'f05_local_dessert', 'Sobremesa F05', 'Sobremesa da casa F05',
    'service', 'serving', 1, 2, 19.90,
    (select id from public.catalog_categories where property_id = '91100000-0000-4000-8000-000000000001' and key = 'f05_desserts'),
    10, 'Contém lactose.', true, 8
  )
$$, 'operations_admin A1 crea un producto local con precio decimal y categoría local');
select lives_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '91500000-0000-4000-8000-000000000006',
    (select id from public.articles where key = 'f05_local_dessert' and property_id = '91100000-0000-4000-8000-000000000001')
  )
$$, 'operations_admin A1 vincula el producto local a su catálogo de propiedad');
reset role;

select is(
  (
    select price_amount::text || '|' || guest_name || '|' || c.name
    from public.resolve_property_catalog_full('91100000-0000-4000-8000-000000000001', 'room_service')
    join public.catalog_categories c on c.id = (
      select id from public.catalog_categories where property_id = '91100000-0000-4000-8000-000000000001' and key = 'f05_desserts'
    )
    where article_key = 'f05_local_dessert'
    limit 1
  ),
  '19.90|Sobremesa da casa F05|Sobremesas F05',
  'el producto local se resuelve con precio exacto, nombre de huésped y categoría local'
);

-- ---------------------------------------------------------------------------
-- 8) Imágenes: bucket, políticas y helper de rutas multi-tenant
-- ---------------------------------------------------------------------------
select is(
  (
    select count(*)::int from pg_policies
    where schemaname = 'storage' and tablename = 'objects'
      and policyname like 'catalog_images_%'
  ),
  4,
  'el bucket catalog-images tiene 4 políticas (SELECT público + INSERT/UPDATE/DELETE autorizados)'
);

select ok(
  exists (
    select 1 from storage.buckets
    where id = 'catalog-images' and public = true
      and 'image/webp' = any(allowed_mime_types)
  ),
  'el bucket catalog-images está configurado con tipos MIME de imagen permitidos'
);

select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000004","role":"authenticated"}', true);
set local role authenticated;
select is(
  public.can_manage_catalog_image_path('org/91000000-0000-4000-8000-000000000001/property/91100000-0000-4000-8000-000000000001/department/governance/products/a.webp'),
  true,
  'operations_admin A1 puede escribir imágenes en la ruta de su organización/propiedad/departamento'
);
select is(
  public.can_manage_catalog_image_path('org/91000000-0000-4000-8000-000000000001/property/91100000-0000-4000-8000-000000000002/department/governance/products/a.webp'),
  false,
  'operations_admin A1 no puede escribir imágenes en la ruta de la propiedad A2'
);
select is(
  public.can_manage_catalog_image_path('org/91000000-0000-4000-8000-000000000002/property/91100000-0000-4000-8000-000000000003/department/governance/products/a.webp'),
  false,
  'operations_admin A1 no puede escribir imágenes en la ruta de otra organización'
);
select is(
  public.can_manage_catalog_image_path('org/not-a-uuid/property/shared/department/governance/a.webp'),
  false,
  'el helper rechaza rutas malformadas'
);
select is(
  public.can_manage_catalog_image_path('org/91000000-0000-4000-8000-000000000001/property/shared/department/room_service/categories/a.png'),
  false,
  'operations_admin A1 no puede escribir en la ruta compartida (plantilla) de la organización'
);
reset role;
select set_config('request.jwt.claims', '{"sub":"91700000-0000-4000-8000-000000000002","role":"authenticated"}', true);
set local role authenticated;
select is(
  public.can_manage_catalog_image_path('org/91000000-0000-4000-8000-000000000001/property/shared/department/room_service/categories/a.png'),
  true,
  'organization_admin A puede gestionar la ruta compartida de su organización'
);
select is(
  public.can_manage_catalog_image_path('org/91000000-0000-4000-8000-000000000002/property/shared/department/governance/categories/a.png'),
  false,
  'organization_admin A no puede gestionar rutas compartidas de otra organización'
);
reset role;

select * from finish();
rollback;
