# Estructura del proyecto

Árbol comentado del repositorio en la Ficha 01 y convenciones para extenderlo.

## Raíz

```text
hotel_request/
├─ AGENTS.md                  Reglas de agente generadas por `next dev` (Next 16.5.3); se versiona
├─ README.md                  Guía principal: stack, puesta en marcha, rutas, demo y validación
├─ next.config.ts             cacheComponents, partialPrefetching, loader de Tailwind en Turbopack
├─ package.json               Scripts y dependencias (pnpm 8.15.1, Node >=20.9)
├─ pnpm-lock.yaml             Lockfile de dependencias
├─ tsconfig.json              TS estricto + alias `@/*` → `src/*`
├─ eslint.config.mjs          ESLint 10 flat config con eslint-config-next
├─ components.json            Metadatos de componentes estilo shadcn/ui
├─ .env.example               Plantilla solo con comentarios (no se requiere ninguna variable)
├─ .gitattributes / .gitignore
├─ public/
│  ├─ favicon.ico             Favicon 48×48
│  ├─ icons/                  Iconos PWA 192, 512, maskable y apple-touch
│  └─ images/                 Ilustración SVG de la landing (arcos de Aurora)
├─ docs/                      Documentación (ver abajo)
└─ src/                       Código fuente
```

## `src/`

```text
src/
├─ app/
│  ├─ layout.tsx              Root layout: fuentes (Fraunces + Manrope), metadata PWA, lang, Suspense + AppProviders
│  ├─ globals.css             Tailwind 4 (@theme inline), base, utilidades bg-aurora-wash, bg-grain, scrollbar-subtle, no-scrollbar
│  ├─ manifest.ts             /manifest.webmanifest (start_url /demo/guest, iconos, standalone)
│  ├─ (public)/
│  │  ├─ layout.tsx           Header + footer del sitio público
│  │  └─ page.tsx             Ruta `/` (landing)
│  ├─ (guest)/
│  │  ├─ layout.tsx           DemoShell (barra DEMO sin campana)
│  │  └─ demo/guest/page.tsx  Ruta `/demo/guest`
│  └─ (staff)/
│     ├─ layout.tsx           DemoShell (barra DEMO con campana)
│     ├─ demo/department/page.tsx  Ruta `/demo/department`
│     └─ demo/reception/page.tsx   Ruta `/demo/reception`
├─ components/
│  ├─ public/                 landing-page, site-header, site-footer
│  ├─ guest/
│  │  ├─ guest-experience.tsx Flujo por pasos: departamento → artículos → revisión → éxito
│  │  └─ guest-requests.tsx   Lista "Minhas solicitações" del huésped demo con progreso
│  ├─ department/
│  │  └─ department-board.tsx Pestañas por departamento + kanban de 4 columnas + avance de estado
│  ├─ reception/
│  │  └─ reception-dashboard.tsx  KPIs, distribución por departamento, filtros y listado
│  ├─ notifications/
│  │  └─ notification-center.tsx  Sheet lateral: lista, filtros todas/no leídas, marcar leída/todas
│  ├─ demo/
│  │  ├─ demo-shell.tsx       Marco común: barra, campana, reset, toast, skip link, contexto de departamento
│  │  ├─ demo-bar.tsx         Navegación entre experiencias, indicador DEMO, idioma, campana, reset
│  │  ├─ reset-demo-dialog.tsx Diálogo de confirmación de reset
│  │  └─ staff-department-context.tsx  Departamento activo compartido con la campana
│  ├─ shared/
│  │  ├─ app-providers.tsx    Providers globales + inyección de repositorios mock
│  │  ├─ brand-mark.tsx       Marca gráfica
│  │  ├─ demo-pill.tsx        Insignia discreta DEMO
│  │  ├─ department-icon.tsx  Icono por departamento
│  │  ├─ language-selector.tsx Selector PT/ES/EN
│  │  ├─ priority-badge.tsx   Badge de prioridad
│  │  ├─ status-badge.tsx     Badge de estado
│  │  ├─ time-text.tsx        Tiempo relativo y fecha/hora localizada
│  │  └─ user-chip.tsx        Chip del usuario/función demo
│  └─ ui/                     Primitivos estilo shadcn/ui sobre Radix: badge, button, card, dialog, dropdown-menu, label, select, sheet, textarea
├─ config/
│  ├─ site.ts                 Nombre, marca, colores, start_url y descripción
│  ├─ departments.ts          Presentación (icono, clases de color) por DepartmentKey
│  └─ status.ts               Clases de color por estado y prioridad
├─ hooks/
│  └─ use-now.ts              Reloj reactivo para tiempos relativos
├─ lib/
│  ├─ i18n/
│  │  ├─ config.ts            Locales, labels, claves de localStorage
│  │  ├─ dictionaries/        pt-BR.ts (define TranslationKey), es.ts, en.ts, index.ts
│  │  ├─ format.ts            Interpolación `{param}`
│  │  ├─ localize.ts          Resuelve LocalizedText según locale
│  │  └─ provider.tsx         LanguageProvider con store externo + useI18n + TranslateFn
│  ├─ repositories/
│  │  ├─ types.ts             Interfaz Repositories (hotel, requests, notifications, demo)
│  │  ├─ provider.tsx         RepositoriesProvider + useRepositories
│  │  └─ errors.ts            RepositoryError con códigos técnicos
│  ├─ validations/
│  │  └─ service-request.ts   createServiceRequestSchema (Zod) y límites
│  └─ utils/cn.ts             clsx + tailwind-merge
├─ modules/
│  ├─ organizations/types.ts  Organization
│  ├─ properties/types.ts     Property, PropertySettings
│  ├─ departments/types.ts    DEPARTMENT_KEYS, DepartmentKey, Department, isDepartmentKey
│  ├─ rooms/types.ts          Room
│  ├─ staff/types.ts          STAFF_ROLES, StaffRole, DemoUser
│  ├─ catalogs/
│  │  ├─ types.ts             Catalog, Article, ResolvedCatalog
│  │  ├─ resolve-catalog.ts   resolveEffectiveCatalog (herencia organización → propiedad)
│  │  └─ hooks.ts             useEffectiveCatalog
│  ├─ hotel/
│  │  ├─ types.ts             HotelSnapshot, HotelRepository, DemoControlRepository
│  │  └─ hooks.ts             useHotel
│  ├─ service-requests/
│  │  ├─ types.ts             ServiceRequest, RequestItem, estados, prioridades, filtros
│  │  ├─ repository.ts        Contrato ServiceRequestRepository
│  │  ├─ status.ts            REQUEST_STATUS_FLOW, getNextStatus, selectRequests
│  │  ├─ presentation.ts      Claves i18n de estado, prioridad, acción siguiente y progreso
│  │  └─ hooks.ts             useServiceRequests, useRequestStatusMutation
│  └─ notifications/
│     ├─ types.ts             AppNotification, payload semántico, audiencias, ámbito
│     ├─ repository.ts        Contrato NotificationRepository
│     ├─ factory.ts           Constructores de notificaciones (new_request, status_change, general)
│     ├─ presentation.ts      buildNotificationCopy (texto según idioma)
│     └─ hooks.ts             useNotifications(scope)
├─ mocks/
│  ├─ hotel.ts                Ensambla demoHotel (HotelSnapshot)
│  ├─ data/                   organization, properties, rooms, departments, users, catalogs, articles
│  ├─ seed.ts                 Seed determinista relativo a `now` (SR-1041…SR-1052 + 12 notificaciones)
│  ├─ demo-store.ts           DemoStore: reglas, secuencia, persistencia v1, reset
│  └─ create-demo-repositories.ts  Implementación mock de Repositories
├─ styles/
│  └─ tokens.css              Tokens de diseño: color, radios, elevación, keyframes, reduced-motion
└─ types/
   └─ common.ts               LocalizedText, WithChildren
```

## `docs/`

```text
docs/
├─ architecture/
│  ├─ OVERVIEW.md             Capas, flujo de datos, contratos, renderizado, i18n, camino a Supabase
│  ├─ MULTI_TENANCY.md        Modelo multi-tenant, esquema propuesto, RLS, roles, migración
│  ├─ PROJECT_STRUCTURE.md    Este documento
│  └─ DECISIONS.md            ADRs 001–014 y preguntas abiertas
├─ security/
│  └─ SECURITY_PRINCIPLES.md  Principios, alcance real de la demo y checklist futura
├─ notifications/
│  └─ NOTIFICATIONS.md        Modelo local, ámbitos, límites y plan de Web Push
├─ design/
│  └─ DESIGN_SYSTEM.md        Tokens, tipografía, componentes, movimiento, accesibilidad
├─ screenshots/               21 capturas PNG + README.md con galería
└─ VALIDATION.md              Comandos, resultados, matriz E2E y revisión de secretos
```

## Convenciones

### Límites de módulo

- `components/**` **no importa** `@/mocks/*` ni `localStorage` directamente; consume hooks de `modules/*` o `useI18n`. La única excepción deliberada es `components/shared/app-providers.tsx`, que inyecta los repositorios.
- Las pantallas no importan datos mock; los hooks de módulo (`useServiceRequests`, `useNotifications`, `useHotel`, `useEffectiveCatalog`) son la única puerta.
- `modules/*/types.ts` no importa React. Los hooks viven en `hooks.ts` y llevan `"use client"`.
- La lógica pura (filtros, transiciones, resolución de catálogo, copy de notificaciones) se separa de los hooks para poder probarla o reutilizarla en servidor.

### Componentes

- Server Components por defecto; `"use client"` solo donde hay estado, efectos, eventos o APIs del navegador.
- Los primitivos de `components/ui/` son genéricos (sin dominio); los de `components/shared/` conocen dominio o marca.
- Los componentes usan utilidades Tailwind y tokens CSS (`var(--…)` o clases semánticas como `bg-card`, `text-muted-foreground`); no se usan colores hex sueltos salvo casos puntuales de la campana.
- Iconos: `lucide-react`, siempre `aria-hidden="true"` cuando son decorativos.
- Texto visible: siempre con `t("clave")` o `localize(texto, locale)`. No se añaden literales visibles en componentes. Los `aria-label` también se traducen.
- Los atributos `data-testid` existentes (`request-card-*`, `department-tab-*`, `reception-row-*`, etc.) se conservan para la validación E2E.

### Dominio e i18n

- `DEPARTMENT_KEYS` y `REQUEST_STATUSES` son la fuente de verdad; si se añade un departamento hay que actualizar: `DepartmentKey`, datos mock, `DEPARTMENT_PRESENTATION`, diccionarios (nombres, estados completados, acciones), `ALL_STAFF_AUDIENCES`, seed y tests manuales.
- Las claves de diccionario son planas y con puntos (`guest.review.title`). `pt-BR.ts` es la fuente de tipos; `es.ts` y `en.ts` deben satisfacer `Record<TranslationKey, string>`.
- Si se añade texto visible, se añade a los tres diccionarios a la vez; `pnpm typecheck` detecta faltantes.
- Los textos de dominio (`LocalizedText`) requieren los tres locales.

### Mocks y persistencia

- Cualquier cambio de forma en `localStorage["hotel-requests:demo:v1"]` debe incrementar `STORAGE_VERSION` y actualizar `isPersistedState`; los datos de una versión anterior se descartan y se reemplazan por el seed.
- Las reglas de negocio nuevas (p. ej. cancelación) van en `DemoStore` y en validaciones/dominio, no en componentes.
- No añadir dependencias externas, backend ni secretos en esta ficha sin revisar alcance.

### Scripts

| Comando | Uso |
| --- | --- |
| `pnpm dev` | Desarrollo con Turbopack en `http://localhost:3000` |
| `pnpm build` | Build de producción (debe pasar antes de entregar) |
| `pnpm start` | Sirve el build (acepta `--port`) |
| `pnpm typecheck` | `tsc --noEmit` |
| `pnpm lint` | ESLint (flat config) |

No hay script de tests dentro del repositorio en esta ficha; ver [VALIDATION.md](../VALIDATION.md).
