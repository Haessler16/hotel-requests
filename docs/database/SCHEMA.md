# Esquema de base de datos — Fichas 02, 03 y 05

Modelo de datos relacional de **Hotel Requests** en PostgreSQL 17 (Supabase local), definido mediante migraciones SQL versionadas en `supabase/migrations/`. Es un modelo **multi-tenant** (organización → propiedades) pensado para cadenas hoteleras y hoteles independientes; no asume que el producto sea solo de Curitiba ni de un único hotel. La Ficha 03 añadió el modelo relacional de identidades, membresías, roles y auditoría, además de las funciones de autorización y políticas RLS efectivas. La Ficha 05 añade el dominio completo de catálogos, servicios y menús (categorías, variantes/complementos, disponibilidad con histórico, texto multiidioma, precios/moneda, imágenes en Storage, resolvers/RPCs y panel `/app/catalogs`).

> **Estado**: esquema aplicado y probado en la base local de desarrollo (`127.0.0.1:54322`) con la CLI de Supabase 3.5.0. **No hay proyecto remoto**; la demo `/demo/*` sigue sin conectarse a la base y el panel de staff (`/login`, `/app`, `/app/catalogs`) usa el **stack local completo** de Supabase (Auth/PostgREST/Storage). Ver [MULTI_TENANCY.md](../architecture/MULTI_TENANCY.md), [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md), [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md), [AUTHENTICATION.md](../security/AUTHENTICATION.md), [RLS_POLICIES.md](../security/RLS_POLICIES.md) y [docs/catalogs/](../catalogs/CATALOGS.md). Las estancias, solicitudes, estados/notas y autenticación de huéspedes quedan para la Ficha 06+.

## Resumen

| Elemento | Cantidad | Detalle |
| --- | --- | --- |
| Tablas en `public` | 23 | 12 de negocio base (F02): `organizations`, `properties`, `setting_definitions`, `organization_settings`, `property_settings`, `departments`, `property_departments`, `floors`, `rooms`, `catalogs`, `articles`, `catalog_articles`; 5 de seguridad (F03): `user_profiles`, `organization_memberships`, `property_memberships`, `role_assignments`, `security_audit_log`; 6 de catálogos (F05): `catalog_categories`, `article_variant_groups`, `article_variants`, `article_addon_groups`, `article_addons`, `catalog_availability_history` |
| Vistas | 3 | `property_effective_config`, `property_effective_settings`, `property_departments_effective` (todas `security_invoker = true`) |
| Funciones de negocio (`public`, `SECURITY INVOKER`) | 12 | F02: `resolve_property_by_slugs`, `get_effective_setting`, `resolve_property_catalog` (legado intacto); F05: 3 resolvers efectivos (`resolve_property_catalog_full`, `resolve_property_categories`, `resolve_article_options`), 5 resolvers admin (`*_admin`), `assert_article_selection_valid` (detalle abajo; todas `search_path = ''`) |
| Funciones de seguridad/RPC (`public`, `SECURITY DEFINER`) | 49 | Helpers de autorización/RLS, RPCs de administración auditadas, RPCs de catálogo F05 y procedimientos privilegiados de `platform_owner` (detalle abajo y en [RLS_POLICIES.md](../security/RLS_POLICIES.md)) |
| Funciones internas (`app`) | 28 | 15 `SECURITY DEFINER` (triggers de perfil/membresías/roles/auditoría/cascada/protección, `write_audit_log` y `log_catalog_availability_change`) y 13 `SECURITY INVOKER` (helpers/triggers F02/F05); esquema no expuesto por la API |
| Triggers | 57 | 56 en `public` (F02 + F03 + F05) + 1 en `auth.users` (`on_auth_user_created`); ver tablas por tabla |
| Restricciones | 240 | PK, FK, UNIQUE, CHECK (incluye seguridad F03 y dominio de catálogos F05) |
| Índices | 89 | Incluye los índices implícitos de PK/UNIQUE, únicos parciales y los índices de categorías/opciones/histórico F05 |
| Políticas RLS | 75 + 4 Storage | RLS en las 23 tablas de `public`; 75 políticas explícitas SELECT/INSERT/UPDATE/DELETE solo para `authenticated`; 0 para `anon`/`PUBLIC`; 0 `USING (true)`; 4 políticas en `storage.objects` (1 lectura pública + 3 escritura autenticada del bucket `catalog-images`) |
| Secuencias | 1 | `public.security_audit_log_id_seq`, creada por `security_audit_log.id` (`bigint GENERATED ALWAYS AS IDENTITY`); el resto de identificadores son `uuid` con `gen_random_uuid()`. Uso/`SELECT`/`UPDATE` solo para `postgres` y `service_role`; sin acceso para `anon`/`PUBLIC`/`authenticated` |

Todos los identificadores principales son `uuid` generados con `gen_random_uuid()`. Los nombres/descripciones base son `text` con idioma `pt-BR`; en catálogos F05 se acompañan de mapas JSONB `*_translations` (`pt-BR`/`es`/`en`) validados. Los campos JSONB están acotados por tipo y tamaño y **no sustituyen relaciones**.

## Diagrama entidad-relación

```mermaid
erDiagram
  organizations ||--o{ properties : "tiene"
  organizations ||--o{ organization_settings : "configura"
  setting_definitions ||--o{ organization_settings : "define"
  setting_definitions ||--o{ property_settings : "define"
  properties ||--o{ property_settings : "sobrescribe"
  organizations ||--o{ floors : "agrupa"
  properties ||--o{ floors : "contiene"
  floors |o--o{ rooms : "ubicación opcional"
  properties ||--o{ rooms : "contiene"
  departments ||--o{ property_departments : "se habilita"
  properties ||--o{ property_departments : "ofrece"
  organizations ||--o{ catalogs : "alcance"
  properties |o--o{ catalogs : "catálogo local"
  departments ||--o{ catalogs : "clasifica"
  organizations ||--o{ articles : "alcance"
  properties |o--o{ articles : "artículo propio"
  departments ||--o{ articles : "clasifica"
  catalogs ||--o{ catalog_articles : "agrupa"
  articles ||--o{ catalog_articles : "pertenece"
  organizations ||--o{ catalog_categories : "alcance"
  properties |o--o{ catalog_categories : "categoría local"
  departments ||--o{ catalog_categories : "clasifica"
  catalog_categories |o--o{ articles : "categoriza"
  article_variant_groups |o--o{ article_variants : "variantes"
  article_addon_groups |o--o{ article_addons : "complementos"
  organizations ||--o{ catalog_availability_history : "alcance"
  properties |o--o{ catalog_availability_history : "scope property"
  articles ||--o{ catalog_availability_history : "historial"
  catalogs |o--o{ catalog_availability_history : "origen"

  organizations {
    uuid id PK
    text name
    text slug UK
    text legal_name
    text status
    text default_locale
    text_list supported_locales
    text timezone
    timestamptz created_at
    timestamptz updated_at
  }

  properties {
    uuid id PK
    uuid organization_id FK
    text name
    text slug
    text code
    text timezone "NULL = heredar"
    text default_locale "NULL = heredar"
    text_list supported_locales "NULL = heredar"
    text status
    text address
    text currency "F05: ISO 4217, default BRL"
    timestamptz created_at
    timestamptz updated_at
  }

  setting_definitions {
    text key PK
    text value_type
    jsonb default_value
    text description
    timestamptz created_at
    timestamptz updated_at
  }

  organization_settings {
    uuid organization_id PK,FK
    text key PK,FK
    jsonb value
    timestamptz created_at
    timestamptz updated_at
  }

  property_settings {
    uuid property_id PK,FK
    uuid organization_id FK
    text key PK,FK
    jsonb value
    timestamptz created_at
    timestamptz updated_at
  }

  departments {
    uuid id PK
    text key UK
    text default_name
    text description
    bool is_system
    timestamptz created_at
    timestamptz updated_at
  }

  property_departments {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK
    uuid department_id FK
    text display_name "NULL = heredar"
    text description "NULL = heredar"
    bool is_enabled
    int sort_order
    jsonb settings
    timestamptz created_at
    timestamptz updated_at
  }

  floors {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK
    text name
    int floor_number
    int sort_order
    timestamptz created_at
    timestamptz updated_at
  }

  rooms {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK
    uuid floor_id FK "opcional"
    text room_number
    text room_type
    text status
    jsonb metadata
    timestamptz created_at
    timestamptz updated_at
  }

  catalogs {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK "NULL = plantilla org"
    uuid department_id FK
    text name
    text guest_name "F05"
    jsonb name_translations "F05"
    jsonb guest_name_translations "F05"
    text description
    jsonb description_translations "F05"
    text_list supported_locales "F05"
    int sort_order "F05"
    jsonb settings "F05"
    text scope "F05 generado"
    bool is_active
    timestamptz created_at
    timestamptz updated_at
  }

  articles {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK "NULL = compartido org"
    uuid department_id FK
    text key
    text name
    text guest_name "F05"
    jsonb name_translations "F05"
    jsonb guest_name_translations "F05"
    text description
    jsonb description_translations "F05"
    text staff_description "F05"
    text image_url "≤500, sin data:"
    text item_type "F05 service|maintenance"
    text unit "F05"
    int min_quantity "F05"
    int max_quantity "F05"
    numeric price_amount "F05 nullable"
    int prep_minutes "F05 nullable"
    text guest_info "F05"
    bool is_active
    bool is_available "F05"
    text unavailable_reason "F05"
    timestamptz unavailable_until "F05"
    uuid category_id FK "F05 SET NULL"
    int sort_order
    jsonb availability
    timestamptz created_at
    timestamptz updated_at
  }

  catalog_articles {
    uuid catalog_id PK,FK
    uuid article_id PK,FK
    text name_override
    text guest_name_override "F05"
    jsonb name_translations_override "F05"
    jsonb guest_name_translations_override "F05"
    text description_override
    jsonb description_translations_override "F05"
    text staff_description_override "F05"
    text image_url_override
    int sort_order_override
    bool is_active_override
    bool is_available_override "F05"
    text unavailable_reason_override "F05"
    timestamptz unavailable_until_override "F05"
    jsonb availability_override
    int min_quantity_override "F05"
    int max_quantity_override "F05"
    text unit_override "F05"
    numeric price_override_amount "F05"
    uuid category_id_override FK "F05 SET NULL"
    int prep_minutes_override "F05"
    text guest_info_override "F05"
    timestamptz created_at
    timestamptz updated_at
  }

  catalog_categories {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK "NULL = org; NOT NULL = local"
    uuid department_id FK
    text key
    text internal_name
    text name
    jsonb name_translations
    text description
    jsonb description_translations
    text image_url
    int sort_order
    bool is_active
    jsonb metadata
    text scope "generado org|property"
    timestamptz created_at
    timestamptz updated_at
  }

  article_variant_groups {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK "NULL = org"
    uuid article_id FK
    text key
    text name
    jsonb name_translations
    text description
    bool is_required
    int min_selections
    int max_selections
    int sort_order
    bool is_active
    text scope "generado"
    timestamptz created_at
    timestamptz updated_at
  }

  article_variants {
    uuid id PK
    uuid group_id FK
    text key
    text name
    jsonb name_translations
    text description
    numeric price_adjustment "firmado ±9999999.99"
    bool is_available
    int sort_order
    bool is_active
    timestamptz created_at
    timestamptz updated_at
  }

  article_addon_groups {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK "NULL = org"
    uuid article_id FK
    text key
    text name
    jsonb name_translations
    text description
    bool is_required
    int min_selections
    int max_selections
    int sort_order
    bool is_active
    text scope "generado"
    timestamptz created_at
    timestamptz updated_at
  }

  article_addons {
    uuid id PK
    uuid group_id FK
    text key
    text name
    jsonb name_translations
    text description
    numeric price_amount "0..9999999.99 nullable"
    bool is_available
    int sort_order
    bool is_active
    timestamptz created_at
    timestamptz updated_at
  }

  catalog_availability_history {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK "nullable"
    uuid article_id FK
    uuid catalog_id FK "nullable SET NULL"
    text scope "organization|property"
    bool is_available
    text reason
    timestamptz unavailable_until
    uuid changed_by FK
    timestamptz created_at
  }
```

> Las líneas `article_variant_groups`/`article_addon_groups` → `articles` no se dibujan como relación Mermaid separada para no cruzar el diagrama; ambas tablas tienen `article_id uuid NOT NULL` con FK compuesta a `articles`. En Mermaid `text_list` representa `text[]`.

> En Mermaid, `text_list` representa `text[]` (PostgreSQL). Las relaciones de propiedad/organización se materializan con **FK compuestas** que no se dibujan como líneas separadas; ver [RELATIONSHIPS.md](RELATIONSHIPS.md).

## Tenencia y configuración

### `organizations` — tenant raíz

Cadena hotelera u hotel independiente. Es la raíz de aislamiento multi-tenant.

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | `gen_random_uuid()` |
| `name` | `text NOT NULL` | 1–160 caracteres sin espacios externos |
| `slug` | `text NOT NULL UNIQUE` | Formato `^[a-z0-9]+(-[a-z0-9]+)*$`, 2–63; único global |
| `legal_name` | `text NULL` | 1–200 caracteres si existe |
| `status` | `text NOT NULL DEFAULT 'active'` | `active` \| `suspended` |
| `default_locale` | `text NOT NULL DEFAULT 'pt-BR'` | Formato BCP-47 simplificado; debe estar en `supported_locales` |
| `supported_locales` | `text[] NOT NULL DEFAULT {pt-BR,es,en}` | 1–10 elementos, sin `NULL`, incluye `default_locale` |
| `timezone` | `text NOT NULL DEFAULT 'UTC'` | Validada contra `pg_timezone_names` por trigger |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | `updated_at` mantenido por trigger |

- Trigger `trg_organizations_enforce_config`: valida timezone IANA, coherencia de locales y evita que un cambio de `supported_locales` deje inconsistente a una propiedad que herede locales.
- La configuración general de la organización (locales y timezone) es explícita en columnas; el resto de ajustes extensibles vive en `organization_settings`.

### `properties` — propiedades físicas (hoteles)

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL FK → organizations(id)` | `ON DELETE RESTRICT`; **inmutable** |
| `name` | `text NOT NULL` | 1–160 |
| `slug` | `text NOT NULL` | Formato igual al de organización; único por `(organization_id, slug)` |
| `code` | `text NULL` | Código operativo opcional (`CWB01`), formato `^[A-Za-z0-9][A-Za-z0-9_-]{0,19}$`; único por `(organization_id, code)` |
| `timezone` | `text NULL` | IANA si existe; `NULL` = heredar de la organización |
| `default_locale` | `text NULL` | `NULL` = heredar; si existe debe pertenecer a los locales efectivos soportados |
| `supported_locales` | `text[] NULL` | `NULL` = heredar; 1–10 elementos sin `NULL` |
| `status` | `text NOT NULL DEFAULT 'active'` | `active` \| `suspended` (desactivación lógica) |
| `address` | `text NULL` | ≤ 500 caracteres; texto libre |
| `currency` | `text NOT NULL DEFAULT 'BRL'` | **F05**: código ISO 4217 (`^[A-Z]{3}$`); moneda usada para formatear precios de catálogo de la propiedad |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Restricciones únicas: `(organization_id, slug)`, `(organization_id, code)` (`UNIQUE` permite varios `NULL` en `code`) y `(id, organization_id)` para ser destino de FK compuestas hijas.
- Trigger `trg_properties_enforce_config` + `enforce_immutable_columns('organization_id')`: valida timezone/locales efectivos y bloquea cambiar de organización.
- Vista `property_effective_config`: resuelve timezone y locales efectivos con su origen (`property` \| `organization`).
- El slug de propiedad solo es único dentro de la organización; la URL lógica se resuelve con `resolve_property_by_slugs(org_slug, property_slug)` para evitar colisiones entre tenants.

### `setting_definitions` — catálogo de ajustes del sistema

| Columna | Tipo | Notas |
| --- | --- | --- |
| `key` | `text PK` | Formato `dominio.clave` (`^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$`), ≤ 80 |
| `value_type` | `text NOT NULL` | `boolean` \| `integer` \| `text` \| `json` |
| `default_value` | `jsonb NOT NULL` | Debe coincidir con `value_type`; ≤ 4096 bytes |
| `description` | `text NOT NULL` | ≤ 500 (por defecto `''`) |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Trigger `trg_setting_definitions_enforce_rules`: `value_type` y `key` inmutables en `UPDATE`; el `default_value` sí puede actualizarse si mantiene el tipo.
- Definiciones sembradas en desarrollo: `catalog.inherit_from_organization` y `catalog.allow_property_overrides` (boolean, `true`). En producción deben promoverse con una migración de datos controlada, no con `seed.sql` (ver [MIGRATIONS.md](MIGRATIONS.md)).

### `organization_settings`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `organization_id` | `uuid NOT NULL` | PK compuesta; FK → `organizations(id)` `ON DELETE CASCADE` |
| `key` | `text NOT NULL` | PK compuesta; FK → `setting_definitions(key)` `ON DELETE RESTRICT` |
| `value` | `jsonb NOT NULL` | ≤ 4096 bytes; tipo validado contra la definición |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

### `property_settings`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `property_id` | `uuid NOT NULL` | PK compuesta; FK compuesta `(property_id, organization_id) → properties(id, organization_id)` `ON DELETE CASCADE` |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE CASCADE`; garantiza coherencia de tenant |
| `key` | `text NOT NULL` | PK compuesta; FK → `setting_definitions(key)` `ON DELETE RESTRICT` |
| `value` | `jsonb NOT NULL` | ≤ 4096 bytes; tipo validado contra la definición |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Los `ON DELETE CASCADE` de settings aplican solo a la configuración de una organización/propiedad que se elimina; no a datos operativos (ver reglas de borrado más abajo).
- `property_settings` **solo guarda overrides**; no se copian los valores de organización.

## Departamentos

### `departments` — catálogo global con clave estable

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `key` | `text NOT NULL UNIQUE` | Clave estable e inmutable: `^[a-z][a-z0-9_]{1,39}$` |
| `default_name` | `text NOT NULL` | 1–120 caracteres |
| `description` | `text NULL` | ≤ 500 |
| `is_system` | `boolean NOT NULL DEFAULT false` | Los departamentos base del sistema no se pueden eliminar ni degradar |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Claves base sembradas: `governance` (Governança), `maintenance` (Manutenção), `room_service` (Serviço de Quarto), todas `is_system = true`.
- El modelo es extensible: se pueden insertar filas con claves nuevas; la clave es la referencia estable y el nombre visible puede cambiar.
- Trigger `trg_departments_enforce_rules`: bloquea cambio de `key`, degradar `is_system` y eliminar departamentos de sistema.

### `property_departments` — departamentos habilitados por propiedad

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)`; FK compuesta con `property_id`; inmutable |
| `property_id` | `uuid NOT NULL` | FK compuesta `(property_id, organization_id) → properties(id, organization_id)` `ON DELETE RESTRICT`; inmutable |
| `department_id` | `uuid NOT NULL` | FK → `departments(id)` `ON DELETE RESTRICT`; inmutable |
| `display_name` | `text NULL` | Nombre local; `NULL` = heredar `departments.default_name`; 1–120 si existe |
| `description` | `text NULL` | `NULL` = heredar; ≤ 500 |
| `is_enabled` | `boolean NOT NULL DEFAULT true` | Permite activar/desactivar por propiedad de forma independiente |
| `sort_order` | `integer NOT NULL DEFAULT 0` | 0–10000 |
| `settings` | `jsonb NOT NULL DEFAULT '{}'` | Objeto ≤ 4096 bytes |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Único: `(property_id, department_id)` — un departamento no se repite en la misma propiedad; dos propiedades pueden habilitarlo/deshabilitarlo por separado.
- Vista `property_departments_effective`: nombre/descripción efectivos y su origen (`property` \| `department`).
- Triggers: `updated_at` e inmutabilidad de `organization_id`, `property_id`, `department_id`.

## Pisos y habitaciones

### `floors`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT`; inmutable |
| `property_id` | `uuid NOT NULL` | FK compuesta `(property_id, organization_id) → properties(id, organization_id)` `ON DELETE RESTRICT`; inmutable |
| `name` | `text NOT NULL` | 1–80 |
| `floor_number` | `integer NOT NULL` | −10..200; numeración libre por hotel (0, −1, 1, 2, …) |
| `sort_order` | `integer NOT NULL DEFAULT 0` | 0–10000 |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Únicos: `(property_id, floor_number)` (misma numeración puede existir en otra propiedad), y `(id, property_id, organization_id)` como destino de la FK compuesta de `rooms`.
- Índice `idx_floors_organization_id`.

### `rooms`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT`; inmutable |
| `property_id` | `uuid NOT NULL` | FK compuesta con `organization_id`; inmutable |
| `floor_id` | `uuid NULL` | Opcional; FK compuesta `(floor_id, property_id, organization_id) → floors(id, property_id, organization_id)` `ON DELETE RESTRICT` (MATCH SIMPLE: si es `NULL` no se comprueba) |
| `room_number` | `text NOT NULL` | 1–20; `^[A-Za-z0-9][A-Za-z0-9._-]*$`; único por `(property_id, room_number)` |
| `room_type` | `text NULL` | Texto libre 1–80 (p. ej. `standard`, `superior`, `deluxe`) |
| `status` | `text NOT NULL DEFAULT 'active'` | `active` \| `inactive` (desactivación lógica preferida) |
| `metadata` | `jsonb NOT NULL DEFAULT '{}'` | Objeto ≤ 2048 bytes; información complementaria, no relaciones |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Un piso de la habitación debe ser de la **misma propiedad y organización**; la FK compuesta triple lo garantiza en base de datos.
- Índices: `idx_rooms_organization_id` y `idx_rooms_floor_tenant (floor_id, property_id, organization_id) WHERE floor_id IS NOT NULL`; `uq_rooms_property_room_number` ya cubre la búsqueda exacta y el listado ordenado por número dentro de la propiedad.
- No existe todavía la tabla `stays` (estancias); se añadirá en la Ficha 06+.
- Triggers: `updated_at` e inmutabilidad de `organization_id`, `property_id`.

## Catálogos y artículos (base F02 + extensión F05)

La estructura base de F02 (`catalogs`, `articles`, `catalog_articles` y la resolución legada de herencia) se amplía en la Ficha 05 con categorías, textos multiidioma, precios/unidades, disponibilidad con motivo/fecha/histórico, variantes/complementos e imágenes en Storage. Contratos, límites y resolución detallada en [CATALOGS.md](../catalogs/CATALOGS.md) e [INHERITANCE.md](../catalogs/INHERITANCE.md).

### `catalogs`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT`; inmutable |
| `property_id` | `uuid NULL` | `NULL` = plantilla compartida de la organización; `NOT NULL` = catálogo local de esa propiedad. FK compuesta con `organization_id` → `properties(id, organization_id)` `ON DELETE RESTRICT`; inmutable |
| `department_id` | `uuid NOT NULL` | FK → `departments(id)` `ON DELETE RESTRICT`; inmutable |
| `name` | `text NOT NULL` | 1–160 |
| `guest_name` | `text NULL` | **F05**: nombre visible al huésped si difiere del interno; 1–160 |
| `name_translations`, `guest_name_translations` | `jsonb NOT NULL DEFAULT '{}'` | **F05**: mapas `pt-BR`/`es`/`en` validados (≤160 por valor, ≤4096 bytes) |
| `description` | `text NULL` | ≤ 500 |
| `description_translations` | `jsonb NOT NULL DEFAULT '{}'` | **F05**: mapa validado (≤500 por valor) |
| `supported_locales` | `text[] NOT NULL DEFAULT {pt-BR,es,en}` | **F05**: subconjunto de los 3 locales, 1–3 |
| `sort_order` | `integer NOT NULL DEFAULT 0` | **F05**: 0–10000 |
| `settings` | `jsonb NOT NULL DEFAULT '{}'` | **F05**: objeto ≤ 4096 bytes |
| `scope` | `text GENERATED ALWAYS AS (case when property_id is null then 'organization' else 'property' end) STORED` | **F05**: ámbito derivado |
| `is_active` | `boolean NOT NULL DEFAULT true` | |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Restricción clave: `UNIQUE NULLS NOT DISTINCT (organization_id, property_id, department_id)` — como máximo una plantilla de organización por departamento y un catálogo local por propiedad y departamento.
- Índices: `idx_catalogs_property_tenant (property_id, organization_id) WHERE property_id IS NOT NULL` y `idx_catalogs_department_id`.
- Triggers: `trg_catalogs_set_updated_at`, `trg_catalogs_immutable_scope` (F05: `scope`/`property_id`/tenant inmutables).

### `articles`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT` |
| `property_id` | `uuid NULL` | `NULL` = artículo compartido por la organización; `NOT NULL` = artículo propio de esa propiedad. FK compuesta con `organization_id` → `properties(id, organization_id)` `ON DELETE RESTRICT` |
| `department_id` | `uuid NOT NULL` | FK → `departments(id)` `ON DELETE RESTRICT` |
| `key` | `text NOT NULL` | Clave estable e inmutable `^[a-z][a-z0-9_]{1,59}$` |
| `name` | `text NOT NULL` | 1–160 |
| `guest_name` | `text NULL` | **F05**: nombre para huésped; 1–160 |
| `name_translations`, `guest_name_translations` | `jsonb NOT NULL DEFAULT '{}'` | **F05**: mapas validados (≤160) |
| `description` | `text NULL` | ≤ 500 |
| `description_translations` | `jsonb NOT NULL DEFAULT '{}'` | **F05**: mapa validado (≤500) |
| `staff_description` | `text NULL` | **F05**: descripción interna/equipo; ≤ 500 |
| `image_url` | `text NULL` | ≤ 500, no vacía y **sin `data:`** (F05) |
| `item_type` | `text NOT NULL DEFAULT 'service'` | **F05**: `service` \| `maintenance` |
| `unit` | `text NOT NULL DEFAULT 'unit'` | **F05**: `unit` \| `serving` \| `bottle` \| `person` \| `kit` |
| `min_quantity` / `max_quantity` | `integer NOT NULL DEFAULT 1` | **F05**: 1–999 y `max_quantity >= min_quantity` |
| `price_amount` | `numeric(12,2) NULL` | **F05**: 0–9 999 999,99; moneda de la propiedad |
| `prep_minutes` | `integer NULL` | **F05**: 0–1440 |
| `guest_info` | `text NULL` | **F05**: info extra al huésped; ≤ 500 |
| `is_active` | `boolean NOT NULL DEFAULT true` | |
| `is_available` | `boolean NOT NULL DEFAULT true` | **F05**: disponibilidad base |
| `unavailable_reason` | `text NULL` | **F05**: ≤ 200 |
| `unavailable_until` | `timestamptz NULL` | **F05**: no disponible hasta la fecha (si es futura) |
| `category_id` | `uuid NULL` | **F05**: FK → `catalog_categories(id)` `ON DELETE SET NULL`; misma org y departamento, no de otra propiedad |
| `sort_order` | `integer NOT NULL DEFAULT 0` | 0–10000 |
| `availability` | `jsonb NOT NULL DEFAULT '{"mode":"always"}'` | Objeto ≤ 2048 bytes; `mode` ∈ `always` \| `scheduled` \| `unavailable` (campo F02 conservado) |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Unicidad por ámbito con índices parciales:
  - `uq_articles_org_department_key (organization_id, department_id, key) WHERE property_id IS NULL`
  - `uq_articles_property_department_key (property_id, department_id, key) WHERE property_id IS NOT NULL`
- Trigger `trg_articles_enforce_scope_rules`: `organization_id`, `property_id`, `department_id` y `key` inmutables; propiedad de la organización; colisiones de `key` entre artículo compartido y de propiedad (con `pg_advisory_xact_lock`).
- Trigger `trg_articles_enforce_catalog_rules` (**F05**, `app.enforce_article_catalog_rules`): si `category_id` no es NULL, la categoría debe ser de la misma organización y departamento, y no puede ser una categoría local de otra propiedad.
- Trigger `trg_articles_log_availability` (**F05**): registra cambios de disponibilidad en `catalog_availability_history`.
- Índices `idx_articles_organization_id`, `idx_articles_department_id` y **`idx_articles_category_id`** (F05).

### `catalog_articles`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `catalog_id` | `uuid NOT NULL` | PK compuesta; FK → `catalogs(id)` `ON DELETE CASCADE` (solo elimina membresías del catálogo) |
| `article_id` | `uuid NOT NULL` | PK compuesta; FK → `articles(id)` `ON DELETE RESTRICT` |
| `name_override` | `text NULL` | Solo catálogos de propiedad; 1–160 |
| `guest_name_override` | `text NULL` | **F05**: 1–160 |
| `name_translations_override`, `guest_name_translations_override` | `jsonb NULL` | **F05**: mapas validados; NULL = heredar |
| `description_override` | `text NULL` | `NULL` = heredar; `''` = vaciar explícitamente; ≤ 500 |
| `description_translations_override` | `jsonb NULL` | **F05** |
| `staff_description_override` | `text NULL` | **F05**: ≤ 500 |
| `image_url_override` | `text NULL` | `NULL` = heredar; `''` = vaciar explícitamente; ≤ 500; sin `data:` |
| `sort_order_override` | `integer NULL` | 0–10000 |
| `is_active_override` | `boolean NULL` | `false` oculta el artículo heredado en esta propiedad |
| `is_available_override` | `boolean NULL` | **F05**: disponibilidad local |
| `unavailable_reason_override` | `text NULL` | **F05**: ≤ 200 |
| `unavailable_until_override` | `timestamptz NULL` | **F05** |
| `availability_override` | `jsonb NULL` | Objeto ≤ 2048 bytes con la misma forma que `articles.availability` |
| `min_quantity_override`, `max_quantity_override` | `integer NULL` | **F05**: 1–999, ambos o ninguno, `max >= min` |
| `unit_override` | `text NULL` | **F05**: `unit` \| `serving` \| `bottle` \| `person` \| `kit` |
| `price_override_amount` | `numeric(12,2) NULL` | **F05**: 0–9 999 999,99 |
| `category_id_override` | `uuid NULL` | **F05**: FK → `catalog_categories(id)` `ON DELETE SET NULL`; categoría visible en el ámbito de la propiedad |
| `prep_minutes_override` | `integer NULL` | **F05**: 0–1440 |
| `guest_info_override` | `text NULL` | **F05**: ≤ 500 |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Trigger `trg_catalog_articles_enforce_rules` (`app.enforce_catalog_article_rules`, actualizado F05):
  - `(catalog_id, article_id)` inmutable.
  - Catálogo y artículo deben pertenecer a la misma organización y al mismo departamento.
  - Catálogo de organización (`catalogs.property_id IS NULL`): solo artículos compartidos y **cero overrides**.
  - Catálogo de propiedad: solo artículos compartidos por su organización o artículos propios de esa misma propiedad (nunca de otra propiedad); `category_id_override` debe ser una categoría de la org del departamento o local de esa propiedad.
- Trigger `trg_catalog_articles_log_availability` (**F05**): registra cambios de disponibilidad local en `catalog_availability_history` (si los overrides son NULL registra la disponibilidad efectiva del artículo).
- Índice `idx_catalog_articles_article_id` (búsqueda de membresías por artículo; la PK cubre `catalog_id`).

### `catalog_categories` (F05)

Categorías (p. ej. secciones de un menú de room service) de plantilla de organización (`property_id NULL`) o locales de una propiedad (`property_id NOT NULL`), con la misma `key` reemplazando a la de org al resolver.

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT`; inmutable |
| `property_id` | `uuid NULL` | `NULL` = org; `NOT NULL` = local. FK compuesta `(property_id, organization_id) → properties(id, organization_id)` `ON DELETE RESTRICT`; inmutable |
| `department_id` | `uuid NOT NULL` | FK → `departments(id)` `ON DELETE RESTRICT`; inmutable |
| `key` | `text NOT NULL` | `^[a-z][a-z0-9_]{1,59}$`; inmutable |
| `internal_name` | `text NOT NULL` | 1–160 |
| `name` | `text NOT NULL` | Nombre visible; 1–160 |
| `name_translations` | `jsonb NOT NULL DEFAULT '{}'` | `app.is_valid_i18n_map(..., 160)` |
| `description` | `text NULL` | ≤ 500 |
| `description_translations` | `jsonb NOT NULL DEFAULT '{}'` | `app.is_valid_i18n_map(..., 500)` |
| `image_url` | `text NULL` | ≤ 500, no vacía, sin `data:` |
| `sort_order` | `integer NOT NULL DEFAULT 0` | 0–10000 |
| `is_active` | `boolean NOT NULL DEFAULT true` | |
| `metadata` | `jsonb NOT NULL DEFAULT '{}'` | Objeto ≤ 2048 bytes |
| `scope` | `text GENERATED ALWAYS AS (case when property_id is null then 'organization' else 'property' end) STORED` | Ámbito derivado |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Único: `(organization_id, property_id, department_id, key)` con `NULLS NOT DISTINCT`; un catálogo/departamento no repite clave en el mismo ámbito.
- Índice adicional `(property_id, organization_id, department_id)` para consultas locales.
- Triggers: `trg_catalog_categories_set_updated_at`, `trg_catalog_categories_immutable_scope` (`property_id`, `department_id`, `key`, `organization_id` inmutables).

### Variantes y complementos (F05)

`article_variant_groups` / `article_addon_groups` definen grupos de selección de un artículo en ámbito organización (`property_id NULL`, solo para artículos compartidos) o propiedad (`property_id` de un artículo propio o compartido de esa propiedad). `article_variants` / `article_addons` contienen las opciones de cada grupo.

| Columna (ambas tablas de grupos) | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT`; inmutable |
| `property_id` | `uuid NULL` | `NULL` = org; FK compuesta con `organization_id` → `properties`; inmutable |
| `article_id` | `uuid NOT NULL` | FK compuesta → `articles(id, organization_id, property_id)` `ON DELETE CASCADE`; inmutable |
| `key` | `text NOT NULL` | `^[a-z][a-z0-9_]{1,59}$`; inmutable |
| `name` | `text NOT NULL` | 1–160 |
| `name_translations` | `jsonb NOT NULL DEFAULT '{}'` | validada (≤160) |
| `description` | `text NULL` | ≤ 500 |
| `is_required` | `boolean NOT NULL DEFAULT false` | `true ⇒ min_selections >= 1`; `false ⇒ min_selections = 0` |
| `min_selections` / `max_selections` | `integer NOT NULL DEFAULT 0` / `1` | `min` 0–50; `max` 1–50; `max >= min` |
| `sort_order` | `integer NOT NULL DEFAULT 0` | 0–10000 |
| `is_active` | `boolean NOT NULL DEFAULT true` | |
| `scope` | `text GENERATED` | `organization` \| `property` |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Único `(organization_id, property_id, article_id, key)` `NULLS NOT DISTINCT` + índice único `(article_id, organization_id, property_id, key)`.
- Triggers: `trg_article_variant_groups_updated_at`/`trg_article_addon_groups_updated_at`, `trg_article_variant_groups_immutable`/`trg_article_addon_groups_immutable` (`scope`/`key`/`property_id`/`article_id` inmutables), `trg_article_variant_groups_rules`/`trg_article_addon_groups_rules` (`app.enforce_article_option_group_rules`: coherencia de org, grupo de org solo para artículo compartido, grupo local no puede apuntar a artículo de otra propiedad).

| Columna (`article_variants`) | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `group_id` | `uuid NOT NULL` | FK → `article_variant_groups(id)` `ON DELETE CASCADE`; inmutable |
| `key` | `text NOT NULL` | `^[a-z][a-z0-9_]{1,59}$`; única por `(group_id, key)`; inmutable |
| `name` / `name_translations` | `text` / `jsonb` | 1–160; mapa validado |
| `description` | `text NULL` | ≤ 500 |
| `price_adjustment` | `numeric(12,2) NOT NULL DEFAULT 0` | Firmado, ±9 999 999,99 |
| `is_available` / `is_active` | `boolean NOT NULL DEFAULT true` | |
| `sort_order` | `integer NOT NULL DEFAULT 0` | 0–10000 |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

`article_addons` es análoga salvo el precio: `price_amount numeric(12,2) NULL` (0–9 999 999,99). Ambas tablas tienen triggers de `updated_at` e inmutabilidad de `key`/`group_id`.

### `catalog_availability_history` (F05)

Histórico **append-only** de cambios de disponibilidad de artículos (ámbito organización o propiedad).

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT` |
| `property_id` | `uuid NULL` | `NULL` = cambio en artículo compartido; `NOT NULL` = cambio local. FK compuesta a `properties` |
| `article_id` | `uuid NOT NULL` | FK → `articles(id)` `ON DELETE CASCADE` |
| `catalog_id` | `uuid NULL` | FK → `catalogs(id)` `ON DELETE SET NULL` |
| `scope` | `text NOT NULL` | `organization` \| `property` (CHECK coherente con `property_id`) |
| `is_available` | `boolean NOT NULL` | Disponibilidad tras el cambio |
| `reason` | `text NULL` | ≤ 200 |
| `unavailable_until` | `timestamptz NULL` | |
| `changed_by` | `uuid NULL` | FK → `auth.users(id)` `ON DELETE SET NULL` (`auth.uid()` del actor) |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` | |

- Índices: `(article_id, created_at DESC)`, `(organization_id, created_at DESC)` y parcial `(property_id, created_at DESC) WHERE property_id IS NOT NULL`.
- Escrita **solo** por `app.log_catalog_availability_change()` (trigger `SECURITY DEFINER`); `EXECUTE` de esa función solo `service_role`. Sin `UPDATE`/`DELETE` para `authenticated`; solo política `SELECT` acotada por `can_access_availability_history(article_id, property_id)`.

### Contratos de lectura y escritura (F05)

Resumen; firmas y reglas completas en [CATALOGS.md](../catalogs/CATALOGS.md):

- **Resolvers efectivos (`SECURITY INVOKER`, `STABLE`)**: `resolve_property_catalog_full(property, department_key)` (todos los campos + `currency` + `is_available` calculado + `options` + `origin` + `is_customized`), `resolve_property_categories(property, department_key)` y `resolve_article_options(property, article_id)`. El legado `resolve_property_catalog(property, department_key)` no cambió.
- **Resolvers de administración**: `resolve_property_catalog_admin`, `resolve_organization_catalog_admin`, `resolve_property_categories_admin`, `resolve_organization_categories_admin`, `resolve_article_options_admin`; incluyen inactivos/deshabilitados y exponen orígenes (`organization` \| `property_customized` \| `property` \| `property_disabled`).
- **RPCs `SECURITY DEFINER` F05**: `save_catalog_article_customization` (upsert de overrides locales), `set_catalog_article_availability`, `set_catalog_article_active`, `set_catalog_article_sort_order`, `save_article_option_groups` (reemplazo transaccional de grupos/opciones).
- **Helper `SECURITY INVOKER`**: `assert_article_selection_valid(property, article, variant_ids, addon_ids)` para validar selecciones de variantes/complementos en pedidos futuros.
- **Helpers `SECURITY DEFINER` F05**: `can_access_catalog_article_scope`, `can_manage_catalog_article_scope`, `can_access_variant_group`, `can_manage_variant_group`, `can_access_addon_group`, `can_manage_addon_group`, `can_access_availability_history`, `can_manage_catalog_image_path`.

### Imágenes en Storage (F05)

Bucket `catalog-images` (`public = true`, `file_size_limit = 2097152`, MIME `image/jpeg`, `image/png`, `image/webp`, `image/avif`) con 4 políticas en `storage.objects`: `catalog_images_select_public` (SELECT público del bucket) e INSERT/UPDATE/DELETE `catalog_images_*_authorized` para `authenticated` con `bucket_id = 'catalog-images' AND can_manage_catalog_image_path(name)`. Ruta `org/{organization_uuid}/property/{property_uuid|shared}/department/{department_key}/{uuid}.{ext}`. Detalle en [IMAGES.md](../catalogs/IMAGES.md).

## Modelo de seguridad (Ficha 03)

La Ficha 03 añade cinco tablas en `public` para identidades de staff, pertenencia multi-tenant, roles relacionales y auditoría. El diagrama ER completo de este submodelo, la matriz de permisos y la autoridad de las RPCs están en [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md#2-modelo-relacional-y-diagrama); las políticas y privilegios efectivos, en [RLS_POLICIES.md](../security/RLS_POLICIES.md).

### `user_profiles` — perfil 1:1 con Supabase Auth

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | FK → `auth.users(id)` `ON DELETE CASCADE`; sin contraseñas ni credenciales |
| `display_name` | `text NOT NULL` | 1–160 sin espacios externos; por defecto nombre de metadatos o prefijo del email |
| `avatar_url` | `text NULL` | ≤ 500 si existe |
| `locale` | `text NOT NULL DEFAULT 'pt-BR'` | Formato BCP-47 simplificado |
| `status` | `text NOT NULL DEFAULT 'active'` | `active` \| `disabled` |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | `updated_at` por trigger |

- Trigger `on_auth_user_created` (`AFTER INSERT ON auth.users`) ejecuta `app.handle_new_auth_user()` (`SECURITY DEFINER`, `search_path = ''`) y crea el perfil activo; se hizo backfill de usuarios existentes en la migración.
- `trg_user_profiles_enforce_rules`: bloquea `DELETE`, cambio de `id`/`created_at` y cambio de `status` por `authenticated`; solo `platform_owner`/`service_role` pueden cambiar `status` y el cambio se audita.
- `trg_user_profiles_audit_status`: registra `user.status_changed` en `security_audit_log`.

### `organization_memberships` — pertenencia a organización

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | `gen_random_uuid()` |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT` |
| `user_id` | `uuid NOT NULL` | FK → `user_profiles(id)` `ON DELETE RESTRICT` |
| `status` | `text NOT NULL DEFAULT 'active'` | `active` \| `revoked` |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Índice único parcial `uq_organization_memberships_active_user_org`: una membresía activa por `(organization_id, user_id)`; el historial revocado se conserva.
- No se borra (`DELETE` bloqueado); solo transición `active → revoked`. Revocar dispara cascada a `property_memberships` y `role_assignments` de esa org/usuario y audita `membership.revoked`.
- Triggers: `trg_organization_memberships_set_updated_at`, `..._enforce_rules`, `..._audit`, `..._cascade_revocation`.

### `property_memberships` — pertenencia a propiedad(es)

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | `gen_random_uuid()` |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT` |
| `property_id` | `uuid NOT NULL` | FK compuesta `(property_id, organization_id) → properties(id, organization_id)` `ON DELETE RESTRICT` e inmutable |
| `user_id` | `uuid NOT NULL` | FK → `user_profiles(id)` `ON DELETE RESTRICT` |
| `status` | `text NOT NULL DEFAULT 'active'` | `active` \| `revoked` |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Un usuario puede pertenecer a varias propiedades; índice único parcial `uq_property_memberships_active_user_property` (una activa por `property_id`+`user_id`).
- Trigger de reglas exige propiedad de la organización (FK compuesta) y membresía activa de organización; revocar revoca en cascada `role_assignments` de esa propiedad/usuario y audita.
- Triggers: `trg_property_memberships_set_updated_at`, `..._enforce_rules`, `..._audit`, `..._cascade_revocation`.

### `role_assignments` — asignaciones múltiples de rol

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | `gen_random_uuid()` |
| `user_id` | `uuid NOT NULL` | FK → `user_profiles(id)` `ON DELETE RESTRICT`; objetivo activo |
| `role_key` | `text NOT NULL` | `platform_owner` \| `organization_admin` \| `operations_admin` \| `reception` \| `department_admin` \| `operator` |
| `scope_type` | `text NOT NULL` | `platform` \| `organization` \| `property` \| `department` |
| `organization_id` | `uuid NULL` | FK → `organizations(id)`; `NULL` solo en `platform`; obligatorio en el resto |
| `property_id` | `uuid NULL` | FK compuesta `(property_id, organization_id)`; obligatorio en `property`/`department`; `NULL` en `platform`/`organization` |
| `property_department_id` | `uuid NULL` | FK compuesta `(property_department_id, property_id, organization_id)` → `property_departments(id, property_id, organization_id)`; obligatorio y único en `department` |
| `can_manage_operators` | `boolean NOT NULL DEFAULT false` | Solo puede ser `true` en `department_admin` |
| `can_change_priority` | `boolean NOT NULL DEFAULT false` | Solo puede ser `true` en `operator` |
| `granted_by` | `uuid NULL` | FK → `user_profiles(id)`; `NULL` solo en `platform_owner` (bootstrap privilegiado) |
| `created_at` | `timestamptz NOT NULL` | |
| `revoked_at` | `timestamptz NULL` | `NULL` = activa |
| `revoked_by` | `uuid NULL` | FK → `user_profiles(id)` |
| `revocation_reason` | `text NULL` | ≤ 500 |

- CHECK de forma/alcance: `platform_owner` solo con `scope_type = 'platform'` y todos los ámbitos `NULL`; `organization_admin`/`organization` solo con `organization_id`; `operations_admin`/`reception`/`property` con organización y propiedad; `department_admin`/`operator`/`department` con organización, propiedad y `property_department_id`, y coherencia de FKs compuestas.
- CHECK de flags y de autoasignación (`granted_by IS NULL OR granted_by <> user_id`); CHECK de revocación (si `revoked_at IS NULL` entonces `revoked_by`/`revocation_reason` nulos; si no, `revoked_at >= created_at`).
- Índices únicos parciales de asignación activa por usuario+rol+ámbito (permiten varias asignaciones simultáneas distintas, p. ej. `operator` en 2 departamentos y `reception` en otra propiedad); índices de apoyo por usuario/ámbito/rol.
- No hay `DELETE` (trigger `role_assignments_no_delete`); solo `UPDATE active → revoked`. `platform_owner` solo puede insertarse con `granted_by IS NULL` desde `platform_assign_owner`/`service_role`/`postgres`; el trigger de reglas exige membresías activas y ámbitos coherentes para el resto.
- Triggers: `trg_role_assignments_enforce_rules`, `trg_role_assignments_audit`.

### `security_audit_log` — auditoría inmutable

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `bigint PK` | `GENERATED ALWAYS AS IDENTITY` |
| `occurred_at` | `timestamptz NOT NULL DEFAULT now()` | |
| `event_type` | `text NOT NULL` | `role.assigned`, `role.revoked`, `user.status_changed`, `membership.granted`, `membership.revoked` |
| `resource_type` | `text NOT NULL` | `role_assignment`, `user_profile`, `organization_membership`, `property_membership` |
| `resource_id` | `uuid NULL` | Identificador del recurso afectado |
| `actor_user_id` | `uuid NULL` | Usuario actor (`auth.uid()`/operador privilegiado) |
| `actor_role` | `text NOT NULL` | Rol de sesión/operación (`authenticated`, `service_role`, `postgres`, `system`…) |
| `target_user_id` | `uuid NULL` | Usuario afectado |
| `organization_id` / `property_id` / `property_department_id` | `uuid NULL` | Alcance del evento |
| `old_data` / `new_data` | `jsonb NULL` | Solo campos relevantes del cambio (≤ 8192 bytes); nunca contraseñas, tokens, códigos ni secretos |
| `reason` | `text NULL` | Motivo de la operación (≤ 500) |

- Append-only: triggers `trg_security_audit_log_no_update_delete` y `trg_security_audit_log_no_truncate` bloquean `UPDATE`, `DELETE` y `TRUNCATE` incluso para conexiones administrativas normales (no contra superusuario/owner).
- Sin FKs para conservar trazabilidad histórica; lectura filtrada por RLS (`can_view_audit_log`). Escritura solo a través de `app.write_audit_log()` desde triggers/RPCs `SECURITY DEFINER`; `authenticated` no tiene DML.

## Vistas

| Vista | Propósito | Columnas relevantes |
| --- | --- | --- |
| `property_effective_config` | Configuración efectiva de locales/timezone por propiedad | `property_id`, `organization_id`, `timezone`, `timezone_source`, `default_locale`, `default_locale_source`, `supported_locales`, `supported_locales_source`. Origen `property` \| `organization`. |
| `property_effective_settings` | Ajustes efectivos por propiedad | `property_id`, `organization_id`, `setting_key`, `value`, `source` (`property` \| `organization` \| `system_default`). Una fila por definición y propiedad. |
| `property_departments_effective` | Departamentos efectivos por propiedad | `id`, `organization_id`, `property_id`, `department_id`, `department_key`, `display_name`, `display_name_source` (`property` \| `department`), `description`, `description_source`, `is_enabled`, `sort_order`, `settings`. |

Todas usan `security_invoker = true` y tienen `SELECT` para `authenticated` (F03): la RLS de las tablas subyacentes se aplica con el rol del usuario que consulta.

## Funciones

### Funciones de negocio (`public`, `SECURITY INVOKER`, `search_path = ''`)

| Función | Retorno | Uso |
| --- | --- | --- |
| `resolve_property_by_slugs(p_organization_slug text, p_property_slug text)` | Filas: `property_id`, `organization_id`, `property_name`, `organization_slug`, `property_slug`, `property_status`, `organization_status` | Resuelve la propiedad de una URL lógica `/org-slug/property-slug` (o `/curitiba` dentro de una organización ya identificada) sin colisiones entre tenants; devuelve ambos estados para que el llamador decida qué hacer con propiedades/organizaciones suspendidas. Devuelve 0 filas si no existe la pareja. |
| `get_effective_setting(p_property_id uuid, p_setting_key text)` | `jsonb` | Valor efectivo con precedencia propiedad → organización → default del sistema; `NULL` si la clave no existe o la propiedad no existe. |
| `resolve_property_catalog(p_property_id uuid, p_department_key text DEFAULT NULL)` | Tabla: `department_key`, `article_id`, `article_key`, `name`, `description`, `image_url`, `availability`, `sort_order`, `origin` (`property` \| `organization`) | Catálogo efectivo legado: unión de plantilla de organización (si `catalog.inherit_from_organization` es true) y catálogo local, con overrides por `article_id`; excluye artículos/catálogos inactivos y `is_active_override = false`. **Contrato sin cambios en F05.** |
| `resolve_property_catalog_full(p_property_id uuid, p_department_key text)` | Tabla con `department_key`, `catalog_id`, `article_id`, `article_key`, `article_name`, `guest_name`, `name_translations`, `guest_name_translations`, `description`, `description_translations`, `staff_description`, `image_url`, `category_id`/`category_key`/`category_name`/`category_name_translations`/`category_image_url`, `item_type`, `unit`, `min_quantity`, `max_quantity`, `price_amount`, `currency`, `availability`, `is_active`, `is_available` (calculado con `unavailable_until`), `unavailable_reason`, `unavailable_until`, `sort_order`, `origin` (`organization` \| `property_customized` \| `property`), `is_customized`, `prep_minutes`, `guest_info`, `options` (jsonb variantes/complementos) | **F05**. Catálogo efectivo completo para el huésped/UI. Excluye inactivos y opciones no disponibles/inactivas. |
| `resolve_property_categories(p_property_id uuid, p_department_key text)` | Tabla con `department_key`, `category_id`, `category_key`, `internal_name`, `name`, `name_translations`, `description`, `description_translations`, `image_url`, `sort_order`, `is_active`, `origin` (`organization` \| `property_customized` \| `property`) | **F05**. Categorías efectivas (org no reemplazadas + locales activas). |
| `resolve_article_options(p_property_id uuid, p_article_id uuid)` | `jsonb` `{ variant_groups: [...], addon_groups: [...] }` | **F05**. Grupos/opciones efectivos fusionados por `key` (local reemplaza a org); excluye inactivos/no disponibles. |
| `resolve_property_catalog_admin(p_property_id uuid, p_department_key text)` | Tabla como `resolve_property_catalog_full` + `property_catalog_id`, `organization_catalog_id`, `is_property_owned`; `origin` incluye `property_disabled` | **F05**. Incluye artículos inactivos/deshabilitados y datos de catálogo local/org para el panel. |
| `resolve_organization_catalog_admin(p_organization_id uuid, p_department_key text)` | Tabla con `department_key`, `catalog_id`, `catalog_is_active`, campos del artículo, `options` | **F05**. Plantilla de organización (incluye inactivos). |
| `resolve_property_categories_admin(p_property_id uuid, p_department_key text)` | Tabla con `department_key`, `category_id`, `organization_category_id`, `property_category_id`, `key`, `internal_name`, `name`, `name_translations`, `description`, `description_translations`, `image_url`, `sort_order`, `is_active`, `origin` | **F05**. Categorías org + locales (incluidas inactivas). |
| `resolve_organization_categories_admin(p_organization_id uuid, p_department_key text)` | Tabla con `department_key`, `category_id`, `key`, `internal_name`, `name`, `name_translations`, `description`, `description_translations`, `image_url`, `sort_order`, `is_active` | **F05**. Categorías de plantilla de la org (incluidas inactivas). |
| `resolve_article_options_admin(p_property_id uuid, p_article_id uuid)` | `jsonb` `{ variant_groups, addon_groups }` con `origin` por grupo | **F05**. Opciones efectivas incluyendo inactivas/no disponibles. |
| `assert_article_selection_valid(p_property_id uuid, p_article_id uuid, p_variant_ids uuid[], p_addon_ids uuid[])` | `boolean` | **F05**. Valida selección de opciones contra grupos efectivos (conocidas, activas/disponibles, sin duplicados, cantidades dentro de `min`/`max`). Para pedidos futuros. |

Tras la Ficha 03, `authenticated` y `service_role` tienen `EXECUTE` sobre estas funciones (`anon`/`PUBLIC` no). Al ser `SECURITY INVOKER`, la RLS de las tablas subyacentes limita los resultados al tenant/ámbito del usuario. En F05 los resolvers nuevos son `SECURITY INVOKER` (`STABLE`, `search_path = ''`) y se conceden a `authenticated`/`service_role`; las RPCs de escritura y helpers nuevos son `SECURITY DEFINER` con `EXECUTE` revocado de `PUBLIC`/`anon`.

### Funciones de autorización y administración (`public`, `SECURITY DEFINER`, `search_path = ''`)

La Ficha 03 añade 26 helpers de autorización (usados por RLS y RPCs, siempre desde `auth.uid()` y exigiendo perfil activo/membresía/rol no revocado), 8 RPCs de administración auditadas (`assign_role`, `revoke_role`, `list_role_assignments`, `grant_organization_membership`, `revoke_organization_membership`, `grant_property_membership`, `revoke_property_membership`, `set_user_status`) y 2 procedimientos privilegiados de `platform_owner` (`platform_assign_owner`, `platform_revoke_owner`, solo `service_role`/`postgres`). La lista completa con semántica y autoridad está en [RLS_POLICIES.md](../security/RLS_POLICIES.md#2-funciones-de-autorización) y [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md#32-matriz-de-autoridad-de-rpcs). Todas fijan `search_path = ''`, califican objetos y tienen `EXECUTE` revocado de `PUBLIC`/`anon`; las RPCs escriben auditoría.

La **Ficha 05** añade 8 helpers de autorización de catálogo y 5 RPCs `SECURITY DEFINER` (todas con `search_path = ''` y `EXECUTE` solo `authenticated`/`service_role`):

| Función (F05) | Tipo | Uso |
| --- | --- | --- |
| `save_catalog_article_customization(...)` | RPC | Upsert transaccional de la fila local `catalog_articles` con 22 overrides opcionales (incluye traducciones, precio, categoría, disponibilidad). Nunca toca la plantilla de la org; rechaza catálogos de org, artículos/categorías de otra propiedad, min/max incoherentes y fecha pasada. |
| `set_catalog_article_availability(p_catalog_id, p_article_id, p_is_available, p_reason, p_unavailable_until)` | RPC | Cambia disponibilidad/motivo/fecha según ámbito (org/artículo propio/override local). Reactivar limpia motivo y fecha. Dispara el histórico. |
| `set_catalog_article_active(p_catalog_id, p_article_id, p_is_active)` | RPC | Activa/desactiva sin tocar el resto de overrides. |
| `set_catalog_article_sort_order(p_catalog_id, p_article_id, p_sort_order)` | RPC | Actualiza solo el orden (0–10000). |
| `save_article_option_groups(p_article_id, p_property_id, p_variant_groups, p_addon_groups)` | RPC | Reemplazo transaccional de grupos/opciones del artículo en el ámbito indicado; valida límites, claves duplicadas, grupo activo con opciones y `max <= nº opciones`. |
| `can_access_catalog_article_scope(article, property)` / `can_manage_catalog_article_scope(article, property)` | Helpers | Acceso/gestión de un artículo (compartido o propio) en una propiedad concreta. |
| `can_access_variant_group(group_id)` / `can_manage_variant_group(group_id)` / `can_access_addon_group(group_id)` / `can_manage_addon_group(group_id)` | Helpers | Acceso/gestión de grupos de opciones (vía grupo → artículo/ámbito). |
| `can_access_availability_history(article, property)` | Helper | Lectura del histórico del artículo/propiedad según ámbito accesible. |
| `can_manage_catalog_image_path(name)` | Helper | Valida ruta `org/{org}/property/{property|shared}/department/{dept_key}/{uuid}.{ext}` y autoridad de gestión del catálogo del ámbito (usado por las políticas de Storage). |

### Funciones internas (`app`, esquema no expuesto)

| Función | Seguridad | Uso |
| --- | --- | --- |
| `app.set_updated_at()` | INVOKER | Asigna `now()` a `NEW.updated_at` en `UPDATE`. |
| `app.enforce_immutable_columns(variadic text[])` | INVOKER | Rechaza cambios en las columnas indicadas (usada en `floors`, `rooms`, `catalogs`, `property_departments`). |
| `app.enforce_organization_config()` | INVOKER | Valida timezone IANA y locales de organización; protege consistencia de propiedades heredadas. |
| `app.enforce_property_config()` | INVOKER | Valida timezone/locales efectivos de propiedad y coherencia con la organización. |
| `app.enforce_setting_definition_rules()` | INVOKER | Inmutabilidad de `key`/`value_type`; tipo del `default_value`. |
| `app.enforce_setting_value()` | INVOKER | Valida tipo y tamaño del valor contra `setting_definitions`. |
| `app.enforce_department_rules()` | INVOKER | Inmutabilidad de `key`; protección de departamentos `is_system`. |
| `app.enforce_article_scope_rules()` | INVOKER | Inmutabilidad de ámbito/clave, coherencia de tenant y colisión de claves entre ámbitos. |
| `app.enforce_article_catalog_rules()` | INVOKER | **F05**: `category_id` de artículo debe ser de la misma org y departamento y no de otra propiedad. |
| `app.enforce_catalog_article_rules()` | INVOKER | Coherencia catálogo↔artículo (organización, departamento, ámbito), cero overrides en catálogo de org y reglas F05 de `category_id_override`/pares min/max. |
| `app.enforce_article_option_group_rules()` | INVOKER | **F05**: coherencia de grupos de variantes/complementos con org/artículo/propiedad (org solo para artículo compartido; local solo para artículo propio o compartido de su propiedad). |
| `app.is_valid_i18n_map(value jsonb, max_len int)` | INVOKER | **F05**: valida claves `pt-BR`/`es`/`en`, valores no vacíos ≤`max_len` y ≤4096 bytes totales. |
| `app.log_catalog_availability_change()` | DEFINER | **F05**: trigger de histórico de disponibilidad en `articles`/`catalog_articles`; `EXECUTE` solo `service_role`. |
| `app.handle_new_auth_user()` | DEFINER | Trigger `on_auth_user_created`: alta automática de `user_profiles` desde `auth.users`. |
| `app.write_audit_log(...)` | DEFINER | Inserción interna en `security_audit_log`; `EXECUTE` solo `service_role` (invocada por triggers definer). |
| `app.enforce_user_profile_rules()` | DEFINER | Inmutabilidad de identidad, protección de `status`, bloqueo de `DELETE`, validación de `display_name`/locale. |
| `app.audit_user_profile_status()` | DEFINER | Auditoría de cambios de `status` de perfil. |
| `app.enforce_organization_membership_rules()` | DEFINER | Estados/transiciones, identidad inmutable, no `DELETE`, coherencia de usuario activo. |
| `app.audit_organization_membership()` | DEFINER | Auditoría de alta/revocación de membresía de organización. |
| `app.cascade_organization_membership_revocation()` | DEFINER | Revoca membresías de propiedad y asignaciones de la org/usuario al revocar la membresía de organización. |
| `app.enforce_property_membership_rules()` | DEFINER | Coherencia propiedad↔organización, membresía de organización activa, transiciones y no `DELETE`. |
| `app.audit_property_membership()` | DEFINER | Auditoría de alta/revocación de membresía de propiedad. |
| `app.cascade_property_membership_revocation()` | DEFINER | Revoca asignaciones de rol de la propiedad/usuario al revocar la membresía de propiedad. |
| `app.enforce_role_assignment_rules()` | DEFINER | Forma/alcance, flags, `platform_owner` solo con `granted_by NULL`, membresías activas, target activo, transición única a revocada, no `DELETE`. |
| `app.audit_role_assignment()` | DEFINER | Auditoría de `role.assigned` / `role.revoked` con `old_data`/`new_data` acotados. |
| `app.enforce_organization_update_privileges()` | DEFINER | Restringe `status`/`slug`/`id`/`created_at` de organización a `platform_owner`/`service_role`. |
| `app.enforce_property_department_update_privileges()` | DEFINER | Impide que `department_admin` cambie `is_enabled` (reservado a quien gestiona operaciones de la propiedad). |
| `app.prevent_audit_tampering()` | INVOKER | Bloquea `UPDATE`/`DELETE`/`TRUNCATE` sobre `security_audit_log` (append-only). |

Todas fijan `search_path = ''` y califican los objetos con su esquema. `authenticated` y `service_role` tienen `USAGE` sobre `app`; `PUBLIC`/`anon` no tienen `USAGE` ni `EXECUTE` sobre funciones de `app`. Las funciones `SECURITY DEFINER` son de propiedad de `postgres`, necesarias para evitar recursión RLS en membresías/roles y para triggers internos; su `EXECUTE` está restringido (los helpers públicos solo a `authenticated`/`service_role`; las internas de trigger no se conceden a `authenticated`). `anon` no tiene acceso.

### Triggers por tabla

| Tabla | Triggers |
| --- | --- |
| `organizations` | `trg_organizations_set_updated_at`, `trg_organizations_enforce_config` |
| `properties` | `trg_properties_set_updated_at`, `trg_properties_enforce_config` |
| `setting_definitions` | `trg_setting_definitions_set_updated_at`, `trg_setting_definitions_enforce_rules` |
| `organization_settings` | `trg_organization_settings_set_updated_at`, `trg_organization_settings_enforce_value` |
| `property_settings` | `trg_property_settings_set_updated_at`, `trg_property_settings_enforce_value` |
| `departments` | `trg_departments_set_updated_at`, `trg_departments_enforce_rules` |
| `property_departments` | `trg_property_departments_set_updated_at`, `trg_property_departments_immutable_tenant` |
| `floors` | `trg_floors_set_updated_at`, `trg_floors_immutable_tenant` |
| `rooms` | `trg_rooms_set_updated_at`, `trg_rooms_immutable_tenant` |
| `catalogs` | `trg_catalogs_set_updated_at`, `trg_catalogs_immutable_scope` |
| `articles` | `trg_articles_set_updated_at`, `trg_articles_enforce_scope_rules`, `trg_articles_enforce_catalog_rules` (F05), `trg_articles_log_availability` (F05) |
| `catalog_articles` | `trg_catalog_articles_set_updated_at`, `trg_catalog_articles_enforce_rules`, `trg_catalog_articles_log_availability` (F05) |
| `catalog_categories` (F05) | `trg_catalog_categories_set_updated_at`, `trg_catalog_categories_immutable_scope` |
| `article_variant_groups` (F05) | `trg_article_variant_groups_updated_at`, `trg_article_variant_groups_immutable`, `trg_article_variant_groups_rules` |
| `article_variants` (F05) | `trg_article_variants_updated_at`, `trg_article_variants_immutable` |
| `article_addon_groups` (F05) | `trg_article_addon_groups_updated_at`, `trg_article_addon_groups_immutable`, `trg_article_addon_groups_rules` |
| `article_addons` (F05) | `trg_article_addons_updated_at`, `trg_article_addons_immutable` |
| `organizations` (F03) | `trg_organizations_enforce_update_privileges` (protege `status`/`slug`/`id`/`created_at`) |
| `property_departments` (F03) | `trg_property_departments_enforce_update_privileges` (protege `is_enabled` frente a `department_admin`) |
| `user_profiles` | `trg_user_profiles_set_updated_at`, `trg_user_profiles_enforce_rules`, `trg_user_profiles_audit_status` |
| `organization_memberships` | `trg_organization_memberships_set_updated_at`, `trg_organization_memberships_enforce_rules`, `trg_organization_memberships_audit`, `trg_organization_memberships_cascade_revocation` |
| `property_memberships` | `trg_property_memberships_set_updated_at`, `trg_property_memberships_enforce_rules`, `trg_property_memberships_audit`, `trg_property_memberships_cascade_revocation` |
| `role_assignments` | `trg_role_assignments_enforce_rules`, `trg_role_assignments_audit` |
| `security_audit_log` | `trg_security_audit_log_no_update_delete`, `trg_security_audit_log_no_truncate` |
| `auth.users` | `on_auth_user_created` (`AFTER INSERT`, crea `user_profiles`) |

Total: **56 triggers en `public`** (F02 + F03 + F05) + 1 en `auth.users` = **57**. `catalog_availability_history` no tiene triggers propios: solo recibe inserciones desde los triggers de `articles`/`catalog_articles`.

## Índices y criterio

- **PK y UNIQUE** (incluidos en los 89 índices): cubren búsquedas exactas y restricciones de unicidad; no se duplican con índices redundantes.
- **Aislamiento y consultas por tenant/propiedad**:
  - `idx_floors_organization_id`, `idx_rooms_organization_id`, `idx_property_departments_organization_id`, `idx_articles_organization_id`.
  - `uq_rooms_property_room_number (property_id, room_number)` cubre habitación por número y listado por propiedad; no se añade un índice adicional `(property_id)`.
  - `idx_rooms_floor_tenant (floor_id, property_id, organization_id) WHERE floor_id IS NOT NULL` soporta la FK compuesta y el listado por piso.
  - `idx_property_departments_property_department` (el UNIQUE) cubre la consulta por propiedad; se añade `idx_property_departments_department_id` para búsquedas por departamento.
  - `idx_catalogs_property_tenant (property_id, organization_id) WHERE property_id IS NOT NULL` para catálogos locales; `uq_catalogs_scope_department` cubre alcance y departamento.
  - En `articles`, los índices parciales únicos cubren `(organization_id, department_id, key)` y `(property_id, department_id, key)`; se mantienen `idx_articles_organization_id` e `idx_articles_department_id` para consultas por ámbito/departamento.
  - `idx_catalog_articles_article_id` para el borrado/actualización de artículos y consultas inversas.
- **Seguridad (F03, incluidos en los 89 índices)**:
  - Únicos parciales activos: `uq_organization_memberships_active_user_org (organization_id, user_id) WHERE status = 'active'`, `uq_property_memberships_active_user_property (property_id, user_id) WHERE status = 'active'` y los índices parciales de `role_assignments` por asignación activa (`user_id`, `role_key`, ámbito) que permiten múltiples asignaciones simultáneas distintas.
  - Apoyo a consultas RLS/RPC/auditoría: índices por `user_id`, `organization_id`, `property_id`, `property_department_id` en membresías, asignaciones y auditoría; `(occurred_at DESC)` en `security_audit_log`.
  - `property_departments` añade `uq_property_departments_id_property_organization (id, property_id, organization_id)` para la FK compuesta de `role_assignments`.
- **Catálogos F05 (incluidos en los 89 índices)**:
  - `idx_articles_category_id` para artículos por categoría.
  - En `catalog_categories`: único `(organization_id, property_id, department_id, key)` `NULLS NOT DISTINCT` e índice de apoyo `(property_id, organization_id, department_id)`.
  - En grupos de opciones: único `(organization_id, property_id, article_id, key)` `NULLS NOT DISTINCT` + índice `(article_id, organization_id, property_id, key)`; en opciones: único `(group_id, key)`.
  - En `catalog_availability_history`: `(article_id, created_at DESC)`, `(organization_id, created_at DESC)` y parcial `(property_id, created_at DESC) WHERE property_id IS NOT NULL`.
  - En `catalog_articles`: PK y `idx_catalog_articles_article_id` existentes; FKs de `category_id`/`category_id_override` apoyadas por los índices anteriores.
- **Evitados deliberadamente**: índices simples sobre `property_id` donde ya existe un índice compuesto que empieza por `property_id`; índices sobre columnas booleanas de baja cardinalidad (`is_active`, `is_enabled`); índices GIN sobre JSONB mientras no haya consultas definidas (los mapas de traducción se leen por fila, no se filtran en SQL).

## Límites de JSONB

| Tabla.columna | Forma | Tamaño máximo | Validación |
| --- | --- | --- | --- |
| `rooms.metadata` | Objeto JSON | 2048 bytes | `jsonb_typeof = 'object'` |
| `property_departments.settings` | Objeto JSON | 4096 bytes | `jsonb_typeof = 'object'` |
| `organization_settings.value`, `property_settings.value` | Cualquiera según definición | 4096 bytes | Trigger contra `setting_definitions.value_type` |
| `setting_definitions.default_value` | Según `value_type` | 4096 bytes | CHECK de tipo |
| `articles.availability` | Objeto con `mode` | 2048 bytes | `mode` ∈ `always` \| `scheduled` \| `unavailable` |
| `catalog_articles.availability_override` | Objeto con `mode` o `NULL` | 2048 bytes | Igual que `articles.availability` |
| `catalogs.settings` | Objeto JSON | 4096 bytes | `jsonb_typeof = 'object'` (F05) |
| `catalog_categories.metadata` | Objeto JSON | 2048 bytes | `jsonb_typeof = 'object'` (F05) |
| `catalogs.name_translations` / `guest_name_translations` | Mapa `pt-BR`/`es`/`en` | 4096 bytes | `app.is_valid_i18n_map(jsonb, 160)` (F05) |
| `catalogs.description_translations` | Mapa `pt-BR`/`es`/`en` | 4096 bytes | `app.is_valid_i18n_map(jsonb, 500)` (F05) |
| `articles.name_translations` / `guest_name_translations` / `description_translations` | Mapa `pt-BR`/`es`/`en` | 4096 bytes | `app.is_valid_i18n_map` con 160 (nombres) o 500 (descripción) (F05) |
| `catalog_articles.*_translations_override` | Mapa o `NULL` (heredar) | 4096 bytes | Igual que el campo base; `NULL` permitido (F05) |
| `catalog_categories.name_translations` / `description_translations` | Mapa `pt-BR`/`es`/`en` | 4096 bytes | `app.is_valid_i18n_map(160/500)` (F05) |
| `article_variant_groups.name_translations`, `article_addon_groups.name_translations`, `article_variants.name_translations`, `article_addons.name_translations` | Mapa `pt-BR`/`es`/`en` | 4096 bytes | `app.is_valid_i18n_map(160)` (F05) |

Regla: JSONB solo para configuración/extensión acotada y mapas de traducción validados; nunca para relaciones del dominio ni para reemplazar columnas con integridad referencial. Las traducciones base (`pt-BR`) viven en las columnas `name`/`guest_name`/`description`; los mapas evitan tablas EAV (ADR-030).

## Reglas de borrado y desactivación

| Entidad | Borrado físico | Alternativa lógica | Motivo |
| --- | --- | --- | --- |
| `organizations` | Bloqueado por FK `RESTRICT` si tiene propiedades; no existe procedimiento de borrado en cascada | `status = 'suspended'` | No destruir datos de tenants con propiedades |
| `properties` | Bloqueado por FK `RESTRICT` si tiene pisos, habitaciones, departamentos, catálogos, artículos o settings asociados (salvo settings, que son config) | `status = 'suspended'` | Preservar datos operativos e históricos |
| `floors` | Bloqueado si tiene habitaciones (`rooms.floor_id`) | Reasignar/eliminar habitaciones o mantener | Evitar huérfanos |
| `rooms` | Permitido solo si no hay referencias operativas futuras; hoy sin `stays` | `status = 'inactive'` | Desactivación lógica preferida |
| `departments` | Bloqueado para `is_system` (trigger) y por FK `RESTRICT` si está referenciado | `is_system` solo cambia a `true`, nunca a `false` | Claves base estables |
| `property_departments` | FK `RESTRICT` en propiedad/departamento; la fila puede borrarse si no hay referencias | `is_enabled = false` | Conservar configuración local |
| `catalogs` | `catalog_articles` se elimina en cascada (son membresías, no histórico) | `is_active = false` | Ocultar sin perder configuración |
| `articles` | Bloqueado si está referenciado por `catalog_articles` (`RESTRICT`); al borrarse un artículo se eliminan en cascada sus grupos/opciones y su histórico (`catalog_availability_history`) | `is_active = false` / `is_available = false` | Preservar catálogos e histórico operativo; desactivación lógica preferida |
| `catalog_articles` | Permitido (membresía) | `is_active_override = false` para ocultar un artículo heredado | No modificar el artículo compartido |
| `catalog_categories` (F05) | Bloqueado si hay artículos que la referencian? No: `articles.category_id` y `catalog_articles.category_id_override` usan `ON DELETE SET NULL`; la fila de org se puede borrar si no hay dependencias de categoría (los artículos quedan sin categoría) | `is_active = false` | Categoría de org vs local: la propiedad nunca borra la de org; oculta con fila local `is_active = false` o no la usa |
| `article_variant_groups` / `article_addon_groups` (F05) | Permitido; opciones en cascada (`ON DELETE CASCADE`) | `is_active = false` | Conservar el artículo y ocultar el grupo |
| `article_variants` / `article_addons` (F05) | Permitido (opción de grupo) | `is_active = false` / `is_available = false` | Ocultar/no ofrecer sin romper selecciones históricas de pedidos (snapshot futuro) |
| `catalog_availability_history` (F05) | Bloqueado (`DELETE` no concedido a `authenticated`); se elimina en cascada solo al borrar el artículo | No aplica (append-only) | Historial de disponibilidad inmutable |
| `property_settings`, `organization_settings` | Cascada al eliminar la propiedad/organización (son configuración, no datos operativos) | Eliminar la fila de override o cambiar valor | Configuración sin valor histórico |
| `setting_definitions` | Bloqueado si hay settings que la usan (`RESTRICT`) | Cambiar `default_value` (manteniendo tipo) | Integridad de definiciones |
| `user_profiles` (F03) | Bloqueado (`DELETE` no concedido y trigger); se elimina en cascada solo si se borra el usuario de `auth.users` | `status = 'disabled'` | Conservar identidad y auditoría; desactivación lógica |
| `organization_memberships` / `property_memberships` (F03) | Bloqueado (`DELETE` no concedido y trigger); nunca se borran | `status = 'revoked'` | Historial y cascada controlada a asignaciones |
| `role_assignments` (F03) | Bloqueado (`DELETE` no concedido y trigger) | `revoked_at`/`revoked_by`/`revocation_reason` | Historial de permisos; revocación explícita |
| `security_audit_log` (F03) | Bloqueado (`UPDATE`/`DELETE`/`TRUNCATE` por trigger) | No aplica | Auditoría inmutable/append-only |

No hay borrado en cascada destructivo sobre futuros datos históricos (`stays`, `service_requests`, `notifications`): las Fichas 06+ deberán usar `RESTRICT`/desactivación lógica y un procedimiento explícito si se requiere purga. El único borrado en cascada de F05 son opciones al borrar su grupo, grupos/histórico al borrar el artículo y la configuración de catálogo al borrar la organización; las categorías usan `SET NULL` para no borrar artículos.

## RLS y privilegios (estado Ficha 05)

- RLS **habilitado en las 23 tablas** de `public`: **75 políticas** explícitas `TO authenticated` separadas por operación (SELECT/INSERT/UPDATE/DELETE), **0** para `anon`/`PUBLIC`, **0** `USING (true)`/`WITH CHECK (true)`, sin políticas `FOR ALL`. Además hay **4 políticas** en `storage.objects`: 1 `SELECT` pública del bucket `catalog-images` y 3 de escritura (`INSERT`/`UPDATE`/`DELETE`) solo `authenticated` con `bucket_id = 'catalog-images' AND can_manage_catalog_image_path(name)`.
- `authenticated` tiene `USAGE` en `public`, `SELECT` en todas las tablas y vistas, DML solo en tablas de negocio según RLS; `user_profiles` admite `SELECT` acotado y `UPDATE` propio/plataforma con trigger de protección (sin `INSERT`/`DELETE`). `organization_memberships`, `property_memberships`, `role_assignments`, `security_audit_log` y `catalog_availability_history` son **solo SELECT** para `authenticated`: las escrituras se hacen únicamente mediante RPCs `SECURITY DEFINER` auditadas y/o triggers `SECURITY DEFINER` (el histórico solo por trigger).
- En F05 las tablas nuevas tienen políticas de escritura acotadas por ámbito (`can_manage_catalog*`); las categorías/grupos de la organización solo las escribe quien administra la org, y las filas locales solo quien administra el catálogo/propiedad/departamento. Los artículos compartidos se personalizan por RPC (`save_catalog_article_customization`, `set_catalog_article_availability`, `set_catalog_article_active`, `set_catalog_article_sort_order`, `save_article_option_groups`) para no tocar la plantilla.
- `anon`/`PUBLIC` sin `USAGE` en `public`/`app`, sin privilegios de tabla/vista/secuencia/función ni políticas (preparación de huéspedes sin exposición de datos internos); solo puede leer objetos del bucket público `catalog-images` vía la política `SELECT` de Storage.
- `service_role` (solo servidor, nunca en cliente) conserva acceso administrativo a las 23 tablas, 3 vistas y funciones de `public`, y `USAGE`/`EXECUTE` en `app`; `platform_assign_owner`/`platform_revoke_owner`, `app.write_audit_log` y `app.log_catalog_availability_change` solo están concedidas a `service_role`/`postgres`.
- Funciones de autorización y RPCs son `SECURITY DEFINER` con `search_path = ''`, identidad desde `auth.uid()`, perfil activo + membresía + asignación no revocada; se revocó `EXECUTE` de `PUBLIC`/`anon` en funciones de `public` (incluidas funciones `app` de triggers, que PostgreSQL concede a `PUBLIC` por defecto al crearlas). Las funciones de negocio/resolvers (`resolve_*`, `assert_article_selection_valid`) son `SECURITY INVOKER` con `search_path = ''` y `EXECUTE` para `authenticated` (sujetas a RLS).
- Vistas `security_invoker = true`; privilegios por defecto de `postgres` en `public` siguen revocados para `anon`/`authenticated`/`PUBLIC`.

Detalle completo de las 75 + 4 políticas, helpers, RPCs y privilegios en [RLS_POLICIES.md](../security/RLS_POLICIES.md), [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md) y [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md).

## Relación con el prototipo (resumen)

El prototipo de la Ficha 01/04 sigue usando sus mocks en `src/mocks/` y **no se conecta a esta base**. El panel de staff de la Ficha 05 (`/login`, `/app`, `/app/catalogs`) sí usa Supabase Auth/PostgREST/Storage locales. El modelo SQL no duplica literalmente los tipos mock; diferencias conscientes y mapeo completo en [MULTI_TENANCY.md](../architecture/MULTI_TENANCY.md#relación-con-el-prototipo-mock-vs-base-de-datos):

- Departamento mock `housekeeping` ↔ clave SQL `governance` (el prototipo se conserva intacto; el panel mapea a presentación).
- `LocalizedText` mock ↔ `text` base + mapas JSONB `*_translations` validados en los catálogos SQL (F05); el mock sigue usando `LocalizedText`.
- Catálogos mock con artículos duplicados por propiedad ↔ SQL con artículo compartido/propio + `catalog_articles` con overrides + `catalog_categories`/grupos de opciones locales por `key`.
- El mock no modela categorías, variantes/complementos, precios/moneda, disponibilidad con motivo/fecha/histórico ni imágenes en Storage; el panel F05 sí.
- El seed local crea *Hotel Requests Demo* / *Hotel Curitiba Demo* (`101`–`303`) con 6 usuarios Auth demo, 6 catálogos, 29 artículos, 8 categorías, opciones y 30 filas de histórico; el mock usa *Aurora Boutique Hotel* (`108`…`412`). El panel lee el seed local; la demo mock no.
- La Ficha 03 añadió identidades de staff (`user_profiles`), membresías y asignaciones de rol (`role_assignments`) más auditoría; el panel F05 inicia sesión con los usuarios Auth demo y la demo no las consulta. No hay tablas todavía para estancias, solicitudes ni notificaciones (Ficha 06+).

Ver también [RELATIONSHIPS.md](RELATIONSHIPS.md) y [MIGRATIONS.md](MIGRATIONS.md).
