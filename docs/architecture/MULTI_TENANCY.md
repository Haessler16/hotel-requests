# Multi-tenancy

Hotel Requests está pensado como un SaaS para cadenas hoteleras y hoteles independientes. Este documento describe el modelo multi-tenant **implementado en la Ficha 02** (PostgreSQL/Supabase local), cómo convive con el prototipo mock de la Ficha 01 y el diseño previsto de RLS y roles para la Ficha 03.

> **Estado tras la Ficha 02**
> - Existe un esquema SQL local completo en `supabase/migrations/` con 12 tablas, constraints, triggers, vistas y funciones (ver [SCHEMA.md](../database/SCHEMA.md) y [RELATIONSHIPS.md](../database/RELATIONSHIPS.md)).
> - La RLS está **habilitada y es restrictiva** (0 políticas, 0 privilegios para `anon`/`authenticated`). No hay login ni acceso de usuarios reales todavía.
> - El prototipo Next.js **sigue usando mocks locales** y no está conectado a la base; las pantallas de la Ficha 01 no se modificaron.
> - **No** existen tablas de usuarios/membresías, estancias, solicitudes ni notificaciones: son de fichas posteriores (03/04/05). Nada de lo etiquetado como “Ficha 03” o “propuesta” está implementado.

## Modelo implementado

```text
organizations (tenant raíz: cadena hotelera u hotel independiente)
├─ properties (hotel / propiedad física; slug único por organización)
│  ├─ floors (numeración libre por hotel)
│  │  └─ rooms (floor_id opcional; mismo property+organization)
│  ├─ property_departments ── departments (catálogo global de claves)
│  ├─ catalogs locales ── catalog_articles (overrides) ── articles
│  ├─ articles propios (property_id NOT NULL)
│  └─ property_settings (overrides de configuración)
├─ catalogs compartidos (property_id NULL) ── catalog_articles ── articles compartidos
├─ organization_settings
└─ setting_definitions (definiciones y default del sistema)
```

Reglas estructurales:

- **Tenant = organización**. Es la raíz de aislamiento. Toda tabla operativa tiene `organization_id` directo o vía propiedad; las FK compuestas impiden referencias cruzadas entre organizaciones o propiedades.
- **Aislamiento operativo = propiedad**. Dos hoteles de la misma cadena comparten organización, plantilla de catálogo y ajustes heredados, pero no habitaciones, pisos, catálogos locales, departamentos configurados ni (en fichas futuras) solicitudes, estancias, personal o notificaciones.
- **Claves estables**: `departments.key` (`governance`, `maintenance`, `room_service`, extensible a nuevas claves) y `articles.key` no se traducen ni se renombran; los campos visibles (`default_name`, `display_name`, `name`, `description`) sí pueden cambiar.
- **Integridad en base de datos**: FKs compuestas de tenant/propiedad, restricciones `CHECK`, unicidad por ámbito, triggers de inmutabilidad y de coherencia de configuración/catálogo, y `updated_at` automático. El detalle está en [SCHEMA.md](../database/SCHEMA.md) y [RELATIONSHIPS.md](../database/RELATIONSHIPS.md).
- **Borrado**: sin cascadas destructivas sobre datos operativos; se prefieren estados lógicos (`organizations.status`, `properties.status`, `rooms.status`, `is_enabled`, `is_active`) y `ON DELETE RESTRICT`. Ver matriz en [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#borrado-y-desactivación).

### Mapa de tablas y alcance

| Tabla | Alcance / tenant | Clave de unicidad relevante | Notas |
| --- | --- | --- | --- |
| `organizations` | Raíz | `slug` global | Config general: locale(s) y timezone |
| `properties` | Organización | `(organization_id, slug)`, `(organization_id, code)` | Config de locale/timezone heredable con `NULL`; `status` |
| `setting_definitions` | Global (sistema) | `key` | Valor por defecto y tipo; sin tenant |
| `organization_settings` | Organización | `(organization_id, key)` | Valor de organización |
| `property_settings` | Organización + propiedad | `(property_id, key)` | Solo overrides locales |
| `departments` | Global (sistema) | `key` | Catálogo de claves de departamento; extensible |
| `property_departments` | Organización + propiedad | `(property_id, department_id)` | Habilitación, orden, nombre/descripción local, settings acotados |
| `floors` | Organización + propiedad | `(property_id, floor_number)` | Número de piso libre por hotel |
| `rooms` | Organización + propiedad | `(property_id, room_number)` | `floor_id` opcional de la misma propiedad; `status` |
| `catalogs` | Organización (plantilla) o propiedad (local) | `(organization_id, property_id, department_id)` con `NULLS NOT DISTINCT` | Máx. 1 por departamento y ámbito |
| `articles` | Organización (compartido) o propiedad (propio) | `key` por org+departamento (parcial) y por propiedad+departamento (parcial) + trigger anti-colisión | Sin duplicar artículos compartidos |
| `catalog_articles` | Derivado del catálogo | PK `(catalog_id, article_id)` | Membresía + overrides solo en catálogo local |

### Estrategia de herencia (resumen)

| Ámbito | Mecanismo | Precedencia | Cómo se lee |
| --- | --- | --- | --- |
| Config de propiedad (timezone, locales) | Columnas `NULL` = heredar de `organizations`; trigger de coherencia | propiedad > organización | Vista `property_effective_config` con `*_source` |
| Ajustes extensibles | Filas de override por propiedad; definición global con `default_value` | propiedad > organización > default del sistema | `get_effective_setting()` y vista `property_effective_settings` con `source` |
| Departamentos | Catálogo global + fila por propiedad con `display_name`/`description` opcionales | propiedad > departamento | Vista `property_departments_effective` con `*_source` |
| Catálogos/artículos | Artículos compartidos (`property_id NULL`) o propios; catálogo local con overrides en `catalog_articles` | ítem local > ítem heredado (por `article_id`); ocultable con `is_active_override = false` | `resolve_property_catalog(property_id, department_key)` |

No se copian los valores de la organización a cada propiedad: si cambia un valor heredado, todas las propiedades que lo heredan lo ven. La configuración de una propiedad nunca modifica la de su organización ni la de propiedades hermanas. Detalle completo en [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#herencia-y-precedencia).

## Relación con el prototipo (mock vs base de datos)

La Ficha 02 **no conecta** el prototipo a Supabase ni reemplaza sus mocks. La UI sigue funcionando con `src/mocks/` y las pantallas de la Ficha 01 no se cambiaron. La tabla siguiente documenta las diferencias conscientes para que la futura integración (Ficha 03+) no se confunda con una correspondencia 1:1.

| Concepto mock (`src/modules/*`, `src/mocks/data/*`) | Modelo SQL Ficha 02 | Diferencia / mapeo |
| --- | --- | --- |
| `Organization` (`id`, `name`, `slug`, `defaultLocale`, `settings.allowPropertyCatalogOverrides`) | `organizations` (`id`, `name`, `slug`, `legal_name`, `status`, `default_locale`, `supported_locales`, `timezone`, timestamps) + `setting_definitions`/`organization_settings` | SQL añade estado, nombre legal, locales múltiples y timezone; el ajuste de overrides pasa a `setting_definitions` (`catalog.allow_property_overrides`). El mock no tiene `status` ni timezone. |
| `Property` (`id`, `organizationId`, `name`, `slug`, `city`, `country`, `description: LocalizedText`, `settings: { locale, timezone, currency, enabledDepartments, inheritCatalogsFromOrganization }`) | `properties` (`organization_id`, `name`, `slug`, `code`, `timezone`, `default_locale`, `supported_locales`, `status`, `address`, timestamps) + `property_settings` + `property_departments` | SQL no tiene `city`/`country`/`description` (se usa `address` o se difiere la descripción); no hay ajuste `currency` todavía; `enabledDepartments` se normaliza en `property_departments`; `inheritCatalogsFromOrganization` pasa a `catalog.inherit_from_organization`; locale/timezone pueden heredarse (`NULL`). |
| `Department` (objeto por propiedad con `key`, `name`/`description` `LocalizedText`, `isActive`, `sortOrder`, `organizationId`, `propertyId`) | `departments` (global, `key`, `default_name`, `description`, `is_system`) + `property_departments` (`display_name`, `description`, `is_enabled`, `sort_order`, `settings`, `organization_id`, `property_id`) | SQL separa catálogo global y configuración por propiedad; textos planos (`text`) en vez de `LocalizedText`; `isActive` ↔ `is_enabled`; nombre/description locales opcionales con `NULL` = heredar. |
| `DEPARTMENT_KEYS = ["housekeeping", "maintenance", "room_service"]` | Claves base `governance`, `maintenance`, `room_service` | **Divergencia de clave**: el prototipo conserva `housekeeping` para no romper pantallas ni `localStorage`; la base y el seed usan `governance` (exigido en Ficha 02). Mapeo documentado: `housekeeping (mock) ↔ governance (SQL)`. |
| `Article` (`id`, `key`, `name`/`description` `LocalizedText`, `isActive`, `sortOrder`) | `articles` (`organization_id`, `property_id` nullable, `department_id`, `key`, `name`, `description`, `image_url`, `is_active`, `sort_order`, `availability` JSONB) | SQL añade ámbito organización/propiedad, departamento, imagen y disponibilidad; sin `LocalizedText`. En el mock la propiedad **duplica** artículos con la misma `key`; en SQL el artículo compartido existe una vez y el catálogo local referencia el mismo `article_id` con overrides. |
| `Catalog` (`organizationId`, `propertyId`, `departmentKey`, `name: LocalizedText`, `source`, `articleIds`, `isActive`) | `catalogs` (`organization_id`, `property_id` nullable, `department_id`, `name`, `description`, `is_active`) + `catalog_articles` (overrides) | SQL usa `department_id` y tabla puente con overrides (`name_override`, `description_override`, `image_url_override`, `sort_order_override`, `is_active_override`, `availability_override`); no hay `source` almacenado (se calcula por `property_id`). |
| `resolveEffectiveCatalog()` en `src/modules/catalogs/resolve-catalog.ts` | `resolve_property_catalog(property_id, department_key)` | Mock fusiona por `article.key` con artículos duplicados y `source: "merged"`; SQL fusiona por `article_id`, prioriza el ítem local, marca `origin` (`property` \| `organization`) y aplica `is_active_override = false` para ocultar. |
| `Room` (`number`, `floor` entero, `type: LocalizedText`, `propertyId`) | `rooms` (`organization_id`, `property_id`, `floor_id` uuid nullable, `room_number`, `room_type` text, `status`, `metadata`) + `floors` | SQL normaliza pisos como entidad (numeración libre por propiedad) y piso opcional por habitación; `room_type` es texto libre; añade estado y metadata acotada. |
| Datos demo mock: organización `org-grupo-aurora` · *Grupo Aurora Hotéis* / propiedad `prop-aurora-rio` · *Aurora Boutique Hotel* (Río de Janeiro), habitaciones `108, 201, 210, 304, 305, 412` | Seed local: *Hotel Requests Demo* (`hotel-requests-demo`) / *Hotel Curitiba Demo* (`curitiba`), pisos 1–3, habitaciones `101–303` | Son **dos conjuntos independientes**: el mock de la UI no lee la base y el seed local no alimenta la UI. Que convivan es intencional en esta ficha. |
| `ServiceRequest`, `RequestItem`, `AppNotification`, `DemoUser`, `StaffRole` | Sin tablas en Ficha 02 | Solicitudes, notificaciones, lecturas, usuarios/membresías y estancias quedan para Fichas 03/04. |

Otras notas de convivencia:

- Los tipos del mock (`LocalizedText`, `PropertySettings`, etc.) **no se modificaron**. La base usa `text` por fila para nombres/descripciones; la estrategia de contenido multiidioma (columnas por idioma, tabla de traducciones o JSONB validado) se decidirá en la ficha de catálogos/contenido (Ficha 05) y se documentará antes de conectar la UI.
- El mock sigue siendo single-tenant/single-property y sus rutas `/demo/*` siguen abiertas; nada de eso cambia por tener un esquema SQL local.
- El seed de desarrollo es solo para PostgreSQL local (`supabase/seed.sql`); no se ejecuta en producción ni se sirve a la app.

## RLS y acceso — estado actual (Ficha 02)

La seguridad de acceso es deliberadamente restrictiva y **no permite todavía el acceso de usuarios finales**:

- RLS **habilitado en las 12 tablas** de `public` con **cero políticas**: toda lectura/escritura de `anon`/`authenticated` queda denegada por defecto.
- Sin privilegios (`GRANT`) de tablas, secuencias, funciones ni `CREATE` en `public` para `public`, `anon` ni `authenticated`.
- Los privilegios por defecto de `postgres` en `public` se revocaron para `anon`/`authenticated`/`PUBLIC`; las futuras migraciones deben conceder permisos explícitamente.
- `service_role` (solo servidor, nunca en cliente) conserva acceso a tablas/vistas/funciones de `public` y `USAGE`/`EXECUTE` en `app` para tareas administrativas y pruebas; en Supabase tiene `BYPASSRLS`.
- Esquema `app` (no expuesto por la API) aloja helpers y triggers; `authenticated` tiene `USAGE` y `EXECUTE` para que los triggers funcionen cuando la Ficha 03 le conceda DML, pero `anon` no tiene acceso.
- Vistas con `security_invoker = true` y funciones de negocio `SECURITY INVOKER` con `search_path = ''`: cuando se conceda acceso, la RLS del usuario que consulta seguirá aplicando.
- `resolve_property_by_slugs()`, `get_effective_setting()` y `resolve_property_catalog()` todavía solo son ejecutables por `service_role`.

Esto está verificado por `supabase/tests/database/04_rls_and_privileges.sql` (ver [VALIDATION.md](../VALIDATION.md#ficha-02--capa-de-datos-postgresqlsupabase-local)).

## Diseño de RLS y roles para la Ficha 03 (propuesta, no implementada)

> Nada de esta sección existe aún en migraciones. Es el diseño a revisar/aprobar antes de la Ficha 03.

### Cómo se determina la organización, propiedad y acceso del usuario autenticado

1. **Identidad**: Supabase Auth emite la sesión; el usuario llega a Postgres como rol `authenticated` con `auth.uid()`. No se confía en `user_metadata` editable por el usuario para autorización. Los claims de sesión, si se usan, deben venir de `app_metadata` controlado por servidor; la fuente de verdad de permisos será una tabla de membresías.
2. **Membresías** (tabla futura `memberships`): filas `(user_id uuid → auth.users(id), organization_id uuid → organizations(id), property_id uuid NULL → properties(id), role text, department_id uuid NULL → departments(id), is_active boolean, ...)`. `property_id NULL` = alcance de organización; `NOT NULL` = alcance de propiedad. `department_id` solo aplica a roles de departamento. Restricciones: FKs compuestas para que la propiedad pertenezca a la organización; unicidad por `(user_id, organization_id, property_id, role, department_id)` (con `NULLS NOT DISTINCT` o columnas centinela); `is_active` para revocar sin borrar.
3. **Contexto activo**: el frontend/server elige una organización y una propiedad de entre las memberships activas del usuario (p. ej. ruta `/org-slug/property-slug` resuelta con `resolve_property_by_slugs` y verificada contra las memberships). La selección de UI **no otorga permisos**: RLS evalúa siempre `auth.uid()` contra las membresías reales; si el usuario intenta consultar otra propiedad, la política devuelve 0 filas.
4. **Helpers** (`SECURITY DEFINER`, `STABLE`, `SET search_path = ''`, propiedad de `postgres`, sin recursión sobre `memberships`):
   - `is_org_member(target_org uuid)`: existe membership activa con `organization_id = target_org` y (`property_id IS NULL` o cualquier propiedad de la organización, según se defina).
   - `has_org_role(target_org uuid, roles text[])`: membership activa de organización con rol permitido.
   - `property_access(target_property uuid, roles text[])` / `can_access_property(target_property uuid)`: existe membership activa con `property_id = target_property` y rol permitido, o membership de organización con rol `org_admin`/equivalente.
   - `is_department_member(target_property uuid, target_department uuid, roles text[])`: membership activa de la propiedad con `department_id` coincidente (o rol de recepción/manager según política).
   - `is_platform_owner()`: ver abajo.
   - Para evitar recursión RLS al consultar `memberships` dentro de las políticas, estas funciones se ejecutan con los privilegios de su dueño (`postgres`) o se usa una política mínima de `memberships` que solo permite `user_id = auth.uid()`. Probar ambas variantes con pgTAP antes de elegir.
5. **Platform owner** (propietario/operador de la plataforma): **fuera de la jerarquía de tenants**. Propuesta: tabla `platform_members` o `platform_owners` (`user_id uuid PK → auth.users(id)`, `is_active`, `created_at`, alta solo por migración/operación server-side con `service_role`), helper `is_platform_owner()`. Las políticas que lo permitan (p. ej. gestión de organizaciones/propiedades y soporte) deben ser explícitas, auditadas y separadas de los roles de tenant. Evitar un claim de `app_metadata` como única fuente: es más difícil de revocar/auditar que una tabla. El alta del primer owner se hará por procedimiento operativo, nunca por auto-registro.
6. **Huésped/sesión ligera**: mecanismo aún por decidir (enlace/QR firmado por estancia, código de un solo uso o login ligero). No debe permitir fijar `organization_id`, `property_id`, `room_id` ni `status` desde el cliente: la creación de solicitudes irá por RPC/Edge Function o política con `WITH CHECK` derivado de una sesión de estancia firmada. Hasta definirlo, `anon` no tiene acceso a ninguna tabla.
7. **`service_role`**: solo servidor (Route Handlers/Edge Functions/scripts), nunca en el navegador ni en `NEXT_PUBLIC_*`. Se usa para operaciones administrativas/de confianza (Web Push, generación de notificaciones, tareas programadas), no como atajo para el acceso normal de usuarios.

### Matriz orientativa de acceso por tabla (Ficha 03)

| Tabla | SELECT | INSERT/UPDATE/DELETE (propuesta) |
| --- | --- | --- |
| `organizations` | Miembros de la organización; platform owner | `org_admin` (update); crear organización solo platform owner / onboarding controlado; sin delete con propiedades |
| `properties` | Miembros con acceso a la propiedad (o `org_admin` de la org); platform owner | `org_admin` (crear/actualizar/suspender); `property_manager` solo update de su propiedad |
| `setting_definitions` | staff autenticado (catálogo de ajustes) | Solo platform owner / migraciones; sin escritura de tenant |
| `organization_settings` | Miembros de la organización | `org_admin` |
| `property_settings` | Miembros con acceso a la propiedad | `property_manager`/`org_admin` de esa propiedad |
| `departments` | staff autenticado | platform owner (catálogo base); claves inmutables |
| `property_departments` | Miembros con acceso a la propiedad | `property_manager`/`org_admin` de esa propiedad |
| `floors`, `rooms` | Miembros con acceso a la propiedad | `property_manager`/`org_admin`; staff de departamento solo lectura si se requiere |
| `catalogs`, `articles` (compartidos) | Miembros de la organización | `org_admin` para plantillas/artículos compartidos; `property_manager` solo lectura de la plantilla |
| `catalogs`, `articles` (propios de propiedad) | Miembros con acceso a la propiedad | `property_manager`/`org_admin` de esa propiedad |
| `catalog_articles` | Según el catálogo (org o propiedad) | `org_admin` en catálogo de organización (sin overrides); `property_manager`/`org_admin` en catálogo local |

Las escrituras deben usar `WITH CHECK` además de `USING`, comprobar que `organization_id`/`property_id` del `NEW` coinciden con el ámbito autorizado y dejar las invariantes críticas (inmutabilidad de tenant, coherencia de claves, transiciones) en triggers/RPC, no solo en RLS. Las funciones de negocio pasarán a `GRANT EXECUTE ... TO authenticated` cuando sus políticas y parámetros estén validados (incluida la comprobación de que `p_property_id` pertenece a una propiedad accesible).

### Roles previstos (no implementados en Ficha 02)

| Rol | Alcance | Capacidades esperadas |
| --- | --- | --- |
| Huésped | Estancia/habitación | Crear solicitudes de su habitación y ver las suyas (Ficha 04); sin acceso a paneles |
| `reception` | Propiedad | Ver todas las solicitudes y notificaciones de recepción; avance de estados por confirmar |
| Staff de departamento (`governance`, `maintenance`, `room_service`, futuros) | Propiedad + departamento | Ver y avanzar solicitudes de su departamento; notificaciones de su ámbito |
| `property_manager` | Propiedad | Configurar catálogos locales, habitaciones, departamentos y ver operación de su hotel |
| `org_admin` | Organización | Gestionar propiedades, plantillas de catálogo, ajustes de organización y membresías |
| Platform owner | Plataforma (fuera de tenants) | Gestión de organizaciones y soporte; operaciones auditadas |

En la Ficha 01/02 **ningún rol se aplica en la UI**: los usuarios demo son etiquetas visuales y las rutas `/demo/*` siguen abiertas. La autorización real vivirá en RLS y en comprobaciones de servidor, nunca solo en ocultar botones.

### Esquema ilustrativo de políticas (no ejecutado)

```sql
-- Ilustrativo: NO forma parte de las migraciones de la Ficha 02.
-- Requiere memberships y helpers de la Ficha 03.
create policy rooms_select on public.rooms
for select to authenticated
using (public.can_access_property(property_id));

create policy rooms_write on public.rooms
for all to authenticated
using (public.has_property_role(property_id, array['org_admin','property_manager']))
with check (
  public.has_property_role(property_id, array['org_admin','property_manager'])
  and exists (
    select 1 from public.properties p
    where p.id = property_id
      and p.organization_id = organization_id
      and public.has_property_role(p.id, array['org_admin','property_manager'])
  )
);
```

Antes de producción hay que probar cada política con usuarios de distintos tenants, propiedades y departamentos, incluidos intentos de lectura/escritura cruzada, y con `platform owner`. La aceptación de la Ficha 03 debe incluir pruebas pgTAP con JWT/claims simulados o usuarios de prueba locales.

## Preguntas abiertas (Ficha 02 → Ficha 03+)

1. **Membresías y roles**: ¿se confirma el modelo `memberships(user_id, organization_id, property_id nullable, role, department_id nullable, is_active)`? ¿Recepción puede avanzar estados o solo departamento? ¿Se admiten roles personalizados?
2. **Platform owner**: ¿tabla `platform_owners`/`platform_members` o claim de `app_metadata`? ¿Qué operaciones exactas puede hacer sobre datos de un tenant (solo lectura de soporte, impersonación auditada, gestión de suscripciones)?
3. **Sesión del huésped**: enlace/QR firmado por habitación y estancia, código corto de un solo uso o login ligero. Afecta a creación de solicitudes, RLS y protección contra abuso.
4. **Contenido multiidioma**: la UI usa `LocalizedText`; la base guarda `text` por fila. ¿Tabla de traducciones por entidad+locale, columnas por idioma o JSONB validado? ¿Se mantiene pt-BR como `default_name` con traducciones en Ficha 05?
5. **Clave de departamento**: la base usa `governance` (Ficha 02) y el mock `housekeeping` (Ficha 01). ¿Se mantiene `governance` como clave SQL y se mapea en la futura capa de repositorios, o se alinea el mock cuando se conecte?
6. **Configuración**: `catalog.allow_property_overrides` está definido/sembrado pero no aplicado; ¿qué alcance tendrá? ¿Se necesita `currency` u otros ajustes como `setting_definitions` o columnas?
7. **Tipo de habitación**: hoy `room_type text` libre; ¿se normaliza en tabla de tipos o catálogo en una ficha posterior?
8. **Datos de referencia en producción**: ¿los departamentos base y `setting_definitions` se promueven con migración de datos versionada (recomendado) o con un seed de producción separado?
9. **Borrado/purga**: ¿se requiere procedimiento administrativo explícito para purgar una organización suspendida (con auditoría y plazos de retención)? ¿O basta suspensión lógica?
10. **Alineación del prototipo**: ¿cuándo se sustituyen los mocks por una implementación Supabase (Ficha 03/04) y cómo se migran los tipos mock (`LocalizedText`, `PropertySettings`, `housekeeping`) a los contratos SQL?
