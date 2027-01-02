# Multi-tenancy

Hotel Requests está pensado como un SaaS para cadenas hoteleras y hoteles independientes. Este documento describe el modelo multi-tenant **implementado en las Fichas 02, 03 y 05** (PostgreSQL/Supabase local), cómo convive con el prototipo mock de la Ficha 01/04 y cómo se aplica la seguridad por tenant, propiedad y departamento.

> **Estado tras la Ficha 05**
> - Existe un esquema SQL local completo en `supabase/migrations/` con **23 tablas** (12 de negocio de F02 + 5 de seguridad de F03 + 6 de catálogos F05), constraints, triggers, vistas, funciones de autorización, RPCs auditadas/de catálogo y **75 políticas RLS** en `public` más **4 políticas en `storage.objects`** (ver [SCHEMA.md](../database/SCHEMA.md), [RELATIONSHIPS.md](../database/RELATIONSHIPS.md), [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md), [RLS_POLICIES.md](../security/RLS_POLICIES.md) y [docs/catalogs/](../catalogs/CATALOGS.md)).
> - La **autenticación de staff** y el **panel de catálogos** funcionan contra el stack local completo: `/login`, `/app` y `/app/catalogs` usan Supabase Auth/PostgREST/Storage locales con usuarios demo del seed. La autenticación de huéspedes no existe.
> - El prototipo Next.js `/demo/*` de las Fichas 01/04 **sigue usando mocks locales** y no está conectado a la base ni importa Supabase.
> - **No** existen tablas de estancias, códigos de acceso, check-in/check-out, solicitudes ni notificaciones: son de fichas posteriores (F06+). `stays`/`service_requests`/`notifications` no se han creado.
> - Sigue sin haber proyecto Supabase remoto, `supabase link` ni cambios en producción.

## Modelo implementado

```text
organizations (tenant raíz: cadena hotelera u hotel independiente)
├─ properties (hotel / propiedad física; slug único por organización; currency)
│  ├─ floors (numeración libre por hotel)
│  │  └─ rooms (floor_id opcional; mismo property+organization)
│  ├─ property_departments ── departments (catálogo global de claves)
│  ├─ catalogs locales ── catalog_articles (overrides) ── articles
│  ├─ catalog_categories locales (property_id NOT NULL)
│  ├─ articles propios (property_id NOT NULL)
│  ├─ property_settings (overrides de configuración)
│  ├─ property_memberships (staff ↔ propiedad)
│  └─ role_assignments de alcance property/department
├─ catalogs compartidos (property_id NULL) ── catalog_articles ── articles compartidos (property_id NULL)
├─ catalog_categories de organización (property_id NULL)
├─ article_variant_groups / article_addon_groups (organization o property)
│  └─ article_variants / article_addons (opciones por grupo)
├─ catalog_availability_history (append-only; scope organization o property)
├─ organization_settings
├─ organization_memberships (staff ↔ organización)
├─ role_assignments de alcance organization
└─ setting_definitions (definiciones y default del sistema)

Global (fuera de tenants): user_profiles (1:1 auth.users), role_assignments scope=platform
(role_key=platform_owner), security_audit_log (append-only)
Storage: bucket público `catalog-images` (lectura pública; escritura por ruta/tenant)
```

Reglas estructurales:

- **Tenant = organización**. Es la raíz de aislamiento. Toda tabla operativa tiene `organization_id` directo o vía propiedad; las FK compuestas impiden referencias cruzadas entre organizaciones o propiedades.
- **Aislamiento operativo = propiedad**. Dos hoteles de la misma cadena comparten organización, plantilla de catálogo y ajustes heredados, pero no habitaciones, pisos, catálogos locales, categorías locales, grupos de opciones locales, departamentos configurados ni personal/asignaciones (salvo `platform_owner` o `organization_admin` de la organización).
- **Departamentos**: `department_admin` y `operator` solo acceden a los `property_departments` asignados; `reception` y `operations_admin` acceden a todos los departamentos de su propiedad; `organization_admin` a los de su organización; `platform_owner` globalmente.
- **Claves estables**: `departments.key` (`governance`, `maintenance`, `room_service`, extensible a nuevas claves), `articles.key`, `catalogs`/`catalog_categories.key`, `article_*_groups.key` y `article_variants`/`article_addons.key` no se traducen ni se renombran; los campos visibles (`default_name`, `display_name`, `name`, `guest_name`, `description`, mapas `*_translations`) sí pueden cambiar.
- **Integridad en base de datos**: FKs compuestas de tenant/propiedad, restricciones `CHECK`, unicidad por ámbito (`NULLS NOT DISTINCT` donde aplica), triggers de inmutabilidad y de coherencia de configuración/catálogo, y `updated_at` automático. El detalle está en [SCHEMA.md](../database/SCHEMA.md) y [RELATIONSHIPS.md](../database/RELATIONSHIPS.md).
- **Borrado**: sin cascadas destructivas sobre datos operativos; se prefieren estados lógicos (`organizations.status`, `properties.status`, `rooms.status`, `is_enabled`, `is_active`, `is_available`) y `ON DELETE RESTRICT`. Se eliminan en cascada solo opciones de artículo al borrar el grupo/artículo, el histórico de disponibilidad del artículo, `catalog_articles` y settings de configuración; membresías, asignaciones y auditoría no se borran: se revocan o desactivan. Ver matriz en [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#borrado-y-desactivación).

### Mapa de tablas y alcance

| Tabla | Alcance / tenant | Clave de unicidad relevante | Notas |
| --- | --- | --- | --- |
| `organizations` | Raíz | `slug` global | Config general: locale(s) y timezone; `status`/`slug`/`id` protegidos a `platform_owner` |
| `properties` | Organización | `(organization_id, slug)`, `(organization_id, code)` | Config de locale/timezone heredable con `NULL`; `status`; **`currency`** (`^[A-Z]{3}$`, default `BRL`, F05) |
| `setting_definitions` | Global (sistema) | `key` | Valor por defecto y tipo; sin tenant; escritura solo `platform_owner` |
| `organization_settings` | Organización | `(organization_id, key)` | Valor de organización |
| `property_settings` | Organización + propiedad | `(property_id, key)` | Solo overrides locales |
| `departments` | Global (sistema) | `key` | Catálogo de claves de departamento; extensible; escritura solo `platform_owner` |
| `property_departments` | Organización + propiedad | `(property_id, department_id)` | Habilitación, orden, nombre/descripción local, settings acotados; `id` participa en FK compuesta de roles |
| `floors` | Organización + propiedad | `(property_id, floor_number)` | Número de piso libre por hotel |
| `rooms` | Organización + propiedad | `(property_id, room_number)` | `floor_id` opcional de la misma propiedad; `status` |
| `catalogs` | Organización (plantilla) o propiedad (local) | `(organization_id, property_id, department_id)` con `NULLS NOT DISTINCT` | Máx. 1 por departamento y ámbito; F05 añade `guest_name`, mapas de traducción, `supported_locales`, `sort_order`, `settings`, `scope` generado |
| `articles` | Organización (compartido) o propiedad (propio) | `key` por org+departamento (parcial) y por propiedad+departamento (parcial) + trigger anti-colisión | Sin duplicar artículos compartidos; F05 añade `guest_name`, traducciones, `staff_description`, `item_type service\|maintenance`, `unit`, min/max, precio, `prep_minutes`, `guest_info`, `is_available`, motivo/fecha, `category_id` y reglas de categoría |
| `catalog_articles` | Derivado del catálogo | PK `(catalog_id, article_id)` | Membresía + overrides solo en catálogo local (sin overrides en filas de org); F05 amplía overrides (nombre/huésped/traducciones/descripciones, min/max, unidad, precio, categoría, preparación, info, disponibilidad, motivo/fecha) |
| `catalog_categories` | Organización (`property_id NULL`) o propiedad | Única `(organization_id, property_id, department_id, key)` `NULLS NOT DISTINCT` | F05: categorías del menú/catálogo; `key`/`scope` inmutables; override local con la misma `key` reemplaza a la de org |
| `article_variant_groups` / `article_addon_groups` | Organización (`property_id NULL`, solo artículo compartido) o propiedad | Única por `(organization_id, property_id, article_id, key)` | F05: `is_required`, `min_selections`, `max_selections`, `sort_order`, `is_active`; `scope` generado e inmutable |
| `article_variants` | Hereda el ámbito del grupo | Única `(group_id, key)` | F05: `price_adjustment` firmado, `is_available`, `is_active` |
| `article_addons` | Hereda el ámbito del grupo | Única `(group_id, key)` | F05: `price_amount` opcional, `is_available`, `is_active` |
| `catalog_availability_history` | Organización o propiedad (`scope`) | `id`; índices por artículo/org/propiedad + fecha desc | F05: append-only; solo triggers `SECURITY DEFINER`; `SELECT` acotado por ámbito |
| `user_profiles` | Global (identidad) | PK `id` = `auth.users.id` | Perfil mínimo; `status active\|disabled`; sin credenciales |
| `organization_memberships` | Organización + usuario | Activa única `(organization_id, user_id)` | `status active\|revoked`; sin `DELETE` |
| `property_memberships` | Organización + propiedad + usuario | Activa única `(property_id, user_id)` | Requiere org activa y propiedad de la org; sin `DELETE` |
| `role_assignments` | Global/org/propiedad/departamento según rol | Activa única por usuario+rol+ámbito | 6 roles, 4 alcances, flags explícitos, revocación con historial |
| `security_audit_log` | Global con ámbito opcional | `id` identidad | Append-only; lectura filtrada por ámbito/rol |

### Estrategia de herencia (resumen)

| Ámbito | Mecanismo | Precedencia | Cómo se lee |
| --- | --- | --- | --- |
| Config de propiedad (timezone, locales) | Columnas `NULL` = heredar de `organizations`; trigger de coherencia | propiedad > organización | Vista `property_effective_config` con `*_source` |
| Ajustes extensibles | Filas de override por propiedad; definición global con `default_value` | propiedad > organización > default del sistema | `get_effective_setting()` y vista `property_effective_settings` con `source` |
| Departamentos | Catálogo global + fila por propiedad con `display_name`/`description` opcionales | propiedad > departamento | Vista `property_departments_effective` con `*_source` |
| Catálogos/artículos | Artículos compartidos (`property_id NULL`) o propios; catálogo local con overrides en `catalog_articles` | campo local no nulo > campo del artículo (por `article_id`); disponibilidad/estado local; ocultable con `is_active_override = false` | `resolve_property_catalog_full(property_id, department_key)` (y legado `resolve_property_catalog`); admin: `resolve_property_catalog_admin` |
| Categorías | Categorías de org (`property_id NULL`) + filas locales con la misma `key` que reemplazan | fila local (misma `key`) > categoría de org | `resolve_property_categories` / `resolve_property_categories_admin` |
| Variantes/complementos | Grupos de org + grupos locales fusionados por `key` | grupo local (misma `key`) > grupo de org | `resolve_article_options` / `resolve_article_options_admin` |
| Disponibilidad | Flag + `unavailable_until` en artículo y override local; trigger de histórico | local > org; disponible = flag AND (fecha NULL o pasada) | Campos calculados de los resolvers; `catalog_availability_history` append-only |
| Imágenes | URL en artículo/categoría/override; binario opcional en Storage | local > org | `image_url` en resolvers; bucket `catalog-images` |

No se copian los valores de la organización a cada propiedad: si cambia un valor heredado, todas las propiedades que lo heredan lo ven. La configuración de una propiedad nunca modifica la de su organización ni la de propiedades hermanas. Detalle completo en [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#herencia-y-precedencia) e [INHERITANCE.md](../catalogs/INHERITANCE.md).

## Relación con el prototipo (mock vs base de datos)

Las Fichas 02, 03 y 05 **no conectan** el prototipo `/demo/*` a Supabase ni reemplazan sus mocks. La UI demo sigue funcionando con `src/mocks/` (con las mejoras visuales de F04). El panel `/app/catalogs` es una interfaz separada que sí consulta el stack local mediante `src/modules/catalogs/admin-repository.ts`. La tabla siguiente documenta las diferencias conscientes entre ambos mundos.

| Concepto mock (`src/modules/*`, `src/mocks/data/*`) | Modelo SQL (F02/F03/F05) | Diferencia / mapeo |
| --- | --- | --- |
| `Organization` (`id`, `name`, `slug`, `defaultLocale`, `settings.allowPropertyCatalogOverrides`) | `organizations` (`id`, `name`, `slug`, `legal_name`, `status`, `default_locale`, `supported_locales`, `timezone`, timestamps) + `setting_definitions`/`organization_settings` | SQL añade estado, nombre legal, locales múltiples y timezone; el ajuste de overrides pasa a `setting_definitions` (`catalog.allow_property_overrides`, aún reservado). El mock no tiene `status` ni timezone. |
| `Property` (`id`, `organizationId`, `name`, `slug`, `city`, `country`, `description: LocalizedText`, `settings: { locale, timezone, currency, enabledDepartments, inheritCatalogsFromOrganization }`) | `properties` (mismo modelo) + `property_settings` + `property_departments` | SQL no tiene `city`/`country`/`description` (se usa `address` o se difiere la descripción); **`currency` ya existe como columna** (`properties.currency`, `^[A-Z]{3}$`, default `BRL`, F05); `enabledDepartments` se normaliza en `property_departments`; `inheritCatalogsFromOrganization` pasa a `catalog.inherit_from_organization`; locale/timezone pueden heredarse (`NULL`). |
| `Department` (objeto por propiedad con `key`, `name`/`description` `LocalizedText`, `isActive`, `sortOrder`, `organizationId`, `propertyId`) | `departments` (global, `key`, `default_name`, `description`, `is_system`) + `property_departments` (`display_name`, `description`, `is_enabled`, `sort_order`, `settings`, `organization_id`, `property_id`) | SQL separa catálogo global y configuración por propiedad; textos planos (`text`) en vez de `LocalizedText`; `isActive` ↔ `is_enabled`; nombre/descripción locales opcionales con `NULL` = heredar. |
| `DEPARTMENT_KEYS = ["housekeeping", "maintenance", "room_service"]` | Claves base `governance`, `maintenance`, `room_service` | **Divergencia de clave**: el prototipo conserva `housekeeping` para no romper pantallas ni `localStorage`; la base y el seed usan `governance`. Mapeo documentado: `housekeeping (mock) ↔ governance (SQL)`. |
| `Article` (`id`, `key`, `name`/`description` `LocalizedText`, `isActive`, `sortOrder`) | `articles` (`organization_id`, `property_id` nullable, `department_id`, `key`, `name`, `guest_name`, mapas `*_translations`, `description`, `staff_description`, `image_url`, `item_type`, `unit`, `min_quantity`, `max_quantity`, `price_amount`, `prep_minutes`, `guest_info`, `is_active`, `is_available`, `unavailable_reason`, `unavailable_until`, `category_id`, `sort_order`, `availability` JSONB) | SQL añade ámbito org/propiedad, departamento, categoría, precios/unidades, disponibilidad extendida, imagen y texto multiidioma (base + mapas `pt-BR`/`es`/`en`); el mock sigue con `LocalizedText` y no tiene precios/opciones. En el mock la propiedad **duplica** artículos con la misma `key`; en SQL el artículo compartido existe una vez y el catálogo local referencia el mismo `article_id` con overrides. |
| `Catalog` (`organizationId`, `propertyId`, `departmentKey`, `name: LocalizedText`, `source`, `articleIds`, `isActive`) | `catalogs` (`organization_id`, `property_id` nullable, `department_id`, `name`, `guest_name`, mapas de traducción, `description`, `supported_locales`, `sort_order`, `settings`, `scope`, `is_active`) + `catalog_articles` (overrides) | SQL usa `department_id` y tabla puente con overrides; `scope` se deriva de `property_id`; no hay `source` almacenado. F05 añade categorías (`catalog_categories`) que el mock no modela. |
| `resolveEffectiveCatalog()` en `src/modules/catalogs/resolve-catalog.ts` | `resolve_property_catalog_full(property_id, department_key)` (+ `resolve_property_categories`, `resolve_article_options`, contrato legado `resolve_property_catalog`) | Mock fusiona por `article.key` con artículos duplicados y `source: "merged"`; SQL fusiona por `article_id`/`key`, prioriza la fila local campo a campo, marca `origin` (`organization` \| `property_customized` \| `property` \| `property_disabled`) y calcula disponibilidad con `unavailable_until`; el mock no tiene variantes/complementos ni histórico. |
| `Room` (`number`, `floor` entero, `type: LocalizedText`, `propertyId`) | `rooms` (`organization_id`, `property_id`, `floor_id` uuid nullable, `room_number`, `room_type` text, `status`, `metadata`) + `floors` | SQL normaliza pisos como entidad (numeración libre por propiedad) y piso opcional por habitación; `room_type` es texto libre; añade estado y metadata acotada. |
| `ServiceRequest`, `RequestItem`, `AppNotification` | Sin tablas todavía (F06+) | Solicitudes, ítems y notificaciones quedan para la Ficha 06, con RLS, snapshot de artículo/opciones y validaciones de transición en base de datos. `assert_article_selection_valid` (F05) ya valida selecciones de variantes/complementos para ese futuro. |
| `DemoUser`, `StaffRole` y usuarios demo | `user_profiles`, `organization_memberships`, `property_memberships`, `role_assignments` (F03) + usuarios `auth.users` demo del seed F05 | Los usuarios demo del prototipo son etiquetas visuales; el modelo SQL usa Supabase Auth local (staff) con 6 usuarios del seed (`gestor@`, `operacoes@`, `governanca@`, `manutencao@`, `roomservice@`, `operador@hotel-requests.local`), membresías y asignaciones de 6 roles. La demo no consulta estas tablas. |
| Datos demo mock: organización `org-grupo-aurora` · *Grupo Aurora Hotéis* / propiedad `prop-aurora-rio` · *Aurora Boutique Hotel* (Río de Janeiro), habitaciones `108, 201, 210, 304, 305, 412` | Seed local: *Hotel Requests Demo* (`hotel-requests-demo`) / *Hotel Curitiba Demo* (`curitiba`), pisos 1–3, habitaciones `101–303`, 6 catálogos, 29 artículos, 8 categorías, 4+2 grupos de opciones, 30 filas de histórico | Son **dos conjuntos independientes**: el mock de la UI no lee la base y el seed local no alimenta la UI demo; el panel `/app/catalogs` sí lee el seed local. |

Otras notas de convivencia:

- Los tipos del mock (`LocalizedText`, `PropertySettings`, etc.) **no se modificaron**. La base usa `text` por fila + mapas JSONB `*_translations` validados (`pt-BR` base, `es`, `en`) para el contenido multiidioma de catálogos; el panel resuelve con fallback a `pt-BR`/base.
- El mock sigue siendo single-tenant/single-property y sus rutas `/demo/*` siguen abiertas; el panel F05 es la primera UI conectada a Supabase (solo para staff/catálogos) y no comparte providers de demo.
- El seed de desarrollo es solo para PostgreSQL local (`supabase/seed.sql`); no se ejecuta en producción ni se sirve a la app demo. En F05 sí crea usuarios Auth locales y catálogos para poder probar el panel en local; sus credenciales son solo de desarrollo.
- Las imágenes de catálogo del panel viven en el bucket local `catalog-images` (público de lectura); la demo no sube imágenes ni usa Storage.

## Seguridad multi-tenant implementada (Fichas 03 y 05)

La seguridad efectiva vive en PostgreSQL (RLS + helpers + RPCs auditadas) y en las políticas de Storage; el proxy `/app` solo comprueba autenticación y perfil activo, y las capabilities del frontend son solo UX. Detalle completo en [RLS_POLICIES.md](../security/RLS_POLICIES.md), [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md), [AUTHENTICATION.md](../security/AUTHENTICATION.md) e [IMAGES.md](../catalogs/IMAGES.md).

### Roles y alcances

| Rol | Alcance | Capacidades clave |
| --- | --- | --- |
| `platform_owner` | Global (`scope=platform`) | Acceso/gestión auditada de todas las organizaciones, propiedades, configuración global, `organization_admin`, usuarios y datos de soporte; sin secretos ni datos personales innecesarios. Solo asignable por procedimiento privilegiado `service_role`/`postgres`. |
| `organization_admin` | Organización | Gestiona propiedades, configuración heredada, usuarios/membresías de su organización, roles de propiedad/departamento y **plantilla de catálogos de la organización** (categorías/grupos/artículos compartidos), incluida la subida de imágenes `property/shared`; nunca otra organización ni `organization_admin`/`platform_owner`. |
| `operations_admin` | Propiedad | Ve y gestiona todos los departamentos, operación, indicadores, configuración permitida, **catálogos locales de su propiedad** (categorías, opciones, disponibilidad, imágenes de propiedad) y empleados de su propiedad; asigna roles operativos (`reception`, `department_admin`, `operator`) en su propiedad. |
| `reception` | Propiedad | Ve todos los departamentos de su propiedad (estados/prioridades) y catálogos en modo lectura; crea solicitudes internas y atiende huéspedes; sin gestionar estructura/roles/catálogos ni otras propiedades. Check-in/out será F06. |
| `department_admin` | Departamento | Solo departamentos asignados: cambia estados/prioridad/notas internas, **gestiona catálogo local, categorías, opciones, disponibilidad e imágenes de su departamento en su propiedad** (no la plantilla de la org ni otra propiedad) y, **solo con `can_manage_operators = true`**, gestiona `operator` de su departamento. |
| `operator` | Departamento | Solo departamentos asignados: estados permitidos, notas internas, prioridad **solo con `can_change_priority = true`** y lectura de catálogos de sus departamentos; no administra rol, empleados ni catálogos. |

Un usuario puede tener **múltiples asignaciones simultáneas** (p. ej. `operator` en dos departamentos y `reception` en otra propiedad); las asignaciones no se borran, se revocan con historial. Un perfil `disabled` pierde todo acceso aunque conserve asignaciones activas.

### Cómo se aplica el aislamiento

1. **Identidad**: Supabase Auth local emite la sesión (usuarios demo del seed); Postgres recibe `auth.uid()` y rol `authenticated`. No se confía en metadatos editables por el usuario ni en IDs de tenant/propiedad enviados por el frontend.
2. **Funciones de autorización** (`SECURITY DEFINER`, `search_path = ''`, identidad solo de `auth.uid()`): helpers base de F03 (`is_active_user()`, `is_platform_owner()`, `is_organization_member(org)`, `is_property_member(property)`, `has_organization_role/property_role/department_role`, `can_access_department(pd)`, `can_manage_department(pd)`, `can_access_catalog`, `can_manage_catalog`, `can_access_article_row`, `can_manage_article_row`, `can_access_catalog_row`, `can_manage_catalog_row`, etc.) y helpers F05 específicos de catálogo: `can_access_catalog_article_scope(article, property)`, `can_manage_catalog_article_scope(article, property)`, `can_access_variant_group`, `can_manage_variant_group`, `can_access_addon_group`, `can_manage_addon_group`, `can_access_availability_history(article, property)` y `can_manage_catalog_image_path(name)`. Todas exigen perfil activo + membresía/asignación activas + ámbito coherente, y evitan recursión RLS.
3. **RLS**: **75 políticas** explícitas `TO authenticated` en `public` por operación (`SELECT`/`INSERT`/`UPDATE`/`DELETE` separadas), sin `USING (true)` ni `WITH CHECK (true)`; `anon`/`PUBLIC` sin acceso. Las tablas nuevas F05 (`catalog_categories`, `article_variant_groups`, `article_variants`, `article_addon_groups`, `article_addons`) tienen 4 políticas cada una (lectura/escritura acotadas por ámbito); `catalog_availability_history` solo tiene `SELECT` acotado por ámbito. **4 políticas** adicionales protegen `storage.objects` del bucket `catalog-images`: lectura pública y escritura autenticada ligada a la ruta y a `can_manage_catalog_image_path`.
4. **Escrituras sensibles**: membresías y asignaciones son solo lectura para `authenticated`; las escrituras se hacen mediante RPCs `SECURITY DEFINER` auditadas que verifican autoridad, bloquean autoasignación, ámbitos cruzados y `platform_owner`, y escriben en `security_audit_log` (append-only). Los cambios de disponibilidad se registran además en `catalog_availability_history` (append-only, escritas solo por triggers `SECURITY DEFINER`; `authenticated` solo puede leer su ámbito). Las personalizaciones de artículos heredados, disponibilidad, opciones, orden y activación pasan por RPCs validadas que nunca tocan la plantilla de la organización.
5. **Contexto activo**: el panel `/app/catalogs` elige propiedad y departamento entre los accesibles (`staff-overview` y resolvers admin filtrados), pero esa selección **no otorga permisos**: RLS/RPCs evalúan siempre la identidad real y devuelven 0 filas o error `42501` fuera de ámbito.
6. **Huéspedes (preparación)**: `anon` sin acceso a tablas/vistas/funciones internas ni al bucket (solo lectura pública de imágenes); `enable_anonymous_sign_ins: false`; sin tablas de estancias/solicitudes. La F06 definirá identidad de huésped separada, acceso acotado a su estancia, revocación al checkout y aislamiento absoluto staff/huésped.
7. **`service_role`**: solo servidor (scripts/operaciones de confianza/bootstrap), nunca en navegador ni `NEXT_PUBLIC_*`; no se usa como atajo del acceso normal. El panel usa la clave `anon` + sesión del usuario.

### Matriz orientativa de acceso por tabla (implementada en F03/F05)

| Tabla | SELECT | INSERT/UPDATE/DELETE |
| --- | --- | --- |
| `organizations` | `platform_owner`; miembros activos de la organización | Crear/borrar solo `platform_owner`; actualizar `platform_owner` u `organization_admin` (trigger restringe `status`/`slug`/`id`/`created_at` a `platform_owner`) |
| `properties` | `platform_owner`; `organization_admin` de la org; miembros activos de la propiedad | Crear/actualizar/borrar solo `platform_owner` u `organization_admin` de la org |
| `setting_definitions` | Cualquier usuario activo | Solo `platform_owner` |
| `organization_settings` | `platform_owner`; miembros activos de la org | `platform_owner` u `organization_admin` de la org |
| `property_settings` | `can_view_property` (platform/org_admin/miembros de la propiedad) | `platform_owner`, `organization_admin` de la org u `operations_admin` de la propiedad |
| `departments` | Quien tenga acceso a algún departamento de propiedad de esa clave; platform/org_admin/ops_admin según ámbito | Solo `platform_owner` (claves inmutables) |
| `property_departments` | `can_access_department(id)` (reception/ops_admin ven todos; dept roles solo asignados) | Platform/org_admin/ops_admin de la propiedad; `department_admin` puede actualizar campos permitidos (no `is_enabled`) en los asignados |
| `floors`, `rooms` | `can_view_property(property_id)` | Platform/org_admin/ops_admin de la propiedad |
| `catalogs`, `articles` | `can_access_catalog(...)` según ámbito y departamentos accesibles | `can_manage_catalog(...)`: platform/org_admin en plantillas compartidas; ops_admin/dept_admin (asignados) en catálogo local |
| `catalog_articles` | Catálogo y artículo accesibles (`can_access_catalog_article_scope`) | Gestión del catálogo + artículo accesible (`can_manage_catalog_article_scope`); overrides de artículo compartido vía RPC; sin overrides en filas de org |
| `catalog_categories` | `can_access_catalog(organization_id, property_id, department_id)` (org o propiedad) | `can_manage_catalog(...)` del mismo ámbito; la propiedad solo crea/edita su fila local (`property_id = property`), nunca la de org |
| `article_variant_groups` / `article_addon_groups` | `can_access_catalog_article_scope(article_id, property_id)` | `can_manage_catalog_article_scope(...)`; grupo de org solo sobre artículo compartido |
| `article_variants` / `article_addons` | `can_access_variant_group(group_id)` / `can_access_addon_group(group_id)` | `can_manage_variant_group(group_id)` / `can_manage_addon_group(group_id)` |
| `catalog_availability_history` | `can_access_availability_history(article_id, property_id)` | **Sin DML** para `authenticated` (append-only, solo trigger `SECURITY DEFINER`) |
| `user_profiles` | Propio, platform, org_admin (miembros activos de su org), ops_admin (miembros activos de su propiedad), dept_admin con `can_manage_operators` (operadores de su depto) | `UPDATE` solo propio o `platform_owner` (trigger protege `status`/identidad); sin `INSERT`/`DELETE` para `authenticated` |
| `organization_memberships` / `property_memberships` / `role_assignments` | Platform/org_admin/ops_admin según ámbito, propias y (dept_admin con `can_manage_operators`) operadores de su depto; `platform_owner` ajeno oculto | **Solo lectura para `authenticated`**; altas/revocaciones vía RPCs auditadas |
| `security_audit_log` | Platform (todo), org_admin (su org), ops_admin (su propiedad), dept_admin (sus departamentos) | Sin DML (append-only) |
| `storage.objects` (`catalog-images`) | Lectura pública del bucket (`SELECT TO public`) | INSERT/UPDATE/DELETE solo `authenticated` con `bucket_id = 'catalog-images'` y `can_manage_catalog_image_path(name)` (ruta de su org/propiedad/departamento, o `property/shared` solo admin de org) |

Detalle exacto (75 políticas + 4 Storage, condiciones y privilegios) en [RLS_POLICIES.md](../security/RLS_POLICIES.md). Verificado con `supabase/tests/database/04_rls_and_privileges.sql`, `06_security_model_and_privileges.sql`, `07_rbac_rpcs_escalation_and_disabled.sql`, `08_rls_tenant_isolation.sql` y `09_catalog_system.sql` (691 aserciones en 9 archivos; ver [VALIDATION.md](../VALIDATION.md)).

## Preguntas abiertas (F03/F05 → F06+)

1. **Recepción y estados**: ¿recepción puede iniciar/avanzar estados o solo el departamento responsable? El modelo ya contempla `reception` con visibilidad de todos los departamentos y `can_change_department_priority`; el flujo operativo de solicitudes será F06.
2. **Operaciones de `platform_owner`**: además de la gestión actual auditada (organizaciones, propiedades, configuración global, admins, usuarios, soporte), ¿se requiere impersonación auditada, suscripciones u otras operaciones con datos personales?
3. **Sesión del huésped**: enlace/QR firmado por habitación y estancia, código corto de un solo uso o login ligero. Afecta a creación de solicitudes, RLS, validación de selección con `assert_article_selection_valid` y protección contra abuso (F06).
4. **Contenido multiidioma**: resuelto en F05 con mapas JSONB `*_translations` (`pt-BR` base, `es`, `en`) validados por `app.is_valid_i18n_map` y fallback en resolvers/UI. Queda pendiente decidir si las descripciones de propiedad/unidad se traducen igual en una ficha de contenido.
5. **Clave de departamento**: la base usa `governance` (F02/F03/F05) y el mock `housekeeping` (F01). Se mantiene `governance` en SQL y el mapeo de presentación (`toPresentationDepartmentKey` en el panel) para compatibilidad; decidir si el mock se alinea al integrar repositorios.
6. **Configuración**: `catalog.allow_property_overrides` sigue reservado en `setting_definitions` sin aplicarse; F05 controla la personalización local por RLS/permisos y `catalog.inherit_from_organization` por setting efectivo. Decidir si `allow_property_overrides` limita la creación de filas locales o se elimina. `currency` ya es columna de `properties`.
7. **Tipo de habitación**: hoy `room_type text` libre; ¿se normaliza en tabla de tipos o catálogo en una ficha posterior?
8. **Datos de referencia en producción**: ¿los departamentos base y `setting_definitions` se promueven con migración de datos versionada (recomendado) o con un seed de producción separado? Los usuarios/catálogos demo del seed F05 nunca deben ir a producción.
9. **Borrado/purga**: ¿se requiere procedimiento administrativo explícito para purgar una organización suspendida o anonimizar datos personales (con auditoría y plazos de retención)? ¿O basta suspensión lógica? Para imágenes públicas de catálogo y el histórico de disponibilidad también habrá que definir retención.
10. **Alineación del prototipo y UI**: `/login`, `/app` y `/app/catalogs` ya existen (F05) para staff/catálogos; queda conectar el resto de módulos operativos y decidir cuándo se sustituyen los mocks de la demo por Supabase y cómo se migran `LocalizedText`/`PropertySettings`/`housekeeping` a los contratos SQL.
11. **Resto de UI de autenticación**: registro, confirmación de email, recuperación y cambio de contraseña, y administración de usuarios/roles en `/app`; hoy solo existe login y logout con usuarios del seed.
