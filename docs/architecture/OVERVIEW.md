# Visión de arquitectura

Documento de referencia para entender cómo están construidas las Fichas 01–05 de **Hotel Requests**: una base técnica y un prototipo visual de solicitudes de huéspedes para hoteles, con datos mock locales, capa de datos PostgreSQL/Supabase local, seguridad de staff y panel de administración de catálogos.

- **Ficha 01**: aplicación Next.js con tres experiencias demo (huésped, departamento, recepción) sobre mocks y `localStorage`.
- **Ficha 02**: modelo de datos PostgreSQL/Supabase multi-tenant (migraciones SQL locales, seed de desarrollo, pruebas pgTAP, ERD y documentación).
- **Ficha 03**: autenticación de staff con Supabase Auth (utilidades, sesión en cookies y proxy del prefijo reservado `/app`), RBAC relacional (perfiles, membresías, asignaciones múltiples, 6 roles), helpers de autorización `SECURITY DEFINER`, RPCs auditadas, RLS explícita y auditoría append-only.
- **Ficha 04**: mejora de la **experiencia de huésped** en la demo: grid responsive por container queries, iconografía de departamentos/artículos (`article-icons.ts`), estados de selección accesibles y validación visual en 7 viewports. La demo sigue sin backend.
- **Ficha 05**: **catálogos, servicios y menús**: modelo de dominio extendido (categorías, variantes/complementos, disponibilidad con histórico append-only, texto multiidioma `pt-BR`/`es`/`en`, precios/moneda por propiedad e imágenes opcionales en Supabase Storage), RPCs/resolvers de lectura y administración, RBAC/RLS específicas y **panel de staff** (`/login`, `/app`, `/app/catalogs`) que usa Supabase Auth/PostgREST/Storage locales. La demo `/demo/*` sigue con mocks y no importa Supabase.

El objetivo estructural es que **las pantallas dependan de contratos de dominio, no de los mocks**. La demo inyecta implementaciones mock; el panel de staff de F05 usa una capa de administración separada sobre Supabase.

## Principios

1. **Dominio primero**: tipos, invariantes y reglas viven en `src/modules/*` y `src/lib/validations`. Los componentes no conocen `localStorage` ni importan arrays mock. La lógica pura de administración de catálogos vive en `src/modules/catalogs/admin-logic.ts` y se prueba sin navegador.
2. **Repositorios como frontera**: en la demo toda lectura/escritura pasa por `Repositories` (`src/lib/repositories/types.ts`). En el panel F05, `src/modules/catalogs/admin-repository.ts` es la única frontera con Supabase (lecturas por resolvers admin, escrituras por RLS/RPCs, imágenes por Storage).
3. **Todo lo que se ve está tipado**: el dominio demo usa `LocalizedText` y la UI usa claves de diccionario; no hay texto visible hardcodeado en componentes.
4. **Límites explícitos**: la demo (`/`, `/demo/*`) sigue sin backend conectado, autenticación de usuario ni Web Push; lo que parece sesión demo es estado del navegador. Las Fichas 02–05 añaden la capa SQL local, las utilidades de auth/datos/autorización y el panel `/app`, pero **la UI demo (/demo/*) no los importa ni consulta la base**. La autorización efectiva vive en RLS/RPCs de PostgreSQL y en las políticas de Storage, no en ocultar botones.
5. **Abstracciones finas**: sin librerías de estado, i18n ni ORM. React, TypeScript y el navegador son suficientes para el alcance actual y no hipotecan la migración futura.

## Capas

```text
┌──────────────────────────────────────────────────────────────────────┐
│ app/            Rutas App Router: públicas, demo (guest/department/  │
│                 reception), login, panel staff (/app, /app/catalogs) │
├──────────────────────────────────────────────────────────────────────┤
│ components/     UI: public, guest, department, reception,            │
│                 notifications, demo, staff, catalogs, shared,        │
│                 ui (primitivos)                                      │
├──────────────────────────────────────────────────────────────────────┤
│ modules/        Dominio por entidad: types, hooks, helpers,          │
│                 presentación (claves i18n, filtros, estados);        │
│                 catalogs/admin-* (validadores, repositorio admin)    │
├──────────────────────────────────────────────────────────────────────┤
│ lib/            i18n, contratos de repositorio + provider + errores, │
│                 validaciones Zod, auth/data/authorization/navigation │
│                 (F03), utilidades                                   │
├──────────────────────────────────────────────────────────────────────┤
│ mocks/          Implementación de repositorios: DemoStore, seed,     │
│                 datos de referencia (hotel, catálogos, usuarios)     │
└──────────────────────────────────────────────────────────────────────┘
```

Regla de dependencias: `app → components → modules → lib`; `mocks` implementa los contratos de `lib`/`modules` y solo lo importa `components/shared/app-providers.tsx` (y los propios mocks entre sí). Los componentes nunca importan `src/mocks`. El panel de staff (`app/login`, `app/app`, `components/staff`, `components/catalogs`) depende de `lib/auth`, `lib/authorization`, `lib/data`, `modules/catalogs/admin-*` y `@supabase/*`; la demo no.

La capa de datos y seguridad de las Fichas 02–05 vive en `supabase/` (migraciones, seed y tests) y no es importada por la demo `/demo/*`:

```text
┌──────────────────────────────────────────────────────────────────────┐
│ supabase/migrations/   13 migraciones SQL versionadas: esquema       │
│                        multi-tenant (23 tablas), catálogos F05,      │
│                        helpers/RPCs, políticas RLS y Storage         │
├──────────────────────────────────────────────────────────────────────┤
│ supabase/config.jsonc  Configuración local de Supabase CLI y Auth    │
├──────────────────────────────────────────────────────────────────────┤
│ supabase/seed.sql      Datos demo de desarrollo local (idempotente;  │
│                        incluye usuarios Auth, catálogos y opciones)   │
├──────────────────────────────────────────────────────────────────────┤
│ supabase/tests/        9 archivos pgTAP (691 aserciones): esquema,   │
│                        herencia, catálogos, seguridad, aislamiento,  │
│                        sistema de catálogos F05                      │
└──────────────────────────────────────────────────────────────────────┘
```

## Flujo de datos

### Demo (`/`, `/demo/*`, Fichas 01 y 04)

```text
DemoStore (listeners + snapshot)
   ▲                         │
   │ subscribe / getSnapshot │ mutaciones
   │                         ▼
useSyncExternalStore  ◄──  hooks de módulo (useServiceRequests,
   │                        useNotifications, useHotel, useEffectiveCatalog…)
   ▼
Componentes de pantalla
```

- Los repositorios exponen `subscribe`, `getSnapshot` y `getServerSnapshot`.
- Los hooks de módulo (`src/modules/*/hooks.ts`) encapsulan `useSyncExternalStore` y devuelven datos ya ordenados/filtrados.
- `getSnapshot` devuelve siempre la misma referencia mientras el estado no cambia (`useSyncExternalStore` lo exige).
- `getServerSnapshot` devuelve el seed estable del servidor, de modo que la hidratación coincide con el HTML prerenderizado y el estado persistido se aplica después.

### Panel de staff (`/login`, `/app`, `/app/catalogs`, Ficha 05)

```text
/login (login-form)
   │ signInWithPassword (Supabase Auth local) + cookies SSR
   ▼
src/proxy.ts (solo /app*) ── sin sesión/perfil activo → /login?error=...&next=...
   ▼
/app (staff-overview) ── perfil, roles, propiedades y departamentos autorizados
   ▼
/app/catalogs (catalog-admin-workspace)
   │ fetch*Admin / resolvers RPC (PostgREST)
   │ mutaciones: RLS directa en catálogos/categorías propias,
   │             RPCs transaccionales para overrides/opciones/disponibilidad,
   │             Storage `catalog-images` para imágenes
   ▼
PostgreSQL/RLS/RPC + Storage (stack local de Supabase)
```

- `src/modules/catalogs/admin-repository.ts` centraliza las lecturas (resolvers admin), las escrituras (con `ensurePropertyCatalog` para catálogos locales) y la subida de imágenes; mapea errores a `CatalogAdminError`.
- `src/modules/catalogs/admin-logic.ts` concentra validaciones puras y helpers de presentación (claves, dinero, límites de selección, reordenación, imágenes, traducciones), reutilizados por UI y tests unitarios.
- La UI no asume permisos por rol para seguridad: oculta acciones como UX, pero PostgreSQL (RLS + RPCs con `SECURITY DEFINER` y `search_path = ''`) es la autoridad final. El modo solo lectura del operador sale de `canManageDepartment`/capabilities y de que RLS/REST rechaza escrituras fuera de ámbito.

### Escritura demo (mutaciones de sesión)

| Acción | Pantalla | Repositorio | Efecto en `DemoStore` |
| --- | --- | --- | --- |
| Crear solicitud | Huésped | `requests.create(input)` | Valida con Zod y reglas de dominio; asigna `SR-####`; inserta la solicitud y una notificación `new_request`. |
| Avanzar estado | Departamento | `requests.updateStatus(id, next)` | Solo permite el siguiente estado del flujo lineal; inserta notificación `status_change`. |
| Marcar leída | Centro de notificaciones | `notifications.markAsRead(id)` | Fija `readAt` si estaba pendiente. |
| Marcar todas como leídas | Centro de notificaciones | `notifications.markManyAsRead(ids)` | Fija `readAt` en las no leídas del ámbito visible. |
| Restablecer demo | Barra de demo | `demo.reset()` | Regenera el seed con fechas relativas a `Date.now()` y sobrescribe lo persistido. |

Todas las mutaciones son `async` aunque el mock resuelva de inmediato: así la UI ya gestiona estados de carga/error compatibles con llamadas de red futuras.

### Contratos demo

| Contrato | Archivo | Lectura | Escritura |
| --- | --- | --- | --- |
| `HotelRepository` | `src/modules/hotel/types.ts` | snapshot estático del hotel demo | — |
| `ServiceRequestRepository` | `src/modules/service-requests/repository.ts` | `subscribe` / `getSnapshot` / `getServerSnapshot` | `create`, `updateStatus` |
| `NotificationRepository` | `src/modules/notifications/repository.ts` | `subscribe` / `getSnapshot` / `getServerSnapshot` | `markAsRead`, `markManyAsRead` |
| `DemoControlRepository` | `src/modules/hotel/types.ts` | — | `reset` |

`RepositoriesProvider` (`src/lib/repositories/provider.tsx`) inyecta el conjunto y `useRepositories()` lo consume. `AppProviders` (`src/components/shared/app-providers.tsx`) crea la implementación mock una sola vez por montaje con `createDemoRepositories()`.

## DemoStore, seed y persistencia

`src/mocks/demo-store.ts` es el corazón de la simulación:

- **Seed**: `createSeedData(hotel, now)` genera 12 solicitudes (`SR-1041`–`SR-1052`, 4 por departamento, una por estado en cada uno) y 12 notificaciones (nuevas, cambios de estado y 3 avisos generales). Las fechas son relativas a `now` para que la actividad reciente parezca actual; el seed se regenera al restablecer.
- **Secuencia**: las nuevas solicitudes continúan desde el mayor `SR-####` existente (`SR-1053` en un seed limpio).
- **Validación de creación**: esquema Zod (`createServiceRequestSchema`) + reglas de dominio: habitación existente, usuario existente, departamento activo y habilitado en la propiedad, artículo activo dentro del catálogo efectivo, cantidades 1–20 por artículo (agrupando líneas repetidas, máximo 20 por artículo) y nota de hasta 280 caracteres. Los fallos lanzan `RepositoryError` con un código técnico.
- **Transiciones**: `getNextStatus()` define el único salto permitido; cualquier otro intento lanza `RepositoryError("INVALID_STATUS_TRANSITION")`.
- **Persistencia**: `localStorage["hotel-requests:demo:v1"]` con `{ version: 1, requests, notifications }`. Al arrancar se valida la forma y la versión; si el dato está corrupto o es de otra versión se ignora y se usa el seed. Si el almacenamiento falla (lleno o bloqueado), la demo sigue en memoria.
- **Reset**: `reset()` recrea el seed, recalcula la secuencia, persiste y emite a los listeners.
- **Sin sincronización entre pestañas**: solo el idioma se sincroniza vía `storage`. Dos pestañas con la demo abierta mantienen estados independientes y la última en escribir prevalece en `localStorage`.
- **Iconografía y grid (F04)**: `src/config/article-icons.ts` mapea 16 claves estables de artículo a iconos Lucide con respaldo `Package`; `ArticleIcon` los renderiza sin creación dinámica de componentes. Las pantallas de huésped usan container queries para 1 o 2 columnas según el ancho del contenedor y mantienen nombres/descripciones completos sin scroll horizontal desde 360 px.

Esta persistencia es **comodidad de demostración**, no persistencia real. Ver [MULTI_TENANCY.md](MULTI_TENANCY.md) y [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md).

## Capa de datos y seguridad (Fichas 02–05)

Las Fichas 02, 03 y 05 entregan el modelo de datos relacional, la seguridad de staff y los catálogos administrables en **PostgreSQL 17 / Supabase local**, sin conectar la UI demo y sin tocar los mocks de la Ficha 01:

| Pieza | Ubicación | Contenido |
| --- | --- | --- |
| Migraciones F02 | `supabase/migrations/20261229100000…100600` | Esquema `app` interno (helpers y triggers), `organizations`/`properties`, configuración heredable, `departments`/`property_departments`, `floors`/`rooms`, `catalogs`/`articles`/`catalog_articles` |
| Migraciones F03 | `supabase/migrations/20261230100000…100200` | `user_profiles`, `organization_memberships`, `property_memberships`, `role_assignments`, `security_audit_log`; helpers de autorización y RPCs auditadas; primeras 54 políticas RLS y privilegios explícitos |
| Migraciones F05 | `supabase/migrations/20261231100000…100200` | Dominio de catálogo extendido y tablas `catalog_categories`, `article_variant_groups`, `article_variants`, `article_addon_groups`, `article_addons`, `catalog_availability_history`; i18n/moneda; overrides de `catalog_articles`; triggers de integridad/inmutabilidad/histórico; resolvers efectivos y admin; RPCs transaccionales; RLS/grants y bucket `catalog-images` con 4 políticas de Storage |
| Auth/config local | `supabase/config.jsonc`, `src/lib/auth/*`, `src/proxy.ts` | Supabase Auth email+contraseña (confirmación, recuperación, cierre, refresco), cookies SSR, protección fail-closed de `/app`; UI `/login` y resumen `/app` en F05 |
| Datos/autorización frontend | `src/lib/data/*`, `src/lib/authorization/*`, `src/lib/navigation/*`, `src/modules/catalogs/admin-*` | DTOs Zod y consultas RLS, contexto de autorización, capabilities puras, navegación tipada y capa de administración de catálogos |
| Seed local | `supabase/seed.sql` | *Hotel Requests Demo* / *Hotel Curitiba Demo*, 3 pisos, 9 habitaciones, 3 departamentos base, 6 usuarios Auth demo con roles, 6 catálogos, 29 artículos, 8 categorías, opciones y 30 filas de histórico; solo desarrollo, idempotente |
| Pruebas SQL | `supabase/tests/database/01…09*.sql` | **9 archivos, 691 aserciones pgTAP**: esquema/constraints, herencia, catálogos, RLS/privilegios, seed, modelo de seguridad, RPCs/escalamiento/desactivación, aislamiento real con identidades autenticadas simuladas y sistema de catálogos F05 |
| Pruebas unitarias | `tests/unit/catalog-admin.test.mjs` | **15 tests** (`pnpm test`): validadores, claves, dinero, límites de opciones, reordenación, imágenes y traducciones |
| Documentación | `docs/database/*`, `docs/security/*`, `docs/catalogs/*` | ERD, tablas, constraints, triggers, herencia, borrado, comandos locales, autenticación, roles/permisos, RLS, principios de seguridad, catálogos, herencia y imágenes |

Principios aplicados en la capa de datos y seguridad:

- **Tenant raíz = `organizations`**; aislamiento operativo por `properties` y por `property_departments`. Las tablas hijas llevan `organization_id` y FKs compuestas que impiden cruzar organización/propiedad/departamento.
- **PK `uuid`**, columnas de alcance inmutables, `UNIQUE` por ámbito, `CHECK` de formato/rango, `updated_at` por trigger y JSONB acotado (traducciones, settings, metadata) validado por función; nunca para permisos.
- **Herencia sin copia**: configuración de propiedad (`NULL` = heredar), `setting_definitions` → `organization_settings` → `property_settings`; catálogos con artículos compartidos/propiedad + `catalog_articles` (overrides), categorías locales por misma `key` y grupos de opciones locales por misma `key`, resueltos por `resolve_property_catalog_full`, `resolve_property_categories` y `resolve_article_options` (el contrato legado `resolve_property_catalog` permanece). La escritura de un override de propiedad nunca modifica la fila de la organización. Ver [INHERITANCE.md](../catalogs/INHERITANCE.md).
- **Borrado seguro**: `RESTRICT` y desactivación lógica (`status`, `is_active`, `is_enabled`) en lugar de cascadas destructivas; solo se eliminan en cascada configuración, opciones de artículos, membresías de catálogo e histórico de disponibilidad del artículo. Membresías, roles y auditoría no se borran: se revocan/desactivan o son append-only.
- **Disponibilidad e histórico**: `is_available` efectivo combina el flag con `unavailable_until`; `catalog_availability_history` es append-only y solo la escriben triggers `SECURITY DEFINER`.
- **Texto multiidioma**: mapas JSONB `*_translations` con claves `pt-BR`/`es`/`en` validados por `app.is_valid_i18n_map(jsonb, max_len)`; `pt-BR` es el idioma base.
- **Imágenes**: nunca Base64 en PostgreSQL; `image_url` ≤500 y sin `data:`; bucket `catalog-images` público en lectura, 2 MiB y JPEG/PNG/WebP/AVIF, con escritura limitada por ruta y `can_manage_catalog_image_path`. Ver [IMAGES.md](../catalogs/IMAGES.md).
- **Identidad y RBAC**: `user_profiles` 1:1 con `auth.users` (sin credenciales); `organization_memberships` y `property_memberships` con una activa por ámbito; `role_assignments` con 6 roles, 4 alcances, flags explícitos y múltiples asignaciones simultáneas; `platform_owner` global solo por procedimiento privilegiado `service_role`/`postgres` auditado.
- **Autorización en PostgreSQL**: helpers `SECURITY DEFINER` con `search_path = ''` desde `auth.uid()` (perfil activo + membresía + rol no revocado + ámbito coherente); RPCs auditadas para asignar/revocar roles y membresías, cambiar estado de usuario, personalizar artículos, disponibilidad, opciones y orden; sin escritura directa de `authenticated` en tablas de seguridad ni en el histórico de disponibilidad.
- **RLS efectiva**: **23 tablas** en `public` con RLS y **75 políticas** explícitas para `authenticated`, **0 políticas** para `anon`/`PUBLIC`, sin `USING (true)`/`WITH CHECK (true)`, más **4 políticas** en `storage.objects` (lectura pública del bucket de catálogo, escritura autenticada por ruta). `service_role` solo servidor.
- **Separación de capas frontend**: auth (sesión) ≠ autorización (helpers UX) ≠ navegación ≠ datos; la demo no importa Supabase y ocultar UI no es seguridad. El panel F05 usa la sesión y capabilities, pero la autoridad y el aislamiento son PostgreSQL/Storage.
- **Prototipo intacto**: el mock conserva `housekeeping` y `LocalizedText`; la base usa `governance` y mapas JSONB `*_translations`. El mapeo y las diferencias están documentados en [MULTI_TENANCY.md](MULTI_TENANCY.md#relación-con-el-prototipo-mock-vs-base-de-datos).

Detalle del modelo en [docs/database/SCHEMA.md](../database/SCHEMA.md), relaciones/herencia en [RELATIONSHIPS.md](../database/RELATIONSHIPS.md), flujo local en [MIGRATIONS.md](../database/MIGRATIONS.md), catálogos en [CATALOGS.md](../catalogs/CATALOGS.md), autenticación en [AUTHENTICATION.md](../security/AUTHENTICATION.md), roles/permisos en [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md) y políticas en [RLS_POLICIES.md](../security/RLS_POLICIES.md).

## Renderizado y estado

- **Server Components por defecto**: layouts y páginas son Server Components; la interactividad vive en componentes `"use client"`.
- **Providers globales**: `RootLayout` envuelve la app con `<Suspense>` y `AppProviders` (idioma + repositorios + `MotionConfig reducedMotion="user"`).
- **Suspense y Cache Components**: `next.config.ts` activa `cacheComponents` y `partialPrefetching`. El prototipo usa `Date.now()`/hora del navegador para sembrar la demo y mostrar tiempos relativos. Sin un límite `<Suspense>` alrededor de los providers, `next build` falla con *"Next.js encountered the unstable value `Date.now()` in a Client Component"*. El fallback es un bloque `min-h-dvh bg-aurora-wash` para evitar saltos visuales.
- **Rutas prerenderizadas**: `/`, `/demo/guest`, `/demo/department`, `/demo/reception` y `/manifest.webmanifest` se generan estáticamente; el estado de la demo se resuelve en el cliente. Las rutas del panel F05 (`/login`, `/app`, `/app/catalogs`) se renderizan dinámicamente con cookies de sesión y datos de Supabase en cliente/servidor.
- **`<Activity>` de Next 16**: las rutas visitadas se conservan ocultas en lugar de desmontarse. Esto conserva el estado de UI (filtros, pestaña activa, paso del huésped) al navegar y volver. Implicaciones:
  - Los hooks de datos leen de stores externos, por lo que una pantalla oculta sigue recibiendo actualizaciones al volver.
  - El selector de idioma también usa un store externo (ver abajo) para que una pantalla oculta no quede con el idioma anterior.
  - Los tests/automatizaciones deben filtrar elementos visibles, porque puede haber DOM oculto de rutas previas.

### Internacionalización

- Diccionarios planos y tipados: `pt-BR.ts` define `TranslationKey`; `es.ts` y `en.ts` son `Record<TranslationKey, string>`. Una clave faltante o sobrante rompe `tsc`.
- `useI18n()` expone `{ locale, setLocale, t }`; `formatMessage` interpola `{param}` y no usa `Intl` para los textos.
- `LanguageProvider` mantiene un **store externo** de locale consumido con `useSyncExternalStore` (no un `useState` en contexto). `getServerSnapshot` devuelve `pt-BR`. Un efecto aplica la preferencia guardada tras la hidratación y escucha el evento `storage` para sincronizar entre pestañas; otro mantiene `document.documentElement.lang`.
- El HTML inicial siempre es pt-BR (requisito de hidratación); el cambio de idioma es inmediato en cliente y persiste en `localStorage["hotel-requests:locale"]`. El panel F05 usa el mismo provider y selector en `/login` y `/app`.
- Texto de dominio demo (`LocalizedText`) se resuelve con `localize(text, locale)` en componentes. En catálogos SQL, el texto multiidioma viaja como mapas `*_translations` y el panel resuelve con fallback `locale → pt-BR → base`.
- Las notificaciones guardan una carga semántica y `buildNotificationCopy()` compone el texto en el idioma activo (ver [NOTIFICATIONS.md](../notifications/NOTIFICATIONS.md)).
- Los metadatos (`<title>`, `description`, manifest) se generan en pt-BR; no cambian con el selector.

## PWA

- `src/app/manifest.ts` sirve `/manifest.webmanifest` con `start_url: /demo/guest`, iconos 192/512/maskable, `display: standalone`, colores y categorías.
- `src/app/layout.tsx` declara `manifest`, iconos, `appleWebApp` y `themeColor`.
- **No hay service worker, caché offline ni Web Push.** La app es instalable como PWA básica, pero requiere red. Ver [DECISIONS.md](DECISIONS.md#adr-008-pwa-instalable-sin-service-worker-ni-web-push).

## Camino a Supabase (Fichas 06+)

Las Fichas 02, 03 y 05 ya dejaron creados y probados en local el esquema, las restricciones, la resolución de herencia, la seguridad de staff, el dominio de catálogos y el panel `/app/catalogs`. La demo sigue desacoplada. Pendiente:

1. **Ficha 06 (siguiente)**: estancias (`stays`), check-in/check-out, códigos de acceso, solicitudes (`service_requests`/items con snapshot y validación de selección de variantes/complementos mediante `assert_article_selection_valid`), estados/notas internas, notificaciones/lecturas por usuario y autenticación de huésped separada (identidad anónima/estancia, RLS propia, revocación en checkout) con validaciones de transición en base de datos.
2. Completar la **UI de auth y panel `/app`**: hoy existen `/login`, `/app` y `/app/catalogs`; faltan registro/confirmación/recuperación/cambio de contraseña, administración de usuarios/roles y demás módulos del panel usando `src/lib/auth/*` y la navegación por capabilities, recordando que la autorización real sigue en PostgreSQL.
3. Implementar `Repositories` con consultas filtradas por el tenant del usuario; `subscribe` respaldado con caché invalidada tras cada mutación y, opcionalmente, Realtime. Mantener las firmas de `ServiceRequestRepository`, `NotificationRepository` y `HotelRepository`; sustituir `createDemoRepositories()` en `AppProviders` o convivir con `/demo/*`.
4. Retirar el marco DEMO y el reset local en la ruta de producto, manteniendo `/demo/*` como escaparate si se decide conservarlo.
5. Añadir Web Push en una ficha posterior (ver [NOTIFICATIONS.md](../notifications/NOTIFICATIONS.md)).
6. Antes de producción: proyecto Supabase real, SMTP/plantillas de email, deshabilitar auto-registro, MFA/SSO para administradores, gestión de secretos (nunca `service_role` en cliente), CDN/retención de imágenes, cabeceras de seguridad, retención/purga y monitoreo.

Las decisiones y preguntas abiertas están en [DECISIONS.md](DECISIONS.md). El modelo multi-tenant y la seguridad implementada están en [MULTI_TENANCY.md](MULTI_TENANCY.md).
