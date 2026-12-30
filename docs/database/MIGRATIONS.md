# Migraciones, seeds y entorno local — Ficha 02

Guía reproducible para aplicar el esquema de **Hotel Requests** en PostgreSQL/Supabase **solo en local**, ejecutar el seed de desarrollo y validar la base con pgTAP. En esta ficha no hay proyecto Supabase remoto, no se ha hecho `supabase link` y no se ejecuta nada contra producción.

## Requisitos

| Herramienta | Versión probada | Notas |
| --- | --- | --- |
| Supabase CLI | 3.5.0 | `supabase start`, `db reset`, `db lint`, `test db` |
| Docker Desktop / Docker Engine | 28.0.1 | Contenedor local de PostgreSQL; en macOS puede requerir permisos de compartición de carpetas (ver incidencia) |
| PostgreSQL del contenedor | 17.12 | `public.ecr.aws/supabase/postgres:17.12.0.006` |
| pgTAP | Extensión de Supabase local | Se crea con `create extension if not exists pgtap` en cada test |
| pg_prove | Imagen `public.ecr.aws/supabase/pg_prove:3.36` | Descargada automáticamente por `supabase test db` |

No hay `psql` en el host de referencia; las consultas manuales se hacen con `docker exec -i supabase_db_hotel_request psql -U postgres -d postgres`.

## Arranque de la base local

El stack completo de Supabase (Auth, Studio, PostgREST, Realtime, etc.) no es necesario para la Ficha 02. Se arranca solo la base:

```bash
supabase start -x gotrue,realtime,storage-api,imgproxy,kong,mailpit,postgrest,postgres-meta,studio,edge-runtime,logflare,vector,supavisor
```

- Base local: `127.0.0.1:54322`, usuario `postgres`, base `postgres` (credenciales de desarrollo por defecto de Supabase; **no usar en producción**).
- El proyecto local se identifica como `hotel_request` en `supabase/config.jsonc` (generado por la CLI; no se cambia el stack experimental).
- `supabase/config.jsonc` expone los esquemas `public` y `graphql_public` en la API local; el esquema `app` no está expuesto.
- Parar el stack: `supabase stop`.

## Migraciones

Ubicación: `supabase/migrations/`. Se aplican **en orden de nombre** con `supabase db reset`.

| Archivo | Contenido |
| --- | --- |
| `20261229100000_app_schema_and_helpers.sql` | Esquema interno `app` (no expuesto) y helpers: `app.set_updated_at()`, `app.enforce_immutable_columns(variadic text[])` |
| `20261229100100_organizations_and_properties.sql` | `organizations` (tenant raíz, locales/timezone), `properties` (slug por organización, config heredable con `NULL`), triggers de configuración e inmutabilidad, vista `property_effective_config`, función `resolve_property_by_slugs()` |
| `20261229100200_settings_inheritance.sql` | `setting_definitions`, `organization_settings`, `property_settings`, triggers de tipo/inmutabilidad, `get_effective_setting()` y vista `property_effective_settings` |
| `20261229100300_departments_and_property_departments.sql` | `departments` (claves estables, protección de `is_system`), `property_departments` (habilitación por propiedad, overrides de nombre/descripción), vista `property_departments_effective` |
| `20261229100400_floors_and_rooms.sql` | `floors` (numeración libre por propiedad), `rooms` (piso opcional de la misma propiedad, unicidad por propiedad, `metadata` acotada), FKs compuestas triples |
| `20261229100500_catalogs_and_articles.sql` | `catalogs`, `articles` (compartidos vs propios), `catalog_articles` (membresías y overrides), triggers de alcance y `resolve_property_catalog()` |
| `20261229100600_rls_and_grants.sql` | RLS habilitado en las 12 tablas sin políticas, revocación de privilegios para `public`/`anon`/`authenticated`, grants solo a `service_role`, permisos del esquema `app`, revocación de privilegios por defecto de `postgres` en `public` para `anon`/`authenticated` |

Todas las migraciones son idempotentes respecto de un `db reset` limpio (no usan `if not exists` para tablas; recrean la base). Una vez aplicadas a un entorno real, los cambios posteriores deben ir en **nuevas migraciones**, no editando las existentes.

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
Seeding data from supabase/seed.sql...
Restarting containers...
Finished supabase db reset on branch dev.
```

`db reset` **borra y recrea** la base local y vuelve a ejecutar `supabase/seed.sql`. No ejecutar contra remotos.

### Lint de esquema

```bash
supabase db lint                 # nivel warning por defecto
supabase db lint --fail-on warning
```

Resultado en la validación de la Ficha 02: **“No schema errors found”** (esquemas `app`, `extensions`, `public`).

## Seed de desarrollo

Archivo: `supabase/seed.sql`. Se ejecuta automáticamente en `supabase db reset` local.

- **Solo desarrollo local. No ejecutar en producción.** Los UUID son deterministas y pensados para la demo; no son datos reales de un hotel.
- Reproducible e idempotente: `INSERT ... ON CONFLICT (id) DO UPDATE` (y `ON CONFLICT (key)` en `setting_definitions`), envuelto en una transacción. Ejecutarlo dos veces deja las mismas filas.
- Contenido:
  - Organización **Hotel Requests Demo** (`slug: hotel-requests-demo`, `pt-BR`, locales `pt-BR, es, en`, timezone `UTC`).
  - Propiedad **Hotel Curitiba Demo** (`slug: curitiba`, `code: CWB01`, timezone `America/Sao_Paulo`, `default_locale` y `supported_locales` `NULL` para demostrar herencia, dirección `Curitiba, Paraná, Brasil`).
  - Pisos 1, 2, 3 (`1º andar`, `2º andar`, `3º andar`).
  - Habitaciones `101–103` (standard), `201–203` (superior), `301–303` (deluxe), todas activas y asignadas a su piso.
  - Departamentos base `governance`, `maintenance`, `room_service` (`is_system = true`).
  - Departamentos habilitados en la propiedad demo con nombres `Governança`, `Manutenção`, `Serviço de Quarto`.
  - Definiciones `catalog.inherit_from_organization` (`true`) y `catalog.allow_property_overrides` (`true`).
  - No siembra catálogos, artículos, miembros ni settings de organización/propiedad.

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
  order by 1;"
```

Resultado esperado (y obtenido en la validación): `organizations=1`, `properties=1`, `floors=3`, `rooms=9`, `departments=3`, `property_departments=3`, `setting_definitions=2`.

### Datos de referencia en producción (pendiente, no en esta ficha)

El seed local **no es un mecanismo de datos de referencia de producción**. Antes de la puesta en producción (fichas posteriores), los departamentos base (`governance`, `maintenance`, `room_service`) y las definiciones `setting_definitions` (`catalog.*`) deberán promoverse mediante una o varias migraciones de datos controladas, revisadas y sin UUID de demo, separadas del seed de desarrollo. Los catálogos demo de Curitiba no deben crearse en producción.

## Tests de base de datos (pgTAP)

Ubicación: `supabase/tests/database/`. Cada archivo abre una transacción (`begin`), fija `search_path = public, extensions, pg_catalog`, declara `select plan(N)`, ejecuta aserciones y termina con `select * from finish(); rollback;`.

| Archivo | Aserciones | Cubre |
| --- | --- | --- |
| `01_schema_and_constraints.sql` | 51 | Alta de organizaciones/propiedades, unicidad de slugs, timezone inválida, resolución por URL, pisos, habitaciones (aislamiento entre propiedades, unicidad por propiedad, piso de otra propiedad, organización cruzada, `floor_id` opcional), `updated_at`, reglas de borrado (`RESTRICT`), departamentos (`key` única/formato/inmutable, sistema no eliminable), `property_departments` (unicidad por propiedad, habilitación independiente, herencia de nombre, inmutabilidad de tenant) |
| `02_settings_inheritance.sql` | 39 | Precedencia default → organización → propiedad, origen en la vista, no copia a propiedades, aislamiento entre propiedades y organizaciones, validación de tipos, claves desconocidas, coherencia de organización en `property_settings`, inmutabilidad de `value_type`, cambio de default, herencia de timezone/locales, coherencia de locales heredados |
| `03_catalogs_and_articles.sql` | 60 | Catálogos por ámbito (org/propiedad), unicidad, artículos compartidos vs propios, colisión de claves entre ámbitos, disponibilidad, miembros y overrides solo en catálogo de propiedad, aislamiento entre propiedades, resolución del catálogo efectivo (herencia activada/desactivada, ocultar, sobrescribir, catálogo/artículo inactivo, otra organización), borrado en cascada solo de membresías |
| `04_rls_and_privileges.sql` | 23 | RLS en las 12 tablas, 0 políticas, 0 grants a `anon`/`authenticated`/`PUBLIC`, acceso `service_role`, permisos de `app`, ejecución de funciones de negocio, `security_invoker` en vistas, `SECURITY INVOKER` en funciones, bloqueo real de SELECT/INSERT/UPDATE con RLS sin políticas incluso con grant temporal |
| `05_seed_verification.sql` | 18 | Organización y propiedad demo, resolución `/curitiba` por slugs, pisos, 9 habitaciones y su piso, departamentos base y `is_system`, departamentos habilitados/efectivos, definiciones de settings, configuración efectiva (timezone propia, locale heredado), ausencia de catálogos/artículos en el seed |
| **Total** | **191** | |

### Ejecución con `supabase test db`

En un entorno con Docker Desktop sin restricciones de carpetas:

```bash
supabase test db
# o un archivo concreto:
supabase test db supabase/tests/database/01_schema_and_constraints.sql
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
supabase start -x gotrue,realtime,storage-api,imgproxy,kong,mailpit,postgrest,postgres-meta,studio,edge-runtime,logflare,vector,supavisor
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

Salida esperada: `All tests successful. Files=5, Tests=191 ... Result: PASS`. Los archivos fuente de verdad siguen siendo `supabase/tests/database/*.sql` del repositorio; si se editan, hay que volver a copiarlos al workdir. Alternativa definitiva: mover el repo a una ruta permitida por Docker Desktop o habilitar la carpeta en *Settings → Resources → File Sharing*.

## Consultas manuales e inspección

```bash
# Conteos del seed
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c "
  select 'organizations' t, count(*) from public.organizations
  union all select 'rooms', count(*) from public.rooms;"

# Configuración efectiva de la propiedad demo
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select * from public.property_effective_config;"

# Settings efectivos
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select * from public.property_effective_settings;"

# Departamentos efectivos
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select department_key, display_name, is_enabled from public.property_departments_effective order by sort_order;"

# Catálogo efectivo
docker exec -i supabase_db_hotel_request psql -U postgres -d postgres -c
  "select * from public.resolve_property_catalog('a1000000-0000-4000-8000-000000000001');"
```

## Nueva migración: checklist

1. Crear archivo con timestamp UTC posterior en `supabase/migrations/` (formato `YYYYMMDDHHMMSS_descripcion.sql`).
2. Tablas nuevas:
   - PK `uuid` con `gen_random_uuid()` (o clave natural estable cuando corresponda, como `setting_definitions.key`).
   - `organization_id` en tablas multi-tenant y FK compuesta con la propiedad/entidad padre (`(property_id, organization_id) → properties(id, organization_id)`); usar `ON DELETE RESTRICT` salvo configuración/membresías justificadas.
   - Restricciones `CHECK` de formato/rango/tamaño y unicidad por ámbito; JSONB acotado (tipo objeto y límite de bytes) solo para configuración, no para relaciones.
   - Trigger `app.set_updated_at()` en todas las tablas con `updated_at`; inmutabilidad de columnas de alcance con `app.enforce_immutable_columns(...)` o trigger específico.
   - Índices justificados por consultas/FKs; evitar duplicar el prefijo de un índice existente.
3. Seguridad:
   - `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` y políticas explícitas por operación y rol en la migración de la ficha que corresponda (no usar `USING (true)`).
   - Conceder `GRANT` explícitos a `authenticated`/`anon` solo si hay política que lo justifique. Recordar que la migración `...100600_rls_and_grants.sql` ya revocó los privilegios por defecto de `postgres` en `public` para `anon`/`authenticated`/`PUBLIC`.
   - Vistas con `security_invoker = true`; funciones de negocio `SECURITY INVOKER` con `set search_path = ''` y nombres calificados. Si se justifica `SECURITY DEFINER`, documentar motivo, fijar `search_path` y restringir `EXECUTE`.
   - No exponer `service_role` ni claves en el cliente; no usar `service_role` en migraciones de RLS.
4. Tests: añadir archivo(s) pgTAP en `supabase/tests/database/` con `plan(N)` correcto, incluyendo casos de aislamiento cruzado y de borrado, y actualizar [VALIDATION.md](../VALIDATION.md).
5. Ejecutar `supabase db reset`, suite completa de pgTAP y `supabase db lint --fail-on warning`.
6. Actualizar [SCHEMA.md](SCHEMA.md), [RELATIONSHIPS.md](RELATIONSHIPS.md) y [DECISIONS.md](../architecture/DECISIONS.md) si cambia el modelo.
7. **Nunca** `supabase db push`, `--remote`, `supabase link` ni ejecutar `seed.sql` fuera de local en esta ficha.

## Alcance y límites

- Sin proyecto remoto, sin despliegue, sin credenciales de producción.
- El prototipo Next.js no se conecta a esta base; `supabase/config.jsonc` existe solo para el entorno local y no se referencia desde `src/` ni desde variables de entorno de la app.
- Los tests pgTAP se ejecutan como `postgres` (superusuario local) dentro de transacciones con `rollback`; las pruebas de RLS usan `set local role authenticated` con un `GRANT` temporal dentro de la transacción. Las políticas reales de la Ficha 03 requerirán pruebas adicionales con usuarios/claims simulados.
- El seed no incluye usuarios de Auth (`auth.users`) ni membresías; esas tablas pertenecen a la Ficha 03.
