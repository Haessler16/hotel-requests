# Multi-tenancy

Hotel Requests está pensado como un SaaS para cadenas hoteleras y hoteles independientes. Este documento describe el modelo multi-tenant **implementado en las Fichas 02 y 03** (PostgreSQL/Supabase local), cómo convive con el prototipo mock de la Ficha 01 y cómo se aplica la seguridad por tenant, propiedad y departamento.

> **Estado tras la Ficha 03**
> - Existe un esquema SQL local completo en `supabase/migrations/` con **17 tablas** (12 de negocio + 5 de seguridad), constraints, triggers, vistas, funciones de autorización, RPCs auditadas y **54 políticas RLS** (ver [SCHEMA.md](../database/SCHEMA.md), [RELATIONSHIPS.md](../database/RELATIONSHIPS.md), [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md) y [RLS_POLICIES.md](../security/RLS_POLICIES.md)).
> - La **autenticación de staff** está preparada con Supabase Auth (email+contraseña) y utilidades de sesión/proxy `/app`; **no hay UI de login/panel todavía** y la autenticación de huéspedes no existe.
> - El prototipo Next.js **sigue usando mocks locales** y no está conectado a la base; las pantallas `/demo/*` de la Ficha 01 no se modificaron y no importan Supabase.
> - **No** existen tablas de estancias, códigos de acceso, check-in/check-out, solicitudes ni notificaciones: son de fichas posteriores (F04+). `stays`/`service_requests`/`notifications` no se han creado.
> - Sigue sin haber proyecto Supabase remoto, `supabase link` ni cambios en producción.

## Modelo implementado

```text
organizations (tenant raíz: cadena hotelera u hotel independiente)
├─ properties (hotel / propiedad física; slug único por organización)
│  ├─ floors (numeración libre por hotel)
│  │  └─ rooms (floor_id opcional; mismo property+organization)
│  ├─ property_departments ── departments (catálogo global de claves)
│  ├─ catalogs locales ── catalog_articles (overrides) ── articles
│  ├─ articles propios (property_id NOT NULL)
│  ├─ property_settings (overrides de configuración)
│  ├─ property_memberships (staff ↔ propiedad)
│  └─ role_assignments de alcance property/department
├─ catalogs compartidos (property_id NULL) ── catalog_articles ── articles compartidos
├─ organization_settings
├─ organization_memberships (staff ↔ organización)
├─ role_assignments de alcance organization
└─ setting_definitions (definiciones y default del sistema)

Global (fuera de tenants): user_profiles (1:1 auth.users), role_assignments scope=platform
(role_key=platform_owner), security_audit_log (append-only)
```

Reglas estructurales:

- **Tenant = organización**. Es la raíz de aislamiento. Toda tabla operativa tiene `organization_id` directo o vía propiedad; las FK compuestas impiden referencias cruzadas entre organizaciones o propiedades.
- **Aislamiento operativo = propiedad**. Dos hoteles de la misma cadena comparten organización, plantilla de catálogo y ajustes heredados, pero no habitaciones, pisos, catálogos locales, departamentos configurados ni personal/asignaciones (salvo `platform_owner` o `organization_admin` de la organización).
- **Departamentos**: `department_admin` y `operator` solo acceden a los `property_departments` asignados; `reception` y `operations_admin` acceden a todos los departamentos de su propiedad; `organization_admin` a los de su organización; `platform_owner` globalmente.
- **Claves estables**: `departments.key` (`governance`, `maintenance`, `room_service`, extensible a nuevas claves) y `articles.key` no se traducen ni se renombran; los campos visibles (`default_name`, `display_name`, `name`, `description`) sí pueden cambiar.
- **Integridad en base de datos**: FKs compuestas de tenant/propiedad, restricciones `CHECK`, unicidad por ámbito, triggers de inmutabilidad y de coherencia de configuración/catálogo, y `updated_at` automático. El detalle está en [SCHEMA.md](../database/SCHEMA.md) y [RELATIONSHIPS.md](../database/RELATIONSHIPS.md).
- **Borrado**: sin cascadas destructivas sobre datos operativos; se prefieren estados lógicos (`organizations.status`, `properties.status`, `rooms.status`, `is_enabled`, `is_active`) y `ON DELETE RESTRICT`. Membresías, asignaciones y auditoría no se borran: se revocan o desactivan. Ver matriz en [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#borrado-y-desactivación).

### Mapa de tablas y alcance

| Tabla | Alcance / tenant | Clave de unicidad relevante | Notas |
| --- | --- | --- | --- |
| `organizations` | Raíz | `slug` global | Config general: locale(s) y timezone; `status`/`slug`/`id` protegidos a `platform_owner` |
| `properties` | Organización | `(organization_id, slug)`, `(organization_id, code)` | Config de locale/timezone heredable con `NULL`; `status` |
| `setting_definitions` | Global (sistema) | `key` | Valor por defecto y tipo; sin tenant; escritura solo `platform_owner` |
| `organization_settings` | Organización | `(organization_id, key)` | Valor de organización |
| `property_settings` | Organización + propiedad | `(property_id, key)` | Solo overrides locales |
| `departments` | Global (sistema) | `key` | Catálogo de claves de departamento; extensible; escritura solo `platform_owner` |
| `property_departments` | Organización + propiedad | `(property_id, department_id)` | Habilitación, orden, nombre/descripción local, settings acotados; `id` participa en FK compuesta de roles |
| `floors` | Organización + propiedad | `(property_id, floor_number)` | Número de piso libre por hotel |
| `rooms` | Organización + propiedad | `(property_id, room_number)` | `floor_id` opcional de la misma propiedad; `status` |
| `catalogs` | Organización (plantilla) o propiedad (local) | `(organization_id, property_id, department_id)` con `NULLS NOT DISTINCT` | Máx. 1 por departamento y ámbito |
| `articles` | Organización (compartido) o propiedad (propio) | `key` por org+departamento (parcial) y por propiedad+departamento (parcial) + trigger anti-colisión | Sin duplicar artículos compartidos |
| `catalog_articles` | Derivado del catálogo | PK `(catalog_id, article_id)` | Membresía + overrides solo en catálogo local |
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
| Catálogos/artículos | Artículos compartidos (`property_id NULL`) o propios; catálogo local con overrides en `catalog_articles` | ítem local > ítem heredado (por `article_id`); ocultable con `is_active_override = false` | `resolve_property_catalog(property_id, department_key)` |

No se copian los valores de la organización a cada propiedad: si cambia un valor heredado, todas las propiedades que lo heredan lo ven. La configuración de una propiedad nunca modifica la de su organización ni la de propiedades hermanas. Detalle completo en [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#herencia-y-precedencia).

## Relación con el prototipo (mock vs base de datos)

Las Fichas 02 y 03 **no conectan** el prototipo a Supabase ni reemplazan sus mocks. La UI sigue funcionando con `src/mocks/` y las pantallas de la Ficha 01 no se cambiaron. La tabla siguiente documenta las diferencias conscientes para que la futura integración no se confunda con una correspondencia 1:1.

| Concepto mock (`src/modules/*`, `src/mocks/data/*`) | Modelo SQL (F02/F03) | Diferencia / mapeo |
| --- | --- | --- |
| `Organization` (`id`, `name`, `slug`, `defaultLocale`, `settings.allowPropertyCatalogOverrides`) | `organizations` (`id`, `name`, `slug`, `legal_name`, `status`, `default_locale`, `supported_locales`, `timezone`, timestamps) + `setting_definitions`/`organization_settings` | SQL añade estado, nombre legal, locales múltiples y timezone; el ajuste de overrides pasa a `setting_definitions` (`catalog.allow_property_overrides`). El mock no tiene `status` ni timezone. |
| `Property` (`id`, `organizationId`, `name`, `slug`, `city`, `country`, `description: LocalizedText`, `settings: { locale, timezone, currency, enabledDepartments, inheritCatalogsFromOrganization }`) | `properties` (mismo modelo) + `property_settings` + `property_departments` | SQL no tiene `city`/`country`/`description` (se usa `address` o se difiere la descripción); no hay ajuste `currency` todavía; `enabledDepartments` se normaliza en `property_departments`; `inheritCatalogsFromOrganization` pasa a `catalog.inherit_from_organization`; locale/timezone pueden heredarse (`NULL`). |
| `Department` (objeto por propiedad con `key`, `name`/`description` `LocalizedText`, `isActive`, `sortOrder`, `organizationId`, `propertyId`) | `departments` (global, `key`, `default_name`, `description`, `is_system`) + `property_departments` (`display_name`, `description`, `is_enabled`, `sort_order`, `settings`, `organization_id`, `property_id`) | SQL separa catálogo global y configuración por propiedad; textos planos (`text`) en vez de `LocalizedText`; `isActive` ↔ `is_enabled`; nombre/descripción locales opcionales con `NULL` = heredar. |
| `DEPARTMENT_KEYS = ["housekeeping", "maintenance", "room_service"]` | Claves base `governance`, `maintenance`, `room_service` | **Divergencia de clave**: el prototipo conserva `housekeeping` para no romper pantallas ni `localStorage`; la base y el seed usan `governance`. Mapeo documentado: `housekeeping (mock) ↔ governance (SQL)`. |
| `Article` (`id`, `key`, `name`/`description` `LocalizedText`, `isActive`, `sortOrder`) | `articles` (`organization_id`, `property_id` nullable, `department_id`, `key`, `name`, `description`, `image_url`, `is_active`, `sort_order`, `availability` JSONB) | SQL añade ámbito organización/propiedad, departamento, imagen y disponibilidad; sin `LocalizedText`. En el mock la propiedad **duplica** artículos con la misma `key`; en SQL el artículo compartido existe una vez y el catálogo local referencia el mismo `article_id` con overrides. |
| `Catalog` (`organizationId`, `propertyId`, `departmentKey`, `name: LocalizedText`, `source`, `articleIds`, `isActive`) | `catalogs` (`organization_id`, `property_id` nullable, `department_id`, `name`, `description`, `is_active`) + `catalog_articles` (overrides) | SQL usa `department_id` y tabla puente con overrides; no hay `source` almacenado (se calcula por `property_id`). |
| `resolveEffectiveCatalog()` en `src/modules/catalogs/resolve-catalog.ts` | `resolve_property_catalog(property_id, department_key)` | Mock fusiona por `article.key` con artículos duplicados y `source: "merged"`; SQL fusiona por `article_id`, prioriza el ítem local, marca `origin` (`property` \| `organization`) y aplica `is_active_override = false` para ocultar. |
| `Room` (`number`, `floor` entero, `type: LocalizedText`, `propertyId`) | `rooms` (`organization_id`, `property_id`, `floor_id` uuid nullable, `room_number`, `room_type` text, `status`, `metadata`) + `floors` | SQL normaliza pisos como entidad (numeración libre por propiedad) y piso opcional por habitación; `room_type` es texto libre; añade estado y metadata acotada. |
| `ServiceRequest`, `RequestItem`, `AppNotification` | Sin tablas todavía (F04) | Solicitudes, ítems y notificaciones quedan para la Ficha 04, con RLS y validaciones de transición en base de datos. |
| `DemoUser`, `StaffRole` y usuarios demo | `user_profiles`, `organization_memberships`, `property_memberships`, `role_assignments` (F03) | Los usuarios demo son etiquetas visuales; el modelo SQL real usa Supabase Auth (staff), membresías activas y asignaciones múltiples de 6 roles con alcance y flags explícitos. La demo no consulta estas tablas. |
| Datos demo mock: organización `org-grupo-aurora` · *Grupo Aurora Hotéis* / propiedad `prop-aurora-rio` · *Aurora Boutique Hotel* (Río de Janeiro), habitaciones `108, 201, 210, 304, 305, 412` | Seed local: *Hotel Requests Demo* (`hotel-requests-demo`) / *Hotel Curitiba Demo* (`curitiba`), pisos 1–3, habitaciones `101–303` | Son **dos conjuntos independientes**: el mock de la UI no lee la base y el seed local no alimenta la UI. |

Otras notas de convivencia:

- Los tipos del mock (`LocalizedText`, `PropertySettings`, etc.) **no se modificaron**. La base usa `text` por fila para nombres/descripciones; la estrategia de contenido multiidioma se decidirá en la ficha de catálogos/contenido (F05) y se documentará antes de conectar la UI.
- El mock sigue siendo single-tenant/single-property y sus rutas `/demo/*` siguen abiertas; la F03 añadió utilidades de auth/datos/autorización y un proxy para el prefijo reservado `/app`, pero la demo no importa esos módulos.
- El seed de desarrollo es solo para PostgreSQL local (`supabase/seed.sql`); no se ejecuta en producción ni se sirve a la app, y no crea usuarios de Auth, membresías ni roles.

## Seguridad multi-tenant implementada (Ficha 03)

La seguridad efectiva vive en PostgreSQL (RLS + helpers + RPCs auditadas); el proxy `/app` solo comprueba autenticación y perfil activo, y las capabilities del frontend son solo UX. Detalle completo en [RLS_POLICIES.md](../security/RLS_POLICIES.md), [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md) y [AUTHENTICATION.md](../security/AUTHENTICATION.md).

### Roles y alcances

| Rol | Alcance | Capacidades clave |
| --- | --- | --- |
| `platform_owner` | Global (`scope=platform`) | Acceso/gestión auditada de todas las organizaciones, propiedades, configuración global, `organization_admin`, usuarios y datos de soporte; sin secretos ni datos personales innecesarios. Solo asignable por procedimiento privilegiado `service_role`/`postgres`. |
| `organization_admin` | Organización | Gestiona propiedades, configuración heredada, usuarios/membresías de su organización y roles de propiedad/departamento; nunca otra organización ni `organization_admin`/`platform_owner`. |
| `operations_admin` | Propiedad | Ve y gestiona todos los departamentos, operación, indicadores, configuración permitida y empleados de su propiedad; asigna roles operativos (`reception`, `department_admin`, `operator`) en su propiedad. |
| `reception` | Propiedad | Ve todos los departamentos de su propiedad (estados/prioridades), crea solicitudes internas y atiende huéspedes; sin gestionar estructura/roles ni otras propiedades. Check-in/out será F04. |
| `department_admin` | Departamento | Solo departamentos asignados: cambia estados/prioridad/notas internas, configuración permitida y, **solo con `can_manage_operators = true`**, gestiona `operator` de su departamento. |
| `operator` | Departamento | Solo departamentos asignados: estados permitidos, notas internas y prioridad **solo con `can_change_priority = true`**. No administra roles ni empleados. |

Un usuario puede tener **múltiples asignaciones simultáneas** (p. ej. `operator` en dos departamentos y `reception` en otra propiedad); las asignaciones no se borran, se revocan con historial. Un perfil `disabled` pierde todo acceso aunque conserve asignaciones activas.

### Cómo se aplica el aislamiento

1. **Identidad**: Supabase Auth emite la sesión; Postgres recibe `auth.uid()` y rol `authenticated`. No se confía en metadatos editables por el usuario ni en IDs de tenant/propiedad enviados por el frontend.
2. **Funciones de autorización** (`SECURITY DEFINER`, `search_path = ''`, identidad solo de `auth.uid()`): `is_active_user()`, `is_platform_owner()`, `is_organization_member(org)`, `is_property_member(property)`, `has_organization_role(org, role)`, `has_property_role(property, role)`, `has_department_role(property_department, role)`, `can_access_department(pd)`, `can_manage_department(pd)` y helpers de operación/catálogo/perfil/auditoría. Todas exigen perfil activo + membresía/asignación activas + ámbito coherente, y evitan recursión RLS.
3. **RLS**: 54 políticas explícitas `TO authenticated` por operación (`SELECT`/`INSERT`/`UPDATE`/`DELETE` separadas), sin `USING (true)` ni `WITH CHECK (true)`; `anon`/`PUBLIC` sin acceso. Cada política comprueba el ámbito real de la fila contra la autoridad del actor.
4. **Escrituras sensibles**: membresías y asignaciones son solo lectura para `authenticated`; las escrituras se hacen mediante RPCs `SECURITY DEFINER` auditadas que verifican autoridad, bloquean autoasignación, ámbitos cruzados y `platform_owner`, y escriben en `security_audit_log` (append-only).
5. **Contexto activo**: el futuro panel `/app` elegirá organización/propiedad/departamento entre los accesibles (ver `loadAuthorizationContext` y `src/lib/data/security-queries.ts`), pero esa selección **no otorga permisos**: RLS evalúa siempre la identidad real y devuelve 0 filas fuera de ámbito.
6. **Huéspedes (preparación)**: `anon` sin acceso a tablas/vistas/funciones internas; `enable_anonymous_sign_ins: false`; sin tablas de estancias/solicitudes. La F04 definirá identidad de huésped separada, acceso acotado a su estancia, revocación al checkout y aislamiento absoluto staff/huésped.
7. **`service_role`**: solo servidor (scripts/operaciones de confianza/bootstrap), nunca en navegador ni `NEXT_PUBLIC_*`; no se usa como atajo del acceso normal.

### Matriz orientativa de acceso por tabla (implementada en F03)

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
| `catalog_articles` | Catálogo y artículo accesibles | Gestión del catálogo + acceso al artículo; triggers F02 validan coherencia |
| `user_profiles` | Propio, platform, org_admin (miembros activos de su org), ops_admin (miembros activos de su propiedad), dept_admin con `can_manage_operators` (operadores de su depto) | `UPDATE` solo propio o `platform_owner` (trigger protege `status`/identidad); sin `INSERT`/`DELETE` para `authenticated` |
| `organization_memberships` / `property_memberships` / `role_assignments` | Platform/org_admin/ops_admin según ámbito, propias y (dept_admin con `can_manage_operators`) operadores de su depto; `platform_owner` ajeno oculto | **Solo lectura para `authenticated`**; altas/revocaciones vía RPCs auditadas |
| `security_audit_log` | Platform (todo), org_admin (su org), ops_admin (su propiedad), dept_admin (sus departamentos) | Sin DML (append-only) |

Detalle exacto (54 políticas, condiciones y privilegios) en [RLS_POLICIES.md](../security/RLS_POLICIES.md). Verificado con `supabase/tests/database/04_rls_and_privileges.sql`, `06_security_model_and_privileges.sql`, `07_rbac_rpcs_escalation_and_disabled.sql` y `08_rls_tenant_isolation.sql` (593 aserciones totales en 8 archivos; ver [VALIDATION.md](../VALIDATION.md)).

## Preguntas abiertas (F02/F03 → F04+)

1. **Recepción y estados**: ¿recepción puede iniciar/avanzar estados o solo el departamento responsable? El modelo ya contempla `reception` con visibilidad de todos los departamentos y `can_change_department_priority`; el flujo operativo de solicitudes será F04.
2. **Operaciones de `platform_owner`**: además de la gestión actual auditada (organizaciones, propiedades, configuración global, admins, usuarios, soporte), ¿se requiere impersonación auditada, suscripciones u otras operaciones con datos personales?
3. **Sesión del huésped**: enlace/QR firmado por habitación y estancia, código corto de un solo uso o login ligero. Afecta a creación de solicitudes, RLS y protección contra abuso (F04).
4. **Contenido multiidioma**: la UI usa `LocalizedText`; la base guarda `text` por fila. ¿Tabla de traducciones por entidad+locale, columnas por idioma o JSONB validado? ¿Se mantiene pt-BR como `default_name` en F05?
5. **Clave de departamento**: la base usa `governance` (F02/F03) y el mock `housekeeping` (F01). ¿Se mantiene `governance` como clave SQL y se mapea en la futura capa de repositorios, o se alinea el mock al conectar?
6. **Configuración**: `catalog.allow_property_overrides` está definido/sembrado pero no aplicado; ¿qué alcance tendrá? ¿Se necesita `currency` u otros ajustes como `setting_definitions` o columnas?
7. **Tipo de habitación**: hoy `room_type text` libre; ¿se normaliza en tabla de tipos o catálogo en una ficha posterior?
8. **Datos de referencia en producción**: ¿los departamentos base y `setting_definitions` se promueven con migración de datos versionada (recomendado) o con un seed de producción separado?
9. **Borrado/purga**: ¿se requiere procedimiento administrativo explícito para purgar una organización suspendida o anonimizar datos personales (con auditoría y plazos de retención)? ¿O basta suspensión lógica?
10. **Alineación del prototipo y UI**: ¿cuándo y con qué alcance se sustituyen los mocks por Supabase y se implementan las páginas `/login` y `/app`? ¿Cómo se migran los tipos mock (`LocalizedText`, `PropertySettings`, `housekeeping`) a los contratos SQL?
