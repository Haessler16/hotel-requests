# Visión de arquitectura

Documento de referencia para entender cómo están construidas las Fichas 01 y 02 de **Hotel Requests**: una base técnica y un prototipo visual de solicitudes de huéspedes para hoteles, con datos mock locales y sin backend real conectado a la app.

- **Ficha 01**: aplicación Next.js con tres experiencias (huésped, departamento, recepción) sobre mocks y `localStorage`.
- **Ficha 02**: primera versión completa del modelo de datos PostgreSQL/Supabase multi-tenant (migraciones SQL locales, seed de desarrollo, pruebas pgTAP, ERD y documentación). La app sigue usando mocks y **no** se conecta a la base; no hay proyecto remoto ni RLS de acceso todavía.

El objetivo estructural es que **las pantallas dependan de contratos de dominio, no de los mocks**. La demo inyecta implementaciones mock; una ficha futura podrá inyectar implementaciones Supabase sin reescribir la UI.

## Principios

1. **Dominio primero**: tipos, invariantes y reglas viven en `src/modules/*` y `src/lib/validations`. Los componentes no conocen `localStorage` ni importan arrays mock.
2. **Repositorios como frontera**: toda lectura/escritura pasa por `Repositories` (`src/lib/repositories/types.ts`). Cambiar de mock a Supabase es cambiar la fábrica en `AppProviders`.
3. **Todo lo que se ve está tipado**: el dominio usa `LocalizedText` y la UI usa claves de diccionario; no hay texto visible hardcodeado en componentes.
4. **Límites explícitos**: la app de la Ficha 01 sigue sin backend conectado, autenticación, RLS de acceso, Web Push ni proveedores externos; lo que parece sesión es estado del navegador. La Ficha 02 añade solo una capa SQL local (migraciones, seed y tests) sin integrarla aún con el frontend. La RLS actual es restrictiva (0 políticas) hasta la Ficha 03.
5. **Abstracciones finas**: sin librerías de estado, i18n ni ORM. React, TypeScript y el navegador son suficientes para el alcance actual y no hipotecan la migración futura.

## Capas

```text
┌──────────────────────────────────────────────────────────────────────┐
│ app/            Rutas App Router (layouts por grupo, manifest, meta) │
├──────────────────────────────────────────────────────────────────────┤
│ components/     UI: public, guest, department, reception,            │
│                 notifications, demo, shared, ui (primitivos)         │
├──────────────────────────────────────────────────────────────────────┤
│ modules/        Dominio por entidad: types, hooks, helpers,          │
│                 presentación (claves i18n, filtros, estados)         │
├──────────────────────────────────────────────────────────────────────┤
│ lib/            i18n, contratos de repositorio + provider + errores, │
│                 validaciones Zod, utilidades                         │
├──────────────────────────────────────────────────────────────────────┤
│ mocks/          Implementación de repositorios: DemoStore, seed,     │
│                 datos de referencia (hotel, catálogos, usuarios)     │
└──────────────────────────────────────────────────────────────────────┘
```

Regla de dependencias: `app → components → modules → lib`; `mocks` implementa los contratos de `lib`/`modules` y solo lo importa `components/shared/app-providers.tsx` (y los propios mocks entre sí). Los componentes nunca importan `src/mocks`.

La capa de datos de la Ficha 02 vive **fuera** del árbol de la app, en `supabase/` (migraciones, seed y tests), y no es importada ni consultada por `src/`:

```text
┌──────────────────────────────────────────────────────────────────────┐
│ supabase/migrations/   Esquema SQL versionado (12 tablas, triggers,  │
│                        vistas, funciones, RLS restrictiva)           │
├──────────────────────────────────────────────────────────────────────┤
│ supabase/seed.sql      Datos demo de desarrollo local (idempotente)   │
├──────────────────────────────────────────────────────────────────────┤
│ supabase/tests/        Pruebas pgTAP (aislamiento, herencia, RLS,    │
│                        seed)                                          │
└──────────────────────────────────────────────────────────────────────┘
```

## Flujo de datos

### Lectura reactiva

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

### Escritura (mutaciones de sesión)

| Acción | Pantalla | Repositorio | Efecto en `DemoStore` |
| --- | --- | --- | --- |
| Crear solicitud | Huésped | `requests.create(input)` | Valida con Zod y reglas de dominio; asigna `SR-####`; inserta la solicitud y una notificación `new_request`. |
| Avanzar estado | Departamento | `requests.updateStatus(id, next)` | Solo permite el siguiente estado del flujo lineal; inserta notificación `status_change`. |
| Marcar leída | Centro de notificaciones | `notifications.markAsRead(id)` | Fija `readAt` si estaba pendiente. |
| Marcar todas como leídas | Centro de notificaciones | `notifications.markManyAsRead(ids)` | Fija `readAt` en las no leídas del ámbito visible. |
| Restablecer demo | Barra de demo | `demo.reset()` | Regenera el seed con fechas relativas a `Date.now()` y sobrescribe lo persistido. |

Todas las mutaciones son `async` aunque el mock resuelva de inmediato: así la UI ya gestiona estados de carga/error compatibles con llamadas de red futuras.

### Contratos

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

Esta persistencia es **comodidad de demostración**, no persistencia real. Ver [MULTI_TENANCY.md](MULTI_TENANCY.md) y [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md).

## Capa de datos (Ficha 02)

La Ficha 02 entrega el primer modelo de datos relacional completo en **PostgreSQL 17 / Supabase local**, sin conectar la UI y sin tocar los mocks de la Ficha 01:

| Pieza | Ubicación | Contenido |
| --- | --- | --- |
| Migraciones | `supabase/migrations/20261229100000…100600` | Esquema `app` interno (helpers y triggers), `organizations`/`properties`, configuración heredable, `departments`/`property_departments`, `floors`/`rooms`, `catalogs`/`articles`/`catalog_articles`, RLS restrictiva y privilegios |
| Seed local | `supabase/seed.sql` | *Hotel Requests Demo* / *Hotel Curitiba Demo*, 3 pisos, 9 habitaciones, 3 departamentos base y 2 definiciones de catálogo; solo desarrollo, idempotente |
| Pruebas SQL | `supabase/tests/database/01…05*.sql` | 191 aserciones pgTAP: esquema y constraints, herencia de settings, catálogos, RLS/privilegios y seed |
| Documentación | `docs/database/SCHEMA.md`, `RELATIONSHIPS.md`, `MIGRATIONS.md` | ERD, tablas, constraints, índices, triggers, herencia, borrado, comandos locales |

Principios aplicados en la capa de datos:

- **Tenant raíz = `organizations`**; aislamiento operativo por `properties`. Las tablas hijas llevan `organization_id` y FKs compuestas que impiden cruzar organización/propiedad (p. ej. una habitación no puede apuntar a un piso de otra propiedad).
- **PK `uuid`**, columnas de alcance inmutables, `UNIQUE` por ámbito, `CHECK` de formato/rango, `updated_at` por trigger y JSONB acotado solo para extensión.
- **Herencia sin copia**: configuración de propiedad (`NULL` = heredar), `setting_definitions` → `organization_settings` → `property_settings` (precedencia propiedad > organización > default del sistema), y catálogos con artículos compartidos/propiedad + `catalog_articles` (overrides locales) resueltos por `resolve_property_catalog()`.
- **Borrado seguro**: `RESTRICT` y desactivación lógica (`status`, `is_active`, `is_enabled`) en lugar de cascadas destructivas; solo se eliminan en cascada configuración y membresías de catálogo.
- **RLS restrictiva**: 12 tablas con RLS y **cero políticas**; sin privilegios para `public`/`anon`/`authenticated`; solo `service_role` (servidor) tiene acceso. La Ficha 03 añadirá membresías, roles y políticas; el diseño está en [MULTI_TENANCY.md](MULTI_TENANCY.md).
- **Prototipo intacto**: el mock conserva `housekeeping` y `LocalizedText`; la base usa `governance` y `text` por fila. El mapeo y las diferencias están documentados en [MULTI_TENANCY.md](MULTI_TENANCY.md#relación-con-el-prototipo-mock-vs-base-de-datos).

Detalle del modelo en [docs/database/SCHEMA.md](../database/SCHEMA.md), relaciones/herencia en [RELATIONSHIPS.md](../database/RELATIONSHIPS.md) y flujo local en [MIGRATIONS.md](../database/MIGRATIONS.md).

## Renderizado y estado

- **Server Components por defecto**: layouts y páginas son Server Components; la interactividad vive en componentes `"use client"`.
- **Providers globales**: `RootLayout` envuelve la app con `<Suspense>` y `AppProviders` (idioma + repositorios + `MotionConfig reducedMotion="user"`).
- **Suspense y Cache Components**: `next.config.ts` activa `cacheComponents` y `partialPrefetching`. El prototipo usa `Date.now()`/hora del navegador para sembrar la demo y mostrar tiempos relativos. Sin un límite `<Suspense>` alrededor de los providers, `next build` falla con *"Next.js encountered the unstable value `Date.now()` in a Client Component"*. El fallback es un bloque `min-h-dvh bg-aurora-wash` para evitar saltos visuales.
- **Rutas prerenderizadas**: `/`, `/demo/guest`, `/demo/department`, `/demo/reception` y `/manifest.webmanifest` se generan estáticamente; el estado de la demo se resuelve en el cliente.
- **`<Activity>` de Next 16**: las rutas visitadas se conservan ocultas en lugar de desmontarse. Esto conserva el estado de UI (filtros, pestaña activa, paso del huésped) al navegar y volver. Implicaciones:
  - Los hooks de datos leen de stores externos, por lo que una pantalla oculta sigue recibiendo actualizaciones al volver.
  - El selector de idioma también usa un store externo (ver abajo) para que una pantalla oculta no quede con el idioma anterior.
  - Los tests/automatizaciones deben filtrar elementos visibles, porque puede haber DOM oculto de rutas previas.

### Internacionalización

- Diccionarios planos y tipados: `pt-BR.ts` define `TranslationKey`; `es.ts` y `en.ts` son `Record<TranslationKey, string>`. Una clave faltante o sobrante rompe `tsc`.
- `useI18n()` expone `{ locale, setLocale, t }`; `formatMessage` interpola `{param}` y no usa `Intl` para los textos.
- `LanguageProvider` mantiene un **store externo** de locale consumido con `useSyncExternalStore` (no un `useState` en contexto). `getServerSnapshot` devuelve `pt-BR`. Un efecto aplica la preferencia guardada tras la hidratación y escucha el evento `storage` para sincronizar entre pestañas; otro mantiene `document.documentElement.lang`.
- El HTML inicial siempre es pt-BR (requisito de hidratación); el cambio de idioma es inmediato en cliente y persiste en `localStorage["hotel-requests:locale"]`.
- Texto de dominio (`LocalizedText`) se resuelve con `localize(text, locale)` en componentes.
- Las notificaciones guardan una carga semántica y `buildNotificationCopy()` compone el texto en el idioma activo (ver [NOTIFICATIONS.md](../notifications/NOTIFICATIONS.md)).
- Los metadatos (`<title>`, `description`, manifest) se generan en pt-BR; no cambian con el selector.

## PWA

- `src/app/manifest.ts` sirve `/manifest.webmanifest` con `start_url: /demo/guest`, iconos 192/512/maskable, `display: standalone`, colores y categorías.
- `src/app/layout.tsx` declara `manifest`, iconos, `appleWebApp` y `themeColor`.
- **No hay service worker, caché offline ni Web Push.** La app es instalable como PWA básica, pero requiere red. Ver [DECISIONS.md](DECISIONS.md#adr-008-pwa-instalable-sin-service-worker-ni-web-push).

## Camino a Supabase (Fichas 03+)

La Ficha 02 ya dejó creados y probados en local el esquema, las restricciones, los índices y la resolución de herencia (ver [SCHEMA.md](../database/SCHEMA.md)). La integración prevista no requiere reescribir pantallas:

1. **Ficha 03**: añadir autenticación, `memberships` (usuario ↔ organización/propiedad/rol/departamento), `platform_owners` y políticas RLS por tabla; conceder privilegios explícitos a `authenticated` y revisar triggers/helpers. Añadir cliente Supabase y variables `NEXT_PUBLIC_SUPABASE_URL` / `NEXT_PUBLIC_SUPABASE_ANON_KEY` (nunca `service_role` en frontend) cuando corresponda conectar la app.
2. **Ficha 04**: añadir estancias (`stays`), solicitudes (`service_requests`/items con snapshot) y notificaciones/lecturas por usuario con RLS y validaciones de transición en base de datos.
3. Implementar `Repositories` con consultas filtradas por el tenant del usuario; `subscribe` se respalda con caché invalidada tras cada mutación y, opcionalmente, Realtime.
4. Mantener las firmas de `ServiceRequestRepository`, `NotificationRepository` y `HotelRepository`; sustituir `createDemoRepositories()` en `AppProviders`.
5. Resolver la sesión real (huésped por enlace/QR/código y staff autenticado) y retirar el marco DEMO y el reset local.
6. Añadir Web Push en una ficha posterior (ver [NOTIFICATIONS.md](../notifications/NOTIFICATIONS.md)).

Las decisiones y preguntas abiertas están en [DECISIONS.md](DECISIONS.md). El modelo multi-tenant y el diseño de RLS están en [MULTI_TENANCY.md](MULTI_TENANCY.md).
