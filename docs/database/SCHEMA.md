# Esquema de base de datos — Fichas 02 y 03

Modelo de datos relacional de **Hotel Requests** en PostgreSQL 17 (Supabase local), definido mediante migraciones SQL versionadas en `supabase/migrations/`. Es un modelo **multi-tenant** (organización → propiedades) pensado para cadenas hoteleras y hoteles independientes; no asume que el producto sea solo de Curitiba ni de un único hotel. La Ficha 03 añade el modelo relacional de identidades, membresías, roles y auditoría, además de las funciones de autorización y políticas RLS efectivas.

> **Estado**: esquema aplicado y probado en la base local de desarrollo (`127.0.0.1:54322`) con la CLI de Supabase 3.5.0. **No hay proyecto remoto, ni conexión del prototipo Next.js a esta base, ni UI de login/panel todavía** (ver [MULTI_TENANCY.md](../architecture/MULTI_TENANCY.md), [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md), [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md), [AUTHENTICATION.md](../security/AUTHENTICATION.md) y [RLS_POLICIES.md](../security/RLS_POLICIES.md)). La Ficha 04 añadirá estancias, solicitudes, estados/notas y autenticación de huéspedes; la Ficha 05 la funcionalidad completa de catálogos y la integración/UI pendiente.

## Resumen

| Elemento | Cantidad | Detalle |
| --- | --- | --- |
| Tablas en `public` | 17 | 12 de negocio (F02): `organizations`, `properties`, `setting_definitions`, `organization_settings`, `property_settings`, `departments`, `property_departments`, `floors`, `rooms`, `catalogs`, `articles`, `catalog_articles`; 5 de seguridad (F03): `user_profiles`, `organization_memberships`, `property_memberships`, `role_assignments`, `security_audit_log` |
| Vistas | 3 | `property_effective_config`, `property_effective_settings`, `property_departments_effective` (todas `security_invoker = true`) |
| Funciones de negocio (`public`, `SECURITY INVOKER`) | 3 | `resolve_property_by_slugs`, `get_effective_setting`, `resolve_property_catalog` (todas `search_path = ''`, `EXECUTE` para `authenticated` bajo RLS) |
| Funciones de seguridad/RPC (`public`, `SECURITY DEFINER`) | 36 | 26 helpers de autorización/RLS, 6 RPCs de administración auditadas y 2 procedimientos privilegiados de `platform_owner` (detalle abajo y en [RLS_POLICIES.md](../security/RLS_POLICIES.md)) |
| Funciones internas (`app`) | 24 | 14 `SECURITY DEFINER` (triggers de perfil/membresías/roles/auditoría/cascada/protección y `write_audit_log`) y 10 `SECURITY INVOKER` (helpers/triggers F02); esquema no expuesto por la API |
| Triggers | 42 | 41 en `public` (F02 + F03) + 1 en `auth.users` (`on_auth_user_created`); ver tablas por tabla |
| Restricciones | 132 | PK, FK, UNIQUE y CHECK (incluye `role_assignments` y membresías F03) |
| Índices | 63 | Incluye los índices implícitos de PK/UNIQUE y los índices parciales únicos de membresías/asignaciones activas |
| Políticas RLS | 54 | RLS en las 17 tablas; 54 políticas explícitas SELECT/INSERT/UPDATE/DELETE solo para `authenticated`; 0 para `anon`/`PUBLIC`; 0 `USING (true)` (F03) |
| Secuencias | 1 | `public.security_audit_log_id_seq`, creada por `security_audit_log.id` (`bigint GENERATED ALWAYS AS IDENTITY`); el resto de identificadores son `uuid` con `gen_random_uuid()`. Uso/`SELECT`/`UPDATE` solo para `postgres` y `service_role`; sin acceso para `anon`/`PUBLIC`/`authenticated` |

Todos los identificadores principales son `uuid` generados con `gen_random_uuid()`. Los nombres/descripciones son `text` (el modelo guarda un valor por fila; la localización completa es de una ficha posterior, ver [MULTI_TENANCY.md](../architecture/MULTI_TENANCY.md)). Los campos JSONB están acotados por tipo y tamaño y **no sustituyen relaciones**.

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
    text description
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
    text description
    text image_url
    bool is_active
    int sort_order
    jsonb availability
    timestamptz created_at
    timestamptz updated_at
  }

  catalog_articles {
    uuid catalog_id PK,FK
    uuid article_id PK,FK
    text name_override
    text description_override
    text image_url_override
    int sort_order_override
    bool is_active_override
    jsonb availability_override
    timestamptz created_at
    timestamptz updated_at
  }
```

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
- No existe todavía la tabla `stays` (estancias); se añadirá en la Ficha 04.
- Triggers: `updated_at` e inmutabilidad de `organization_id`, `property_id`.

## Catálogos y artículos (estructura base)

La funcionalidad completa de catálogos, disponibilidad horaria y administración es de la Ficha 05. Esta ficha deja la estructura relacional y la resolución de herencia sin duplicar artículos.

### `catalogs`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT`; inmutable |
| `property_id` | `uuid NULL` | `NULL` = plantilla compartida de la organización; `NOT NULL` = catálogo local de esa propiedad. FK compuesta con `organization_id` → `properties(id, organization_id)` `ON DELETE RESTRICT`; inmutable |
| `department_id` | `uuid NOT NULL` | FK → `departments(id)` `ON DELETE RESTRICT`; inmutable |
| `name` | `text NOT NULL` | 1–160 |
| `description` | `text NULL` | ≤ 500 |
| `is_active` | `boolean NOT NULL DEFAULT true` | |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Restricción clave: `UNIQUE NULLS NOT DISTINCT (organization_id, property_id, department_id)` — como máximo una plantilla de organización por departamento y un catálogo local por propiedad y departamento.
- Índices: `idx_catalogs_property_tenant (property_id, organization_id) WHERE property_id IS NOT NULL` y `idx_catalogs_department_id`.
- Triggers: `updated_at` e inmutabilidad de `organization_id`, `property_id`, `department_id`.

### `articles`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `id` | `uuid PK` | |
| `organization_id` | `uuid NOT NULL` | FK → `organizations(id)` `ON DELETE RESTRICT` |
| `property_id` | `uuid NULL` | `NULL` = artículo compartido por la organización; `NOT NULL` = artículo propio de esa propiedad. FK compuesta con `organization_id` → `properties(id, organization_id)` `ON DELETE RESTRICT` |
| `department_id` | `uuid NOT NULL` | FK → `departments(id)` `ON DELETE RESTRICT` |
| `key` | `text NOT NULL` | Clave estable e inmutable `^[a-z][a-z0-9_]{1,59}$` |
| `name` | `text NOT NULL` | 1–160 |
| `description` | `text NULL` | ≤ 500 |
| `image_url` | `text NULL` | ≤ 500, no vacía si existe |
| `is_active` | `boolean NOT NULL DEFAULT true` | |
| `sort_order` | `integer NOT NULL DEFAULT 0` | 0–10000 |
| `availability` | `jsonb NOT NULL DEFAULT '{"mode":"always"}'` | Objeto ≤ 2048 bytes; `mode` ∈ `always` \| `scheduled` \| `unavailable` |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Unicidad por ámbito con índices parciales:
  - `uq_articles_org_department_key (organization_id, department_id, key) WHERE property_id IS NULL`
  - `uq_articles_property_department_key (property_id, department_id, key) WHERE property_id IS NOT NULL`
- Trigger `trg_articles_enforce_scope_rules`:
  - `organization_id`, `property_id`, `department_id` y `key` son inmutables en `UPDATE`.
  - La propiedad debe pertenecer a la organización (además de la FK compuesta).
  - Rechaza colisiones de `key` entre artículo compartido y artículo de propiedad dentro de la misma organización + departamento (con `pg_advisory_xact_lock` para evitar carreras).
- Índices `idx_articles_organization_id` y `idx_articles_department_id`.

### `catalog_articles`

| Columna | Tipo | Notas |
| --- | --- | --- |
| `catalog_id` | `uuid NOT NULL` | PK compuesta; FK → `catalogs(id)` `ON DELETE CASCADE` (solo elimina membresías del catálogo) |
| `article_id` | `uuid NOT NULL` | PK compuesta; FK → `articles(id)` `ON DELETE RESTRICT` |
| `name_override` | `text NULL` | Solo catálogos de propiedad; 1–160 |
| `description_override` | `text NULL` | `NULL` = heredar; `''` = vaciar explícitamente; ≤ 500 |
| `image_url_override` | `text NULL` | `NULL` = heredar; `''` = vaciar explícitamente; ≤ 500 |
| `sort_order_override` | `integer NULL` | 0–10000 |
| `is_active_override` | `boolean NULL` | `false` oculta el artículo heredado en esta propiedad |
| `availability_override` | `jsonb NULL` | Objeto ≤ 2048 bytes con la misma forma que `articles.availability` |
| `created_at` / `updated_at` | `timestamptz NOT NULL` | |

- Trigger `trg_catalog_articles_enforce_rules`:
  - `(catalog_id, article_id)` inmutable.
  - Catálogo y artículo deben pertenecer a la misma organización y al mismo departamento.
  - Catálogo de organización (`catalogs.property_id IS NULL`): solo artículos compartidos y **cero overrides**.
  - Catálogo de propiedad: solo artículos compartidos por su organización o artículos propios de esa misma propiedad (nunca de otra propiedad).
- Índice `idx_catalog_articles_article_id` (búsqueda de membresías por artículo; la PK cubre `catalog_id`).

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
| `resolve_property_catalog(p_property_id uuid, p_department_key text DEFAULT NULL)` | Tabla: `department_key`, `article_id`, `article_key`, `name`, `description`, `image_url`, `availability`, `sort_order`, `origin` (`property` \| `organization`) | Catálogo efectivo: unión de plantilla de organización (si `catalog.inherit_from_organization` es true) y catálogo local, con overrides por `article_id`; excluye artículos/catálogos inactivos y `is_active_override = false`. |

Tras la Ficha 03, `authenticated` y `service_role` tienen `EXECUTE` sobre estas funciones (`anon`/`PUBLIC` no). Al ser `SECURITY INVOKER`, la RLS de las tablas subyacentes limita los resultados al tenant/ámbito del usuario.

### Funciones de autorización y administración (`public`, `SECURITY DEFINER`, `search_path = ''`)

La Ficha 03 añade 26 helpers de autorización (usados por RLS y RPCs, siempre desde `auth.uid()` y exigiendo perfil activo/membresía/rol no revocado), 8 RPCs de administración auditadas (`assign_role`, `revoke_role`, `list_role_assignments`, `grant_organization_membership`, `revoke_organization_membership`, `grant_property_membership`, `revoke_property_membership`, `set_user_status`) y 2 procedimientos privilegiados de `platform_owner` (`platform_assign_owner`, `platform_revoke_owner`, solo `service_role`/`postgres`). La lista completa con semántica y autoridad está en [RLS_POLICIES.md](../security/RLS_POLICIES.md#2-funciones-de-autorización) y [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md#32-matriz-de-autoridad-de-rpcs). Todas fijan `search_path = ''`, califican objetos y tienen `EXECUTE` revocado de `PUBLIC`/`anon`; las RPCs escriben auditoría.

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
| `app.enforce_catalog_article_rules()` | INVOKER | Coherencia catálogo↔artículo (organización, departamento, ámbito) y reglas de overrides. |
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
| `articles` | `trg_articles_set_updated_at`, `trg_articles_enforce_scope_rules` |
| `catalog_articles` | `trg_catalog_articles_set_updated_at`, `trg_catalog_articles_enforce_rules` |
| `organizations` (F03) | `trg_organizations_enforce_update_privileges` (protege `status`/`slug`/`id`/`created_at`) |
| `property_departments` (F03) | `trg_property_departments_enforce_update_privileges` (protege `is_enabled` frente a `department_admin`) |
| `user_profiles` | `trg_user_profiles_set_updated_at`, `trg_user_profiles_enforce_rules`, `trg_user_profiles_audit_status` |
| `organization_memberships` | `trg_organization_memberships_set_updated_at`, `trg_organization_memberships_enforce_rules`, `trg_organization_memberships_audit`, `trg_organization_memberships_cascade_revocation` |
| `property_memberships` | `trg_property_memberships_set_updated_at`, `trg_property_memberships_enforce_rules`, `trg_property_memberships_audit`, `trg_property_memberships_cascade_revocation` |
| `role_assignments` | `trg_role_assignments_enforce_rules`, `trg_role_assignments_audit` |
| `security_audit_log` | `trg_security_audit_log_no_update_delete`, `trg_security_audit_log_no_truncate` |
| `auth.users` | `on_auth_user_created` (`AFTER INSERT`, crea `user_profiles`) |

Total: 41 triggers en `public` + 1 en `auth.users` = 42.

## Índices y criterio

- **PK y UNIQUE** (incluidos en los 34 índices): cubren búsquedas exactas y restricciones de unicidad; no se duplican con índices redundantes.
- **Aislamiento y consultas por tenant/propiedad**:
  - `idx_floors_organization_id`, `idx_rooms_organization_id`, `idx_property_departments_organization_id`, `idx_articles_organization_id`.
  - `uq_rooms_property_room_number (property_id, room_number)` cubre habitación por número y listado por propiedad; no se añade un índice adicional `(property_id)`.
  - `idx_rooms_floor_tenant (floor_id, property_id, organization_id) WHERE floor_id IS NOT NULL` soporta la FK compuesta y el listado por piso.
  - `idx_property_departments_property_department` (el UNIQUE) cubre la consulta por propiedad; se añade `idx_property_departments_department_id` para búsquedas por departamento.
  - `idx_catalogs_property_tenant (property_id, organization_id) WHERE property_id IS NOT NULL` para catálogos locales; `uq_catalogs_scope_department` cubre alcance y departamento.
  - En `articles`, los índices parciales únicos cubren `(organization_id, department_id, key)` y `(property_id, department_id, key)`; se mantienen `idx_articles_organization_id` e `idx_articles_department_id` para consultas por ámbito/departamento.
  - `idx_catalog_articles_article_id` para el borrado/actualización de artículos y consultas inversas.
- **Seguridad (F03, incluidos en los 63 índices)**:
  - Únicos parciales activos: `uq_organization_memberships_active_user_org (organization_id, user_id) WHERE status = 'active'`, `uq_property_memberships_active_user_property (property_id, user_id) WHERE status = 'active'` y los índices parciales de `role_assignments` por asignación activa (`user_id`, `role_key`, ámbito) que permiten múltiples asignaciones simultáneas distintas.
  - Apoyo a consultas RLS/RPC/auditoría: índices por `user_id`, `organization_id`, `property_id`, `property_department_id` en membresías, asignaciones y auditoría; `(occurred_at DESC)` en `security_audit_log`.
  - `property_departments` añade `uq_property_departments_id_property_organization (id, property_id, organization_id)` para la FK compuesta de `role_assignments`.
- **Evitados deliberadamente**: índices simples sobre `property_id` donde ya existe un índice compuesto que empieza por `property_id`; índices sobre columnas booleanas de baja cardinalidad (`is_active`, `is_enabled`); índices GIN sobre JSONB mientras no haya consultas definidas (se evaluarán en Ficha 05).

## Límites de JSONB

| Tabla.columna | Forma | Tamaño máximo | Validación |
| --- | --- | --- | --- |
| `rooms.metadata` | Objeto JSON | 2048 bytes | `jsonb_typeof = 'object'` |
| `property_departments.settings` | Objeto JSON | 4096 bytes | `jsonb_typeof = 'object'` |
| `organization_settings.value`, `property_settings.value` | Cualquiera según definición | 4096 bytes | Trigger contra `setting_definitions.value_type` |
| `setting_definitions.default_value` | Según `value_type` | 4096 bytes | CHECK de tipo |
| `articles.availability` | Objeto con `mode` | 2048 bytes | `mode` ∈ `always` \| `scheduled` \| `unavailable` |
| `catalog_articles.availability_override` | Objeto con `mode` o `NULL` | 2048 bytes | Igual que `articles.availability` |

Regla: JSONB solo para configuración/extensión acotada; nunca para relaciones del dominio ni para reemplazar columnas con integridad referencial.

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
| `articles` | Bloqueado si está referenciado por `catalog_articles` (`RESTRICT`) | `is_active = false` | Preservar catálogos e histórico futuro |
| `catalog_articles` | Permitido (membresía) | `is_active_override = false` para ocultar un artículo heredado | No modificar el artículo compartido |
| `property_settings`, `organization_settings` | Cascada al eliminar la propiedad/organización (son configuración, no datos operativos) | Eliminar la fila de override o cambiar valor | Configuración sin valor histórico |
| `setting_definitions` | Bloqueado si hay settings que la usan (`RESTRICT`) | Cambiar `default_value` (manteniendo tipo) | Integridad de definiciones |
| `user_profiles` (F03) | Bloqueado (`DELETE` no concedido y trigger); se elimina en cascada solo si se borra el usuario de `auth.users` | `status = 'disabled'` | Conservar identidad y auditoría; desactivación lógica |
| `organization_memberships` / `property_memberships` (F03) | Bloqueado (`DELETE` no concedido y trigger); nunca se borran | `status = 'revoked'` | Historial y cascada controlada a asignaciones |
| `role_assignments` (F03) | Bloqueado (`DELETE` no concedido y trigger) | `revoked_at`/`revoked_by`/`revocation_reason` | Historial de permisos; revocación explícita |
| `security_audit_log` (F03) | Bloqueado (`UPDATE`/`DELETE`/`TRUNCATE` por trigger) | No aplica | Auditoría inmutable/append-only |

No hay borrado en cascada destructivo sobre futuros datos históricos (`stays`, `service_requests`, `notifications`): las Fichas 04/05 deberán usar `RESTRICT`/desactivación lógica y un procedimiento explícito si se requiere purga.

## RLS y privilegios (estado Ficha 03)

- RLS **habilitado en las 17 tablas** de `public`: **54 políticas** explícitas `TO authenticated` separadas por operación (SELECT/INSERT/UPDATE/DELETE), **0** para `anon`/`PUBLIC`, **0** `USING (true)`/`WITH CHECK (true)`, sin políticas `FOR ALL`.
- `authenticated` tiene `USAGE` en `public`, `SELECT` en todas las tablas y vistas, DML solo en tablas de negocio según RLS; `user_profiles` admite `SELECT` acotado y `UPDATE` propio/plataforma con trigger de protección (sin `INSERT`/`DELETE`). `organization_memberships`, `property_memberships`, `role_assignments` y `security_audit_log` son **solo SELECT** para `authenticated`: las escrituras se hacen únicamente mediante RPCs `SECURITY DEFINER` auditadas.
- `anon`/`PUBLIC` sin `USAGE` en `public`/`app`, sin privilegios de tabla/vista/secuencia/función ni políticas (preparación de huéspedes sin exposición de datos internos).
- `service_role` (solo servidor, nunca en cliente) conserva acceso administrativo a las 17 tablas, 3 vistas y funciones de `public`, y `USAGE`/`EXECUTE` en `app`; `platform_assign_owner`/`platform_revoke_owner` y `app.write_audit_log` solo están concedidas a `service_role`/`postgres`.
- Funciones de autorización y RPCs son `SECURITY DEFINER` con `search_path = ''`, identidad desde `auth.uid()`, perfil activo + membresía + asignación no revocada; se revocó `EXECUTE` de `PUBLIC`/`anon` en funciones de `public` (incluidas funciones `app` de triggers, que PostgreSQL concede a `PUBLIC` por defecto al crearlas).
- Vistas `security_invoker = true`; funciones de negocio `SECURITY INVOKER` con `EXECUTE` para `authenticated`; privilegios por defecto de `postgres` en `public` siguen revocados para `anon`/`authenticated`/`PUBLIC`.

Detalle completo de las 54 políticas, helpers y privilegios en [RLS_POLICIES.md](../security/RLS_POLICIES.md) y [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md).

## Relación con el prototipo (resumen)

El prototipo de la Ficha 01 sigue usando sus mocks en `src/mocks/` y **no se conecta a esta base**. El modelo SQL no duplica literalmente los tipos mock; diferencias conscientes y mapeo completo en [MULTI_TENANCY.md](../architecture/MULTI_TENANCY.md#relación-con-el-prototipo-mock-vs-base-de-datos):

- Departamento mock `housekeeping` ↔ clave SQL `governance` (el prototipo se conserva intacto).
- `LocalizedText` mock ↔ `text` por fila en SQL; la localización por idioma llega en ficha posterior.
- Catálogos mock con artículos duplicados por propiedad ↔ SQL con artículo compartido/propio + `catalog_articles` con overrides.
- El seed local crea *Hotel Curitiba Demo* (`101`–`303`); el mock usa *Aurora Boutique Hotel* (`108`…`412`). Ambos coexisten sin conexión.
- La Ficha 03 añadió identidades de staff (`user_profiles`), membresías y asignaciones de rol (`role_assignments`) más auditoría; la demo no las consulta. No hay tablas todavía para estancias, solicitudes ni notificaciones (Ficha 04+).

Ver también [RELATIONSHIPS.md](RELATIONSHIPS.md) y [MIGRATIONS.md](MIGRATIONS.md).
