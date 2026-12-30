# Relaciones e integridad — Ficha 02

Complemento de [SCHEMA.md](SCHEMA.md) centrado en **cómo se relacionan las entidades**, cómo se aplica el aislamiento multi-tenant y cómo se resuelven la herencia y el borrado. El esquema se aplica con las migraciones de `supabase/migrations/` (ver [MIGRATIONS.md](MIGRATIONS.md)).

## Jerarquía y alcance

```text
organizations (tenant raíz)
├─ properties (propiedades físicas / hoteles)
│  ├─ floors
│  │  └─ rooms (floor_id opcional)
│  ├─ property_departments ── departments (catálogo global)
│  ├─ catalogs (catálogo local) ── catalog_articles ── articles
│  ├─ articles propios (property_id NOT NULL)
│  └─ property_settings (overrides) ── setting_definitions
├─ catalogs compartidos (property_id NULL) ── catalog_articles ── articles compartidos
├─ organization_settings ── setting_definitions
├─ floors / rooms / properties también llevan organization_id propio
└─ (Fichas posteriores) memberships, stays, service_requests, notifications…
```

- **Tenant = organización**. Todas las tablas operativas llevan `organization_id` (directa o por la propiedad) y las FK compuestas impiden cruzar datos entre organizaciones o propiedades.
- **Aislamiento operativo = propiedad**. Dos hoteles de la misma cadena comparten organización, plantillas de catálogo y ajustes heredados, pero no habitaciones, pisos, catálogos locales, configuraciones locales ni (en fichas futuras) solicitudes o personal.
- **Departamentos**: el catálogo de claves es global (`departments`); qué departamentos ofrece cada propiedad y con qué nombre/estado se define en `property_departments`.
- **Configuración**: la organización define valores base; cada propiedad hereda (`NULL` en columnas de config o ausencia de fila en `property_settings`) y puede sobrescribir sin copiar.

## FKs compuestas de tenant y propiedad

La integridad no depende solo de columnas `organization_id` sueltas: cada relación hija usa una FK compuesta contra una clave única del padre que incluye el tenant (y la propiedad cuando aplica).

| Tabla hija | Columnas | Referencia | Acción | Qué garantiza |
| --- | --- | --- | --- | --- |
| `properties` | `organization_id` | `organizations(id)` | `RESTRICT` / `RESTRICT` | Propiedad siempre de una organización existente |
| `property_departments` | `(property_id, organization_id)` | `properties(id, organization_id)` (`uq_properties_id_organization`) | `RESTRICT` / `RESTRICT` | La fila pertenece a una propiedad real de esa organización |
| `property_settings` | `(property_id, organization_id)` | `properties(id, organization_id)` | `RESTRICT` / `CASCADE` | Override de una propiedad y su organización coherentes |
| `floors` | `(property_id, organization_id)` | `properties(id, organization_id)` | `RESTRICT` / `RESTRICT` | Piso de una propiedad existente de la organización |
| `rooms` | `(property_id, organization_id)` | `properties(id, organization_id)` | `RESTRICT` / `RESTRICT` | Habitación de una propiedad existente de la organización |
| `rooms` | `(floor_id, property_id, organization_id)` | `floors(id, property_id, organization_id)` (`uq_floors_id_property_organization`) | `RESTRICT` / `RESTRICT` | Si `floor_id` no es `NULL`, el piso es de **la misma propiedad y organización** que la habitación (MATCH SIMPLE permite `NULL`) |
| `catalogs` | `(property_id, organization_id)` | `properties(id, organization_id)` | `RESTRICT` / `RESTRICT` | Catálogo local de una propiedad y organización coherentes (`property_id NULL` = plantilla de organización) |
| `articles` | `(property_id, organization_id)` | `properties(id, organization_id)` | `RESTRICT` / `RESTRICT` | Artículo propio de una propiedad y organización coherentes (`property_id NULL` = compartido) |

Además, las tablas llevan FK directa `organization_id → organizations(id)` con `RESTRICT` para que el borrado de organización nunca cascadee datos operativos. Excepciones de configuración (no operativas): `organization_settings`, `property_settings` y `catalog_articles` usan `CASCADE` en el lado del padre que solo contiene configuración/membresías (ver [Borrado y desactivación](#borrado-y-desactivación)).

### Inmutabilidad de columnas de alcance

Triggers `BEFORE UPDATE` impiden mover filas entre tenants/propiedades/departamentos o cambiar claves estables:

| Tabla | Columnas inmutables | Mecanismo |
| --- | --- | --- |
| `properties` | `organization_id` | `enforce_immutable_columns` |
| `setting_definitions` | `key`, `value_type` | `enforce_setting_definition_rules` |
| `departments` | `key` (y no se puede degradar `is_system`) | `enforce_department_rules` |
| `property_departments` | `organization_id`, `property_id`, `department_id` | `enforce_immutable_columns` |
| `floors` | `organization_id`, `property_id` | `enforce_immutable_columns` |
| `rooms` | `organization_id`, `property_id` | `enforce_immutable_columns` |
| `catalogs` | `organization_id`, `property_id`, `department_id` | `enforce_immutable_columns` |
| `articles` | `organization_id`, `property_id`, `department_id`, `key` | `enforce_article_scope_rules` |
| `catalog_articles` | `catalog_id`, `article_id` | `enforce_catalog_article_rules` |

Para “mover” una entidad de propiedad o ámbito debe crearse una nueva y desactivarse/eliminarse la anterior según las reglas de borrado. Esto evita cambios accidentales de tenant/propiedad en datos operativos e históricos.

## Cardinalidades

| Relación | Cardinalidad | Notas |
| --- | --- | --- |
| Organización → propiedades | 1 : N | Una propiedad no puede existir sin organización |
| Organización → `organization_settings` | 1 : N (por `key`) | PK `(organization_id, key)` |
| Definición → settings de org/propiedad | 1 : N | FK `RESTRICT` desde settings; no se borra una definición en uso |
| Propiedad → `property_settings` | 1 : N (por `key`) | Solo overrides locales |
| Departamento → `property_departments` | 1 : N | Único por `(property_id, department_id)` |
| Propiedad → `property_departments` | 1 : N | Cada propiedad elige sus departamentos |
| Propiedad → pisos | 1 : N | `floor_number` único dentro de la propiedad (no global) |
| Propiedad → habitaciones | 1 : N | `room_number` único dentro de la propiedad (no global) |
| Piso → habitaciones | 1 : N (opcional en la habitación) | `rooms.floor_id` nullable, pero si existe debe ser del mismo piso/propiedad/organización |
| Organización → catálogos compartidos | 1 : N (máx. 1 por departamento) | `property_id IS NULL`; único con `NULLS NOT DISTINCT` |
| Propiedad → catálogos locales | 1 : N (máx. 1 por departamento) | `property_id IS NOT NULL` |
| Catálogo ↔ artículos | N : M vía `catalog_articles` | Un artículo puede estar en varios catálogos; un catálogo agrupa varios artículos |
| Organización → artículos compartidos | 1 : N | `property_id IS NULL`; `key` única por org + departamento |
| Propiedad → artículos propios | 1 : N | `property_id IS NOT NULL`; `key` única por org/propiedad + departamento y sin colisión con la compartida |

La unicidad de `slug` de organización es global; la de `slug` y `code` de propiedad es por organización. La de `room_number` es por propiedad.

## Resolución de propiedad por URL

`resolve_property_by_slugs(organization_slug, property_slug)` (SQL `STABLE`, `SECURITY INVOKER`) devuelve como máximo una fila:

```text
entrada:  p_organization_slug = 'hotel-requests-demo', p_property_slug = 'curitiba'
salida:   property_id, organization_id, property_name, organization_slug, property_slug,
          property_status, organization_status
```

- Evita colisiones entre tenants: dos organizaciones pueden tener una propiedad con slug `curitiba`; la pareja `(org_slug, property_slug)` es única porque `slug` es único en `organizations` y `(organization_id, slug)` en `properties`.
- Para URLs cortas del tipo `/curitiba`, la organización debe resolverse antes (por subdominio, contexto de sesión o enrutado); la función no adivina la organización.
- Devuelve también `property_status` y `organization_status` para que el llamador aplique la lógica de suspensión (hoy no hay política de acceso; Ficha 03).
- No expone datos sensibles y respeta RLS de las tablas subyacentes porque es `SECURITY INVOKER`.

## Herencia y precedencia

### 1. Configuración general de propiedad (`property_effective_config`)

Columnas de `properties` que pueden ser `NULL` = heredar de `organizations`:

| Campo | En `organizations` | En `properties` | Efectivo |
| --- | --- | --- | --- |
| `timezone` | `NOT NULL` (validado IANA) | `NULL` = heredar; si existe, validado IANA | `coalesce(property.timezone, organization.timezone)` |
| `default_locale` | `NOT NULL` | `NULL` = heredar | `coalesce(property.default_locale, organization.default_locale)` |
| `supported_locales` | `NOT NULL` (1–10) | `NULL` = heredar; si existe, 1–10 sin `NULL` | `coalesce(property.supported_locales, organization.supported_locales)` |

La vista `property_effective_config` expone el valor y su origen (`property` \| `organization`). Los triggers `enforce_organization_config` y `enforce_property_config` garantizan:

- timezone válida contra `pg_timezone_names`;
- el `default_locale` efectivo siempre pertenece a los `supported_locales` efectivos;
- un cambio en `organizations.supported_locales` no puede dejar inconsistente a una propiedad que herede locales y sobrescriba `default_locale` (el cambio se rechaza).

No se copian valores de la organización en la propiedad; si la organización cambia, las propiedades que heredan lo reflejan automáticamente.

### 2. Ajustes extensibles (`setting_definitions` → org → propiedad)

Precedencia de mayor a menor:

```text
1. property_settings (override de la propiedad)        → source = 'property'
2. organization_settings (valor de la organización)    → source = 'organization'
3. setting_definitions.default_value (sistema)         → source = 'system_default'
```

- `get_effective_setting(property_id, key)` devuelve el `jsonb` efectivo (o `NULL` si la clave no existe).
- `property_effective_settings` devuelve una fila por definición con `property_id`, `organization_id`, `setting_key`, `value`, `source`.
- `property_settings` tiene FK compuesta `(property_id, organization_id)` para que un override no pueda declarar otra organización; el trigger `enforce_setting_value` valida el tipo declarado en `setting_definitions.value_type` y el límite de 4096 bytes.
- Si se cambia el `default_value` de una definición, las propiedades sin override reflejan el nuevo valor; los overrides existentes siguen ganando.
- La definición `catalog.allow_property_overrides` está definida y sembrada (`true`) pero **su cumplimiento no está aplicado todavía**; queda reservada para la Ficha 05.

### 3. Departamentos por propiedad (`property_departments_effective`)

- `departments` define la clave estable y el nombre/descripción por defecto globales.
- `property_departments` asocia departamento ↔ propiedad; `display_name`/`description` `NULL` = heredar de `departments` (`property > department`).
- `is_enabled` permite desactivar un departamento en una propiedad sin afectar a otras; `sort_order` permite ordenar la oferta local; `settings` es configuración complementaria acotada (objeto ≤ 4096 bytes).
- Un departamento no se repite en la misma propiedad (`UNIQUE (property_id, department_id)`), pero sí puede estar en varias propiedades con distinto nombre, orden o estado.
- Trigger de inmutabilidad de `(organization_id, property_id, department_id)`.

### 4. Catálogos y artículos (`articles` + `catalogs` + `catalog_articles`)

Estrategia: **sin duplicar artículos compartidos** en cada propiedad.

- **Artículo compartido**: `articles.property_id IS NULL`; disponible para todas las propiedades de la organización.
- **Artículo propio**: `articles.property_id = <propiedad>`; disponible solo para esa propiedad.
- **Plantilla de organización**: `catalogs.property_id IS NULL` (máximo uno por organización + departamento). Solo puede contener artículos compartidos y sin overrides.
- **Catálogo local**: `catalogs.property_id = <propiedad>` (máximo uno por propiedad + departamento). Puede contener artículos compartidos y artículos propios de esa misma propiedad, con overrides opcionales:
  - `name_override`, `description_override` (`''` vacía explícitamente), `image_url_override` (`''` vacía explícitamente), `sort_order_override`, `is_active_override` (`false` oculta el artículo en esa propiedad), `availability_override`.
  - Los overrides viven en `catalog_articles` del catálogo local; nunca modifican `articles` ni afectan a otras propiedades.
- **Resolver** `resolve_property_catalog(property_id, department_key DEFAULT NULL)`:
  1. Lee el ajuste efectivo `catalog.inherit_from_organization` (precedencia propiedad → organización → default; verdadero si no existe definición).
  2. Si la herencia está activa, toma los catálogos activos de la organización y sus artículos activos.
  3. Toma los catálogos activos de la propiedad y sus artículos activos, aplicando overrides.
  4. Fusiona por `article_id`: si existe ítem local para un artículo compartido, gana el local con `origin = 'property'`; si no, el heredado con `origin = 'organization'`.
  5. Excluye filas con `is_active_override = false`, artículos inactivos y catálogos inactivos.
  6. Ordena por `department_key`, `sort_order`, `name`, `article_key`.
- Con `catalog.inherit_from_organization = false`, solo se resuelven artículos del catálogo local de la propiedad (aunque el artículo compartido referenciado siga existiendo).
- La colisión de `key` entre artículo compartido y propio dentro de la misma organización + departamento se rechaza en trigger (con bloqueo consultivo transaccional para evitar carreras). La `key` es por tanto inequívoca dentro de organización + departamento.
- La sola referencia a un artículo compartido desde un catálogo local ya produce un ítem local en la resolución (aunque no tenga overrides), con `origin = 'property'`.

Ejemplos cubiertos por los tests (`03_catalogs_and_articles.sql`):

- Propiedad A1 oculta un artículo compartido (`is_active_override = false`), sobrescribe otro y añade uno propio: resuelve los dos visibles con sus overrides.
- Propiedad A2, hermana de A1, sigue viendo el artículo compartido con sus valores originales y su propio override: no hay contaminación entre propiedades.
- Propiedad A3 sin catálogo local recibe la plantilla de organización intacta.
- Desactivar un catálogo local o un artículo compartido afecta la resolución según las reglas anteriores.

## Borrado y desactivación

| Escenario | Comportamiento en base de datos | Procedimiento / recomendación |
| --- | --- | --- |
| Eliminar organización con propiedades | Rechazado por `fk_properties_organization` (`RESTRICT`) y por las demás FK `RESTRICT` | No existe borrado en cascada. Procedimiento explícito futuro: suspender (`status = 'suspended'`); si se requiere purga física, hacerlo en una tarea administrativa controlada tras vaciar propiedades/hijos y dejar constancia. No implementado en Ficha 02. |
| Eliminar propiedad con pisos/habitaciones/departamentos/catálogos/artículos | Rechazado por FK `RESTRICT` (`floors`, `rooms`, `property_departments`, `catalogs`, `articles`, etc.) | Suspender (`status = 'suspended'`). El borrado físico de `property_settings` sí cascadea porque es configuración. |
| Eliminar piso con habitaciones | Rechazado por `fk_rooms_floor_tenant` (`RESTRICT`) | Reasignar habitaciones (misma propiedad) o eliminar habitaciones antes; preferir mantener el piso y ordenar. |
| Eliminar habitación | Permitido hoy si no hay referencias (aún no hay `stays` ni solicitudes) | Preferir `status = 'inactive'`. En Ficha 04, las referencias operativas bloquearán el borrado (`RESTRICT`) y la habitación quedará inactiva. |
| Eliminar departamento de sistema | Rechazado por trigger `departments_system_no_delete` | No se elimina; se deshabilita en las propiedades con `property_departments.is_enabled = false` |
| Eliminar departamento referenciado | Rechazado por FK `RESTRICT` en `property_departments`, `catalogs`, `articles` | Deshabilitar en propiedades; mantener catálogo histórico |
| Eliminar catálogo | Permitido; `catalog_articles` se elimina en cascada (son membresías del catálogo, no histórico ajeno) y las referencias desde otras tablas son `RESTRICT` | Preferir `is_active = false`; el borrado es aceptable para catálogos creados por error y sin datos históricos |
| Eliminar artículo referenciado | Rechazado por `fk_catalog_articles_article` (`RESTRICT`) | `is_active = false` (oculta en todas las propiedades) o `is_active_override = false` en un catálogo local |
| Quitar artículo de un catálogo | Permitido (membresía) | Para conservar el artículo heredado pero oculto en una propiedad, usar `is_active_override = false` en lugar de borrar la membresía local cuando la intención sea esa |
| Eliminar settings | Cascada solo al eliminar organización/propiedad; el `DELETE` directo de una fila de override está permitido | Volver a heredar eliminando el override; las definiciones en uso no se pueden borrar (`RESTRICT`) |

## Invariantes y dónde se garantizan

| Invariante | Mecanismo |
| --- | --- |
| Unicidad de slug de organización, slug/código de propiedad por organización | `UNIQUE` |
| Unicidad de número de habitación/piso por propiedad | `UNIQUE` |
| Habitación y piso en la misma propiedad y organización | FK compuesta triple `rooms → floors` |
| Hijos de propiedad en la organización correcta | FK compuestas `(property_id, organization_id)` + triggers |
| Una propiedad no cambia de organización; entidades no cambian de propiedad/ámbito | `enforce_immutable_columns` / triggers de alcance |
| Un departamento por propiedad (sin duplicados); varios estados por propiedad | `UNIQUE (property_id, department_id)` |
| Como máximo un catálogo por ámbito y departamento | `UNIQUE NULLS NOT DISTINCT` |
| Un artículo por clave dentro de organización + departamento (compartido o propio) | Índices únicos parciales + trigger con bloqueo consultivo |
| Catálogo y artículo de la misma organización/departamento; reglas de alcance y overrides | Trigger `enforce_catalog_article_rules` |
| Tipo de valor de setting y tamaño; `default_value` coherente con `value_type` | Triggers + CHECK |
| Timezone IANA y coherencia de locales efectivos | Triggers de configuración |
| Departamento de sistema no se elimina ni se degrada; `key` inmutable | Trigger `enforce_department_rules` |
| Timestamps `updated_at` coherentes | Trigger `set_updated_at` en todas las tablas con `updated_at` |
| Sin borrado destructivo de organización/propiedad/datos operativos | FKs `RESTRICT` (salvo configuración/membresías indicadas) |

Estas invariantes se verifican en `supabase/tests/database/` (191 aserciones pgTAP, ver [VALIDATION.md](../VALIDATION.md#ficha-02--capa-de-datos-postgresqlsupabase-local)).
