# Visión de arquitectura

Documento de referencia para entender cómo está construida la Ficha 01 de **Hotel Requests**: una base técnica y un prototipo visual de solicitudes de huéspedes para hoteles, con datos mock locales y sin backend real.

El objetivo estructural es que **las pantallas dependan de contratos de dominio, no de los mocks**. La demo inyecta implementaciones mock; una ficha futura podrá inyectar implementaciones Supabase sin reescribir la UI.

## Principios

1. **Dominio primero**: tipos, invariantes y reglas viven en `src/modules/*` y `src/lib/validations`. Los componentes no conocen `localStorage` ni importan arrays mock.
2. **Repositorios como frontera**: toda lectura/escritura pasa por `Repositories` (`src/lib/repositories/types.ts`). Cambiar de mock a Supabase es cambiar la fábrica en `AppProviders`.
3. **Todo lo que se ve está tipado**: el dominio usa `LocalizedText` y la UI usa claves de diccionario; no hay texto visible hardcodeado en componentes.
4. **Límites explícitos**: sin backend, autenticación, RLS, migraciones, Web Push ni proveedores externos en esta ficha. Lo que parece sesión es estado del navegador.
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

## Camino a Supabase (ficha futura)

La integración prevista no requiere reescribir pantallas:

1. Añadir cliente Supabase y variables `NEXT_PUBLIC_SUPABASE_URL` / `NEXT_PUBLIC_SUPABASE_ANON_KEY` (nunca `service_role` en frontend).
2. Crear tablas, restricciones, índices y políticas RLS según [MULTI_TENANCY.md](MULTI_TENANCY.md).
3. Implementar `Repositories` con consultas filtradas por el tenant del usuario; `subscribe` se respalda con caché invalidada tras cada mutación y, opcionalmente, Realtime.
4. Mantener las firmas de `ServiceRequestRepository`, `NotificationRepository` y `HotelRepository`; sustituir `createDemoRepositories()` en `AppProviders`.
5. Resolver la sesión real (huésped por enlace/QR/código y staff autenticado) y retirar el marco DEMO y el reset local.
6. Añadir Web Push en una ficha posterior (ver [NOTIFICATIONS.md](../notifications/NOTIFICATIONS.md)).

Las decisiones y preguntas abiertas están en [DECISIONS.md](DECISIONS.md).
