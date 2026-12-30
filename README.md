# Hotel Requests · Fichas 01 y 02

**Fundación técnica, prototipo visual y primera capa de datos multi-tenant** de un SaaS para solicitudes de huéspedes en hoteles.

- **Ficha 01**: base arquitectónica y tres experiencias navegables (huésped, departamento, recepción) con **datos mock locales** y persistencia del navegador. La app **no** está conectada a ningún backend, no tiene autenticación real ni envío de notificaciones, y sigue funcionando sin Supabase.
- **Ficha 02**: primer modelo de datos relacional completo en **PostgreSQL/Supabase local** (`supabase/migrations/`): 12 tablas multi-tenant con constraints, FKs compuestas, triggers, índices, vistas, funciones de resolución, RLS restrictiva (0 políticas), seed de desarrollo idempotente y 191 pruebas pgTAP. **No hay proyecto remoto ni producción tocada, y el prototipo aún no consume esta base.**

![Landing pública de Hotel Requests](docs/screenshots/01-landing-desktop.png)

## Índice

- [Qué incluye](#qué-incluye)
- [Stack y versiones](#stack-y-versiones)
- [Puesta en marcha](#puesta-en-marcha)
- [Rutas](#rutas)
- [Recorrido de demostración](#recorrido-de-demostración)
- [Datos mock y persistencia local](#datos-mock-y-persistencia-local)
- [Internacionalización](#internacionalización)
- [PWA](#pwa)
- [Base de datos local (Ficha 02)](#base-de-datos-local-ficha-02)
- [Estructura del proyecto](#estructura-del-proyecto)
- [Documentación](#documentación)
- [Capturas](#capturas)
- [Validación](#validación)
- [Fuera de alcance y pendientes](#fuera-de-alcance-y-pendientes)

## Qué incluye

- **Landing pública** (`/`) con acceso a las tres experiencias.
- **Experiencia de huésped** (`/demo/guest`, mobile-first): identificación del hotel demo, habitación 304, selección de departamento (Governança, Manutenção y Serviço de Quarto), selección de artículos con cantidades, nota opcional, prioridad urgente, envío y seguimiento por etapas.
- **Panel departamental** (`/demo/department`): tablero kanban por estado (Pendientes → En preparación → A camino → Concluídas) para los tres departamentos, con avance de estado, prioridad, ítems, nota del huésped y contador de solicitudes activas/concluidas.
- **Panel de recepción** (`/demo/reception`): indicadores globales (total, pendientes, urgentes activas, concluidas), distribución por departamento y estado, y listado general con filtros por departamento, habitación y estado.
- **Centro de notificaciones** local (campana en los paneles de staff): nuevas solicitudes, cambios de estado y avisos generales del hotel, con lectura/no lectura, filtro y "marcar todas como leídas". Sin Web Push ni Realtime.
- **Tres idiomas**: pt-BR (por defecto), es y en, con selector persistente y sin texto visible hardcodeado en componentes.
- **Modelo de dominio tipado** (TypeScript estricto) con repositorios que abstraen los mocks de la UI, validación con Zod y mutaciones en sesión.
- **Datos demo restablecibles** desde la barra superior, con persistencia local solo como comodidad de demo.
- **PWA básica**: manifest, iconos y metadatos (sin service worker ni Web Push).
- **Capa de datos local (Ficha 02)**: migraciones SQL en `supabase/migrations/` para organizaciones, propiedades, pisos, habitaciones, departamentos, configuración heredable y catálogos base; triggers, constraints e índices; RLS restrictiva sin acceso de usuarios todavía; seed de desarrollo idempotente; pruebas pgTAP (191 aserciones).
- **Documentación** de arquitectura, multi-tenancy, modelo de datos/ERD, relaciones, migraciones, estructura, decisiones y principios de seguridad.

## Stack y versiones

Versiones instaladas (ver `pnpm-lock.yaml` para el árbol completo):

| Área | Paquete / herramienta | Versión |
| --- | --- | --- |
| Framework | Next.js (App Router, Turbopack, Cache Components, Partial Prefetching) | 16.5.3 |
| UI | React / React DOM | 19.3.1 |
| Lenguaje | TypeScript (`strict`, `noUncheckedIndexedAccess`, `noImplicitOverride`) | 5.9.3 |
| Estilos | Tailwind CSS + `@tailwindcss/turbopack` | 4.3.3 |
| Componentes base | Radix UI (`dialog`, `dropdown-menu`, `label`, `select`, `slot`) envueltos al estilo shadcn/ui | ver `package.json` |
| Iconos | lucide-react | 1.96.0 |
| Animación | framer-motion | 15.0.3 |
| Validación | zod | 4.6.7 |
| Utilidades CSS | clsx, tailwind-merge, class-variance-authority | 2.1.1 / 3.7.3 / 0.7.1 |
| Lint | ESLint + `eslint-config-next` | 10.17.0 / 16.5.3 |
| Gestor | pnpm | 8.15.1 |
| Entorno probado | Node.js | v24.22.2 (`engines: >=20.9.0`) |
| Base de datos local (Ficha 02) | PostgreSQL (contenedor Supabase) | 17.12 |
| Herramienta local (Ficha 02) | Supabase CLI / Docker | 3.5.0 / 28.0.1 |
| Pruebas SQL (Ficha 02) | pgTAP vía `supabase test db` (pg_prove) | extensión de Supabase / 3.36 |

> **Nota sobre peers**: `eslint-config-next@16.5.3` arrastra plugins que declaran peer `eslint <= 9`, mientras el proyecto usa ESLint 10 (valor por defecto de `create-next-app`). `pnpm install` muestra advertencias informativas; `pnpm lint` funciona sin errores. Ver [DECISIONS.md](docs/architecture/DECISIONS.md#adr-014-versionado-e-instalación).

## Puesta en marcha

Requisitos: Node.js ≥ 20.9 y pnpm 8.x (el proyecto fija `packageManager: pnpm@8.15.1`).

```bash
pnpm install          # instala dependencias (usar el lockfile)
pnpm dev              # servidor de desarrollo en http://localhost:3000
```

Otros scripts:

```bash
pnpm typecheck        # tsc --noEmit
pnpm lint             # eslint (flat config)
pnpm build            # build de producción
pnpm start            # sirve el build (por defecto puerto 3000)
```

No se requiere ninguna variable de entorno: ni para la app ni para la base local. `.env.example` lo documenta; no hay claves, tokens ni credenciales en el repositorio.

### Base de datos local (opcional, Ficha 02)

La app **no** se conecta a la base; estos comandos solo aplican el esquema y ejecutan sus pruebas en local (requieren Supabase CLI 3.5.0 y Docker). No hay proyecto remoto ni `supabase link`.

```bash
# Arranca solo PostgreSQL local (sin Auth/Studio/API); 127.0.0.1:54322
supabase start -x gotrue,realtime,storage-api,imgproxy,kong,mailpit,postgrest,postgres-meta,studio,edge-runtime,logflare,vector,supavisor

supabase db reset              # recrea la base, aplica las 7 migraciones y ejecuta supabase/seed.sql
supabase db lint               # "No schema errors found"
supabase test db               # 5 archivos pgTAP, 191 aserciones (ver incidencia de Docker Desktop en macOS)
```

El seed local crea *Hotel Requests Demo* / *Hotel Curitiba Demo* (pisos 1–3, habitaciones 101–303, departamentos `governance`, `maintenance`, `room_service`) y es solo de desarrollo. Guía completa, incidencia de montaje de Docker Desktop en macOS y workaround: [docs/database/MIGRATIONS.md](docs/database/MIGRATIONS.md).

## Rutas

| Ruta | Experiencia | Descripción |
| --- | --- | --- |
| `/` | Pública | Landing con propuesta de valor, acceso a las tres experiencias y pilares técnicos. |
| `/demo/guest` | Huésped | Flujo móvil de solicitud y lista "Minhas solicitações" de la habitación demo. |
| `/demo/department` | Departamento | Tablero operativo con pestañas por departamento y avance de estados. |
| `/demo/reception` | Recepción | Visión global, distribución por departamento y listado filtrable. |
| `/manifest.webmanifest` | PWA | Manifest generado por `src/app/manifest.ts`. |

La navegación entre las tres experiencias está siempre disponible en la barra superior de demo, junto con el indicador discreto **DEMO**, el selector de idioma, la campana de notificaciones (solo staff) y el botón de restablecer datos.

> Las rutas `/demo/*` **no son un control de seguridad**: cualquiera puede navegar entre paneles y departamentos. Ver [SECURITY_PRINCIPLES.md](docs/security/SECURITY_PRINCIPLES.md).

## Recorrido de demostración

1. Abre `/` y entra como huésped (o ve directo a `/demo/guest`).
2. En el móvil, elige **Governança**, agrega ítems y cantidades, añade una nota y marca la solicitud como urgente. Envía: recibirás un protocolo (p. ej. `SR-1053`).
3. Ve a **Departamento** desde la barra de demo. La nueva solicitud aparece en *Pendientes* con prioridad urgente. Avanza su estado con el botón de cada tarjeta: *Iniciar preparação → Marcar a caminho → Marcar como entregue*.
4. Observa la campana: cada evento genera una notificación no leída para recepción y para el departamento. Ábrela para leer, filtrar o marcar todas como leídas.
5. Ve a **Recepción**: los indicadores y la distribución se actualizan y la solicitud aparece en el listado. Filtra por departamento, habitación y/o estado; usa *Limpar filtros* para volver a la lista completa.
6. Vuelve a **Huésped**: la solicitud muestra su nuevo estado y la barra de progreso completa.
7. Cambia el idioma (PT / ES / EN) desde el selector de la barra superior: toda la interfaz se traduce y la preferencia persiste al recargar.
8. Pulsa el botón de **restablecer datos demo** (icono circular en la barra superior): confirma y los datos vuelven al estado inicial (`SR-1041`–`SR-1052` y 12 notificaciones).

## Datos mock y persistencia local

- **Hotel demo**: *Aurora Boutique Hotel* (organización *Grupo Aurora Hotéis*, `org-grupo-aurora` / `prop-aurora-rio`).
- **Habitaciones**: 108, 201, 210, 304 (habitación demo de la experiencia huésped, *Suíte Aurora*), 305 y 412.
- **Departamentos**: `housekeeping` (Governança), `maintenance` (Manutenção) y `room_service` (Serviço de Quarto).
- **Usuarios demo**: un huésped y un responsable por panel/departamento (solo dan contexto visual; no autentican).
- **Seed**: 12 solicitudes `SR-1041`–`SR-1052` (4 por departamento, una por estado en cada uno) y 12 notificaciones (nuevas, cambios de estado y 3 avisos generales). Las fechas se generan relativas a la hora de la primera carga para que la actividad reciente siempre parezca actual; las nuevas solicitudes empiezan en `SR-1053`.

**Persistencia**: las solicitudes y notificaciones creadas o modificadas se guardan en `localStorage` bajo la clave `hotel-requests:demo:v1` (`version: 1`), y el idioma bajo `hotel-requests:locale`. Al recargar, el estado se restaura desde el navegador.

> Esto es **solo una comodidad de demostración**: es persistencia del navegador, no una persistencia real. No hay servidor, base de datos ni sincronización entre dispositivos o navegadores. Los datos son ficticios y pueden perderse al limpiar el almacenamiento del navegador o al usar otro perfil. Restablecer datos demo regenera el seed y sobrescribe lo guardado.

## Internacionalización

- Idioma por defecto: **pt-BR**; idiomas soportados: **es** y **en**.
- Diccionarios planos y tipados en `src/lib/i18n/dictionaries/`: `pt-BR.ts` define las claves (`TranslationKey`) y `es.ts` / `en.ts` se tipan como `Record<TranslationKey, string>`, de modo que una clave faltante o sobrante rompe `tsc`.
- El texto de dominio (nombres/descripciones de departamentos, artículos, habitaciones, hotel) vive como `LocalizedText = Record<Locale, string>` en los mocks.
- Las notificaciones guardan una **carga semántica** (no texto traducido) y componen su título/cuerpo en la UI según el idioma activo.
- El locale se aplica tras la hidratación (el HTML inicial siempre es pt-BR) y se sincroniza entre pestañas mediante el evento `storage`.

Detalles en [DECISIONS.md (ADR-005)](docs/architecture/DECISIONS.md#adr-005-i18n-propia-tipada-sin-librería-externa) y [OVERVIEW.md](docs/architecture/OVERVIEW.md#internacionalización).

## PWA

- `src/app/manifest.ts` expone `/manifest.webmanifest` con `start_url: /demo/guest`, iconos 192/512/maskable, colores y modo `standalone`.
- Iconos en `public/icons/` y `public/favicon.ico`; metadatos `appleWebApp` y `themeColor` en `src/app/layout.tsx`.
- **No** hay service worker, caché offline ni Web Push (VAPID) en esta ficha. Ver [DECISIONS.md (ADR-008)](docs/architecture/DECISIONS.md#adr-008-pwa-instalable-sin-service-worker-ni-web-push) y [docs/notifications/NOTIFICATIONS.md](docs/notifications/NOTIFICATIONS.md).

## Base de datos local (Ficha 02)

Modelo relacional multi-tenant en PostgreSQL 17 (Supabase local), **sin conexión con la app todavía**. Vive en `supabase/` y se documenta en `docs/database/`:

| Pieza | Contenido |
| --- | --- |
| `organizations` → `properties` | Tenant raíz y hoteles; `slug` de propiedad único por organización; timezone/locales heredables (`NULL` = heredar) |
| `floors` / `rooms` | Pisos con numeración libre por hotel; habitaciones con `room_number` único por propiedad, piso opcional de la misma propiedad (`floor_id`), estado `active`/`inactive` y `metadata` acotada. Sin `stays` todavía |
| `departments` / `property_departments` | Catálogo global con claves estables e inmutables (`governance`, `maintenance`, `room_service`, extensible) y habilitación/nombre/orden independientes por propiedad |
| `setting_definitions` / `organization_settings` / `property_settings` | Configuración con precedencia **propiedad > organización > default del sistema**; los valores de organización no se copian a las propiedades |
| `catalogs` / `articles` / `catalog_articles` | Estructura base (funcionalidad completa en Ficha 05): artículos compartidos por organización o propios de una propiedad, catálogo plantilla/local y overrides locales por ítem; el artículo compartido no se duplica ni se modifica desde una propiedad |
| Vistas y funciones | `property_effective_config`, `property_effective_settings`, `property_departments_effective`; `resolve_property_by_slugs()`, `get_effective_setting()`, `resolve_property_catalog()` |
| Seguridad | RLS habilitada en las 12 tablas con **0 políticas**; sin privilegios para `anon`/`authenticated`/`PUBLIC`; solo `service_role` (servidor) tiene acceso; vistas `security_invoker` y funciones `SECURITY INVOKER` con `search_path = ''` |
| Seed local | `supabase/seed.sql`: **Hotel Requests Demo** (slug `hotel-requests-demo`) / **Hotel Curitiba Demo** (slug `curitiba`, `CWB01`), 3 pisos, 9 habitaciones (`101`–`303`), 3 departamentos y 3 `property_departments`, 2 definiciones de settings. Idempotente; **no usar en producción** |
| Pruebas | `supabase/tests/database/`: 5 archivos pgTAP, **191 aserciones** (esquema/constraints/borrado, herencia, catálogos, RLS/privilegios, seed) |

Documentos clave:

- [docs/database/SCHEMA.md](docs/database/SCHEMA.md) — ERD Mermaid, tablas, columnas, constraints, índices, límites JSONB, triggers, vistas, funciones y reglas de borrado.
- [docs/database/RELATIONSHIPS.md](docs/database/RELATIONSHIPS.md) — jerarquía, FKs compuestas, cardinalidades, URL por slugs, herencia/precedencia, matriz de borrado e invariantes.
- [docs/database/MIGRATIONS.md](docs/database/MIGRATIONS.md) — archivos de migración, comandos locales, seed idempotente, tests pgTAP, incidencia de Docker Desktop en macOS y checklist para nuevas migraciones.
- [docs/architecture/MULTI_TENANCY.md](docs/architecture/MULTI_TENANCY.md) — modelo implementado, comparación mock↔base de datos y diseño de RLS/roles para la Ficha 03.

> **Prototipo vs base**: la UI mantiene *Aurora Boutique Hotel* y la clave mock `housekeeping`; la base usa *Hotel Curitiba Demo* y `governance`. Son dos conjuntos independientes que conviven sin conexión en esta ficha. El mapeo completo está en [MULTI_TENANCY.md](docs/architecture/MULTI_TENANCY.md#relación-con-el-prototipo-mock-vs-base-de-datos).

## Estructura del proyecto

```text
src/
├─ app/                 Rutas App Router, layouts por grupo y manifest PWA
├─ components/
│  ├─ public/           Landing (header, footer, hero, tarjetas)
│  ├─ guest/            Experiencia huésped y lista de solicitudes
│  ├─ department/       Tablero departamental
│  ├─ reception/        Panel de recepción
│  ├─ notifications/    Centro de notificaciones
│  ├─ demo/             Marco de demo (barra, reset, contexto de departamento)
│  ├─ shared/           Providers y componentes reutilizables
│  └─ ui/               Primitivos shadcn-style sobre Radix
├─ modules/             Dominio tipado por entidad (types, hooks, helpers)
├─ mocks/               Datos demo, store con reglas y repositorios mock
├─ lib/                 i18n, repositorios (contratos/provider/errores), validaciones, utils
├─ config/              Presentación de departamentos/estados y configuración del sitio
├─ hooks/               Hooks transversales (reloj reactivo)
├─ styles/              Tokens de diseño y keyframes
└─ types/               Tipos compartidos (LocalizedText)

supabase/               Capa de datos local de la Ficha 02 (no conectada a src/)
├─ config.jsonc         Configuración local de Supabase CLI (sin proyecto remoto)
├─ seed.sql             Seed de desarrollo idempotente (Hotel Requests Demo / Hotel Curitiba Demo)
├─ migrations/          7 migraciones SQL versionadas
└─ tests/database/      5 archivos pgTAP (191 aserciones)
```

Árbol comentado completo en [PROJECT_STRUCTURE.md](docs/architecture/PROJECT_STRUCTURE.md).

## Documentación

| Documento | Contenido |
| --- | --- |
| [docs/architecture/OVERVIEW.md](docs/architecture/OVERVIEW.md) | Visión de arquitectura, capas, flujo de datos, estado, renderizado, capa de datos e integración futura. |
| [docs/architecture/MULTI_TENANCY.md](docs/architecture/MULTI_TENANCY.md) | Modelo multi-tenant implementado, comparación mock↔base de datos, herencia de catálogos y diseño de RLS/roles para la Ficha 03. |
| [docs/database/SCHEMA.md](docs/database/SCHEMA.md) | ERD, tablas, columnas, constraints, índices, triggers, vistas, funciones y límites JSONB. |
| [docs/database/RELATIONSHIPS.md](docs/database/RELATIONSHIPS.md) | Relaciones, FKs compuestas, cardinalidades, herencia/precedencia, borrado e invariantes. |
| [docs/database/MIGRATIONS.md](docs/database/MIGRATIONS.md) | Entorno local, migraciones, seed, pgTAP, incidencia de Docker Desktop y checklist para nuevas migraciones. |
| [docs/architecture/PROJECT_STRUCTURE.md](docs/architecture/PROJECT_STRUCTURE.md) | Árbol de carpetas y convenciones para extender el código. |
| [docs/architecture/DECISIONS.md](docs/architecture/DECISIONS.md) | Registro de decisiones (ADRs 001–021) y preguntas abiertas. |
| [docs/security/SECURITY_PRINCIPLES.md](docs/security/SECURITY_PRINCIPLES.md) | Principios, controles de la demo y de la capa de datos local, y checklist para la integración real. |
| [docs/notifications/NOTIFICATIONS.md](docs/notifications/NOTIFICATIONS.md) | Modelo de notificaciones local y plan futuro de Web Push. |
| [docs/design/DESIGN_SYSTEM.md](docs/design/DESIGN_SYSTEM.md) | Dirección visual, tokens, tipografía, componentes y movimiento. |
| [docs/VALIDATION.md](docs/VALIDATION.md) | Comandos ejecutados, resultados, matriz de escenarios y revisión de secretos. |
| [docs/screenshots/README.md](docs/screenshots/README.md) | Galería de capturas de las pantallas principales. |

## Capturas

| | |
| --- | --- |
| ![Huésped · departamento](docs/screenshots/03-guest-departments-mobile.png) | ![Huésped · revisión](docs/screenshots/05-guest-review-mobile.png) |
| ![Panel departamental](docs/screenshots/08-department-on-the-way-desktop.png) | ![Recepción](docs/screenshots/13-reception-overview-desktop.png) |
| ![Notificaciones](docs/screenshots/12-notifications-desktop.png) | ![Recepción en español](docs/screenshots/17-reception-es-desktop.png) |

Galería completa (21 capturas, escritorio y móvil, 3 idiomas) en [docs/screenshots/README.md](docs/screenshots/README.md).

## Validación

Resumen de la validación ejecutada el 2026-12-29 sobre la rama `dev` (detalle en [docs/VALIDATION.md](docs/VALIDATION.md)):

**Ficha 01 — app y prototipo**

- `pnpm install --frozen-lockfile`: correcto (solo advertencias de peers de ESLint, ver arriba).
- `pnpm typecheck`: sin errores.
- `pnpm lint`: sin errores ni advertencias.
- `pnpm build`: build de producción correcto (Next 16.5.3; rutas `/`, `/demo/guest`, `/demo/department`, `/demo/reception` y `/manifest.webmanifest`); comprobación HTTP posterior: 200 en las rutas de la app y el manifest, 404 en ruta inexistente.
- Pruebas E2E con Playwright (Chromium, harness temporal fuera del repo) ejecutadas en la Ficha 01 sobre el build de producción: 13 escenarios en verde, cero errores de consola.
- Revisión de secretos/entorno: sin `.env`, sin credenciales, sin `service_role` en la app, sin llamadas a servicios externos en runtime.

**Ficha 02 — base de datos local**

- `supabase db reset`: aplica las 7 migraciones y `supabase/seed.sql` sin errores.
- `supabase db lint`: `No schema errors found`.
- `supabase test db` (con workaround de montaje de Docker Desktop en macOS): **5 archivos, 191 aserciones pgTAP, Result: PASS**.
- Seed idempotente: ejecutado dos veces mantiene los conteos (organizations=1, properties=1, floors=3, rooms=9, departments=3, property_departments=3, setting_definitions=2).
- Revisión de privilegios/RLS: 12 tablas con RLS y 0 políticas; 0 privilegios de tabla/función para `anon`/`authenticated`/`PUBLIC` en `public`; solo `service_role` con acceso; privilegios por defecto de `postgres` en `public` revocados para `anon`/`authenticated`.
- La app no se modificó en la Ficha 02 y `pnpm typecheck`/`lint`/`build` siguen pasando.

## Fuera de alcance y pendientes

**Fuera de alcance de las Fichas 01 y 02** (por diseño): backend real conectado a la app, proyecto Supabase remoto o producción, autenticación real, membresías/roles, políticas RLS de acceso, `stays`, check-in/check-out, NFC, códigos de acceso, solicitudes/notificaciones en base de datos, Web Push/VAPID, Realtime, proveedores externos, notificaciones reales, secretos o credenciales, y cualquier funcionalidad de fichas posteriores (la Ficha 03 no se ha iniciado).

**Limitaciones conocidas**

- La app no está conectada a PostgreSQL; sigue usando mocks y `localStorage`. El esquema SQL y el seed local no alimentan la UI.
- Una sola organización/propiedad/hotel demo hardcodeada en el prototipo; no hay UI de configuración de propiedades, departamentos o catálogos.
- Los catálogos y datos de referencia mock son estáticos; solo solicitudes y notificaciones mutan en sesión.
- La persistencia de la app es exclusivamente del navegador y no se sincroniza entre pestañas (salvo el idioma) ni dispositivos.
- El personal de recepción no puede cambiar estados desde su panel (solo visualiza y filtra); el cambio de estado vive en el panel departamental.
- El acceso a los paneles no está restringido por rol ni autenticación.
- Metadatos de página (`<title>`) en pt-BR; el contenido visible sí se traduce.
- Sin suite E2E versionada; la validación E2E de la Ficha 01 se ejecutó con un harness temporal. Los tests pgTAP de la Ficha 02 sí están versionados en `supabase/tests/database/`.
- La RLS de la Ficha 02 no permite acceso a usuarios finales (0 políticas por diseño); las políticas y roles llegan en la Ficha 03.
- En macOS con Docker Desktop bajo `~/Documents`, `supabase test db` puede requerir el workaround documentado en [MIGRATIONS.md](docs/database/MIGRATIONS.md) por una restricción de montaje de carpetas de Docker.

**Preguntas abiertas para revisión** (detalle en [DECISIONS.md](docs/architecture/DECISIONS.md#preguntas-abiertas-para-revisión)):

1. ¿Se confirma `room_service` (Serviço de Quarto) como tercer departamento operativo?
2. ¿Debe recepción poder avanzar estados o solo el departamento responsable?
3. ¿La sesión de huésped futura será por enlace/QR por habitación, código corto de estadía o login ligero?
4. ¿Los avisos generales del hotel se gestionarán por propiedad o por organización?
5. ¿Se mantiene la transición lineal de estados o se permiten saltos/retrocesos con rol supervisor?
6. ¿Se confirman `memberships` y una tabla de `platform_owners` fuera de los tenants para la Ficha 03?
7. ¿Se mantiene `governance` en SQL y se mapea `housekeeping` del mock, o se alinea el mock al conectar?
8. ¿Qué estrategia de contenido multiidioma se usará en base de datos (`LocalizedText` mock ↔ `text` por fila)?
9. ¿Cómo se promueven los datos de referencia (`departments` base, `setting_definitions`) a producción y se purga una organización suspendida?
10. ¿Cuándo y con qué alcance se sustituyen los mocks por Supabase?

---

Fichas 01 y 02 · Fundación, arquitectura, prototipo visual (mock) y capa de datos PostgreSQL/Supabase local. Sin backend conectado ni proyecto remoto.
