# Estructura del proyecto

Árbol comentado del repositorio en las Fichas 01–05 y convenciones para extenderlo. La demo Next.js de las Fichas 01/04 sigue aislada de Supabase; la capa de datos y seguridad vive en `supabase/` y en módulos de `src/lib/` más `src/proxy.ts`; la Ficha 05 añade el módulo `src/modules/catalogs/admin-*`, el panel de staff en `src/app/{login,app}`, `src/components/{staff,catalogs}` y el primitivo `src/components/ui/input.tsx`.

## Base de datos (`supabase/`)

```text
supabase/
├─ config.jsonc               Configuración local de Supabase CLI (project_id hotel_request; sin proyecto remoto)
│                             y Auth local F03 (confirmación email, password, refresh rotation, anon off, redirects)
├─ .gitignore                 Ignora .branches, .temp y archivos .env locales
├─ seed.sql                   Seed solo de desarrollo (idempotente): hotel demo, departamentos, usuarios Auth + roles,
│                             6 catálogos, 29 artículos, 8 categorías, variantes/complementos, histórico y overrides
├─ migrations/
│  ├─ 20261229100000_app_schema_and_helpers.sql
│  ├─ 20261229100100_organizations_and_properties.sql
│  ├─ 20261229100200_settings_inheritance.sql
│  ├─ 20261229100300_departments_and_property_departments.sql
│  ├─ 20261229100400_floors_and_rooms.sql
│  ├─ 20261229100500_catalogs_and_articles.sql
│  ├─ 20261229100600_rls_and_grants.sql
│  ├─ 20261230100000_security_model_and_audit.sql
│  ├─ 20261230100100_authorization_functions_and_rpcs.sql
│  ├─ 20261230100200_rls_policies_and_grants.sql
│  ├─ 20261231100000_catalog_domain_extensions.sql     F05: dominio extendido, categorías, opciones, histórico, resolvers
│  ├─ 20261231100100_catalog_rpcs_rls_and_grants.sql   F05: helpers, RPCs, RLS/grants y bucket/políticas Storage
│  └─ 20261231100200_catalog_admin_resolvers_and_actions.sql  F05: resolvers admin, activar/ordenar
└─ tests/database/
   ├─ 01_schema_and_constraints.sql      (51 aserciones)
   ├─ 02_settings_inheritance.sql        (39)
   ├─ 03_catalogs_and_articles.sql       (60)
   ├─ 04_rls_and_privileges.sql          (29; actualizado F05)
   ├─ 05_seed_verification.sql           (18; actualizado F05)
   ├─ 06_security_model_and_privileges.sql (60; actualizado F05)
   ├─ 07_rbac_rpcs_escalation_and_disabled.sql (137)
   ├─ 08_rls_tenant_isolation.sql        (199)
   └─ 09_catalog_system.sql              (98; nuevo F05)
```

Total: **13 migraciones** (7 de F02 intactas + 3 de F03 intactas + 3 de F05) y **9 archivos pgTAP con 691 aserciones**. `supabase/.temp/` y `supabase/.branches/` las genera la CLI y están ignoradas por git. No hay proyecto remoto enlazado ni claves en `supabase/`. El seed sí crea usuarios Auth locales (`gestor@`, `operacoes@`, `governanca@`, `manutencao@`, `roomservice@`, `operador@hotel-requests.local`, contraseña `HotelRequests#2026`) con sus perfiles, membresías y roles, además de catálogos/artículos demo; las columnas de token de `auth.users` se fuerzan a `''` (no `NULL`) para que GoTrue local permita el login.

## Raíz

```text
hotel_request/
├─ AGENTS.md                  Reglas de agente generadas por `next dev` (Next 16.5.3); se versiona
├─ README.md                  Guía principal: stack, puesta en marcha, rutas, demo, panel, base y validación
├─ next.config.ts             cacheComponents, partialPrefetching, loader de Tailwind en Turbopack
├─ package.json               Scripts y dependencias (pnpm 8.15.1, Node >=20.9); incluye `pnpm test`
├─ pnpm-lock.yaml             Lockfile de dependencias
├─ tsconfig.json              TS estricto + alias `@/*` → `src/*`
├─ eslint.config.mjs          ESLint 10 flat config con eslint-config-next
├─ components.json            Metadatos de componentes estilo shadcn/ui
├─ .env.example               Plantilla comentada: demo/build sin variables; públicas de Supabase para /login y /app (F05)
├─ .gitattributes / .gitignore (.env y .env*.local ignorados; .env.local no se versiona)
├─ public/
│  ├─ favicon.ico             Favicon 48×48
│  ├─ icons/                  Iconos PWA 192, 512, maskable y apple-touch
│  └─ images/                 Ilustración SVG de la landing (arcos de Aurora)
├─ supabase/                  Capa de datos y seguridad local de F02/F03/F05 (ver arriba)
├─ tests/
│  └─ unit/catalog-admin.test.mjs  15 tests unitarios de `admin-logic` (Node test runner)
├─ docs/                      Documentación (ver abajo)
└─ src/                       Código fuente
```

## `src/`

```text
src/
├─ proxy.ts                   Proxy Next 16: protege solo /app y /app/* (Auth + perfil activo, fail-closed a /login)
├─ app/
│  ├─ layout.tsx              Root layout: fuentes (Fraunces + Manrope), metadata PWA, lang, Suspense + AppProviders
│  ├─ globals.css             Tailwind 4 (@theme inline), base, utilidades bg-aurora-wash, bg-grain, scrollbar-subtle, no-scrollbar
│  ├─ manifest.ts             /manifest.webmanifest (start_url /demo/guest, iconos, standalone)
│  ├─ (public)/
│  │  ├─ layout.tsx           Header + footer del sitio público (enlaces de acceso de staff a /login)
│  │  └─ page.tsx             Ruta `/` (landing)
│  ├─ (guest)/
│  │  ├─ layout.tsx           DemoShell (barra DEMO sin campana)
│  │  └─ demo/guest/page.tsx  Ruta `/demo/guest`
│  ├─ (staff)/
│  │  ├─ layout.tsx           DemoShell (barra DEMO con campana)
│  │  ├─ demo/department/page.tsx  Ruta `/demo/department`
│  │  └─ demo/reception/page.tsx   Ruta `/demo/reception`
│  ├─ login/page.tsx          F05: `/login` (formulario de staff + selector de idioma)
│  └─ app/
│     ├─ layout.tsx           F05: shell del panel staff (`/app` y subrutas; protegido por `src/proxy.ts`)
│     ├─ page.tsx             F05: `/app` resumen de staff (perfil, roles, propiedades, departamentos autorizados)
│     └─ catalogs/page.tsx    F05: `/app/catalogs` administración de catálogos por propiedad y departamento
├─ components/
│  ├─ public/                 landing-page, site-header, site-footer (enlaces a /login)
│  ├─ guest/
│  │  ├─ guest-experience.tsx Flujo por pasos: departamento → artículos → revisión → éxito (grid responsive F04)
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
│  ├─ staff/                  F05: login-form (login + cuentas demo solo en desarrollo), staff-app-shell, staff-overview
│  ├─ catalogs/               F05: catalog-admin-workspace (workspace, pestañas, filtros, badges, acciones),
│  │                          article-dialog, category-dialog, availability-dialog, option-groups-editor,
│  │                          image-field (subida/URL/preview), form-field
│  ├─ shared/
│  │  ├─ app-providers.tsx    Providers globales + inyección de repositorios mock
│  │  ├─ article-icon.tsx     F04: icono Lucide de artículo (mapa directo + fallback)
│  │  ├─ brand-mark.tsx       Marca gráfica
│  │  ├─ demo-pill.tsx        Insignia discreta DEMO
│  │  ├─ department-icon.tsx  Icono por departamento
│  │  ├─ language-selector.tsx Selector PT/ES/EN
│  │  ├─ priority-badge.tsx   Badge de prioridad
│  │  ├─ status-badge.tsx     Badge de estado
│  │  ├─ time-text.tsx        Tiempo relativo y fecha/hora localizada
│  │  └─ user-chip.tsx        Chip del usuario/función demo
│  └─ ui/                     Primitivos estilo shadcn/ui sobre Radix: badge, button, card, dialog, dropdown-menu,
│                             input (F05), label, select, sheet, textarea
├─ config/
│  ├─ site.ts                 Nombre, marca, colores, start_url y descripción
│  ├─ departments.ts          Presentación (icono, clases de color) por DepartmentKey
│  ├─ article-icons.ts        F04: 16 claves estables de artículo → icono Lucide + fallback
│  └─ status.ts               Clases de color por estado y prioridad
├─ hooks/
│  └─ use-now.ts              Reloj reactivo para tiempos relativos
├─ lib/
│  ├─ auth/                      F03: config, tipos, errores, sesión, supabase-browser/server, route-policy, use-staff-session
│  ├─ data/                      F03: types.ts (DTOs Zod) + security-queries.ts (consultas RLS)
│  ├─ authorization/             F03: types.ts, context.ts (loadAuthorizationContext), capabilities.ts (UX)
│  ├─ navigation/                F03: staff-navigation.ts (catálogo /app filtrado por capability)
│  ├─ i18n/
│  │  ├─ config.ts            Locales, labels, claves de localStorage
│  │  ├─ dictionaries/        pt-BR.ts (define TranslationKey), es.ts, en.ts, index.ts (incluye login.*, staff.*, catalogAdmin.*)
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
│  │  ├─ types.ts             Catalog, Article, ResolvedCatalog (mock)
│  │  ├─ resolve-catalog.ts   resolveEffectiveCatalog (herencia mock organización → propiedad)
│  │  ├─ hooks.ts             useEffectiveCatalog
│  │  ├─ admin-types.ts       F05: DTOs/tipos del panel (categorías, artículos, opciones, orígenes, formularios)
│  │  ├─ admin-logic.ts       F05: lógica pura y validadores (claves, dinero, límites, orden, imágenes, traducciones)
│  │  ├─ admin-repository.ts  F05: frontera Supabase admin (resolvers admin, RLS/RPCs, ensurePropertyCatalog, Storage)
│  │  └─ admin-error-messages.ts  F05: mapeo de errores a claves i18n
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
│     └─ hooks.ts             useNotifications(scope) (mock)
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
│  ├─ OVERVIEW.md             Capas, flujo de datos (demo y panel), contratos, renderizado, i18n, capa de datos/seguridad y camino a Supabase
│  ├─ MULTI_TENANCY.md        Modelo multi-tenant implementado, comparación mock↔BD, seguridad por ámbito (F03/F05)
│  ├─ PROJECT_STRUCTURE.md    Este documento
│  └─ DECISIONS.md            ADRs 001–0xx (F01–F05) y preguntas abiertas
├─ catalogs/
│  ├─ CATALOGS.md             F05: modelo de dominio, límites, resolvers, RPCs, panel, seed y pruebas
│  ├─ INHERITANCE.md          F05: ámbitos, herencia org → propiedad, orígenes, disponibilidad/histórico y contrato legado
│  └─ IMAGES.md               F05: bucket `catalog-images`, rutas, políticas, validación y flujo de subida
├─ database/
│  ├─ SCHEMA.md               ERD, tablas (negocio + seguridad + catálogos F05), columnas, constraints, índices, triggers, vistas y funciones
│  ├─ RELATIONSHIPS.md        Cardinalidades, FKs compuestas, herencia/precedencia, seguridad, borrado e invariantes
│  └─ MIGRATIONS.md           Entorno local, 13 migraciones, seed, pgTAP, incidencia Docker y checklist de migración
├─ security/
│  ├─ AUTHENTICATION.md       Supabase Auth local, UI /login y /app, utilidades, flujos, cookies/proxy, bootstrap platform_owner y huéspedes
│  ├─ ROLES_AND_PERMISSIONS.md Roles/alcances, diagrama relacional, matriz de permisos y RPCs, auditoría y cascadas
│  ├─ RLS_POLICIES.md         Helpers de autorización, privilegios, 75 políticas RLS + 4 Storage y casos límite
│  └─ SECURITY_PRINCIPLES.md  Alcance demo, controles F02–F05, riesgos, checklist de producción y secretos
├─ notifications/
│  └─ NOTIFICATIONS.md        Modelo local, ámbitos, límites y plan de Web Push
├─ design/
│  └─ DESIGN_SYSTEM.md        Tokens, tipografía, componentes, panel staff/catálogos, movimiento, accesibilidad
├─ screenshots/               38 capturas PNG + README.md con galería
└─ VALIDATION.md              Validación de Fichas 01–05: comandos, resultados, matriz E2E, pgTAP y secretos
```

## Convenciones

### Límites de módulo

- `components/**` **no importa** `@/mocks/*` ni `localStorage` directamente en la demo; consume hooks de `modules/*` o `useI18n`. La única excepción deliberada es `components/shared/app-providers.tsx`, que inyecta los repositorios.
- Las pantallas demo no importan datos mock; los hooks de módulo (`useServiceRequests`, `useNotifications`, `useHotel`, `useEffectiveCatalog`) son la única puerta.
- `modules/*/types.ts` no importa React. Los hooks viven en `hooks.ts` y llevan `"use client"`.
- La lógica pura (filtros, transiciones, resolución de catálogo, copy de notificaciones, `admin-logic.ts`) se separa de los hooks/componentes para poder probarla o reutilizarla en servidor.
- La demo (`app/(public)`, `app/(guest)`, `app/(staff)`, `components/{public,guest,department,reception,notifications,demo,shared}`) **no importa** `@supabase/*`, `src/lib/auth`, `src/lib/data`, `src/lib/authorization`, `src/lib/navigation` ni `src/modules/catalogs/admin-*`. El panel de staff (`app/login`, `app/app`, `components/staff`, `components/catalogs`) sí.

### Componentes

- Server Components por defecto; `"use client"` solo donde hay estado, efectos, eventos o APIs del navegador.
- Los primitivos de `components/ui/` son genéricos (sin dominio); los de `components/shared/` conocen dominio o marca.
- Los componentes usan utilidades Tailwind y tokens CSS (`var(--…)` o clases semánticas como `bg-card`, `text-muted-foreground`); no se usan colores hex sueltos salvo casos puntuales de la campana.
- Iconos: `lucide-react`, siempre `aria-hidden="true"` cuando son decorativos.
- Texto visible: siempre con `t("clave")` o `localize(texto, locale)`. No se añaden literales visibles en componentes. Los `aria-label` también se traducen.
- Los atributos `data-testid` existentes (`request-card-*`, `department-tab-*`, `reception-row-*`, etc.) se conservan para la validación E2E.

### Dominio e i18n

- `DEPARTMENT_KEYS` y `REQUEST_STATUSES` son la fuente de verdad; si se añade un departamento hay que actualizar: `DepartmentKey`, datos mock, `DEPARTMENT_PRESENTATION`, diccionarios (nombres, estados completados, acciones), `ALL_STAFF_AUDIENCES`, seed y tests manuales.
- Las claves de diccionario son planas y con puntos (`guest.review.title`, `catalogAdmin.origin.organization`). `pt-BR.ts` es la fuente de tipos; `es.ts` y `en.ts` deben satisfacer `Record<TranslationKey, string>`.
- Si se añade texto visible, se añade a los tres diccionarios a la vez; `pnpm typecheck` detecta faltantes.
- Los textos de dominio demo (`LocalizedText`) requieren los tres locales. En catálogos SQL, los textos multiidioma son mapas JSONB `*_translations` con claves `pt-BR`/`es`/`en`; `buildTranslationMap` y `resolveLocalized` centralizan construcción y fallback en `admin-logic.ts`.

### Mocks y persistencia

- Cualquier cambio de forma en `localStorage["hotel-requests:demo:v1"]` debe incrementar `STORAGE_VERSION` y actualizar `isPersistedState`; los datos de una versión anterior se descartan y se reemplazan por el seed.
- Las reglas de negocio nuevas (p. ej. cancelación) van en `DemoStore` y en validaciones/dominio, no en componentes.
- No añadir dependencias externas, backend ni secretos a la demo sin revisar alcance.

### Base de datos y seguridad (Fichas 02–05)

- Las tablas, constraints, índices, triggers y políticas RLS se definen **solo** en `supabase/migrations/`; no se modifican tablas a mano ni se editan migraciones ya aplicadas en un entorno compartido. Las F05 viven exclusivamente en `20261231100000`, `...100100` y `...100200`; F02/F03 quedaron intactas.
- Toda tabla multi-tenant nueva debe llevar `organization_id` y FK compuesta con la propiedad/entidad padre (`ON DELETE RESTRICT` por defecto), trigger de `updated_at` y trigger de inmutabilidad de columnas de alcance.
- Las funciones de negocio nuevas van en `public` con `SECURITY INVOKER` y `search_path = ''`; helpers/triggers en `app` (no expuesto). Helpers de autorización y RPCs sensibles son `SECURITY DEFINER` con `search_path = ''`, identidad desde `auth.uid()`, perfil activo/membresía/rol no revocado, y `EXECUTE` explícitamente acotado (revocar de `PUBLIC`/`anon`; en `app`, revocar siempre porque PostgreSQL concede `EXECUTE` a `PUBLIC` por defecto).
- `authenticated` no escribe directamente membresías, asignaciones ni auditoría: solo `SELECT`; las escrituras pasan por RPCs auditadas. Toda tabla nueva con RLS necesita políticas `SELECT`/`INSERT`/`UPDATE`/`DELETE` separadas, sin `USING (true)`, y pruebas de aislamiento con identidades simuladas (`set local role authenticated` + `request.jwt.claims`).
- **Catálogos F05**: categorías, grupos y opciones llevan `property_id` nullable + `scope` generado (`organization`/`property`), `key` estable e inmutable y triggers de coherencia con el artículo/catálogo. Los mapas `*_translations` se validan con `app.is_valid_i18n_map(jsonb, max_len)`; las imágenes se referencian por URL ≤500 sin `data:` y se suben al bucket público de lectura `catalog-images` (2 MiB, JPEG/PNG/WebP/AVIF) con rutas `org/{org}/property/{property|shared}/department/{dept_key}/{uuid}.{ext}` protegidas por `can_manage_catalog_image_path`. El histórico `catalog_availability_history` es append-only y solo lo escriben triggers `SECURITY DEFINER`. Los overrides de propiedad se escriben con RPCs (`save_catalog_article_customization`, `set_catalog_article_availability`, `set_catalog_article_active`, `set_catalog_article_sort_order`, `save_article_option_groups`) y nunca modifican la fila de la organización. Ver [CATALOGS.md](../catalogs/CATALOGS.md) e [INHERITANCE.md](../catalogs/INHERITANCE.md).
- `platform_owner` solo se concede/revoca con `platform_assign_owner`/`platform_revoke_owner` (`service_role`/`postgres`), nunca por la administración normal.
- Los tests SQL van en `supabase/tests/database/` en transacciones con `rollback` y `plan(N)`; ver [MIGRATIONS.md](../database/MIGRATIONS.md). Los tests unitarios puros van en `tests/unit/*.test.mjs` y se ejecutan con `pnpm test`.
- `supabase/seed.sql` es solo para desarrollo local; no se usa para datos de referencia de producción. En F05 crea usuarios Auth locales con contraseña conocida (`HotelRequests#2026`), roles demo y catálogos; las columnas `*_token` de `auth.users` se escriben como `''` y no `NULL` para permitir login con GoTrue local.
- La demo no importa nada de `supabase/`, `src/lib/auth`, `src/lib/data`, `src/lib/authorization`, `src/lib/navigation` ni `src/modules/catalogs/admin-*`; los cambios de F02–F05 no deben alterar las pantallas ni los mocks de la Ficha 01.
- `service_role` nunca va al navegador ni a `NEXT_PUBLIC_*`; `src/lib/auth/config.ts` rechaza una key pública con rol `service_role`.
- `/login`, `/app` y `/app/catalogs` existen desde F05. `/app*` sigue reservado y protegido por `src/proxy.ts` (solo autenticación/perfil activo, no autorización de negocio).

### Seguridad frontend y panel (Fichas 03 y 05)

- `src/lib/auth/` gestiona sesión, clientes y flujos; no debe importarse desde componentes demo ni desde providers globales.
- `src/lib/data/security-queries.ts` es la única puerta de consultas de seguridad (DTOs Zod, errores saneados); `src/lib/authorization/*` y `src/lib/navigation/*` son helpers puros de UX/navegación y nunca autorizan datos.
- `src/modules/catalogs/admin-repository.ts` es la única puerta del panel hacia PostgREST/RPCs/Storage; las componentes de catálogos no llaman a `supabase` directamente. Los errores se normalizan a `CatalogAdminError` y claves i18n.
- El proxy solo cubre `["/app", "/app/:path*"]`; no ampliar el matcher a `/demo/*` ni a rutas públicas. La redirección a `/login` lleva `error` y `next` saneado (solo rutas internas `/app...`).
- `/login` solo lista las cuentas demo cuando `NODE_ENV === "development"`.
- `.env.example` documenta variables públicas de Supabase para `/login` y `/app`; no crear `.env` versionado ni exponer secretos. El `.env.local` local está ignorado por git.

### Scripts

| Comando | Uso |
| --- | --- |
| `pnpm dev` | Desarrollo con Turbopack en `http://localhost:3000` |
| `pnpm build` | Build de producción (debe pasar antes de entregar) |
| `pnpm start` | Sirve el build (acepta `--port`) |
| `pnpm typecheck` | `tsc --noEmit` |
| `pnpm lint` | ESLint (flat config) |
| `pnpm test` | Tests unitarios (`node --test 'tests/unit/*.test.mjs'`; 15 tests F05) |
| `supabase start` | Stack local completo (DB, Auth, PostgREST, Storage, Studio…) para el panel F05 |
| `supabase db reset` | Recrea la base local, aplica las 13 migraciones y ejecuta el seed |
| `supabase test db` | Ejecuta los 9 archivos pgTAP / 691 aserciones (ver incidencia de montaje en macOS en [MIGRATIONS.md](../database/MIGRATIONS.md)) |
| `supabase db lint --schema app,public --fail-on warning` | Verifica errores de esquema/PL/pgSQL en los esquemas propios (omite `extensions`/pgTAP) |

No hay scripts de base de datos en `package.json`; se ejecutan con la CLI de Supabase (ver [MIGRATIONS.md](../database/MIGRATIONS.md)). No hay suite E2E versionada; las validaciones E2E de las Fichas 01, 04 y 05 se ejecutaron con harnesses temporales fuera del repositorio (ver [VALIDATION.md](../VALIDATION.md)).
