# Roles, permisos y administración de accesos — Fichas 03 y 05

Modelo **relacional** de identidades, membresías y asignaciones de rol para el staff, con autorización efectiva en PostgreSQL (RLS + funciones `SECURITY DEFINER` + RPCs auditadas). No hay JSONB de permisos ni un rol único por usuario: un usuario puede tener **varias asignaciones simultáneas** en distintas organizaciones, propiedades y departamentos (por ejemplo, `operator` en dos departamentos de una propiedad y `reception` en otra propiedad).

> **Estado**: modelo de seguridad implementado en `supabase/migrations/20261230100000_security_model_and_audit.sql`, `...100100_authorization_functions_and_rpcs.sql` y `...100200_rls_policies_and_grants.sql` (F03). La Ficha 05 (migraciones `20261231100000`–`20261231100200`) amplía las capacidades con **catálogos, servicios y menús**: categorías, variantes/complementos, disponibilidad con histórico, imágenes en Storage, helpers `can_access_*`/`can_manage_*` de catálogo y RPCs de administración de catálogo; además añade el panel `/login` + `/app` + `/app/catalogs`. Las utilidades de frontend (`src/lib/authorization/*`, `src/lib/navigation/*`, capacidades del panel) son solo tipado/UX y no sustituyen a PostgreSQL. No hay UI de administración de usuarios/roles todavía.

## 1. Roles y alcances

| Rol (`role_key`) | `scope_type` | Alcance obligatorio | Flags permitidos | Resumen |
| --- | --- | --- | --- | --- |
| `platform_owner` | `platform` | Global (`organization_id`, `property_id`, `property_department_id` = `NULL`) | Ninguno | Propietario/operador de la plataforma. Acceso y gestión global auditada. **Solo asignable por procedimiento privilegiado** (`service_role`/`postgres`). |
| `organization_admin` | `organization` | `organization_id` obligatorio; propiedad y departamento `NULL` | Ninguno | Administra su organización: propiedades, configuración heredada, usuarios/membresías de su organización, roles de propiedad/departamento y **plantilla de catálogos de la organización** (catálogo, artículos compartidos, categorías y grupos de opciones de org, imágenes `property/shared`). Nunca otra organización. |
| `operations_admin` | `property` | `organization_id` + `property_id`; departamento `NULL` | Ninguno | Administra la operación de su propiedad: todos los departamentos, pisos/habitaciones, configuración local, empleados de la propiedad, roles de propiedad/departamento según matriz y **catálogos locales de su propiedad** (categorías, opciones, disponibilidad e imágenes de la propiedad). |
| `reception` | `property` | `organization_id` + `property_id`; departamento `NULL` | Ninguno | Acceso a todos los departamentos de su propiedad (estados/prioridades y datos operativos), atención a huéspedes y **lectura de catálogos**; sin administración de roles/estructura/catálogos ni acceso a otras propiedades. Check-in/check-out será F06+. |
| `department_admin` | `department` | `organization_id`, `property_id` y `property_department_id` obligatorios y coherentes | `can_manage_operators` (opcional) | Gestiona solo sus departamentos asignados: configuración permitida, prioridad, notas internas y estados (dominio F06+) y **catálogo local, categorías, opciones, disponibilidad e imágenes de su departamento en su propiedad** (no la plantilla de la organización ni otra propiedad). Puede gestionar `operator` de su departamento **solo** si `can_manage_operators = true`. |
| `operator` | `department` | `organization_id`, `property_id` y `property_department_id` obligatorios y coherentes | `can_change_priority` (opcional) | Opera solo en sus departamentos asignados. Cambia prioridad solo si `can_change_priority = true`. No administra roles, empleados ni catálogos; **lectura de catálogos** de sus departamentos (panel en modo solo lectura). |

- Los flags son **booleanos explícitos en columnas** (`role_assignments.can_manage_operators`, `role_assignments.can_change_priority`), con `CHECK`: `can_manage_operators` solo puede ser `true` en `department_admin`; `can_change_priority` solo en `operator`.
- Las asignaciones **no se borran**: se revocan (`revoked_at`, `revoked_by`, `revocation_reason`) y se conserva el historial. No hay `DELETE` para `authenticated` (trigger lo bloquea incluso para conexiones administrativas).
- Restricciones de forma en `role_assignments` (`role_assignments_scope_shape_check`, `role_assignments_explicit_permissions_check`, `role_assignments_no_self_grant`, FKs compuestas a organización/propiedad/departamento) impiden combinaciones ambiguas.
- Un usuario puede tener varias filas activas; índices únicos parciales impiden duplicar la **misma** asignación activa (mismo usuario+rol+ámbito) sin impedir asignaciones distintas. `revoked_at IS NULL` = activa.

## 2. Modelo relacional y diagrama

```mermaid
erDiagram
  auth_users ||--|| user_profiles : "perfil 1:1 (trigger)"
  user_profiles ||--o{ organization_memberships : "pertenece"
  organizations ||--o{ organization_memberships : "agrupa"
  user_profiles ||--o{ property_memberships : "trabaja en"
  organizations ||--o{ property_memberships : "alcance"
  properties ||--o{ property_memberships : "asigna"
  user_profiles ||--o{ role_assignments : "recibe"
  user_profiles ||--o{ role_assignments : "granted_by / revoked_by"
  organizations ||--o{ role_assignments : "alcance organización/global"
  properties ||--o{ role_assignments : "alcance propiedad/departamento"
  property_departments ||--o{ role_assignments : "alcance departamento"
  user_profiles ||--o{ security_audit_log : "actor / target"
  organizations ||--o{ security_audit_log : "scope"
  properties ||--o{ security_audit_log : "scope"
  property_departments ||--o{ security_audit_log : "scope"

  auth_users {
    uuid id PK "Supabase Auth"
    text email
    timestamptz email_confirmed_at
  }

  user_profiles {
    uuid id PK,FK "auth.users.id"
    text display_name
    text avatar_url "opcional"
    text locale "default pt-BR"
    text status "active | disabled"
    timestamptz created_at
    timestamptz updated_at
  }

  organization_memberships {
    uuid id PK
    uuid organization_id FK
    uuid user_id FK
    text status "active | revoked"
    timestamptz created_at
    timestamptz updated_at
  }

  property_memberships {
    uuid id PK
    uuid organization_id FK
    uuid property_id FK
    uuid user_id FK
    text status "active | revoked"
    timestamptz created_at
    timestamptz updated_at
  }

  role_assignments {
    uuid id PK
    uuid user_id FK
    text role_key "6 roles"
    text scope_type "platform | organization | property | department"
    uuid organization_id FK "NULL solo platform"
    uuid property_id FK "según alcance"
    uuid property_department_id FK "según alcance"
    boolean can_manage_operators "solo department_admin"
    boolean can_change_priority "solo operator"
    uuid granted_by FK "NULL solo platform_owner"
    timestamptz created_at
    timestamptz revoked_at "NULL = activa"
    uuid revoked_by FK
    text revocation_reason
  }

  security_audit_log {
    bigint id PK
    timestamptz occurred_at
    text event_type
    text resource_type
    uuid resource_id
    uuid actor_user_id
    text actor_role
    uuid target_user_id
    uuid organization_id
    uuid property_id
    uuid property_department_id
    jsonb old_data
    jsonb new_data
    text reason
  }
```

Relaciones clave:

- `user_profiles.id` referencia `auth.users.id` (1:1). No guarda contraseñas, tokens ni credenciales; el alta es automática por trigger y el usuario no puede cambiar su `status` ni su identidad.
- `organization_memberships`: una membresía activa por usuario+organización (índice único parcial). Requerida para cualquier rol de organización, propiedad o departamento.
- `property_memberships`: múltiples propiedades por usuario; FKs compuestas `(property_id, organization_id)` y trigger exigen que la propiedad sea de la organización y que exista membresía de organización activa. Una activa por usuario+propiedad.
- `role_assignments`: `organization_admin` requiere membresía activa de organización; los roles de propiedad/departamento requieren membresía activa de organización **y** de propiedad. `platform_owner` no requiere membresía de tenant.
- `security_audit_log`: sin FKs para no perder trazabilidad histórica si cambian entidades; guarda solo datos acotados del cambio (nunca contraseñas, tokens, códigos de acceso ni secretos). Append-only por trigger (bloquea `UPDATE`, `DELETE`, `TRUNCATE`).

## 3. Permisos efectivos por rol

La autoridad real son las políticas RLS y los helpers documentados en [RLS_POLICIES.md](RLS_POLICIES.md). Esta matriz resume el comportamiento implementado; las capacidades de catálogo F05 ya tienen tablas/RPCs/políticas, mientras que “dominio F06+” indica capacidades cuyo dato (solicitudes, estancias, estados, notas internas) todavía no existe y se añadirá en la Ficha 06+ respetando estos alcances.

### 3.1 Matriz de capacidades

| Capacidad / recurso | `platform_owner` | `organization_admin` | `operations_admin` | `reception` | `department_admin` | `operator` |
| --- | --- | --- | --- | --- | --- | --- |
| Organizaciones: leer | Todas | Solo su organización | Solo su organización | Solo su organización | Solo su organización | Solo su organización |
| Organizaciones: crear / actualizar / borrar | Sí (cualquiera) | Actualizar datos no privilegiados de la suya; **no** `status`, `slug`, `id` ni borrar | No | No | No | No |
| Propiedades: leer | Todas | Todas las de su organización | Solo su propiedad | Solo su propiedad | Solo su propiedad | Solo su propiedad |
| Propiedades: crear / actualizar / borrar | Sí | Sí, en su organización | No | No | No | No |
| Configuración de organización (`organization_settings`) | Leer/escribir | Leer/escribir en su org | Leer en su org | Leer en su org | Leer en su org | Leer en su org |
| `setting_definitions` | Leer/escribir | Solo leer | Solo leer | Solo leer | Solo leer | Solo leer |
| Configuración local (`property_settings`) | Leer/escribir | Leer/escribir en su org | Leer/escribir en su propiedad | Solo leer su propiedad | Solo leer su propiedad | Solo leer su propiedad |
| Departamentos globales (`departments`) | Leer/crear/actualizar/borrar | Leer | Leer | Leer | Leer solo los departamentos donde tiene `property_department` asignado | Leer solo los asignados |
| Departamentos de propiedad (`property_departments`) | Leer/escribir | Leer/escribir en su org | Leer/escribir en su propiedad | Leer todos los de su propiedad | Leer los asignados; actualizar datos permitidos de los asignados (no `is_enabled`) | Leer solo los asignados |
| Pisos (`floors`) y habitaciones (`rooms`) | Leer/escribir | Leer/escribir en su org | Leer/escribir en su propiedad | Solo leer su propiedad | Solo leer su propiedad | Solo leer su propiedad |
| Catálogos/artículos compartidos de organización | Leer/escribir | Leer/escribir en su org | Solo leer los accesibles por sus departamentos | Solo leer accesibles de su propiedad | Solo leer accesibles de sus departamentos | Solo leer accesibles de sus departamentos |
| Catálogos/artículos locales de propiedad | Leer/escribir | Leer/escribir en su org | Leer/escribir en su propiedad | Solo leer accesibles de su propiedad | Leer/escribir los de sus departamentos asignados | Solo leer los accesibles de sus departamentos |
| Categorías de catálogo de organización (F05) | Leer/escribir | Leer/escribir en su org | Solo leer | Solo leer | Solo leer | Solo leer |
| Categorías locales de propiedad (F05) | Leer/escribir | Leer/escribir en su org (puede personalizar propiedades de su org) | Leer/escribir en su propiedad | Solo leer | Leer/escribir las de sus departamentos asignados | Solo leer las accesibles de sus departamentos |
| Variantes y complementos de organización (F05) | Leer/escribir | Leer/escribir en su org (solo artículos compartidos) | Solo leer | Solo leer | Solo leer | Solo leer |
| Variantes y complementos locales de propiedad (F05) | Leer/escribir | Leer/escribir en su org | Leer/escribir en su propiedad | Solo leer | Leer/escribir los de sus departamentos asignados | Solo leer los accesibles de sus departamentos |
| Personalizar artículo heredado (overrides en `catalog_articles`, F05) | Sí | Sí en catálogos de su org | Sí en su propiedad | No | Sí en sus departamentos asignados | No |
| Disponibilidad de artículo (activar/desactivar, motivo, fecha; F05) | Sí | Sí en su org (plantilla) y propiedades de su org | Sí en su propiedad | No | Sí en su departamento/propiedad | No |
| Histórico de disponibilidad (`catalog_availability_history`, F05) | Leer todo | Leer ámbito de su org | Leer ámbito de su propiedad | Leer ámbito de su propiedad | Leer ámbito de sus departamentos | Leer ámbito de sus departamentos |
| Subir/borrar imágenes de catálogo (bucket `catalog-images`, F05) | Sí (cualquier ruta válida) | Sí (rutas de su org y `property/shared` si administra la org) | Sí (rutas `property/{su propiedad}`) | No | Sí (rutas de su propiedad/departamento asignado) | No |
| Perfiles de usuario (`user_profiles`) | Leer todos; actualizar cualquiera (sin cambiar `status` por UPDATE directo) | Leer miembros activos de su org | Leer miembros activos de su propiedad | Solo el propio | Leer operadores activos de su departamento **solo si** `can_manage_operators`; el propio | Solo el propio |
| Cambiar estado de usuario (`active`/`disabled`) | Sí vía `set_user_status` (no a sí mismo) | No | No | No | No | No |
| Ver membresías de organización | Todas | Las de su organización | Las de su organización (solo lectura) | Solo las propias | Solo las propias | Solo las propias |
| Ver membresías de propiedad | Todas | Las de su organización | Las de su propiedad | Solo las propias | Solo las propias | Solo las propias |
| Asignar/revocar `organization_admin` | Asignar (no autoasignarse) y revocar | No | No | No | No | No |
| Asignar/revocar `operations_admin` | Sí | Sí (revocar no a sí mismo) | No | No | No | No |
| Asignar/revocar `reception` | Sí | Sí | Sí, en su propiedad | No | No | No |
| Asignar/revocar `department_admin` | Sí | Sí | Sí, en su propiedad | No | No | No |
| Asignar/revocar `operator` | Sí | Sí | Sí, en su propiedad | No | Solo en su departamento si `can_manage_operators` (y no a sí mismo) | No |
| Asignar/revocar `platform_owner` | **No** por RPC normal; solo procedimiento privilegiado `platform_assign_owner`/`platform_revoke_owner` con `service_role`/`postgres` | No | No | No | No | No |
| Gestionar membresía de organización (alta/revocación) | Sí (no autoalta/autorevoca) | Sí, en su org (no a sí mismo) | No | No | No | No |
| Gestionar membresía de propiedad (alta/revocación) | Sí | Sí, en su org | Sí, en su propiedad (no a sí mismo) | No | No | No |
| Ver asignaciones de rol (`list_role_assignments` / RLS) | Todas | Todas las de su organización excepto `platform_owner` | Las de propiedad/departamento de su propiedad | Solo las propias | Propias y, si `can_manage_operators`, las de `operator` de su departamento | Solo las propias |
| Auditoría de seguridad (`security_audit_log`) | Toda | Ámbito de su organización | Ámbito de su propiedad | No | Ámbito de sus departamentos asignados | No |
| Gestionar operadores de departamento (`can_manage_department_operators`) | Sí | Sí | Sí | No | Solo con `can_manage_operators = true` | No |
| Cambiar prioridad de departamento (`can_change_department_priority`) | Sí | Sí | Sí | No | Sí | Solo con `can_change_priority = true` |
| Acceso a todos los departamentos de la propiedad (`can_access_department`) | Sí (global) | Sí (todas las propiedades de su org) | Sí | Sí | Solo asignados | Solo asignados |
| Gestión de departamento (`can_manage_department`) | Sí (global) | Sí (su org) | Sí (su propiedad) | No | Solo asignados | No |
| Función operativa futura (estados, notas internas, solicitudes) | Todas | Todas en su org | Todas en su propiedad | Ver todas las de su propiedad; crear solicitudes internas/atención (F06+) | Solo asignados | Solo asignados; estados permitidos y notas internas (F06+) |

Notas:

- `reception` y `operations_admin` ven **todos** los departamentos de su propiedad; `department_admin` y `operator` solo los asignados. Un usuario puede sumar varios roles y departamentos simultáneamente.
- `organization_admin` no puede cambiar `status`, `slug`, `id` ni `created_at` de su organización por trigger (`organizations_platform_only_columns`); la suspensión/gestión de estado queda reservada a `platform_owner`.
- `department_admin` puede actualizar campos permitidos de su `property_department` (p. ej. nombre/orden), pero no `is_enabled` (`property_departments_enable_privileged`).
- `platform_owner` no tiene restricciones de tenant para lectura/gestión operativa, pero **no** puede leer secretos porque no existen en estas tablas; sus acciones quedan auditadas y su concesión/revocación está fuera de las RPC normales.

### 3.2 Matriz de autoridad de RPCs

| RPC | Quién puede invocarla | Reglas clave |
| --- | --- | --- |
| `assign_role(p_user_id, p_role_key, p_organization_id, p_property_id, p_property_department_id, p_can_manage_operators, p_can_change_priority, p_reason)` | Actor activo con autoridad según rol objetivo (ver abajo) | Bloquea `platform_owner`, autoasignación, ámbitos inválidos, target inactivo o sin membresías activas, propiedad/departamento que no coinciden; audita `role.assigned` |
| `revoke_role(p_assignment_id, p_reason)` | Autoridad equivalente según rol objetivo | Bloquea auto-revocación, `platform_owner`, assignment ya revocado; marca `revoked_at/by/reason`; audita `role.revoked` |
| `list_role_assignments(p_user_id?, p_organization_id?, p_property_id?, p_property_department_id?, p_include_revoked?)` | Cualquier usuario activo | Devuelve solo filas visibles por su autoridad; `platform_owner` oculto salvo para `platform_owner` o el propio usuario |
| `grant_organization_membership(p_organization_id, p_user_id, p_reason)` | `platform_owner` o `organization_admin` de esa org | Bloquea autoalta, target inactivo, duplicado activo; audita `membership.granted` |
| `revoke_organization_membership(p_membership_id, p_reason)` | `platform_owner` o `organization_admin` de esa org | Bloquea autorevocación/ya revocada; cascada a membresías de propiedad y asignaciones de la org/usuario; audita |
| `grant_property_membership(p_organization_id, p_property_id, p_user_id, p_reason)` | `platform_owner`, `organization_admin` de la org o `operations_admin` de la propiedad | Verifica que la propiedad pertenezca a la org, target activo y con membresía de org activa; bloquea autoalta; audita `membership.granted` |
| `revoke_property_membership(p_membership_id, p_reason)` | `platform_owner`, `organization_admin` de la org o `operations_admin` de la propiedad | Bloquea autorevocación/ya revocada; revoca en cascada asignaciones de rol de esa propiedad/usuario; audita |
| `set_user_status(p_user_id, p_status, p_reason)` | Solo `platform_owner` | Bloquea cambiar el propio estado; `active`/`disabled`; audita `user.status_changed`; un `disabled` queda sin acceso efectivo |
| `platform_assign_owner(p_user_id, p_reason)` | Solo `service_role`/`postgres` (no concedida a `authenticated`/`anon`) | Verifica perfil activo y que no sea ya owner activo; inserta `platform_owner` con `granted_by = NULL`; audita |
| `platform_revoke_owner(p_assignment_id, p_reason)` | Solo `service_role`/`postgres` | Bloquea revocar el último `platform_owner` activo (`23514`); audita |
| `save_catalog_article_customization(p_catalog_id, p_article_id, …22 overrides opcionales…)` (F05) | Quien puede gestionar el catálogo local (`can_manage_catalog`) y el ámbito del artículo (`can_manage_catalog_article_scope`) | Solo catálogo de propiedad (rechaza catálogo de org); upsert de overrides locales sin tocar la plantilla; valida min/max y fecha futura; `NULL` = heredar |
| `set_catalog_article_availability(p_catalog_id, p_article_id, p_is_available, p_reason, p_unavailable_until)` (F05) | `can_manage_catalog` del catálogo y `can_manage_catalog_article_scope` | En catálogo de org actualiza artículo compartido; en propiedad actualiza artículo propio u override local; reactivar limpia motivo/fecha; fecha pasada rechazada; trigger registra histórico |
| `set_catalog_article_active(p_catalog_id, p_article_id, p_is_active)` (F05) | Igual que disponibilidad | Activa/desactiva sin sobrescribir otros overrides |
| `set_catalog_article_sort_order(p_catalog_id, p_article_id, p_sort_order)` (F05) | Igual que disponibilidad | Actualiza solo el orden (0–10000) respetando el ámbito |
| `save_article_option_groups(p_article_id, p_property_id, p_variant_groups, p_addon_groups)` (F05) | `property_id NULL`: administrador de la org sobre artículo compartido; `property_id`: `can_manage_catalog_article_scope` de esa propiedad/artículo | Reemplazo transaccional de grupos/opciones del ámbito indicado; valida `key` únicas, límites min/max, grupo activo con opciones y `max <= nº opciones`; nunca mix de ámbitos |
| `assert_article_selection_valid(p_property_id, p_article_id, p_variant_ids, p_addon_ids)` (F05) | Cualquier usuario activo con acceso al artículo/catálogo (`SECURITY INVOKER`, sujeto a RLS) | Valida selección de variantes/complementos para pedidos futuros: IDs conocidos, activos/disponibles, sin duplicados y cantidades dentro de `min`/`max` de cada grupo efectivo |

Autoridad para `assign_role` / `revoke_role` por rol objetivo:

| Rol objetivo | `platform_owner` | `organization_admin` | `operations_admin` | `department_admin` (`can_manage_operators = true`) | `reception` / `operator` |
| --- | --- | --- | --- | --- | --- |
| `organization_admin` | Sí (no a sí mismo) | No | No | No | No |
| `operations_admin` | Sí | Sí (en su org) | No | No | No |
| `reception` | Sí | Sí (en su org) | Sí (en su propiedad) | No | No |
| `department_admin` | Sí | Sí (en su org) | Sí (en su propiedad) | No | No |
| `operator` | Sí | Sí (en su org) | Sí (en su propiedad) | Solo en su departamento | No |
| `platform_owner` | No por RPC normal | No | No | No | No |

- Todas las RPCs de administración exigen actor activo (`is_active_user()`), validan `reason` ≤ 500 caracteres, usan `SECURITY DEFINER` con `search_path = ''` y escriben auditoría con el motivo.
- El actor no puede asignarse ni concederse membresías a sí mismo ni revocárselas; `platform_owner` no puede cambiar su propio estado.
- **Nadie** puede asignar `platform_owner` desde la administración normal; el intento devuelve `42501`.
- Las RPCs de catálogo F05 (`save_catalog_article_customization`, `set_catalog_article_availability`, `set_catalog_article_active`, `set_catalog_article_sort_order`, `save_article_option_groups`) son `SECURITY DEFINER` con `search_path = ''`, `EXECUTE` solo `authenticated`/`service_role`, y no escriben en `security_audit_log` (no son cambios de identidad/roles); validan autoridad con los helpers `can_manage_catalog`/`can_manage_catalog_article_scope`/`can_manage_variant_group`/`can_manage_addon_group` y los cambios de disponibilidad quedan trazados en `catalog_availability_history` por trigger. `assert_article_selection_valid` es `SECURITY INVOKER`.
- **Helpers F05** usados por RLS/RPCs: `can_access_catalog_article_scope`, `can_manage_catalog_article_scope`, `can_access_variant_group`, `can_manage_variant_group`, `can_access_addon_group`, `can_manage_addon_group`, `can_access_availability_history`, `can_manage_catalog_image_path`. Todos parten de `auth.uid()` y exigen perfil activo, membresía y rol no revocado con el ámbito correspondiente (ver detalle en [RLS_POLICIES.md](RLS_POLICIES.md#2-funciones-de-autorización)).

## 4. Auditoría de seguridad

Tabla `public.security_audit_log` (append-only para todos los roles; `UPDATE`/`DELETE`/`TRUNCATE` bloqueados por trigger, incluidas conexiones administrativas):

| Campo | Contenido |
| --- | --- |
| `id`, `occurred_at` | Identificador y timestamp |
| `event_type` | `role.assigned`, `role.revoked`, `user.status_changed`, `membership.granted`, `membership.revoked` |
| `resource_type`, `resource_id` | `role_assignment`, `user_profile`, `organization_membership`, `property_membership` |
| `actor_user_id`, `actor_role` | Actor (`auth.uid()` o `system` para procedimientos privilegiados) y rol de sesión |
| `target_user_id` | Usuario afectado |
| `organization_id`, `property_id`, `property_department_id` | Alcance del evento (NULL según aplique) |
| `old_data`, `new_data` | JSONB acotado (≤ 8192 bytes) con solo campos relevantes del cambio (rol, alcance, flags, estados, `revoked_at/by`, motivo de revocación) |
| `reason` | Motivo proporcionado a la RPC (≤ 500) |

No se almacenan contraseñas, tokens, códigos de acceso, secretos ni notas de huéspedes. La lectura está filtrada por RLS: `platform_owner` (todo), `organization_admin` (su org), `operations_admin` (su propiedad) y `department_admin` (sus departamentos). `reception` y `operator` no leen auditoría.

### Auditoría específica de catálogo (F05)

Los cambios de disponibilidad de artículos se registran en `public.catalog_availability_history` (append-only distinto de `security_audit_log`):

- Escrita **solo** por el trigger `app.log_catalog_availability_change()` (`SECURITY DEFINER`, `EXECUTE` solo `service_role`; los triggers de `app` no se conceden a `authenticated`). No hay `INSERT`/`UPDATE`/`DELETE` para `authenticated`; solo `SELECT` con política acotada por `can_access_availability_history(article_id, property_id)`.
- Cada fila guarda `organization_id`, `property_id` (NULL si es cambio de organización en artículo compartido), `article_id`, `catalog_id` opcional, `scope` (`organization`/`property`), `is_available`, `reason`, `unavailable_until`, `changed_by` (`auth.uid()`) y `created_at`.
- Los cambios de nombre, precio, categoría, opciones o imágenes no van a `security_audit_log` ni a este histórico; el histórico de catálogo es específicamente de disponibilidad. Queda como mejora futura ampliar auditoría de cambios de catálogo si se requiere trazabilidad completa.

## 5. Revocación, desactivación y cascadas

- **Revocar rol**: la fila queda con `revoked_at`/`revoked_by`/`revocation_reason` y deja de contar en todas las funciones de autorización (`revoked_at IS NULL`). El historial permanece visible según RLS.
- **Revocar membresía de propiedad**: trigger revoca en cascada todas las asignaciones activas de ese usuario en esa propiedad (incluidos roles de departamento de la propiedad).
- **Revocar membresía de organización**: trigger revoca primero las membresías de propiedad activas de esa org/usuario (cuya cascada revoca roles de propiedad/departamento) y luego cualquier asignación activa restante de esa org/usuario.
- **Desactivar perfil (`disabled`)**: no borra asignaciones ni membresías, pero `is_active_user()` pasa a `false`, de modo que todos los helpers y RLS niegan el acceso. Al reactivarlo, las asignaciones que no hayan sido revocadas vuelven a estar activas (decisión operativa a revisar en cada caso).
- **Eliminación**: perfiles, membresías y asignaciones no se borran (`DELETE` bloqueado); solo transición `active → revoked` o `active → disabled`. `security_audit_log` es inmutable/append-only.

## 6. Procedimiento de bootstrap y operación

1. Crear el usuario en Supabase Auth (con confirmación de email) y comprobar su `user_profiles` activo (trigger automático).
2. Designar el primer `platform_owner` con `public.platform_assign_owner(<uuid>, <motivo>)` desde `service_role`/`postgres` (ver [AUTHENTICATION.md](AUTHENTICATION.md#bootstrap-manual-privilegiado-primer-platform_owner)).
3. El `platform_owner` crea la organización/propiedades (o las existentes) y concede membresía de organización y `organization_admin` con las RPCs auditadas.
4. `organization_admin` concede membresías de propiedad y roles de propiedad/departamento; `operations_admin` puede gestionar miembros y roles operativos de su propiedad; `department_admin` con `can_manage_operators` puede gestionar `operator` de su departamento.
5. Para un segundo `platform_owner`, repetir el procedimiento privilegiado; para revocarlo, `platform_revoke_owner` (nunca dejar 0 owners activos).

## 7. Pruebas y referencias

- `supabase/tests/database/06_security_model_and_privileges.sql` (60): modelo, restricciones, perfil automático, auditoría append-only, protección de `status`, privilegios (conteos actualizados F05) y ausencia de tablas de huésped/estancias/solicitudes.
- `supabase/tests/database/07_rbac_rpcs_escalation_and_disabled.sql` (137): helpers, matriz de autoridad, autoasignación, escalamiento (`operator` no asigna `department_admin`; `department_admin` no asigna `operations_admin`; `operations_admin` no asigna `organization_admin`; nadie asigna `platform_owner` por RPC normal), asignaciones múltiples, revocaciones, cascadas, usuario desactivado, bootstrap privilegiado y último owner.
- `supabase/tests/database/08_rls_tenant_isolation.sql` (199): aislamiento efectivo por organización, propiedad y departamento con identidades autenticadas simuladas, y denegación total a `anon`.
- `supabase/tests/database/09_catalog_system.sql` (98): RLS/privilegios de las tablas de catálogo F05 (categorías, grupos/opciones, histórico), autoridad de RPCs de catálogo, histórico append-only, bucket `catalog-images` y `can_manage_catalog_image_path` (propiedad, `shared`, otra org/departamento), resolvers admin/efectivos por rol y ámbito.
- E2E F05 (`f05-permissions`, harness temporal): `operador` en modo solo lectura en su departamento; administradores departamentales acotados; rechazo 403 de RPCs/REST y subida Storage fuera de ámbito; éxito dentro del ámbito; cambio de idioma y saneado de `next`.
- Documentos relacionados: [RLS_POLICIES.md](RLS_POLICIES.md), [AUTHENTICATION.md](AUTHENTICATION.md), [SECURITY_PRINCIPLES.md](SECURITY_PRINCIPLES.md), [CATALOGS.md](../catalogs/CATALOGS.md), [INHERITANCE.md](../catalogs/INHERITANCE.md), [IMAGES.md](../catalogs/IMAGES.md), [VALIDATION.md](../VALIDATION.md).
