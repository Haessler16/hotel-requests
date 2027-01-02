# Migraciones, seeds y entorno local — Fichas 02, 03 y 05

Guía reproducible para aplicar el esquema de **Hotel Requests** en PostgreSQL/Supabase **solo en local**, ejecutar el seed de desarrollo y validar la base con pgTAP. Cubre las **13 migraciones** de las Fichas 02 (modelo de datos base), 03 (identidades, RBAC, RLS y auditoría) y 05 (dominio de catálogos, categorías, variantes/complementos, disponibilidad con histórico, imágenes en Storage, resolvers/RPCs y panel `/app/catalogs`). No hay proyecto Supabase remoto, no se ha hecho `supabase link` y no se ejecuta nada contra producción.

> **Notas de alcance**:
> - **Ficha 03**: las 3 migraciones `20261230100000`–`20261230100200` no editaron ninguna migración de F02 (`20261229100000`–`20261229100600`).
> - **Ficha 05**: las 3 migraciones nuevas (`20261231100000`–`20261231100200`) son incrementales y **no se editó ninguna migración de F02 ni de F03**. Tampoco se modificó el contrato legado `resolve_property_catalog(uuid, text)`.
> - Todas las migraciones actuales son locales; si en el futuro se aplican en un entorno compartido, no deben editarse las ya aplicadas: crear una migración posterior.
> - Rama de desarrollo: `dev` (sin tocar `main`).

## Requisitos

| Herramienta | Versión probada | Notas |
| --- | --- | --- |
| Supabase CLI | 3.5.0 | `supabase start`, `db reset`, `db lint`, `test db` |
| Docker Desktop / Docker Engine | 28.0.1 | Contenedores locales; en macOS puede requerir permisos de compartición de carpetas (ver incidencia) |
| PostgreSQL del contenedor | 17.12 | `public.ecr.aws/supabase/postgres:17.12.0.006` |
| pgTAP | Extensión de Supabase local | Se crea con `create extension if not exists pgtap` en cada test |
| pg_prove | Imagen `public.ecr.aws/supabase/pg_prove:3.36` | Descargada automáticamente por `supabase test db` |
| Node.js / pnpm | v24.22.2 / 8.15.1 | Solo para el frontend (`/login`, `/app`, `/app/catalogs`) y `pnpm test` |

No hay `psql` en el host de referencia; las consultas manuales se hacen con `docker exec -i supabase_db_hotel_request psql -U postgres -d postgres`.

## Arranque de la base local

### Stack mínimo (solo SQL: F02/F03/F05 sin panel)

Para `db reset`, `db lint` y `test db` basta la base; el stack mínimo excluye Auth/Storage/PostgREST. `supabase/config.jsonc` contiene la configuración de Auth y el seed F05 incluye usuarios de Auth, pero con el stack mínimo no hay servidor GoTrue para login:

```bash
supabase start -x gotrue,realtime,storage-api,imgproxy,kong,mailpit,postgrest,postgres-meta,studio,edge-runtime,logflare,vector,supavisor
```

### Stack completo (necesario para `/login`, `/app` y `/app/catalogs` F05)

El panel de la Ficha 05 usa **Supabase Auth** (login de staff), **PostgREST** (resolvers/RPCs/RLS) y **Storage** (bucket `catalog-images`). Por tanto, para validar el panel en local se usa el stack completo:

```bash
supabase start
```

- API/PostgREST/Auth/Storage: `http://127.0.0.1:54321`.
- Base local: `127.0.0.1:54322`, usuario `postgres`, base `postgres` (credenciales de desarrollo por defecto de Supabase; **no usar en producción**).
- El proyecto local se identifica como `hotel_request` en `supabase/config.jsonc` (generado por la CLI; no se cambia el stack experimental).
- `supabase/config.jsonc` expone en la API local los esquemas `public` y `graphql_public`; el esquema `app` no está expuesto. Incluye la configuración de Auth local (confirmación de email desactivada para el flujo local, contraseña, rotación de refresh token, auto-registro anon desactivado, redirects locales).
- Variables públicas para el frontend: crear un **`.env.local` NO versionado** (ignorado por `.gitignore`) con `NEXT_PUBLIC_SUPABASE_URL=http://127.0.0.1:54321` y `NEXT_PUBLIC_SUPABASE_ANON_KEY=<anon key local de supabase status>`. Nunca `service_role` en el cliente; `src/lib/auth/config.ts` rechaza un JWT con rol `service_role`. La demo `/demo/*` y `pnpm build` no necesitan estas variables (ver `.env.example`).
- El bucket `catalog-images` se crea en la migración `20261231100100` (no en `config.jsonc`), por lo que un `supabase db reset` lo recrea junto con sus 4 políticas.
- Parar el stack: `supabase stop`.

## Migraciones

Ubicación: `supabase/migrations/`. Se aplican **en orden de nombre** con `supabase db reset`.

| Archivo | Ficha | Contenido |
| --- | --- | --- |
| `20261229100000_app_schema_and_helpers.sql` | F02 | Esquema interno `app` (no expuesto) y helpers: `app.set_updated_at()`, `app.enforce_immutable_columns(variadic text[])` |
| `20261229100100_organizations_and_properties.sql` | F02 | `organizations` (tenant raíz, locales/timezone), `properties` (slug por organización, config heredable con `NULL`), triggers de configuración e inmutabilidad, vista `property_effective_config`, función `resolve_property_by_slugs()` |
| `20261229100200_settings_inheritance.sql` | F02 | `setting_definitions`, `organization_settings`, `property_settings`, triggers de tipo/inmutabilidad, `get_effective_setting()` y vista `property_effective_settings` |
| `20261229100300_departments_and_property_departments.sql` | F02 | `departments` (claves estables, protección de `is_system`), `property_departments` (habilitación por propiedad, overrides de nombre/descripción), vista `property_departments_effective` |
| `20261229100400_floors_and_rooms.sql` | F02 | `floors` (numeración libre por propiedad), `rooms` (piso opcional de la misma propiedad, unicidad por propiedad, `metadata` acotada), FKs compuestas triples |
| `20261229100500_catalogs_and_articles.sql` | F02 | `catalogs`, `articles` (compartidos vs propios), `catalog_articles` (membresías y overrides), triggers de alcance y `resolve_property_catalog()` |
| `20261229100600_rls_and_grants.sql` | F02 | RLS habilitado en las 12 tablas sin políticas, revocación de privilegios para `public`/`anon`/`authenticated`, grants solo a `service_role`, permisos del esquema `app`, revocación de privilegios por defecto de `postgres` en `public` para `anon`/`authenticated` |
| `20261230100000_security_model_and_audit.sql` | F03 | `user_profiles`, `organization_memberships`, `property_memberships`, `role_assignments`, `security_audit_log`; RLS habilitada en las 5; trigger `on_auth_user_created` + backfill; `app.write_audit_log`; triggers de reglas/auditoría/cascada; protección de perfil y columnas privilegiadas; restricciones, índices parciales activos y privilegios base |
| `20261230100100_authorization_functions_and_rpcs.sql` | F03 | 26 helpers de autorización `SECURITY DEFINER` desde `auth.uid()` (perfil activo/membresía/rol no revocado), 8 RPCs auditadas de asignación/revocación/membresías/estado y 2 procedimientos privilegiados de `platform_owner` solo `service_role`/`postgres`; grants/revokes de `EXECUTE` |
| `20261230100200_rls_policies_and_grants.sql` | F03 | 54 políticas RLS explícitas por operación solo `authenticated`, privilegios explícitos de esquema/tablas/vistas/secuencias/funciones, denegación total a `anon`/`PUBLIC` (incluidas funciones de `app`) y comentarios de estado |
| `20261231100000_catalog_domain_extensions.sql` | F05 | **Dominio extendido**: `properties.currency`; columnas i18n/moneda/unidades/precio/disponibilidad/tipo en `catalogs`/`articles`; `scope` generado en `catalogs`; `catalog_articles` con overrides ampliados; nuevas tablas `catalog_categories`, `article_variant_groups`, `article_variants`, `article_addon_groups`, `article_addons`, `catalog_availability_history`; `app.is_valid_i18n_map`; triggers de integridad (`enforce_article_catalog_rules`, `enforce_catalog_article_rules`, `enforce_article_option_group_rules`, inmutabilidad de scope/key y `log_catalog_availability_change`); resolvers efectivos `resolve_property_catalog_full`, `resolve_property_categories`, `resolve_article_options`; grants de tablas/funciones nuevas |
| `20261231100100_catalog_rpcs_rls_and_grants.sql` | F05 | **Seguridad y escritura**: helpers `can_access_catalog_article_scope`, `can_manage_catalog_article_scope`, `can_access_variant_group`, `can_manage_variant_group`, `can_access_addon_group`, `can_manage_addon_group`, `can_access_availability_history`, `can_manage_catalog_image_path`; RPCs `save_catalog_article_customization`, `set_catalog_article_availability`, `save_article_option_groups`, `assert_article_selection_valid`; RLS/grants de las 6 tablas nuevas (4 políticas por tabla de catálogo/opciones, 1 `SELECT` en histórico); bucket `catalog-images` (público, 2 MiB, JPEG/PNG/WebP/AVIF) y 4 políticas en `storage.objects` |
| `20261231100200_catalog_admin_resolvers_and_actions.sql` | F05 | **Administración**: resolvers `resolve_property_catalog_admin`, `resolve_organization_catalog_admin`, `resolve_property_categories_admin`, `resolve_organization_categories_admin`, `resolve_article_options_admin` (incluyen inactivos y origen `property_disabled`); RPCs `set_catalog_article_active` y `set_catalog_article_sort_order`; grants |

Todas las migraciones son idempotentes respecto de un `db reset` limpio (no usan `if not exists` para tablas; recrean la base). Una vez aplicadas en un entorno compartido/real, los cambios posteriores deben ir en **nuevas migraciones**, no editando las existentes. La única migración previa modificada fue un test (`04_rls_and_privileges.sql`) en F03/F05 para reflejar el estado real; las migraciones F02/F03 no se tocaron.

### Aplicar todo (reset local)

```bash
supabase db reset
```

Salida esperada (resumida):

```text
Resetting local database...
Recreating database...
Initialising schema...
Seeding globals from roles.sql...
Applying migration 20261229100000_app_schema_and_helpers.sql...
...
Applying migration 20261229100600_rls_and_grants.sql...
Applying migration 20261230100000_security_model_and_audit.sql...
Applying migration 20261230100100_authorization_functions_and_rpcs.sql...
Applying migration 20261230100200_rls_policies_and_grants.sql...
Applying migration 20261231100000_catalog_domain_extensions.sql...
Applying migration 20261231100100_catalog_rpcs_rls_and_grants.sql...
Applying migration 20261231100200_catalog_admin_resolvers_and_actions.sql...
Seeding data from supabase/seed.sql...
Restarting containers...
Finished supabase db reset on branch dev.
```

`db reset` **borra y recrea** la base local y vuelve a ejecutar `supabase/seed.sql`. No ejecutar contra remotos.

### Lint de esquema

```bash
supabase db lint                 # nivel warning por defecto
supabase db lint --schema app,public --fail-on warning
```

Resultado en la validación de las Fichas 02, 03 y 05: **“No schema errors found”** en `app` y `public`. Nota: si pgTAP ya está instalado (lo instalan los tests en `extensions`) y se ejecuta `supabase db lint --fail-on warning` sin `--schema`, el linter analiza también las funciones de la extensión pgTAP y reporta errores/falsos positivos ajenos al proyecto; por eso el comando reproducible filtra `--schema app,public` (también sirve ejecutarlo justo tras `supabase db reset`, antes de los tests).

## Seed de desarrollo

Archivo: `supabase/seed.sql`. Se ejecuta automáticamente en `supabase db reset` local.

- **Solo desarrollo local. No ejecutar en producción.** Los UUID son deterministas y pensados para la demo; no son datos reales de un hotel.
- Reproducible e idempotente: `INSERT ... ON CONFLICT ... DO UPDATE/DO NOTHING`, envuelto en una transacción. Ejecutarlo dos veces deja las mismas filas (verificado en F05 con las tablas nuevas).
- Contenido:
  - **F02/F03**:
    - Organización **Hotel Requests Demo** (`slug: hotel-requests-demo`, `pt-BR`, locales `pt-BR, es, en`, timezone `UTC`).
    - Propiedad **Hotel Curitiba Demo** (`slug: curitiba`, `code: CWB01`, timezone `America/Sao_Paulo`, `default_locale` y `supported_locales` `NULL` para demostrar herencia, dirección `Curitiba, Paraná, Brasil`).
    - Pisos 1, 2, 3 (`1º andar`, `2º andar`, `3º andar`).
    - Habitaciones `101–103` (standard), `201–203` (superior), `301–303` (deluxe), todas activas y asignadas a su piso.
    - Departamentos base `governance`, `maintenance`, `room_service` (`is_system = true`) y habilitados en la propiedad demo con nombres `Governança`, `Manutenção`, `Serviço de Quarto`.
    - Definiciones `catalog.inherit_from_organization` (`true`) y `catalog.allow_property_overrides` (`true`).
    - F03 no sembraba todavía usuarios Auth/membresías/roles.
  - **F05**:
    - **Usuarios Auth locales** en `auth.users` + `auth.identities` con UUID deterministas `d0000000-0000-4000-8000-000000000001`…`0006` y contraseña común `HotelRequests#2026`:
      - `gestor@hotel-requests.local` → `organization_admin` de la organización.
      - `operacoes@hotel-requests.local` → `operations_admin` de la propiedad Curitiba.
      - `governanca@hotel-requests.local`, `manutencao@hotel-requests.local`, `roomservice@hotel-requests.local` → `department_admin` de su departamento en Curitiba (`can_manage_operators = false`).
      - `operador@hotel-requests.local` → `operator` en `room_service` (`can_change_priority = false`).
    - Perfiles, membresías de organización/propiedad y asignaciones de rol correspondientes.
    - **6 catálogos**: 3 de organización (`f1000000-…0001..0003`: Gobernanza, Mantenimiento, Room service) y 3 de propiedad Curitiba (`f1000000-…0101..0103`).
    - **29 artículos** (28 de organización: 11 gobernanza, 10 mantenimiento, 7 room service; 1 propio de propiedad `slippers`) y **33 filas** de `catalog_articles`.
    - **8 categorías** de room service (7 de organización: `starters`, `mains`, `sandwiches`, `salads`, `desserts`, `drinks`, `coffees`; 1 override local de `drinks` → «Bebidas geladas»).
    - **4 grupos de variantes** con 10 variantes (`bread`, `platter_size`, `size`, `tea`; obligatorios min=max=1) y **2 grupos de complementos** con 6 complementos (`extras`, `tea_extras`; opcionales min=0 max=2).
    - **Overrides locales de ejemplo**: `amenities_kit` con `guest_name_override` «Kit de amenities Aurora»; `ironing_board` con `is_active_override = false`; `fruit_platter` no disponible con motivo «Sem frutas frescas hoje»; `orange_juice` con `price_override_amount = 16.00`; `slippers` propio de la propiedad.
    - **30 filas** iniciales de `catalog_availability_history`.
    - `properties.currency` queda en `BRL` por defecto.
- Las columnas de token de `auth.users` (`confirmation_token`, `recovery_token`, `email_change_token_new`, `email_change`, `email_change_token_current`, `phone_change`, `phone_change_token`, `reauthentication_token`) se escriben explícitamente como `''` (no `NULL`) para que GoTrue v2.199 local permita el login de los usuarios demo.
- La contraseña demo es pública solo para el entorno local; nunca debe usarse en un entorno compartido.

### Verificar idempotencia manualmente

```bash
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -v ON_ERROR_STOP=1 -q < supabase/seed.sql
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -v ON_ERROR_STOP=1 -q < supabase/seed.sql
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -Atc "
  select 'organizations='||count(*) from public.organizations
  union all select 'properties='||count(*) from public.properties
  union all select 'floors='||count(*) from public.floors
  union all select 'rooms='||count(*) from public.rooms
  union all select 'departments='||count(*) from public.departments
  union all select 'property_departments='||count(*) from public.property_departments
  union all select 'setting_definitions='||count(*) from public.setting_definitions
  union all select 'auth_users='||count(*) from auth.users where id::text like 'd0000000-%'
  union all select 'role_assignments='||count(*) from public.role_assignments
  union all select 'catalogs='||count(*) from public.catalogs
  union all select 'articles='||count(*) from public.articles
  union all select 'catalog_articles='||count(*) from public.catalog_articles
  union all select 'catalog_categories='||count(*) from public.catalog_categories
  union all select 'variant_groups='||count(*) from public.article_variant_groups
  union all select 'variants='||count(*) from public.article_variants
  union all select 'addon_groups='||count(*) from public.article_addon_groups
  union all select 'addons='||count(*) from public.article_addons
  union all select 'availability_history='||count(*) from public.catalog_availability_history
  order by 1;"
```

Resultado esperado (y obtenido en la validación F05): `organizations=1`, `properties=1`, `floors=3`, `rooms=9`, `departments=3`, `property_departments=3`, `setting_definitions=2`, `auth_users=6`, `role_assignments=6`, `catalogs=6`, `articles=29`, `catalog_articles=33`, `catalog_categories=8`, `variant_groups=4`, `variants=10`, `addon_groups=2`, `addons=6`, `availability_history=30`.

### Datos de referencia en producción (pendiente, no en esta ficha)

El seed local **no es un mecanismo de datos de referencia de producción**. Antes de la puesta en producción (fichas posteriores), los departamentos base (`governance`, `maintenance`, `room_service`) y las definiciones `setting_definitions` (`catalog.*`) deberán promoverse mediante una o varias migraciones de datos controladas, revisadas y sin UUID de demo, separadas del seed de desarrollo. Los usuarios Auth, catálogos, artículos, categorías y opciones demo de Curitiba no deben crearse en producción.

## Tests de base de datos (pgTAP)

Ubicación: `supabase/tests/database/`. Cada archivo abre una transacción (`begin`), fija `search_path = public, extensions, pg_catalog`, declara `select plan(N)`, ejecuta aserciones y termina con `select * from finish(); rollback;`.

| Archivo | Aserciones | Cubre |
| --- | --- | --- |
| `01_schema_and_constraints.sql` | 51 | Alta de organizaciones/propiedades, unicidad de slugs, timezone inválida, resolución por URL, pisos, habitaciones (aislamiento entre propiedades, unicidad por propiedad, piso de otra propiedad, organización cruzada, `floor_id` opcional), `updated_at`, reglas de borrado (`RESTRICT`), departamentos (`key` única/formato/inmutable, sistema no eliminable), `property_departments` (unicidad por propiedad, habilitación independiente, herencia de nombre, inmutabilidad de tenant) |
| `02_settings_inheritance.sql` | 39 | Precedencia default → organización → propiedad, origen en la vista, no copia a propiedades, aislamiento entre propiedades y organizaciones, validación de tipos, claves desconocidas, coherencia de organización en `property_settings`, inmutabilidad de `value_type`, cambio de default, herencia de timezone/locales, coherencia de locales heredados |
| `03_catalogs_and_articles.sql` | 60 | Catálogos por ámbito (org/propiedad), unicidad, artículos compartidos vs propios, colisión de claves entre ámbitos, disponibilidad, miembros y overrides solo en catálogo de propiedad, aislamiento entre propiedades, resolución del catálogo efectivo (herencia activada/desactivada, ocultar, sobrescribir, catálogo/artículo inactivo, otra organización), borrado en cascada solo de membresías |
| `04_rls_and_privileges.sql` | 29 | **Actualizado F03/F05**: RLS en las 23 tablas, 75 políticas explícitas en `public` (0 para `anon`/`PUBLIC`, 0 `USING(true)`), políticas solo `authenticated`, grants acotados a `authenticated`, denegación total a `anon`/`PUBLIC`, acceso `service_role`, permisos de `app`, funciones de negocio/resolvers `SECURITY INVOKER` ejecutables por `authenticated`, privilegios de las tablas F05, `security_invoker` en vistas, bloqueo efectivo de SELECT/INSERT/UPDATE/DELETE directo bajo RLS |
| `05_seed_verification.sql` | 18 | **Actualizado F05**: organización y propiedad demo, resolución `/curitiba` por slugs, pisos, 9 habitaciones y su piso, departamentos base y `is_system`, departamentos habilitados/efectivos, definiciones de settings, configuración efectiva (timezone propia, locale heredado), y datos demo F05 (6 usuarios Auth y sus roles/membresías, 6 catálogos, artículos/categorías/opciones/histórico, overrides locales) |
| `06_security_model_and_privileges.sql` | 60 | **Actualizado F05**: 5 tablas de seguridad, constraints/índices/FKs, roles/alcances válidos e inválidos, alta automática de perfiles desde `auth.users`, auditoría append-only, protección de `status`/identidad, privilegios de funciones `SECURITY DEFINER` (`search_path`), `anon`/`PUBLIC` sin acceso, conteos de privilegios actualizados con funciones/tablas F05, ausencia de tablas de estancias/códigos/solicitudes/notificaciones |
| `07_rbac_rpcs_escalation_and_disabled.sql` | 137 | **F03**: helpers de autorización, matriz de autoridad de RPCs, autoasignación/auto-membresía/auto-estado bloqueados, escalamiento (`operator` → `department_admin`, `department_admin` → `operations_admin`, `operations_admin` → `organization_admin`, nadie asigna `platform_owner` por RPC normal), asignaciones múltiples (2 propiedades, 2 departamentos), revocación de rol y cascadas de membresía, usuario desactivado, bootstrap privilegiado de `platform_owner` y protección del último owner, lectura de auditoría por ámbito |
| `08_rls_tenant_isolation.sql` | 199 | **F03**: aislamiento real con `set local role authenticated` + claims `request.jwt.claims`: organización A vs B (admin/miembro), propiedad A1/A2/B (empleado/`operations_admin`/`organization_admin`), departamentos (Governança vs Manutenção vs Serviço de Quarto; `reception`/`operations_admin` ven los 3; `department_admin`/`operator` solo los asignados), escrituras permitidas/denegadas, catálogos/artículos, perfiles/membresías/roles/auditoría, múltiples asignaciones y revocaciones, usuario desactivado, `anon` sin acceso a organizaciones/habitaciones/helpers |
| `09_catalog_system.sql` | 98 | **Nuevo F05**: columnas/límites/constraints de dominio (`item_type`, `unit`, cantidades, precio, moneda, `prep_minutes`, `guest_info`), i18n (`app.is_valid_i18n_map`), inmutabilidad de `scope`/`key` en categorías/artículos/grupos/opciones, categorías por ámbito y FKs de artículo, overrides de `catalog_articles` (pares min/max, categoría, disponibilidad), histórico append-only y privilegios, grupos/opciones de variantes y complementos (límites, claves únicas, coherencia org/propiedad), RPCs (`save_catalog_article_customization`, `set_catalog_article_availability`, `set_catalog_article_active`, `set_catalog_article_sort_order`, `save_article_option_groups`, `assert_article_selection_valid`), resolvers efectivos y admin con orígenes (`organization`, `property_customized`, `property`, `property_disabled`), RLS/grants de tablas nuevas, bucket `catalog-images` y políticas de Storage |
| **Total** | **691** | **9 archivos** (01=51, 02=39, 03=60, 04=29, 05=18, 06=60, 07=137, 08=199, 09=98) |

### Ejecución con `supabase test db`

En un entorno con Docker Desktop sin restricciones de carpetas:

```bash
supabase test db
# o un archivo concreto:
supabase test db supabase/tests/database/09_catalog_system.sql
```

#### Incidencia conocida en macOS (Docker Desktop): mount de `~/Documents`

En el entorno de validación, Docker Desktop no pudo montar el directorio del repositorio (situado bajo `/Users/<usuario>/Documents/...`) en el contenedor de `pg_prove`:

```text
docker: Error response from daemon: error while creating mount source path
'/host_mnt/Users/<usuario>/Documents/Projects/hotel_request/supabase/tests/database':
mkdir /host_mnt/Users/<usuario>/Documents: operation not permitted
```

Es una restricción de Docker Desktop sobre esa carpeta, no un fallo de los tests ni del repositorio. **Solución temporal** (sin cambiar el repo): copiar la configuración y los tests a un directorio temporal permitido y ejecutar allí la CLI contra el mismo stack local ya arrancado.

```bash
# 1) Arrancar la base local y resetear desde el repo
supabase start          # o el stack mínimo si solo se prueban SQL/pgTAP
supabase db reset

# 2) Copiar config y tests a un workdir temporal montable
TMPROOT=/private/var/folders/40/jd6bxw3n6bv1mx5v03j3zvnm0000gn/T/opencode   # ejemplo; usar un tmp permitido
WORK="$TMPROOT/supa-test-workdir"
rm -rf "$WORK"
mkdir -p "$WORK/supabase/tests/database"
cp supabase/config.jsonc "$WORK/supabase/config.jsonc"
cp supabase/tests/database/*.sql "$WORK/supabase/tests/database/"

# 3) Ejecutar pgTAP contra el stack local (Target: 127.0.0.1:54322)
cd "$WORK"
supabase test db
```

Salida esperada: `All tests successful. Files=9, Tests=691 ... Result: PASS`. Los archivos fuente de verdad siguen siendo `supabase/tests/database/*.sql` del repositorio; si se editan, hay que volver a copiarlos al workdir. Alternativa definitiva: mover el repo a una ruta permitida por Docker Desktop o habilitar la carpeta en *Settings → Resources → File Sharing*.

#### Identidades simuladas en pgTAP (Ficha 03 y F05)

Las pruebas de RLS/RBAC no usan un servidor GoTrue real: insertan usuarios directamente en `auth.users` (el trigger `on_auth_user_created` crea su `user_profiles` activo) y simulan la sesión con:

```sql
select set_config(
  'request.jwt.claims',
  '{"sub":"<uuid-del-usuario>","role":"authenticated"}',
  true
);
set local role authenticated;
-- ... aserciones ...
reset role;
```

Cada archivo/test corre en una transacción con `rollback`. Las operaciones privilegiadas (`platform_assign_owner`/`platform_revoke_owner`) se prueban con claims `service_role` o como `postgres`. En F05, los tests de Storage validan el bucket y las políticas directamente en `storage.buckets`/`pg_policies`/`storage.objects` y la función `can_manage_catalog_image_path`; el E2E con login real (GoTrue) y subida HTTP a Storage se ejecutó aparte con el harness temporal (ver [VALIDATION.md](../VALIDATION.md#ficha-05--catálogos-servicios-menús-y-panel-de-administración)).

## Consultas manuales e inspección

```bash
# Conteos del seed
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c "
  select 'organizations' t, count(*) from public.organizations
  union all select 'rooms', count(*) from public.rooms
  union all select 'catalogs', count(*) from public.catalogs
  union all select 'articles', count(*) from public.articles
  union all select 'catalog_categories', count(*) from public.catalog_categories
  union all select 'catalog_availability_history', count(*) from public.catalog_availability_history;"

# Configuración efectiva de la propiedad demo
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select * from public.property_effective_config;"

# Settings efectivos
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select * from public.property_effective_settings;"

# Departamentos efectivos
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select department_key, display_name, is_enabled from public.property_departments_effective order by sort_order;"

# Catálogo efectivo legado (F02, contrato intacto)
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select * from public.resolve_property_catalog('a1000000-0000-4000-8000-000000000001');"

# Catálogo efectivo completo F05 (como postgres; en la app va con sesión autenticada)
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select article_key, origin, is_available, price_amount, currency from public.resolve_property_catalog_full('a1000000-0000-4000-8000-000000000001', 'room_service');"

# Resolvers de administración y opciones
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select article_key, origin, is_active from public.resolve_property_catalog_admin('a1000000-0000-4000-8000-000000000001', 'governance');"
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select * from public.resolve_property_categories('a1000000-0000-4000-8000-000000000001', 'room_service');"
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select * from public.resolve_article_options('a1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000302');"

# Bucket y políticas de Storage
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select id, public, file_size_limit, allowed_mime_types from storage.buckets where id = 'catalog-images';"
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select policyname, cmd, roles from pg_policies where schemaname = 'storage' and tablename = 'objects' order by 1;"

# Conteos de seguridad
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select count(*) filter (where schemaname='public') as public_policies from pg_policies;"
```

> Nota: la propiedad demo del seed tiene UUID `a1000000-0000-4000-8000-000000000001` y sus departamentos/catálogos `f1000000-…0001..0003` (org) y `…0101..0103` (locales). Los IDs exactos de artículos se pueden consultar con `select id, key from public.articles;`.

## Nueva migración: checklist

1. Crear archivo con timestamp UTC posterior en `supabase/migrations/` (formato `YYYYMMDDHHMMSS_descripcion.sql`). No editar migraciones ya aplicadas.
2. Tablas nuevas:
   - PK `uuid` con `gen_random_uuid()` (o clave natural estable cuando corresponda, como `setting_definitions.key`).
   - `organization_id` en tablas multi-tenant y FK compuesta con la propiedad/entidad padre (`(property_id, organization_id) → properties(id, organization_id)`); usar `ON DELETE RESTRICT` salvo configuración/membresías/opciones justificadas.
   - Si la tabla admite fila de organización y fila local, usar `property_id uuid NULL`, `scope` generado (`organization`/`property`), unicidad con `NULLS NOT DISTINCT` y clave estable inmutable (`key`).
   - Restricciones `CHECK` de formato/rango/tamaño y unicidad por ámbito; JSONB acotado (tipo objeto y límite de bytes) solo para configuración/mapas de traducción validados, no para relaciones.
   - Mapas de traducción: validar con `app.is_valid_i18n_map(jsonb, max_len)` (claves `pt-BR`/`es`/`en`, ≤4096 bytes); texto base `pt-BR` en columna `text`.
   - Imágenes: nunca binarios/Base64 en PostgreSQL; `image_url` ≤500 sin `data:`; binario opcional en bucket de Storage con ruta por tenant/propiedad/departamento y políticas por `can_manage_*`.
   - Campos de disponibilidad: no sobrescribir el histórico; cualquier cambio de disponibilidad debe pasar por RPC/trigger que registre en una tabla append-only (patrón `catalog_availability_history`) con `SELECT` acotado y sin DML para `authenticated`.
   - Trigger `app.set_updated_at()` en todas las tablas con `updated_at`; inmutabilidad de columnas de alcance/clave con `app.enforce_immutable_columns(...)` o trigger específico.
   - Índices justificados por consultas/FKs; evitar duplicar el prefijo de un índice existente.
3. Seguridad:
   - `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` y políticas explícitas `SELECT`/`INSERT`/`UPDATE`/`DELETE` separadas, `TO authenticated` salvo justificación; no usar `USING (true)`/`WITH CHECK (true)`.
   - Conceder `GRANT` explícitos a `authenticated` solo si hay política que lo justifique; `anon`/`PUBLIC` sin acceso a datos internos. Recordar que `...100600_rls_and_grants.sql` y `...100200` ya revocaron privilegios por defecto/explícitos para `public`/`anon`.
   - Para consultas dentro de políticas sobre tablas de seguridad, usar helpers `SECURITY DEFINER` con `search_path = ''` y todos los objetos calificados (evita recursión RLS). Si se justifica `SECURITY DEFINER`, documentar motivo, fijar `search_path`, exigir perfil activo/membresía/rol no revocado y restringir `EXECUTE` (revocar de `PUBLIC`/`anon`).
   - Escrituras de membresías/roles/auditoría: no conceder DML a `authenticated`; exponer RPCs `SECURITY DEFINER` que verifiquen autoridad del actor, bloqueen autoasignación, fijen el ámbito y escriban en `security_audit_log`.
   - Personalizaciones de catálogo heredado: no permitir `UPDATE` directo sobre filas de la organización desde una propiedad; usar RPC transaccional que escriba la fila local del catálogo de la propiedad (`catalog_articles`, categoría/grupo con misma `key`) sin tocar la plantilla. Si se añade una acción de catálogo nueva, evaluar si necesita RPC para no pisar otros overrides (patrón `set_catalog_article_*`).
   - Bucket/Storage nuevo: crear bucket en migración con `file_size_limit` y `allowed_mime_types`, y políticas explícitas en `storage.objects`; no confiar en validaciones solo del cliente. Para lectura pública, justificar y documentar (caso `catalog-images`).
   - Toda función nueva en `app` debe recibir `REVOKE ALL ... FROM PUBLIC, anon` explícito (PostgreSQL concede `EXECUTE` a `PUBLIC` por defecto en funciones nuevas). No exponer `service_role` ni claves en el cliente; no usar `service_role` en políticas RLS.
   - `platform_owner` solo por procedimiento privilegiado `service_role`/`postgres` auditado y con protección del último owner.
4. Seed (si aplica a demo local): mantener idempotencia (`ON CONFLICT`), UUID deterministas, y si se añaden usuarios Auth locales escribir las columnas `*_token` como `''` (no `NULL`) para que GoTrue local permita login. Nunca usar contraseñas demo fuera de local.
5. Tests: añadir archivo(s) pgTAP en `supabase/tests/database/` con `plan(N)` correcto, incluyendo casos de aislamiento cruzado, herencia sin tocar la org, borrado y privilegios; actualizar tests existentes si cambian conteos/estructura (p. ej. `04`, `05`, `06`) y [VALIDATION.md](../VALIDATION.md).
6. Ejecutar `supabase db reset`, suite completa de pgTAP, `supabase db lint --schema app,public --fail-on warning`, y si afecta a la UI `pnpm typecheck`, `pnpm lint`, `pnpm test`, `pnpm build`.
7. Actualizar [SCHEMA.md](SCHEMA.md), [RELATIONSHIPS.md](RELATIONSHIPS.md), [DECISIONS.md](../architecture/DECISIONS.md), docs sectoriales y de validación si cambia el modelo.
8. **Nunca** `supabase db push`, `--remote`, `supabase link` ni ejecutar `seed.sql` fuera de local en esta fase.

## Alcance y límites

- Sin proyecto remoto, sin despliegue, sin credenciales de producción.
- La demo `/demo/*` (F01/F04) sigue usando mocks y **no se conecta a esta base** ni importa `supabase/`, `src/lib/auth/` o `@supabase/*`. El panel de staff `/login`, `/app` y `/app/catalogs` (F05) sí usa el stack local (Auth/PostgREST/Storage) con variables públicas `NEXT_PUBLIC_SUPABASE_*` en un `.env.local` no versionado.
- Los tests pgTAP se ejecutan como `postgres` (superusuario local) dentro de transacciones con `rollback`; las pruebas de RLS/RBAC de F03/F05 usan `set local role authenticated` + `request.jwt.claims` con identidades simuladas en `auth.users`. La prueba E2E con login real (GoTrue) y subida a Storage fue un harness temporal no versionado (ver [VALIDATION.md](../VALIDATION.md)).
- El seed F05 incluye usuarios de Auth, perfiles, membresías, roles, catálogos y opciones **solo para desarrollo local**; no debe trasladarse a producción.
- Las migraciones y el seed no se han aplicado a ningún entorno compartido; no se ejecutó `supabase db push`, `--remote` ni `supabase link`.
