# Hotel Requests · Fichas 01, 02 y 03

**Fundación técnica, prototipo visual, capa de datos multi-tenant y seguridad (Auth + RBAC + RLS + auditoría)** de un SaaS para solicitudes de huéspedes en hoteles.

- **Ficha 01**: base arquitectónica y tres experiencias navegables (huésped, departamento, recepción) con **datos mock locales** y persistencia del navegador. La app **no** está conectada a ningún backend, no tiene autenticación real ni envío de notificaciones, y sigue funcionando sin Supabase.
- **Ficha 02**: modelo de datos relacional en **PostgreSQL/Supabase local** (`supabase/migrations/`): 12 tablas multi-tenant de negocio con constraints, FKs compuestas, triggers, índices, vistas y funciones de resolución, seed de desarrollo idempotente y pruebas pgTAP. **No hay proyecto remoto ni producción tocada, y el prototipo aún no consume esta base.**
- **Ficha 03**: **autenticación de staff con Supabase Auth** (utilidades email+contraseña, recuperación, sesión en cookies y proxy `/app`), **RBAC relacional** (`user_profiles`, `organization_memberships`, `property_memberships`, `role_assignments`), **funciones de autorización `SECURITY DEFINER`**, RPCs administrativas auditadas, **54 políticas RLS explícitas** sobre 17 tablas y **auditoría append-only**. Todo probado en local con identidades autenticadas simuladas. **No hay UI de login/panel ni autenticación de huéspedes todavía**, y la demo sigue independiente.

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
- [Base de datos local y seguridad (Fichas 02–03)](#base-de-datos-local-y-seguridad-fichas-0203)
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
- **Capa de datos local (Ficha 02)**: migraciones SQL en `supabase/migrations/` para organizaciones, propiedades, pisos, habitaciones, departamentos, configuración heredable y catálogos base; triggers, constraints e índices; seed de desarrollo idempotente; pruebas pgTAP.
- **Seguridad Ficha 03 (backend local + utilidades frontend)**: Supabase Auth para staff (email+contraseña, confirmación, recuperación, cierre y refresco), sesión en cookies con `@supabase/ssr`, proxy Next 16 que protege el prefijo reservado `/app` (fail-closed), perfiles/membresías/asignaciones múltiples de rol, `platform_owner` solo por procedimiento privilegiado, RPCs auditadas, 54 políticas RLS, auditoría inmutable, consultas/DTOs Zod bajo RLS, helpers de capability y navegación tipada. **Sin páginas `/login` ni `/app` todavía y sin conectar la demo.**
- **Documentación** de arquitectura, multi-tenancy, modelo de datos/ERD, relaciones, migraciones, decisiones, principios de seguridad, autenticación, roles/permisos y políticas RLS.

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
| Supabase Auth/SSR (Ficha 03) | `@supabase/supabase-js` / `@supabase/ssr` | 2.121.0 / 0.12.7 |
| Utilidades CSS | clsx, tailwind-merge, class-variance-authority | 2.1.1 / 3.7.3 / 0.7.1 |
| Lint | ESLint + `eslint-config-next` | 10.17.0 / 16.5.3 |
| Gestor | pnpm | 8.15.1 |
| Entorno probado | Node.js | v24.22.2 (`engines: >=20.9.0`) |
| Base de datos local (Fichas 02–03) | PostgreSQL (contenedor Supabase) | 17.12 |
| Herramienta local (Fichas 02–03) | Supabase CLI / Docker | 3.5.0 / 28.0.1 |
| Pruebas SQL (Fichas 02–03) | pgTAP vía `supabase test db` (pg_prove) | extensión de Supabase / 3.36 |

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

No se requiere ninguna variable de entorno: ni para la demo, ni para las rutas `/demo/*`, ni para `pnpm build`. `.env.example` documenta las dos variables públicas opcionales (`NEXT_PUBLIC_SUPABASE_URL` y `NEXT_PUBLIC_SUPABASE_ANON_KEY`) que usará el prefijo reservado `/app` cuando existan páginas de auth/panel. Sin ellas, `/app*` redirige fail-closed a `/login?error=auth_not_configured`; no hay `.env` versionado ni claves en el repositorio.

### Base de datos local (opcional, Fichas 02–03)

La demo **no** se conecta a la base; estos comandos solo aplican el esquema y ejecutan sus pruebas en local (requieren Supabase CLI 3.5.0 y Docker). No hay proyecto remoto ni `supabase link`.

```bash
# Arranca solo PostgreSQL local (sin Auth/Studio/API); 127.0.0.1:54322
supabase start -x gotrue,realtime,storage-api,imgproxy,kong,mailpit,postgrest,postgres-meta,studio,edge-runtime,logflare,vector,supavisor

supabase db reset              # recrea la base, aplica las 10 migraciones y ejecuta supabase/seed.sql
supabase db lint --schema app,public --fail-on warning   # "No schema errors found" (ignora funciones de pgTAP en extensions)
supabase test db               # 8 archivos pgTAP, 593 aserciones (ver incidencia de Docker Desktop en macOS)
```

El seed local crea *Hotel Requests Demo* / *Hotel Curitiba Demo* (pisos 1–3, habitaciones 101–303, departamentos `governance`, `maintenance`, `room_service`) y es solo de desarrollo. No crea usuarios de Auth ni membresías: el primer `platform_owner` se designa con el procedimiento privilegiado documentado en [AUTHENTICATION.md](docs/security/AUTHENTICATION.md#bootstrap-manual-privilegiado-primer-platform_owner). Guía completa, incidencia de montaje de Docker Desktop en macOS y workaround: [docs/database/MIGRATIONS.md](docs/database/MIGRATIONS.md).

## Rutas

| Ruta | Experiencia | Descripción |
| --- | --- | --- |
| `/` | Pública | Landing con propuesta de valor, acceso a las tres experiencias y pilares técnicos. |
| `/demo/guest` | Huésped | Flujo móvil de solicitud y lista "Minhas solicitações" de la habitación demo. |
| `/demo/department` | Departamento | Tablero operativo con pestañas por departamento y avance de estados. |
| `/demo/reception` | Recepción | Visión global, distribución por departamento y listado filtrable. |
| `/manifest.webmanifest` | PWA | Manifest generado por `src/app/manifest.ts`. |
| `/app` y `/app/*` | **Prefijo privado reservado (Ficha 03)** | Sin páginas implementadas todavía. `src/proxy.ts` protege el prefijo: sin sesión/configuración redirige fail-closed a `/login?error=...`. `/login` también está reservada, aún sin página. |
| `/login` | **Reservada (Ficha 03)** | Destino de redirección del proxy; sin UI todavía. |

La navegación entre las tres experiencias demo está siempre disponible en la barra superior, junto con el indicador discreto **DEMO**, el selector de idioma, la campana de notificaciones (solo staff) y el botón de restablecer datos.

> Las rutas `/demo/*` **no son un control de seguridad**: cualquiera puede navegar entre paneles y departamentos. El proxy de `/app` solo comprueba autenticación de staff y perfil activo; la autorización real de negocio vive en RLS/RPCs de PostgreSQL. Ver [SECURITY_PRINCIPLES.md](docs/security/SECURITY_PRINCIPLES.md) y [RLS_POLICIES.md](docs/security/RLS_POLICIES.md).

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
- El texto de dominio (nombres/descripciones de departamentos, artículos, habitaciones) vive como `LocalizedText = Record<Locale, string>` en los mocks.
- Las notificaciones guardan una **carga semántica** (no texto traducido) y componen su título/cuerpo en la UI según el idioma activo.
- El locale se aplica tras la hidratación (el HTML inicial siempre es pt-BR) y se sincroniza entre pestañas mediante el evento `storage`.

Detalles en [DECISIONS.md (ADR-005)](docs/architecture/DECISIONS.md#adr-005-i18n-propia-tipada-sin-librería-externa) y [OVERVIEW.md](docs/architecture/OVERVIEW.md#internacionalización).

## PWA

- `src/app/manifest.ts` expone `/manifest.webmanifest` con `start_url: /demo/guest`, iconos 192/512/maskable, colores y modo `standalone`.
- Iconos en `public/icons/` y `public/favicon.ico`; metadatos `appleWebApp` y `themeColor` en `src/app/layout.tsx`.
- **No** hay service worker, caché offline ni Web Push (VAPID) en esta ficha. Ver [DECISIONS.md (ADR-008)](docs/architecture/DECISIONS.md#adr-008-pwa-instalable-sin-service-worker-ni-web-push) y [docs/notifications/NOTIFICATIONS.md](docs/notifications/NOTIFICATIONS.md).

## Base de datos local y seguridad (Fichas 02–03)

Modelo relacional multi-tenant en PostgreSQL 17 (Supabase local), **sin conexión con la app demo**. Vive en `supabase/` y se documenta en `docs/database/` y `docs/security/`:

| Pieza | Contenido |
| --- | --- |
| `organizations` → `properties` | Tenant raíz y hoteles; `slug` de propiedad único por organización; timezone/locales heredables (`NULL` = heredar) |
| `floors` / `rooms` | Pisos con numeración libre por hotel; habitaciones con `room_number` único por propiedad, piso opcional de la misma propiedad (`floor_id`), estado `active`/`inactive` y `metadata` acotada. Sin `stays` todavía |
| `departments` / `property_departments` | Catálogo global con claves estables e inmutables (`governance`, `maintenance`, `room_service`, extensible) y habilitación/nombre/orden independientes por propiedad |
| `setting_definitions` / `organization_settings` / `property_settings` | Configuración con precedencia **propiedad > organización > default del sistema**; los valores de organización no se copian a las propiedades |
| `catalogs` / `articles` / `catalog_articles` | Estructura base (funcionalidad completa en Ficha 05): artículos compartidos por organización o propios de una propiedad, catálogo plantilla/local y overrides locales por ítem; el artículo compartido no se duplica ni se modifica desde una propiedad |
| **Seguridad (F03)** | `user_profiles` (perfil 1:1 con `auth.users`), `organization_memberships`, `property_memberships`, `role_assignments` (6 roles, 4 alcances, múltiples asignaciones simultáneas, flags explícitos, revocación con historial) y `security_audit_log` append-only |
| **Roles (F03)** | `platform_owner` (global, solo bootstrap privilegiado), `organization_admin`, `operations_admin`, `reception`, `department_admin` (`can_manage_operators`), `operator` (`can_change_priority`) |
| **Autorización (F03)** | Funciones `SECURITY DEFINER` con `search_path = ''` desde `auth.uid()` (perfil activo + membresía + rol + no revocado); RPCs controladas y auditadas (`assign_role`, `revoke_role`, `list_role_assignments`, `grant/revoke_*_membership`, `set_user_status`, `platform_assign_owner`/`platform_revoke_owner` solo `service_role`/`postgres`) |
| Vistas y funciones F02 | `property_effective_config`, `property_effective_settings`, `property_departments_effective`; `resolve_property_by_slugs()`, `get_effective_setting()`, `resolve_property_catalog()` (ahora ejecutables por `authenticated` bajo RLS) |
| Seguridad RLS (F03) | RLS en las **17 tablas** con **54 políticas** explícitas SELECT/INSERT/UPDATE/DELETE solo para `authenticated`; sin `anon`/`PUBLIC`, sin `USING (true)`; membresías/roles/auditoría solo lectura para `authenticated` (escrituras vía RPCs auditadas); `service_role` solo servidor |
| Auth y frontend (F03) | Configuración local de Supabase Auth (confirmación email, recuperación, política de contraseña, rotación de refresh tokens, anon deshabilitado); utilidades `src/lib/auth/*`; clientes browser/server `@supabase/ssr`; `src/proxy.ts` para `/app*`; consultas Zod `src/lib/data/*`; `src/lib/authorization/*`; navegación `src/lib/navigation/*`. **Sin páginas `/login` ni `/app`** |
| Seed local | `supabase/seed.sql`: **Hotel Requests Demo** (slug `hotel-requests-demo`) / **Hotel Curitiba Demo** (slug `curitiba`, `CWB01`), 3 pisos, 9 habitaciones (`101`–`303`), 3 departamentos y 3 `property_departments`, 2 definiciones de settings. Idempotente; **no usar en producción** y no crea usuarios/membresías |
| Pruebas | `supabase/tests/database/`: **8 archivos pgTAP, 593 aserciones** (esquema/constraints/borrado, herencia, catálogos, RLS/privilegios F03, seed, modelo de seguridad, RPCs/escalamiento/desactivación, aislamiento multi-tenant real con identidades simuladas) |

Documentos clave:

- [docs/database/SCHEMA.md](docs/database/SCHEMA.md) — ERD, tablas, columnas, constraints, índices, límites JSONB, triggers, vistas, funciones y reglas de borrado.
- [docs/database/RELATIONSHIPS.md](docs/database/RELATIONSHIPS.md) — jerarquía, FKs compuestas, cardinalidades, URL por slugs, herencia/precedencia, matriz de borrado e invariantes.
- [docs/database/MIGRATIONS.md](docs/database/MIGRATIONS.md) — 10 archivos de migración, comandos locales, seed idempotente, tests pgTAP, incidencia de Docker Desktop en macOS y checklist para nuevas migraciones.
- [docs/security/AUTHENTICATION.md](docs/security/AUTHENTICATION.md) — configuración local de Supabase Auth, variables públicas, utilidades, flujos, cookies/proxy y bootstrap de `platform_owner`.
- [docs/security/ROLES_AND_PERMISSIONS.md](docs/security/ROLES_AND_PERMISSIONS.md) — roles, alcances, diagrama ER de identidades/membresías/asignaciones, matriz de capacidades y autoridad de RPCs, auditoría y cascadas.
- [docs/security/RLS_POLICIES.md](docs/security/RLS_POLICIES.md) — funciones de autorización, privilegios y las 54 políticas RLS con casos límite verificados.
- [docs/architecture/MULTI_TENANCY.md](docs/architecture/MULTI_TENANCY.md) — modelo multi-tenant implementado, comparación mock↔base de datos y seguridad por tenant/propiedad/departamento.

> **Prototipo vs base**: la UI mantiene *Aurora Boutique Hotel* y la clave mock `housekeeping`; la base usa *Hotel Curitiba Demo* y `governance`. Son dos conjuntos independientes que conviven sin conexión en estas fichas. El mapeo completo está en [MULTI_TENANCY.md](docs/architecture/MULTI_TENANCY.md#relación-con-el-prototipo-mock-vs-base-de-datos).

## Estructura del proyecto

```text
src/
├─ proxy.ts              Protección Next 16 del prefijo reservado /app (Auth + perfil activo, fail-closed)
├─ app/                 Rutas App Router, layouts por grupo y manifest PWA (demo; sin /login ni /app todavía)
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
├─ lib/
│  ├─ auth/             Config, tipos, errores, sesión, clientes browser/server y hook de sesión staff
│  ├─ data/             DTOs Zod y consultas RLS de perfil/membresías/roles/tenants
│  ├─ authorization/    Contexto y helpers puros de capability (solo UX/navegación)
│  ├─ navigation/       Catálogo tipado de navegación /app filtrado por capabilities
│  ├─ i18n/             Diccionarios y proveedor de idioma
│  ├─ repositories/     Contratos mock, provider y errores
│  └─ validations/      Esquemas Zod de la demo
├─ config/              Presentación de departamentos/estados y configuración del sitio
├─ hooks/               Hooks transversales (reloj reactivo)
├─ styles/              Tokens de diseño y keyframes
└─ types/               Tipos compartidos (LocalizedText)

supabase/               Capa de datos y seguridad local (no conectada a la demo)
├─ config.jsonc         Configuración local de Supabase CLI y Auth (sin proyecto remoto)
├─ seed.sql             Seed de desarrollo idempotente (Hotel Requests Demo / Hotel Curitiba Demo)
├─ migrations/          10 migraciones SQL versionadas (7 de F02 + 3 de F03)
└─ tests/database/      8 archivos pgTAP (593 aserciones)
```

Árbol comentado completo en [PROJECT_STRUCTURE.md](docs/architecture/PROJECT_STRUCTURE.md).

## Documentación

| Documento | Contenido |
| --- | --- |
| [docs/architecture/OVERVIEW.md](docs/architecture/OVERVIEW.md) | Visión de arquitectura, capas, flujo de datos, estado, datos y camino a Supabase. |
| [docs/architecture/MULTI_TENANCY.md](docs/architecture/MULTI_TENANCY.md) | Modelo multi-tenant implementado, comparación mock↔base de datos, herencia y seguridad por ámbito. |
| [docs/database/SCHEMA.md](docs/database/SCHEMA.md) | ERD, tablas, columnas, constraints, índices, triggers, vistas, funciones y límites JSONB. |
| [docs/database/RELATIONSHIPS.md](docs/database/RELATIONSHIPS.md) | Relaciones, FKs compuestas, cardinalidades, herencia/precedencia, borrado e invariantes. |
| [docs/database/MIGRATIONS.md](docs/database/MIGRATIONS.md) | Entorno local, 10 migraciones, seed, pgTAP, incidencia de Docker Desktop y checklist para nuevas migraciones. |
| [docs/architecture/PROJECT_STRUCTURE.md](docs/architecture/PROJECT_STRUCTURE.md) | Árbol de carpetas y convenciones para extender el código. |
| [docs/architecture/DECISIONS.md](docs/architecture/DECISIONS.md) | Registro de decisiones (ADRs 001–027) y preguntas abiertas. |
| [docs/security/SECURITY_PRINCIPLES.md](docs/security/SECURITY_PRINCIPLES.md) | Principios, controles de demo/F02/F03, riesgos, checklist de producción y secretos. |
| [docs/security/AUTHENTICATION.md](docs/security/AUTHENTICATION.md) | Supabase Auth local, variables públicas, utilidades, flujos, proxy `/app`, bootstrap de `platform_owner` y preparación de huéspedes. |
| [docs/security/ROLES_AND_PERMISSIONS.md](docs/security/ROLES_AND_PERMISSIONS.md) | Roles, alcances, diagrama relacional, matriz de permisos, RPCs, auditoría y revocaciones. |
| [docs/security/RLS_POLICIES.md](docs/security/RLS_POLICIES.md) | Funciones de autorización, privilegios de tabla y matriz completa de las 54 políticas RLS. |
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

Resumen de la validación ejecutada el **30 de diciembre de 2026** sobre la rama `dev` (detalle en [docs/VALIDATION.md](docs/VALIDATION.md)):

**Ficha 01 — app y prototipo**

- `pnpm install --frozen-lockfile`: correcto (solo advertencias de peers de ESLint, ver arriba).
- `pnpm typecheck`: sin errores.
- `pnpm lint`: sin errores ni advertencias.
- `pnpm build`: build de producción correcto (Next 16.5.3; rutas estáticas de demo + manifest y proxy de `/app`); comprobación HTTP posterior: 200 en rutas demo y manifest, 404 en ruta inexistente.
- Pruebas E2E con Playwright (Chromium, harness temporal fuera del repo) ejecutadas en la Ficha 01 sobre el build de producción: 13 escenarios en verde, cero errores de consola.
- Revisión de secretos/entorno: sin `.env`, sin credenciales, sin `service_role` en la app, sin llamadas a servicios externos en runtime desde la demo.

**Ficha 02 — base de datos local**

- `supabase db reset`: aplica las 7 migraciones de F02 y `supabase/seed.sql` sin errores.
- `supabase db lint`: `No schema errors found`.
- `supabase test db` (con workaround de montaje de Docker Desktop en macOS): pruebas pgTAP de esquema, herencia, catálogos, RLS/privilegios y seed; las aserciones de RLS/privilegios se actualizaron en F03.
- Seed idempotente: ejecutado dos veces mantiene los conteos (organizations=1, properties=1, floors=3, rooms=9, departments=3, property_departments=3, setting_definitions=2).

**Ficha 03 — autenticación, RBAC, RLS y auditoría**

- `supabase db reset`: aplica las **10 migraciones** (7 de F02 intactas + 3 de F03) y el seed sin errores.
- `supabase db lint --schema app,public --fail-on warning`: **“No schema errors found”** (el linter sin filtro también analiza `extensions` y marca falsos positivos en las funciones de pgTAP; los esquemas propios `app`/`public` están limpios).
- `supabase test db` (workaround de montaje): **8 archivos, 593 aserciones pgTAP, Result: PASS** (F03 añade/actualiza 04, 06, 07 y 08; F02 conserva 01, 02, 03 y 05).
- Introspección: **17 tablas** con RLS, **54 políticas** solo `authenticated`, **0** para `anon`/`PUBLIC`, **0** `USING(true)`; **39 funciones públicas** (3 `SECURITY INVOKER` de F02 + 36 `SECURITY DEFINER`), **24 funciones `app`**; **42 triggers**, **132 constraints**, **63 índices**; `platform_assign_owner`/`platform_revoke_owner` solo `service_role`/`postgres`.
- Pruebas con identidades autenticadas simuladas: aislamiento organización A/B, propiedad A1/A2/B, departamentos (Governança/Manutenção/Serviço de Quarto), asignaciones múltiples, revocaciones, usuario desactivado, escalamiento bloqueado y `anon` sin acceso.
- `pnpm typecheck`, `pnpm lint`, `pnpm build`: correctos; build con `ƒ Proxy (Middleware)` y sin variables de entorno.
- Comprobación HTTP con servidor de producción: `/`, `/demo/guest`, `/demo/department`, `/demo/reception`, `/manifest.webmanifest` → 200; `/rota-inexistente` → 404; `/app` y `/app/*` sin configuración → 307 a `/login?error=auth_not_configured` con `next` saneado.
- Revisión de secretos: sin `.env`, sin claves, sin `service_role` en `src/`; `process.env` solo lee las dos variables públicas en `src/lib/auth/config.ts`.

## Fuera de alcance y pendientes

**Fuera de alcance de las Fichas 01–03** (por diseño): backend conectado a la UI demo, proyecto Supabase remoto o producción, UI de login/recuperación/confirmación y panel `/app`, autenticación de huéspedes (identidad anónima/estancia), `stays`, check-in/check-out, NFC, códigos de acceso, solicitudes/notificaciones en base de datos, Web Push/VAPID, Realtime, proveedores externos, notificaciones reales, secretos o credenciales, y cualquier funcionalidad de fichas posteriores (Ficha 04 no iniciada).

**Limitaciones conocidas**

- La demo no está conectada a PostgreSQL; sigue usando mocks y `localStorage`. El esquema SQL, el seed y las utilidades de auth no alimentan las pantallas `/demo/*`.
- **No existen páginas `/login` ni `/app/*`**: el proxy redirige a `/login` (que hoy daría 404 tras el redirect) y las utilidades de auth están listas para conectarse.
- **Sin prueba E2E con GoTrue real**: el stack local es solo PostgreSQL; no se probaron envío de emails, confirmación, recuperación ni refresh real. La lógica se validó con typecheck/build y las pruebas de seguridad con identidades/claims simulados en `auth.users`.
- Una sola organización/propiedad/hotel demo hardcodeada en el prototipo; no hay UI de configuración de propiedades, departamentos, catálogos, usuarios ni roles.
- Los catálogos y datos de referencia mock son estáticos; solo solicitudes y notificaciones mutan en sesión.
- La persistencia de la app es exclusivamente del navegador y no se sincroniza entre pestañas (salvo el idioma) ni dispositivos.
- El personal de recepción no puede cambiar estados desde su panel demo (solo visualiza y filtra); en el modelo SQL `reception` verá todos los departamentos de su propiedad y las operaciones de estados/notas/solicitudes se definirán en F04.
- El acceso a las rutas demo no está restringido por rol ni autenticación.
- Metadatos de página (`<title>`) en pt-BR; el contenido visible sí se traduce.
- Sin suite E2E versionada; la validación E2E de la Ficha 01 se ejecutó con un harness temporal. Los tests pgTAP de F02/F03 sí están versionados en `supabase/tests/database/`.
- En macOS con Docker Desktop bajo `~/Documents`, `supabase test db` puede requerir el workaround documentado en [MIGRATIONS.md](docs/database/MIGRATIONS.md) por una restricción de montaje de carpetas de Docker.
- Producción pendiente: SMTP/plantillas de email, deshabilitar auto-registro (`enable_signup`), MFA/SSO para administradores, purga/retención de datos, cabeceras de seguridad y monitoreo.

**Preguntas abiertas para revisión** (detalle en [DECISIONS.md](docs/architecture/DECISIONS.md#preguntas-abiertas-para-revisión)):

1. ¿Se confirma `room_service` (Serviço de Quarto) como tercer departamento operativo?
2. ¿Debe recepción poder avanzar estados o solo el departamento responsable?
3. ¿La sesión de huésped futura será por enlace/QR por habitación, código corto de estadía o login ligero?
4. ¿Los avisos generales del hotel se gestionarán por propiedad o por organización?
5. ¿Se mantiene la transición lineal de estados o se permiten saltos/retrocesos con rol supervisor?
6. ¿Se mantiene `governance` en SQL y se mapea `housekeeping` del mock, o se alinea el mock al conectar?
7. ¿Qué estrategia de contenido multiidioma se usará en base de datos (`LocalizedText` mock ↔ `text` por fila)?
8. ¿Cómo se promueven los datos de referencia (`departments` base, `setting_definitions`) a producción y se purga una organización suspendida?
9. ¿Cuándo y con qué alcance se sustituyen los mocks por Supabase y se implementan las páginas `/login` y `/app`?

---

Fichas 01–03 · Prototipo visual (mock), capa de datos PostgreSQL/Supabase local y seguridad de staff (Auth + RBAC + RLS + auditoría). Sin backend conectado a la demo ni proyecto remoto.
