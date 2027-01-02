# Catálogos, servicios y menús — Ficha 05

Modelo de dominio, contratos y panel de administración para catálogos multi-tenant, artículos/servicios, categorías (p. ej. secciones de un menú de room service), variantes/complementos y disponibilidad.

> **Estado**: implementado en la **Ficha 05** sobre `dev` (migraciones `20261231100000`, `20261231100100`, `20261231100200` + seed + `src/app/{login,app}` + `src/components/{staff,catalogs}` + `src/modules/catalogs`). Todo es local (PostgreSQL/Supabase local, sin proyecto remoto). La demo de la Ficha 01 (`/demo/*`) sigue usando mocks y no consulta Supabase; el panel `/app/catalogs` sí usa Supabase Auth/PostgREST/Storage locales. Ver también [INHERITANCE.md](INHERITANCE.md), [IMAGES.md](IMAGES.md), [SCHEMA.md](../database/SCHEMA.md) y [RLS_POLICIES.md](../security/RLS_POLICIES.md).

## 1. Modelo de dominio

```text
organizations
└─ properties (currency, settings de herencia)
   └─ property_departments ── departments
catalogs (organization_id + property_id NULL = plantilla de la organización;
          property_id NOT NULL = catálogo local de la propiedad; 1 por propiedad+departamento)
├─ catalog_categories (organization_id + property_id NULL = categoría de la org;
│                      property_id NOT NULL = personalización/override local)
├─ catalog_articles ── articles (article.property_id NULL = artículo compartido de la org;
│                      article.property_id NOT NULL = artículo propio de la propiedad)
│   ├─ article_variant_groups ── article_variants   (variantes: obligatorias u opcionales)
│   └─ article_addon_groups   ── article_addons     (complementos: opcionales normalmente)
└─ catalog_availability_history (append-only; artículo/catálogo/propiedad/alcance)
```

- **Alcance (`scope`)**:
  - Las categorías y los grupos de opciones tienen `property_id` nullable y una columna generada almacenada `scope` (`organization` | `property`). `property_id NULL` = fila de plantilla de la organización (solo puede apuntar a artículos compartidos); `property_id NOT NULL` = fila local de esa propiedad.
  - `catalogs` deriva `scope` de `property_id`; `articles` usa `property_id NULL` para artículos compartidos y `NOT NULL` para propios.
  - `catalog_availability_history.scope` es `organization` (cambios sobre artículo compartido) o `property` (override local de disponibilidad).
- **Un catálogo por propiedad + departamento**: `catalogs` tiene índice único parcial `(property_id, department_id) WHERE property_id IS NOT NULL`. La plantilla de la organización es única por `(organization_id, department_id) WHERE property_id IS NULL`.
- **Categorías**: `key` estable (`^[a-z][a-z0-9_]{1,59}$`), `internal_name`, nombre visible, traducciones, descripción ≤500, imagen opcional, orden 0–10000, `is_active`, `metadata` jsonb ≤2048 bytes. Única por `(organization_id, property_id, department_id, key)` con `NULLS NOT DISTINCT`. La propiedad puede ocultar una categoría de la org creando una fila local con la misma `key` (reemplaza en el resolver efectivo) o crear categorías propias.
- **Artículos/servicios**: `item_type` (`service` | `maintenance`), `unit` (`unit` | `serving` | `bottle` | `person` | `kit`), `min_quantity`/`max_quantity` (1–999, `max >= min`), `price_amount numeric(12,2)` opcional (0–9 999 999,99; la moneda sale de `properties.currency`, por defecto `BRL`), `prep_minutes` opcional (0–1440), `guest_info` ≤500, `staff_description` ≤500, `is_available` (por defecto `true`), `unavailable_reason` ≤200, `unavailable_until timestamptz`, `category_id` (FK a `catalog_categories`, `ON DELETE SET NULL`), `image_url` (≤500, sin `data:`), `guest_name` + mapas de traducción para nombre/descripción.
- **Texto para huésped vs. interno**: el nombre `name`/`guest_name` y las descripciones tienen mapas `*_translations jsonb` con claves `pt-BR`, `es`, `en` (la base `pt-BR` es el idioma por defecto). El nombre de la categoría es `name` con `name_translations`; las traducciones se resuelven con fallback a `pt-BR` y luego al valor base.
- **Variantes**: grupo (`key`, nombre, descripción, `is_required`, `min_selections` 0–50, `max_selections` 1–50, `max >= min`, `sort_order`, `is_active`) con opciones `article_variants` (`key`, nombre, descripción, `price_adjustment numeric(12,2) NOT NULL DEFAULT 0` entre −9 999 999,99 y +9 999 999,99, `is_available`, `sort_order`, `is_active`). Un grupo obligatorio tiene `min_selections >= 1`; uno opcional tiene `min_selections = 0`. Un grupo activo debe tener al menos una opción y `max_selections <= nº de opciones` (validado en RPC y en UI).
- **Complementos**: grupo análogo (`article_addon_groups`) con opciones `article_addons` cuyo precio es `price_amount numeric(12,2)` nullable (0–9 999 999,99) en lugar de ajuste firmado.
- **Disponibilidad**: el flag efectivo combina `is_available` (o su override local) con la ventana `unavailable_until` (`disponible = flag AND (unavailable_until IS NULL OR unavailable_until <= now())`). El motivo y la fecha se limpian al reactivar. `catalog_availability_history` registra cada cambio (append-only, escrita solo por trigger `SECURITY DEFINER`).
- **Moneda**: no se guarda por artículo; cada propiedad define `properties.currency` (`^[A-Z]{3}$`, por defecto `BRL`) y los resolvers la devuelven junto al artículo. La UI formatea con `Intl.NumberFormat(locale, { style: "currency", currency })`.

### Límites y validaciones (servidor y cliente)

| Campo | Límite / regla | Servidor | Cliente (`admin-logic.ts`) |
| --- | --- | --- | --- |
| `key` | `^[a-z][a-z0-9_]{1,59}$`, inmutable tras crear | CHECK + triggers de inmutabilidad | `isValidKey`, `slugifyKey` |
| Nombres (`name`, `internal_name`, `guest_name`) | 1–160 caracteres | CHECK | `validateCategoryForm` / `validateArticleForm` |
| Descripciones / `staff_description` / `guest_info` | ≤500 | CHECK | idem |
| Traducciones `*_translations` | claves solo `pt-BR`/`es`/`en`; valores no vacíos ≤160 (nombres) o ≤500 (descripciones); total ≤4096 bytes | `app.is_valid_i18n_map(jsonb, int)` | `buildTranslationMap` |
| `image_url` | ≤500, no vacío, sin prefijo `data:` | CHECK | `validateArticleForm` |
| `sort_order` | 0–10000 | CHECK | `integerValidationError` |
| `min_quantity` / `max_quantity` | 1–999, `max >= min` | CHECK | `validateArticleForm` |
| `prep_minutes` | 0–1440 | CHECK | idem |
| `price_amount` | 0–9 999 999,99, hasta 2 decimales, opcional | CHECK | `moneyValidationError` |
| `price_adjustment` | −9 999 999,99…+9 999 999,99 | CHECK + RPC | `moneyValidationError({ allowNegative: true })` |
| `min_selections` / `max_selections` | 0–50 / 1–50, `max >= min`; requerido ⇒ `min >= 1`; opcional ⇒ `min = 0` | CHECK + RPC | `validateSelectionLimits` |
| Grupo activo | al menos 1 opción; `max_selections <= nº opciones` | RPC `save_article_option_groups` | `validateSelectionLimits` |
| `catalog.settings` | jsonb ≤4096 bytes | CHECK | — |
| `category.metadata` | jsonb ≤2048 bytes | CHECK | — |
| `supported_locales` | subconjunto de `{pt-BR, es, en}`, 1–3 | CHECK | — |
| Imagen subida | JPEG/PNG/WebP/AVIF, ≤2 MiB | bucket `catalog-images` (`file_size_limit`, `allowed_mime_types`) + RLS de `storage.objects` | `validateImageFile` |

## 2. Herencia y origen

La herencia es **de plantilla de organización a propiedad sin tocar las filas de la organización**: la propiedad nunca edita el artículo/categoría/grupo de la org; escribe una fila local (`catalog_articles` con overrides, o fila de categoría/grupo con el mismo `key`) o desactiva localmente. Reglas detalladas y resolución en [INHERITANCE.md](INHERITANCE.md).

Orígenes expuestos por los resolvers:

| Entidad | `origin` | Significado |
| --- | --- | --- |
| Artículo | `organization` | Fila de plantilla heredada sin personalización local activa |
| Artículo | `property_customized` | Artículo compartido con fila local (`catalog_articles`) que contiene overrides o disponibilidad/estado local |
| Artículo | `property` | Artículo propio de la propiedad (`articles.property_id = property_id`) |
| Artículo | `property_disabled` | Artículo compartido que la propiedad desactivó (`is_active_override = false`) |
| Categoría | `organization` | Categoría de la org sin fila local de la propiedad |
| Categoría | `property_customized` | Categoría de la org reemplazada por una fila local de la misma `key` |
| Categoría | `property` | Categoría propia de la propiedad (sin categoría de org con la misma `key`) |
| Grupo de opciones | `organization` / `property` | Según `property_id` (calculado en el resolver; no se almacena) |

Los resolvers efectivos (`resolve_property_catalog_full`, `resolve_property_categories`, `resolve_article_options`) excluyen filas inactivas y opciones no disponibles/inactivas; los resolvers de administración (`*_admin`) las incluyen para poder reactivarlas. El contrato legado `resolve_property_catalog(uuid, text)` no cambió.

## 3. Resolvers (lectura)

| Resolver | Ámbito | Devuelve |
| --- | --- | --- |
| `resolve_property_catalog(property, department_key)` | Efectivo legado | Firma original sin cambios (columnas base + `origin`) |
| `resolve_property_catalog_full(property, department_key)` | Efectivo | `department_key`, `catalog_id`, `article_id`, `article_key`, `article_name`, `guest_name`, mapas de traducción, descripciones, `image_url`, `category_id`/`category_key`/`category_name`/`category_name_translations`/`category_image_url`, `item_type`, `unit`, `min_quantity`, `max_quantity`, `price_amount`, `currency`, `availability`, `is_active`, `is_available` (calculado con `unavailable_until`), `unavailable_reason`, `unavailable_until`, `sort_order`, `origin`, `is_customized`, `prep_minutes`, `guest_info`, `options` (jsonb con grupos de variantes/complementos) |
| `resolve_property_categories(property, department_key)` | Efectivo | Categorías visibles: org no reemplazadas + locales activas, con `origin` |
| `resolve_article_options(property, article_id)` | Efectivo | `{ variant_groups: [...], addon_groups: [...] }` fusionados por `key` (fila local reemplaza a la org), sin grupos/opciones inactivas |
| `resolve_property_catalog_admin(property, department_key)` | Admin | Como `resolve_property_catalog_full` pero incluye inactivos/deshabilitados, añade `property_catalog_id`, `organization_catalog_id`, `is_property_owned` y usa `origin` de administración (`property_disabled`) |
| `resolve_organization_catalog_admin(organization, department_key)` | Admin | Catálogo de plantilla de la org con todos sus artículos (incluidos inactivos) |
| `resolve_property_categories_admin(property, department_key)` | Admin | Categorías org + locales (incluidas inactivas), con `organization_category_id`/`property_category_id` y `origin` |
| `resolve_organization_categories_admin(organization, department_key)` | Admin | Categorías de plantilla de la org (incluidas inactivas) |
| `resolve_article_options_admin(property, article_id)` | Admin | Opciones org + locales (incluidas inactivas/no disponibles) con `origin` |

`resolve_property_catalog_full` devuelve el catálogo combinado de la propiedad: si `catalog.inherit_from_organization` (setting efectivo, por defecto `true`) está activo, parte de la plantilla de la org y aplica overrides locales; si está desactivado, solo muestra artículos propios/locales de la propiedad.

## 4. RPCs transaccionales (escritura)

Todas son `SECURITY DEFINER`, con `search_path = ''`, validan autoridad con los helpers `can_manage_*` y se revocan de `PUBLIC`/`anon` (grant a `authenticated`/`service_role`). Los errores usan SQLSTATE `22023` (validación), `42501` (permiso) o `P0002`/`23505` (no encontrado/duplicado) y el frontend los mapea a códigos de `CatalogAdminError`.

| RPC | Firma resumida | Comportamiento |
| --- | --- | --- |
| `save_catalog_article_customization` | `(p_catalog_id uuid, p_article_id uuid, p_name_override text, p_guest_name_override text, p_description_override text, p_staff_description_override text, p_image_url_override text, p_sort_order_override int, p_is_active_override bool, p_is_available_override bool, p_unavailable_reason_override text, p_unavailable_until_override timestamptz, p_availability_override jsonb, p_min_quantity_override int, p_max_quantity_override int, p_unit_override text, p_price_override_amount numeric, p_category_id_override uuid, p_prep_minutes_override int, p_guest_info_override text, p_name_translations_override jsonb, p_guest_name_translations_override jsonb, p_description_translations_override jsonb)` | Upsert transaccional de la fila local `catalog_articles` con 22 overrides opcionales. Nunca toca la plantilla de la org. Rechaza catálogos de organización, artículos/categorías de otra propiedad, min/max incoherentes y `unavailable_until_override` en el pasado. Los overrides a `NULL` vuelven a heredar. |
| `set_catalog_article_availability` | `(p_catalog_id uuid, p_article_id uuid, p_is_available bool, p_reason text, p_unavailable_until timestamptz)` | En catálogo de org actualiza el artículo compartido (`articles`); en artículo propio actualiza `articles`; en artículo heredado escribe `is_available_override`/motivo/fecha. Reactivar limpia motivo y fecha; una fecha pasada se rechaza. Registra histórico vía trigger. |
| `set_catalog_article_active` | `(p_catalog_id uuid, p_article_id uuid, p_is_active bool)` | Activa/desactiva sin sobrescribir el resto de personalizaciones (org: `articles.is_active` si es compartido; local: override o artículo propio). |
| `set_catalog_article_sort_order` | `(p_catalog_id uuid, p_article_id uuid, p_sort_order int)` | Actualiza solo el orden (0–10000) respetando el ámbito. |
| `save_article_option_groups` | `(p_article_id uuid, p_property_id uuid, p_variant_groups jsonb, p_addon_groups jsonb)` | Reemplazo transaccional de los grupos de opciones del artículo en el ámbito indicado (`property_id NULL` = org, solo para artículo compartido; `property_id` = local, solo para artículo propio o compartido de esa propiedad). Valida `key` únicas por grupo/artículo, límites `min/max`, grupo activo con ≥1 opción y `max <= nº opciones`. |
| `assert_article_selection_valid` | `(p_property_id uuid, p_article_id uuid, p_variant_ids uuid[], p_addon_ids uuid[]) returns boolean` | `SECURITY INVOKER`. Valida que la selección de variantes/complementos use opciones conocidas, activas/disponibles, sin duplicados y con cantidades dentro de `min_selections`/`max_selections` de cada grupo efectivo. Pensada para que pedidos futuros (F06+) la invoquen en servidor. |

## 5. Panel de administración (`/app/catalogs`)

Flujo: **login → `/app` (resumen de staff) → `/app/catalogs` → propiedad → departamento → catálogo → artículos/categorías**.

- **`/login`** (`src/app/login/page.tsx`, `src/components/staff/login-form.tsx`): email + contraseña con `signInWithPassword`; muestra los usuarios demo locales **solo cuando `NODE_ENV === "development"`**; errores mapeados a claves i18n; redirección segura a `next` (solo rutas internas `/app...`).
- **`/app`** (`src/app/app/page.tsx`, `staff-overview.tsx`): perfil, roles activos, propiedades accesibles y departamentos autorizados; botón para abrir catálogos si el usuario tiene `manageCatalogs` (o modo solo lectura con `readOnlyCatalogs`).
- **`/app/catalogs`** (`src/components/catalogs/catalog-admin-workspace.tsx`): selector de propiedad, pestañas por departamento con contadores, filtro de categorías (`all` / `__none__` / clave), sección de categorías (editar, activar/desactivar, reordenar, añadir) y lista de artículos con badges de origen/estado/disponibilidad (`Herdado da organização`, `Personalizado pela propriedade`, `Próprio da propriedade`, `Desativado nesta propriedade`; `Ativo`/`Inativo`; `Disponível`/`Indisponível`/`Indisponível até {date}`). Acciones por artículo: **Editar** (diálogo de artículo con campos base, traducciones es/en, categoría, tipo/unidad, cantidades, precio, preparación, info al huésped, imagen y editor de variantes/complementos), **Disponibilidade** (diálogo con toggle `Disponível para pedidos`, motivo, fecha/hora), **Ativar/Desativar** y **Mover arriba/abajo** (intercambio de `sort_order` con `set_catalog_article_sort_order`). Diálogo de categoría para crear/editar/ocultar categorías locales.
- **Origen y edición heredada**: al editar un artículo heredado, el repositorio (`admin-repository.ts`) asegura primero el catálogo local de la propiedad (`ensurePropertyCatalog`, con creación perezosa si no existe), conserva la instantánea de disponibilidad y llama a `save_catalog_article_customization`. Así la plantilla de la org nunca se modifica. Las categorías heredadas se personalizan actualizando/creando la fila local con la misma `key`, nunca la fila de la org.
- **Imágenes**: subida opcional a Supabase Storage, bucket público `catalog-images`, ruta `org/{organizationId}/property/{propertyId}/department/{departmentKey}/{uuid}.{ext}`, `upsert: false`, `cacheControl: 3600`, y se guarda la URL pública en el campo de imagen; ver [IMAGES.md](IMAGES.md).
- **Errores**: `admin-error-messages.ts` traduce errores de RPC/RLS/Storage a `catalogAdmin.error.*` (`not_configured`, `forbidden`, `duplicate_key`, `invalid`, `not_found`, `upload_failed`, `unknown`) y de validación a `catalogAdmin.validation.*`.
- **Idioma**: la UI del panel usa el proveedor i18n existente (`pt-BR` por defecto, `es`, `en`); el cambio de idioma se prueba en E2E y se captura en la captura 36.

## 6. Datos demo del seed (F05)

`supabase/seed.sql` añade, de forma idempotente:

- **Usuarios locales** (`auth.users` + `auth.identities`, contraseña `HotelRequests#2026`, columnas de token `''` para que GoTrue v2.199 permita login): `gestor@`, `operacoes@`, `governanca@`, `manutencao@`, `roomservice@`, `operador@hotel-requests.local` (`d0000000-0000-4000-8000-000000000001`…`0006`).
- **Roles**: `gestor` → `organization_admin`; `operacoes` → `operations_admin`; `governanca`, `manutencao`, `roomservice` → `department_admin` de su departamento en la propiedad Curitiba (`can_manage_operators = false`); `operador` → `operator` en `room_service` (`can_change_priority = false`).
- **Catálogos**: 3 de organización (`f1000000-…0001..0003`: Gobernanza «Catálogo de Governança», Mantenimiento «Catálogo de Manutenção», Room service «Menu de Serviço de Quarto») y 3 de propiedad Curitiba (`f1000000-…0101..0103`).
- **Artículos**: 28 de organización (11 gobernanza, 10 mantenimiento, 7 room service) + 1 propio de propiedad (`slippers`, gobernanza). `catalog_articles`: 33 filas.
- **Categorías**: 7 de organización para room service (`starters`, `mains`, `sandwiches`, `salads`, `desserts`, `drinks`, `coffees`) + 1 override local de `drinks` («Bebidas geladas»).
- **Variantes**: 4 grupos (`bread` en `natural_sandwich`, `platter_size` en `fruit_platter`, `size` en `orange_juice`, `tea` en `tea_and_cookies`; obligatorios min=max=1) con 10 opciones. **Complementos**: 2 grupos (`extras` en `natural_sandwich`, `tea_extras` en `tea_and_cookies`; opcionales min=0 max=2) con 6 opciones.
- **Ejemplos de overrides locales**: en el catálogo `0101`, `amenities_kit` con `guest_name_override` «Kit de amenities Aurora» e `ironing_board` con `is_active_override = false`; en `0103`, `fruit_platter` no disponible con motivo «Sem frutas frescas hoje» y `orange_juice` con `price_override_amount = 16.00`; `slippers` es artículo propio de la propiedad.
- **Histórico de disponibilidad**: 30 filas iniciales (28 de organización disponibles, 1 de propiedad no disponible con motivo, 1 de propiedad disponible).

La contraseña demo es solo para el entorno local; nunca debe usarse en un entorno compartido.

## 7. Validación y pruebas

- **pgTAP** `supabase/tests/database/09_catalog_system.sql` (98 tests): constraints/triggers de dominio, i18n, inmutabilidad de claves/scope, categorías y overrides, histórico append-only y privilegios, RPCs (`save_catalog_article_customization`, `set_catalog_article_availability`, `set_catalog_article_active`, `set_catalog_article_sort_order`, `save_article_option_groups`, `assert_article_selection_valid`), resolvers efectivos y admin, orígenes, RLS y grants de Storage.
- **Unitarias** `tests/unit/catalog-admin.test.mjs` (15 tests, `pnpm test`): `slugifyKey`, validación de dinero/enteros, límites de selección, `validateImageFile`, `planReorder`, `buildTranslationMap`/`resolveLocalized`, validadores de formularios, `optionGroupsToPayload`.
- **E2E** (harness temporal fuera del repo): `f05-core` 8/8, `f05-content` 8/8, `f05-permissions` 7/7; ver [VALIDATION.md](../VALIDATION.md#ficha-05--catálogos-servicios-menús-y-panel-de-administración).
- **Lint SQL**: `supabase db lint --schema app,public --fail-on warning` sin errores.
