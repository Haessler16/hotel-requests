-- ============================================================================
-- Ficha 02 · Pruebas 03: catálogos, artículos, overrides y resolución
-- ============================================================================
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pg_catalog;
select plan(60);

-- Asegura la definición usada por el resolver (idempotente con el seed).
insert into public.setting_definitions (key, value_type, default_value, description)
values (
  'catalog.inherit_from_organization',
  'boolean',
  'true'::jsonb,
  'test fixture'
)
on conflict (key) do nothing;

-- Organizaciones, propiedades y departamentos --------------------------------
select lives_ok($$
  insert into public.organizations (id, name, slug)
  values ('03000000-0000-4000-8000-000000000001', 'Rede Catálogos', 'rede-catalogos')
$$, 'crea organización A');

select lives_ok($$
  insert into public.organizations (id, name, slug)
  values ('03000000-0000-4000-8000-000000000002', 'Hotel Catálogos B', 'hotel-catalogos-b')
$$, 'crea organización B');

select lives_ok($$
  insert into public.properties (id, organization_id, name, slug)
  values (
    '03100000-0000-4000-8000-000000000001',
    '03000000-0000-4000-8000-000000000001',
    'Hotel Cat A1', 'a1'
  )
$$, 'crea propiedad A1');

select lives_ok($$
  insert into public.properties (id, organization_id, name, slug)
  values (
    '03100000-0000-4000-8000-000000000002',
    '03000000-0000-4000-8000-000000000001',
    'Hotel Cat A2', 'a2'
  )
$$, 'crea propiedad A2');

select lives_ok($$
  insert into public.properties (id, organization_id, name, slug)
  values (
    '03100000-0000-4000-8000-000000000003',
    '03000000-0000-4000-8000-000000000001',
    'Hotel Cat A3', 'a3'
  )
$$, 'crea propiedad A3 sin catálogo local');

select lives_ok($$
  insert into public.properties (id, organization_id, name, slug)
  values (
    '03100000-0000-4000-8000-000000000004',
    '03000000-0000-4000-8000-000000000002',
    'Hotel Cat B1', 'b1'
  )
$$, 'crea propiedad B1 en otra organización');

select lives_ok($$
  insert into public.departments (id, key, default_name)
  values ('03200000-0000-4000-8000-000000000001', 't03_governance', 'Governança T03')
$$, 'crea departamento de gobierno de prueba');

select lives_ok($$
  insert into public.departments (id, key, default_name)
  values ('03200000-0000-4000-8000-000000000002', 't03_other', 'Outro T03')
$$, 'crea segundo departamento de prueba');

-- Catálogos ------------------------------------------------------------------
select lives_ok($$
  insert into public.catalogs (id, organization_id, property_id, department_id, name)
  values (
    '03300000-0000-4000-8000-000000000001',
    '03000000-0000-4000-8000-000000000001',
    null,
    '03200000-0000-4000-8000-000000000001',
    'Catálogo Governança (organização)'
  )
$$, 'crea catálogo plantilla de organización');

select throws_ok($$
  insert into public.catalogs (organization_id, property_id, department_id, name)
  values (
    '03000000-0000-4000-8000-000000000001',
    null,
    '03200000-0000-4000-8000-000000000001',
    'Duplicado'
  )
$$, '23505', null, 'rechaza segundo catálogo de organización para el mismo departamento');

select lives_ok($$
  insert into public.catalogs (id, organization_id, property_id, department_id, name)
  values (
    '03300000-0000-4000-8000-000000000004',
    '03000000-0000-4000-8000-000000000002',
    null,
    '03200000-0000-4000-8000-000000000001',
    'Catálogo Governança B'
  )
$$, 'permite el mismo departamento en catálogo de otra organización');

select lives_ok($$
  insert into public.catalogs (id, organization_id, property_id, department_id, name)
  values (
    '03300000-0000-4000-8000-000000000002',
    '03000000-0000-4000-8000-000000000001',
    '03100000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'Catálogo Governança A1'
  )
$$, 'crea catálogo local de A1 para el mismo departamento que la plantilla');

select throws_ok($$
  insert into public.catalogs (organization_id, property_id, department_id, name)
  values (
    '03000000-0000-4000-8000-000000000001',
    '03100000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'Duplicado A1'
  )
$$, '23505', null, 'rechaza catálogo duplicado para la misma propiedad y departamento');

select lives_ok($$
  insert into public.catalogs (id, organization_id, property_id, department_id, name)
  values (
    '03300000-0000-4000-8000-000000000003',
    '03000000-0000-4000-8000-000000000001',
    '03100000-0000-4000-8000-000000000002',
    '03200000-0000-4000-8000-000000000001',
    'Catálogo Governança A2'
  )
$$, 'crea catálogo local de A2 para el mismo departamento');

select throws_ok($$
  insert into public.catalogs (organization_id, property_id, department_id, name)
  values (
    '03000000-0000-4000-8000-000000000002',
    '03100000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'Cruzado'
  )
$$, '23503', null, 'rechaza catálogo con organización distinta a la de la propiedad');

select throws_ok($$
  update public.catalogs
     set department_id = '03200000-0000-4000-8000-000000000002'
   where id = '03300000-0000-4000-8000-000000000001'
$$, '23514', null, 'impide cambiar el alcance/departamento de un catálogo');

-- Artículos ------------------------------------------------------------------
select lives_ok($$
  insert into public.articles (id, organization_id, department_id, key, name, description, sort_order)
  values (
    '03400000-0000-4000-8000-000000000001',
    '03000000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'towel', 'Toalha', 'Toalha de algodão', 10
  )
$$, 'crea artículo compartido de organización');

select throws_ok($$
  insert into public.articles (organization_id, department_id, key, name)
  values (
    '03000000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'towel', 'Toalha duplicada'
  )
$$, '23505', null, 'rechaza key duplicada de artículo compartido en la organización y departamento');

select lives_ok($$
  insert into public.articles (id, organization_id, department_id, key, name, sort_order)
  values (
    '03400000-0000-4000-8000-000000000002',
    '03000000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'pillow', 'Travesseiro', 20
  )
$$, 'crea segundo artículo compartido');

select lives_ok($$
  insert into public.articles (id, organization_id, property_id, department_id, key, name, sort_order)
  values (
    '03400000-0000-4000-8000-000000000003',
    '03000000-0000-4000-8000-000000000001',
    '03100000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'bathrobe', 'Roupão', 15
  )
$$, 'crea artículo propio de la propiedad A1');

select throws_ok($$
  insert into public.articles (organization_id, property_id, department_id, key, name)
  values (
    '03000000-0000-4000-8000-000000000001',
    '03100000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'towel', 'Toalha local duplicada'
  )
$$, '23514', null, 'rechaza artículo de propiedad con key que colisiona con artículo compartido');

select throws_ok($$
  insert into public.articles (organization_id, department_id, key, name)
  values (
    '03000000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'bathrobe', 'Roupão compartido'
  )
$$, '23514', null, 'rechaza artículo compartido con key que colisiona con artículo de propiedad');

select lives_ok($$
  insert into public.articles (id, organization_id, department_id, key, name, sort_order)
  values (
    '03400000-0000-4000-8000-000000000004',
    '03000000-0000-4000-8000-000000000002',
    '03200000-0000-4000-8000-000000000001',
    'towel', 'Toalha B', 10
  )
$$, 'permite la misma key de artículo compartido en otra organización');

select lives_ok($$
  insert into public.articles (id, organization_id, property_id, department_id, key, name, sort_order)
  values (
    '03400000-0000-4000-8000-000000000006',
    '03000000-0000-4000-8000-000000000001',
    '03100000-0000-4000-8000-000000000002',
    '03200000-0000-4000-8000-000000000001',
    'balcony', 'Varanda', 30
  )
$$, 'crea artículo propio de la propiedad A2');

select lives_ok($$
  insert into public.articles (id, organization_id, department_id, key, name)
  values (
    '03400000-0000-4000-8000-000000000005',
    '03000000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000002',
    'extra', 'Extra de otro departamento'
  )
$$, 'crea artículo compartido en otro departamento');

select throws_ok($$
  insert into public.articles (organization_id, property_id, department_id, key, name)
  values (
    '03000000-0000-4000-8000-000000000002',
    '03100000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'bad_tenant', 'Artículo cruzado'
  )
$$, '23503', null, 'rechaza artículo con organización distinta a la de la propiedad');

select throws_ok($$
  insert into public.articles (organization_id, department_id, key, name)
  values (
    '03000000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'Clave Inválida!', 'Inválido'
  )
$$, '23514', null, 'rechaza key de artículo con formato inválido');

select throws_ok($$
  insert into public.articles (organization_id, department_id, key, name, availability)
  values (
    '03000000-0000-4000-8000-000000000001',
    '03200000-0000-4000-8000-000000000001',
    'bad_availability', 'Disponibilidad inválida', '{"mode": "sometimes"}'::jsonb
  )
$$, '23514', null, 'rechaza disponibilidad con modo inválido');

select throws_ok($$
  update public.articles
     set property_id = '03100000-0000-4000-8000-000000000001'
   where id = '03400000-0000-4000-8000-000000000001'
$$, '23514', null, 'impide cambiar el ámbito (property_id) de un artículo');

select is(
  (select availability ->> 'mode' from public.articles
    where id = '03400000-0000-4000-8000-000000000002'),
  'always',
  'la disponibilidad por defecto de un artículo es always'
);

-- Membresía catálogo ↔ artículo y reglas de overrides ------------------------
select lives_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000001',
    '03400000-0000-4000-8000-000000000001'
  )
$$, 'añade artículo compartido a la plantilla de organización');

select throws_ok($$
  insert into public.catalog_articles (catalog_id, article_id, name_override)
  values (
    '03300000-0000-4000-8000-000000000001',
    '03400000-0000-4000-8000-000000000002',
    'Travesseiro alterado'
  )
$$, '23514', null, 'rechaza overrides en catálogo de organización');

select lives_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000001',
    '03400000-0000-4000-8000-000000000002'
  )
$$, 'añade segundo artículo compartido a la plantilla');

select throws_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000001',
    '03400000-0000-4000-8000-000000000003'
  )
$$, '23514', null, 'rechaza artículo propio de propiedad en catálogo de organización');

select lives_ok($$
  insert into public.catalog_articles (
    catalog_id, article_id, name_override, sort_order_override
  )
  values (
    '03300000-0000-4000-8000-000000000002',
    '03400000-0000-4000-8000-000000000001',
    'Toalha Extra', 5
  )
$$, 'A1 sobrescribe nombre y orden de un artículo heredado');

select lives_ok($$
  insert into public.catalog_articles (catalog_id, article_id, is_active_override)
  values (
    '03300000-0000-4000-8000-000000000002',
    '03400000-0000-4000-8000-000000000002',
    false
  )
$$, 'A1 oculta localmente un artículo heredado con is_active_override=false');

select lives_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000002',
    '03400000-0000-4000-8000-000000000003'
  )
$$, 'A1 incluye su artículo propio en su catálogo local');

select lives_ok($$
  insert into public.catalog_articles (catalog_id, article_id, name_override)
  values (
    '03300000-0000-4000-8000-000000000003',
    '03400000-0000-4000-8000-000000000001',
    'Toalha A2'
  )
$$, 'A2 sobrescribe el nombre del mismo artículo con un valor distinto');

select throws_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000002',
    '03400000-0000-4000-8000-000000000004'
  )
$$, '23514', null, 'rechaza artículo de otra organización en catálogo de propiedad');

select throws_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000002',
    '03400000-0000-4000-8000-000000000005'
  )
$$, '23514', null, 'rechaza artículo de otro departamento en catálogo de propiedad');

select throws_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000002',
    '03400000-0000-4000-8000-000000000006'
  )
$$, '23514', null, 'rechaza artículo propio de otra propiedad en catálogo local');

select throws_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000003',
    '03400000-0000-4000-8000-000000000003'
  )
$$, '23514', null, 'rechaza artículo propio de A1 en catálogo de A2');

select throws_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000002',
    '03400000-0000-4000-8000-000000000001'
  )
$$, '23505', null, 'rechaza artículo duplicado dentro del mismo catálogo');

select throws_ok($$
  update public.catalog_articles
     set article_id = '03400000-0000-4000-8000-000000000002'
   where catalog_id = '03300000-0000-4000-8000-000000000001'
     and article_id = '03400000-0000-4000-8000-000000000001'
$$, '23514', null, 'impide cambiar la identidad (catálogo, artículo) de una membresía');

select throws_ok($$
  delete from public.articles
   where id = '03400000-0000-4000-8000-000000000001'
$$, '23503', null, 'no permite eliminar un artículo referenciado por catálogos');

select lives_ok($$
  insert into public.catalog_articles (catalog_id, article_id)
  values (
    '03300000-0000-4000-8000-000000000004',
    '03400000-0000-4000-8000-000000000004'
  )
$$, 'añade artículo compartido de B a su catálogo de organización');

-- Resolución del catálogo efectivo -------------------------------------------
select is(
  (select count(*)::int
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000001', 't03_governance'
     )),
  2,
  'A1 resuelve 2 artículos (hereda uno, oculta otro y añade el propio)'
);

select is(
  (select string_agg(article_key || ':' || origin || ':' || name || ':' || sort_order::text, ','
                     order by sort_order, name)
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000001', 't03_governance'
     )),
  'towel:property:Toalha Extra:5,bathrobe:property:Roupão:15',
  'A1 aplica sus overrides y no incluye el artículo oculto'
);

select is(
  (select name from public.articles where id = '03400000-0000-4000-8000-000000000001'),
  'Toalha',
  'el override de A1 no modifica el artículo compartido'
);

select is(
  (select string_agg(article_key || ':' || origin || ':' || name || ':' || sort_order::text, ','
                     order by sort_order, name)
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000002', 't03_governance'
     )),
  'towel:property:Toalha A2:10,pillow:organization:Travesseiro:20',
  'A2 ve los cambios de A1 aislados: su override propio y el artículo heredado visible'
);

select is(
  (select string_agg(article_key || ':' || origin || ':' || name || ':' || sort_order::text, ','
                     order by sort_order, name)
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000003', 't03_governance'
     )),
  'towel:organization:Toalha:10,pillow:organization:Travesseiro:20',
  'A3 sin catálogo local recibe la plantilla de organización intacta'
);

select is(
  (select count(*)::int
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000003', 't03_other'
     )),
  0,
  'el resolver filtra por departamento'
);

select is(
  (select string_agg(article_key || ':' || origin || ':' || name || ':' || sort_order::text, ','
                     order by sort_order, name)
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000004', 't03_governance'
     )),
  'towel:organization:Toalha B:10',
  'B1 solo resuelve artículos de su propia organización'
);

select lives_ok($$
  insert into public.property_settings (property_id, organization_id, key, value)
  values (
    '03100000-0000-4000-8000-000000000002',
    '03000000-0000-4000-8000-000000000001',
    'catalog.inherit_from_organization',
    'false'::jsonb
  )
$$, 'A2 desactiva la herencia de catálogo mediante setting de propiedad');

select is(
  (select string_agg(article_key || ':' || origin || ':' || name || ':' || sort_order::text, ','
                     order by sort_order, name)
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000002', 't03_governance'
     )),
  'towel:property:Toalha A2:10',
  'con herencia desactivada, A2 solo ve su catálogo local'
);

update public.property_settings
   set value = 'true'::jsonb
 where property_id = '03100000-0000-4000-8000-000000000002'
   and key = 'catalog.inherit_from_organization';

update public.catalogs
   set is_active = false
 where id = '03300000-0000-4000-8000-000000000003';

select is(
  (select string_agg(article_key || ':' || origin || ':' || name || ':' || sort_order::text, ','
                     order by sort_order, name)
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000002', 't03_governance'
     )),
  'towel:organization:Toalha:10,pillow:organization:Travesseiro:20',
  'un catálogo local inactivo hace que la propiedad use la plantilla heredada'
);

update public.articles
   set is_active = false
 where id = '03400000-0000-4000-8000-000000000002';

select is(
  (select string_agg(article_key || ':' || origin || ':' || name || ':' || sort_order::text, ','
                     order by sort_order, name)
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000002', 't03_governance'
     )),
  'towel:organization:Toalha:10',
  'un artículo compartido inactivo desaparece para todas las propiedades'
);

select is(
  (select count(*)::int
     from public.resolve_property_catalog(
       '03100000-0000-4000-8000-000000000001', 't03_governance'
     )
    where article_key = 'pillow'),
  0,
  'el artículo compartido inactivo tampoco se resuelve en A1 aunque tenga ítem local'
);

-- Borrado en cascada controlado del catálogo (solo membresías) ---------------
select lives_ok($$
  delete from public.catalogs
   where id = '03300000-0000-4000-8000-000000000004'
$$, 'elimina un catálogo sin datos históricos');

select is(
  (select count(*)::int from public.catalog_articles
    where catalog_id = '03300000-0000-4000-8000-000000000004'),
  0,
  'al eliminar el catálogo se eliminan solo sus membresías catalog_articles'
);

select * from finish();
rollback;
