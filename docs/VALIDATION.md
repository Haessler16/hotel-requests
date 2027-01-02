# Validación — Fichas 01–05

Registro de las validaciones ejecutadas sobre la rama `dev` (las Fichas 01–03 partieron de `main` en `479b589`; las Fichas 04 y 05 parten de `dev`):

- **Ficha 01** (validada el 29 de diciembre de 2026): app y prototipo con datos mock y sin backend conectado.
- **Ficha 02** (validada el 29 de diciembre de 2026): capa de datos PostgreSQL/Supabase local, seed y pruebas pgTAP ([ir a la sección](#ficha-02--capa-de-datos-postgresqlsupabase-local)).
- **Ficha 03** (validada el 30 de diciembre de 2026): autenticación de staff, RBAC relacional, RLS, auditoría, utilidades frontend y proxy `/app` ([ir a la sección](#ficha-03--autenticación-rbac-rls-y-auditoría)).
- **Ficha 04** (validada el 31 de diciembre de 2026): experiencia del huésped, grid responsive, iconografía de departamentos/artículos y validación visual en 7 viewports ([ir a la sección](#ficha-04--experiencia-del-huésped-grid-responsive-e-iconografía)).
- **Ficha 05** (validada el 2 de enero de 2027): catálogos, servicios y menús; categorías, variantes/complementos, disponibilidad con histórico, imágenes en Storage, RBAC/RLS, panel de administración `/login` + `/app` + `/app/catalogs` y E2E completo ([ir a la sección](#ficha-05--catálogos-servicios-menús-y-panel-de-administración)).

Las Fichas 02 y 03 no modificaron las pantallas ni los mocks de la Ficha 01. Al final de la sección de la Ficha 03 se registra la revalidación completa de migraciones, pgTAP, `pnpm install --frozen-lockfile`, `pnpm typecheck`, `pnpm lint`, `pnpm build` y la comprobación HTTP de rutas demo y proxy. La Ficha 04 solo modifica frontend de la experiencia de huésped y la barra de demo; no toca SQL/migraciones, auth/RBAC/RLS, Supabase, la lógica de negocio de solicitudes ni los mocks de datos.

## Entorno

| Elemento | Valor |
| --- | --- |
| SO | macOS (darwin), local |
| Node.js | v24.22.2 |
| pnpm | 8.15.1 |
| Next.js | 16.5.3 (Cache Components + Partial Prefetching, Turbopack) |
| Navegador de pruebas | Google Chrome instalado, controlado con Playwright (`playwright-core` 1.66.1, harness temporal fuera del repositorio) |
| Fecha | 2026-12-29 |

## Comandos y resultados

| # | Comando | Resultado |
| --- | --- | --- |
| 1 | `pnpm install` (instalación limpia) | Correcto. Únicas salidas relevantes: advertencias de peer de plugins de `eslint-config-next` frente a ESLint 10 (informativas; ver [DECISIONS.md](architecture/DECISIONS.md#adr-014-versionado-e-instalación)). |
| 2 | `pnpm install --frozen-lockfile` (verificación final) | Correcto: *Lockfile is up to date, resolution step is skipped. Already up to date* (solo `DeprecationWarning` de Node sobre `url.parse` en pnpm 8, sin efecto). |
| 3 | `pnpm typecheck` (`tsc --noEmit`) | Correcto, sin errores. |
| 4 | `pnpm lint` (`eslint`, flat config) | Correcto, sin errores ni advertencias. |
| 5 | `pnpm build` (`next build`) | Correcto. `✓ Compiled successfully`, TypeScript OK, 7 páginas generadas. |
| 6 | `pnpm start --port 3200` | Servidor de producción listo; usado para E2E, revisión HTTP y capturas. |
| 7 | `pnpm dev --port 3100` | Servidor de desarrollo funcional durante la implementación (Turbopack, Cache Components y Partial Prefetching activos). |

Salida relevante del build:

```text
Route (app)
┌ ○ /
├ ○ /_not-found
├ ○ /demo/department
├ ○ /demo/guest
├ ○ /demo/reception
└ ○ /manifest.webmanifest

○  (Static)  prerendered as static content
```

## Rutas y recursos (build de producción, puerto 3200)

| Ruta | HTTP | Notas |
| --- | --- | --- |
| `/` | 200 | Landing pública |
| `/demo/guest` | 200 | Experiencia huésped |
| `/demo/department` | 200 | Panel departamental |
| `/demo/reception` | 200 | Panel de recepción |
| `/manifest.webmanifest` | 200 | JSON válido: `name`, `short_name`, `start_url: "/demo/guest"`, `display: "standalone"`, iconos 192/512/maskable, `theme_color: "#1f4d3f"` |
| `/favicon.ico` | 200 | Favicon 48×48 generado |
| `/icons/icon-192.png`, `/icons/icon-512.png`, `/icons/maskable-512.png`, `/icons/apple-touch-icon.png` | 200 | Iconos PWA |
| `/rota-inexistente` | 404 | Página no encontrada de Next |

La navegación entre las tres experiencias se verificó en ambos sentidos desde la barra de demo (escritorio y móvil) y desde la landing.

## Pruebas E2E (Playwright sobre el build de producción)

Harness temporal ejecutado contra `http://localhost:3200` con Chrome headless, viewport 1440×1000, `locale: pt-BR`. El script escucha `console.error`, `pageerror` y respuestas HTTP ≥ 400 durante todo el recorrido.

**Resultado: 13/13 escenarios en verde. `ISSUES (0)`** (cero errores de consola, cero excepciones de página, cero respuestas HTTP ≥ 400).

| # | Escenario | Comprobaciones clave | Resultado |
| --- | --- | --- | --- |
| 01 | Landing pública | Renderiza propuesta de valor y enlaces a las tres experiencias; `localStorage` inicial vacío. | ✅ |
| 02 | Huésped: crear solicitud | Flujo completo: elige Governança, añade `Toalhas extras` ×2, `Roupão de banho` ×1, `Travesseiros extras` ×1, nota “Entregar após as 18h, por favor.”, prioridad urgente; envía y obtiene protocolo `SR-1053`. | ✅ |
| 03 | Departamento: nueva solicitud | La tarjeta `SR-1053` aparece en *Pendentes* de Governança con prioridad urgente y los ítems/nota; contadores de pestaña actualizados. | ✅ |
| 04 | Departamento: avanzar estados | Tres avances (`Iniciar preparação` → `Marcar a caminho` → `Marcar como entregue`) mueven la tarjeta entre columnas, actualizan contadores y generan notificaciones. | ✅ |
| 05 | Departamento: cambiar pestaña | Cambiar a Manutenção y Serviço de Quarto muestra sus solicitudes; la campana refleja el ámbito del departamento activo. | ✅ |
| 06 | Notificaciones | Ámbito Governança tras los 4 eventos: 10 notificaciones, 5 no leídas; contiene “Nova solicitação · Quarto 304” (SR-1052 y SR-1053), cambios de estado y avisos generales. Marcar una como leída y “marcar todas como leídas” deja 0 no leídas en el ámbito. | ✅ |
| 07 | Recepción: estadísticas | Tras crear y completar `SR-1053`: total 13, pendientes 3, urgentes activas 2, concluidas 4; distribución por departamento coherente. | ✅ |
| 08 | Recepción: filtros | Departamento Manutenção → 4 de 13; añadir habitación 304 → 0 de 13 con estado vacío; estado Concluída + habitación 304 → 2 de 13; *Limpar filtros* → 13 de 13. | ✅ |
| 09 | Huésped: seguimiento | “Minhas solicitações” muestra `SR-1053` con estado final *Entregue* y barra de progreso completa. | ✅ |
| 10 | Idioma | Cambio a ES y EN aplica en toda la UI, persiste al recargar y vuelve a PT; al regresar a `/demo/guest` (ruta conservada oculta por Next 16) el idioma se actualiza de inmediato sin quedar desactualizado. | ✅ |
| 11 | Persistencia local | Recargar la página conserva `SR-1053` y los cambios de estado (clave `hotel-requests:demo:v1`). | ✅ |
| 12 | Reset de datos demo | Confirmar el diálogo restablece 12 de 12 solicitudes, elimina `SR-1053` y muestra el toast de confirmación. | ✅ |
| 13 | Rutas | `/`, `/demo/guest`, `/demo/department`, `/demo/reception`, `/manifest.webmanifest` responden 200. | ✅ |

Salida resumida de la ejecución final:

```text
✓ 01 Landing pública renderiza y enlaza a las experiencias
✓ 02 Huésped: flujo completo crea una solicitud urgente
✓ 03 Departamento: nueva solicitud aparece en Pendientes
✓ 04 Departamento: avanzar estados mueve la tarjeta y notifica
✓ 05 Departamento: cambiar de pestaña muestra otro departamento
✓ 06 Notificaciones: contiene nueva solicitud y cambios; marcar todas como leídas
✓ 07 Recepción: estadísticas globales reflejan la nueva solicitud
✓ 08 Recepción: filtros por departamento, cuarto y estado + limpiar
✓ 09 Huésped: la solicitud aparece como entregada tras avanzar estados
✓ 10 Idioma: ES y EN aplican, persisten tras recargar y vuelven a PT
✓ 11 Persistencia local: recargar conserva la solicitud creada
✓ 12 Reset de datos demo restaura el estado inicial
✓ 13 Todas las rutas responden 200

ISSUES (0):
```

## Capturas de pantalla

- Se regeneraron las **21 capturas** de `docs/screenshots/` contra el build de producción final (`ISSUES (0)` en el script de capturas).
- Revisión visual directa de muestras: `05-guest-review-mobile.png`, `06-guest-success-mobile.png`, `20-guest-my-requests-mobile.png` (texto completo “Suíte Aurora”, sin artefactos de cabecera sticky, contenido en pt-BR), `08-department-on-the-way-desktop.png`, `13-reception-overview-desktop.png`, `21-reset-dialog-desktop.png`.
- Galería y pies en [docs/screenshots/README.md](screenshots/README.md).

## PWA

- `manifest.webmanifest` responde 200 con JSON válido e iconos 192/512/maskable accesibles (200).
- `appleWebApp`, iconos, `themeColor` y `viewport` declarados en `src/app/layout.tsx`.
- **No** se registra service worker ni se solicitan permisos de notificación (por alcance de la ficha).

## Revisión de secretos y entorno

| Comprobación | Resultado |
| --- | --- |
| Archivos `.env` / `.env.local` / `*.pem` en el repo | Ninguno. Solo existe `.env.example`, con comentarios y sin valores. |
| `.env.example` ignorado por git | No; se versiona como plantilla. `.gitignore` excluye `.env` y `.env*.local`. |
| `process.env` en `src/` | Sin usos. |
| `service_role`, claves, tokens, contraseñas en `src/`, configuración o `public/` | Sin coincidencias (solo comentarios que mencionan Supabase/RLS como trabajo futuro). |
| `SUPABASE_*` / VAPID / `fetch` a terceros en `src/` | Sin usos. |
| `dangerouslySetInnerHTML` / `innerHTML` | Sin usos. |
| `localStorage` | Solo en `src/mocks/demo-store.ts` (estado de demo, clave `hotel-requests:demo:v1`) y `src/lib/i18n/provider.tsx` (preferencia de idioma, `hotel-requests:locale`). |
| Dependencias | Sin SDK de backend ni librerías de auth/push/analítica; ver `package.json`. |

Detalle en [SECURITY_PRINCIPLES.md](security/SECURITY_PRINCIPLES.md).

## Incidencias detectadas y corregidas durante la validación

| Incidencia | Causa | Corrección |
| --- | --- | --- |
| `next build` fallaba con *“Next.js encountered the unstable value `Date.now()` in a Client Component”* | Los providers leen la hora en cliente y Cache Components exige un límite para valores inestables. | Envolver `AppProviders` en `<Suspense>` en `src/app/layout.tsx`. |
| Una ruta visitada previamente conservaba el idioma anterior al cambiarlo en otra pantalla y volver | Next 16 mantiene rutas ocultas con `<Activity>`; el contexto React podía quedar con el valor anterior. | `LanguageProvider` pasó a un store externo consumido con `useSyncExternalStore` + sincronización de `document.documentElement.lang` y evento `storage`. Nuevo escenario E2E de regresión. |
| Scroll automático del huésped al paso inicial en StrictMode | Efecto ejecutado dos veces en desarrollo. | `previousStepRef` para desplazar solo cuando cambia el paso. |
| `/favicon.ico` devolvía 404 | No había favicon en `public/`. | Se generó `public/favicon.ico` y se eliminó un archivo suelto `public/icons/.png` creado durante las pruebas. |
| Capturas iniciales con cabecera sticky a mitad de página | `fullPage` tras hacer scroll en un paso anterior. | El script de capturas hace `scrollTo(0, 0)` antes de capturar. |

## Limitaciones de esta validación

- **No hay suite de tests automatizados dentro del repositorio**: la E2E, las capturas y las comprobaciones de idioma se ejecutaron con scripts temporales de QA fuera del repo (no versionados). Si se quiere CI, la Ficha 02 debería incorporar Playwright/Vitest al proyecto.
- Solo se probó en **Chrome/Chromium** (headless) en macOS; no se ejecutó matriz Firefox/Safari ni dispositivos móviles reales. Los viewports móviles son emulados (390×844).
- No se ejecutaron auditorías formales de accesibilidad (axe/Lighthouse) ni de rendimiento (Core Web Vitals); se revisaron foco visible, etiquetas y contraste de forma manual.
- La instalación PWA no se probó en un dispositivo real (sin service worker ni modo offline por diseño).
- La sincronización entre pestañas del estado de demo no está implementada (solo idioma); no se probó como funcionalidad.
- Los metadatos de página y el manifest permanecen en pt-BR por diseño.
- `pnpm install` en limpio emitió advertencias de peers de ESLint; no se consideran fallo porque `pnpm lint` finaliza sin errores ni advertencias.

## Cómo reproducir

```bash
pnpm install --frozen-lockfile
pnpm typecheck
pnpm lint
pnpm build
pnpm start --port 3200
# Abrir http://localhost:3200
```

Recorrido manual mínimo: landing → `/demo/guest` (crear solicitud urgente) → `/demo/department` (avanzar 3 estados) → campana de notificaciones (leer / marcar todas) → `/demo/reception` (KPIs y filtros) → cambiar idioma ES/EN y recargar → recargar para comprobar persistencia → botón de reset y confirmar.

---

## Ficha 02 — Capa de datos PostgreSQL/Supabase local

Validación ejecutada el **29 de diciembre de 2026** sobre la rama `dev` (sin proyecto remoto ni cambios en producción).

### Entorno Ficha 02

| Elemento | Valor |
| --- | --- |
| Supabase CLI | 3.5.0 (aviso de versión 3.8.0 disponible ignorado) |
| Docker | 28.0.1 |
| Contenedor PostgreSQL | `supabase_db_hotel_request` en `127.0.0.1:54322` |
| PostgreSQL | 17.12 (`public.ecr.aws/supabase/postgres:17.12.0.006`) |
| pg_prove | `public.ecr.aws/supabase/pg_prove:3.36` |
| Stack local | Solo base de datos: `supabase start -x gotrue,realtime,storage-api,imgproxy,kong,mailpit,postgrest,postgres-meta,studio,edge-runtime,logflare,vector,supavisor` |
| `psql` | Sin binario en el host; usado vía `docker exec -i supabase_db_hotel_request psql -U postgres -d postgres` |
| Proyecto remoto | Ninguno; no se ejecutó `supabase link`, `db push` ni `--remote` |

### Comandos y resultados Ficha 02

| # | Comando | Resultado |
| --- | --- | --- |
| 1 | `supabase db reset` | Correcto: recrea la base, aplica las 7 migraciones (`20261229100000` a `20261229100600`) y ejecuta `supabase/seed.sql`. |
| 2 | `supabase db lint` | Correcto: **“No schema errors found”** (esquemas `app`, `extensions`, `public`; sin errores de tipado). |
| 3 | `supabase test db` (5 archivos en `supabase/tests/database/`) | Correcto con workaround de montaje (ver incidencia): **Files=5, Tests=191, Result: PASS**. |
| 4 | `supabase/seed.sql` ejecutado dos veces adicionales con `psql` | Correcto: conteos estables antes y después (`organizations=1`, `properties=1`, `floors=3`, `rooms=9`, `departments=3`, `property_departments=3`, `setting_definitions=2`). |
| 5 | Introspección de RLS/privilegios | 12 tablas con RLS y 0 políticas; 0 grants de tabla/función para `anon`/`authenticated`/`PUBLIC` en `public`; 15 grants SELECT de `service_role` (12 tablas + 3 vistas); 3 vistas con `security_invoker=true`; 3 funciones de negocio `SECURITY INVOKER`; esquema `app` sin acceso para `anon`. |
| 6 | Introspección de defaults | `pg_default_acl` de `postgres` en `public`: tablas/secuencias solo `postgres` y `service_role`; funciones ya no se conceden a `PUBLIC`/`anon`/`authenticated`. |
| 7 | Revalidación app: `pnpm install --frozen-lockfile` | Correcto: *Lockfile is up to date, resolution step is skipped. Already up to date*. |
| 8 | `pnpm typecheck` | Correcto, sin errores. |
| 9 | `pnpm lint` | Correcto, sin errores ni advertencias. |
| 10 | `pnpm build` | Correcto (`Compiled successfully`, TypeScript OK, 7 páginas estáticas). |
| 11 | `pnpm start --port 3217` + `curl` | `/`, `/demo/guest`, `/demo/department`, `/demo/reception`, `/manifest.webmanifest` → 200; `/rota-inexistente` → 404. |

### Pruebas pgTAP

Ejecución (resumen):

```text
01_schema_and_constraints.sql .. ok   (51 aserciones)
02_settings_inheritance.sql .... ok   (39 aserciones)
03_catalogs_and_articles.sql ... ok   (60 aserciones)
04_rls_and_privileges.sql ...... ok   (23 aserciones)
05_seed_verification.sql ....... ok   (18 aserciones)
All tests successful.
Files=5, Tests=191, Result: PASS
```

Cobertura por archivo:

| Archivo | Qué valida |
| --- | --- |
| `01_schema_and_constraints.sql` | Creación de organizaciones/propiedades, slug único, formato y timezone; resolución por `(org_slug, property_slug)`; pisos y habitaciones (aislamiento por propiedad, unicidad de número por propiedad, piso de otra propiedad rechazado, `floor_id` opcional); `updated_at`; `DELETE` restringido de organización/propiedad/piso/departamento; departamentos (`key` única/inmutable, `is_system` no borrable); `property_departments` (unicidad, habilitación independiente, herencia de nombre, inmutabilidad de tenant); suspensión/desactivación lógica. |
| `02_settings_inheritance.sql` | Precedencia `system_default` → `organization` → `property` y origen en la vista; no copia a propiedades; aislamiento entre propiedades y organizaciones; validación de tipos; clave desconocida; coherencia de organización en `property_settings`; inmutabilidad de `value_type`; cambio de default; herencia de timezone/locales; rechazo de cambio de locales de organización que deje una propiedad heredada inconsistente. |
| `03_catalogs_and_articles.sql` | Catálogos de organización/propiedad y unicidad por departamento; artículos compartidos vs propios; colisión de `key` entre ámbitos; formato/disponibilidad; membresía y overrides solo en catálogo local; rechazo de artículos de otra organización/departamento/propiedad; resolución del catálogo efectivo (herencia, overrides, ocultar, inactivos, otra organización); cascada solo de `catalog_articles`. |
| `04_rls_and_privileges.sql` | RLS en las 12 tablas y 0 políticas; 0 privilegios a `anon`/`authenticated`/`PUBLIC`; acceso `service_role`; permisos de `app`; funciones de negocio solo `service_role`; vistas `security_invoker`; funciones `SECURITY INVOKER`; bloqueo efectivo de SELECT/INSERT/UPDATE con `set local role authenticated` y un `GRANT` temporal dentro de la transacción. |
| `05_seed_verification.sql` | Organización y propiedad demo, configuración esperada, resolución por slugs, pisos 1–3, 9 habitaciones y asignación de piso, 3 departamentos base `is_system`, 3 `property_departments` habilitados, definiciones de settings, configuración efectiva (timezone propia + locale heredado), ausencia de catálogos/artículos en el seed. |

### Incidencia de entorno: `supabase test db` y Docker Desktop en macOS

Al ejecutar `supabase test db` directamente desde el repositorio, Docker Desktop falló al montar el directorio bajo `~/Documents`:

```text
docker: Error response from daemon: error while creating mount source path
'/host_mnt/Users/<usuario>/Documents/Projects/hotel_request/supabase/tests/database':
mkdir /host_mnt/Users/<usuario>/Documents: operation not permitted
```

No es un fallo de los tests ni del esquema: es una restricción de montaje de Docker Desktop sobre `Documents`. **Workaround aplicado** (sin modificar el repositorio): copiar `supabase/config.jsonc` y `supabase/tests/database/*.sql` a un workdir temporal permitido (`/private/var/folders/.../T/opencode/supa-test-workdir`) y ejecutar `supabase test db` desde allí contra el mismo stack local `127.0.0.1:54322`. El procedimiento completo está en [MIGRATIONS.md](database/MIGRATIONS.md#incidencia-conocida-en-macos-docker-desktop-mount-de-documents). Limitación: hay que recopiar los tests si se editan; la fuente de verdad sigue en el repositorio.

### Revisión de secretos y alcance (Ficha 02)

| Comprobación | Resultado |
| --- | --- |
| Archivos `.env` / `.env.local` / `*.pem` en el repo | Ninguno. `.env.example` solo contiene comentarios; `.gitignore` y `supabase/.gitignore` excluyen archivos de entorno locales. |
| Claves `anon`/`service_role`/JWT, tokens o URLs de proyecto remoto | Ninguno. `service_role` aparece solo como nombre de rol de PostgreSQL en migraciones, tests y documentación; no hay credencial alguna. |
| `supabase/config.jsonc` | Configuración local (`project_id: hotel_request`, puertos locales); sin secretos ni `project-ref` remoto. |
| `supabase/.temp/` y `.branches/` | Generados por la CLI y excluidos por `supabase/.gitignore`; no se versionan. |
| Conexión a remoto | No se ejecutó `supabase link`, `db push`, `--remote` ni ninguna operación contra un proyecto Supabase real. |
| Dependencias/UI | `package.json` y `src/` sin cambios por la Ficha 02; sin nuevas dependencias de backend. |
| Seed | Solo local, datos ficticios; advertido explícitamente como no apto para producción. |

### Limitaciones de la validación Ficha 02

- No hay autenticación ni políticas RLS activas (0 políticas por diseño); no se probó acceso con usuarios reales ni claims de Auth. Las pruebas de RLS usan un `GRANT` temporal y `set local role authenticated` dentro de la transacción.
- No hay proyecto Supabase remoto, staging ni producción que validar.
- La app sigue desconectada de la base; no se probó ninguna consulta real desde el frontend.
- La prueba de concurrencia del trigger anti-colisión de `articles.key` (`pg_advisory_xact_lock`) no se ejecutó con sesiones paralelas; la lógica se validó de forma secuencial.
- La validación E2E de la Ficha 01 es la registrada arriba (harness temporal, no versionado); en la Ficha 02 solo se revalidaron build, typecheck, lint y respuestas HTTP de rutas.
- La restricción de montaje de Docker Desktop obligó al workaround descrito; en un entorno sin esa restricción `supabase test db` debería ejecutarse directamente en el repo.

### Cómo reproducir la Ficha 02

```bash
supabase start -x gotrue,realtime,storage-api,imgproxy,kong,mailpit,postgrest,postgres-meta,studio,edge-runtime,logflare,vector,supavisor
supabase db reset
supabase db lint

# Si Docker Desktop no puede montar el repo (ver incidencia):
TMPROOT=/private/var/folders/40/jd6bxw3n6bv1mx5v03j3zvnm0000gn/T/opencode
WORK="$TMPROOT/supa-test-workdir"
rm -rf "$WORK" && mkdir -p "$WORK/supabase/tests/database"
cp supabase/config.jsonc "$WORK/supabase/config.jsonc"
cp supabase/tests/database/*.sql "$WORK/supabase/tests/database/"
(cd "$WORK" && supabase test db)
```

Y para la app (sin relación con la base):

```bash
pnpm install --frozen-lockfile
pnpm typecheck
pnpm lint
pnpm build
```

---

## Ficha 03 — Autenticación, RBAC, RLS y auditoría

Validación ejecutada el **30 de diciembre de 2026** sobre la rama `dev` (sin proyecto remoto ni cambios en producción). Cubre las 3 migraciones nuevas, la configuración local de Supabase Auth, las utilidades frontend (`src/lib/auth`, `src/lib/data`, `src/lib/authorization`, `src/lib/navigation`), el proxy `src/proxy.ts` y las 4 suites pgTAP de seguridad.

### Entorno Ficha 03

| Elemento | Valor |
| --- | --- |
| Supabase CLI / Docker | 3.5.0 / 28.0.1 |
| Contenedor PostgreSQL | `supabase_db_hotel_request` en `127.0.0.1:54322` (PostgreSQL 17.12) |
| Stack local | Solo base de datos (`start -x gotrue,…`): **sin servidor GoTrue/Mailpit**; `supabase/config.jsonc` contiene la configuración de Auth preparada |
| Node.js / pnpm / Next.js | v24.22.2 / 8.15.1 / 16.5.3 |
| Dependencias nuevas | `@supabase/supabase-js` 2.121.0, `@supabase/ssr` 0.12.7 |
| Proyecto remoto | Ninguno; no se ejecutó `supabase link`, `db push` ni `--remote`; no hay `.env` |
| Fecha | 2026-12-30 |

### Comandos y resultados Ficha 03

| # | Comando | Resultado |
| --- | --- | --- |
| 1 | `supabase db reset` | Correcto: recrea la base, aplica las **10 migraciones** (7 de F02 intactas + `20261230100000`, `20261230100100`, `20261230100200` de F03) y ejecuta `supabase/seed.sql` sin errores. |
| 2 | `supabase db lint --schema app,public --fail-on warning` | Correcto: **“No schema errors found”**. Nota: sin `--schema`, el linter también analiza `extensions` y falla con errores/falsos positivos de las funciones de pgTAP instaladas por los tests; los esquemas propios están limpios. |
| 3 | `supabase test db` (workaround de montaje) | Correcto: **Files=8, Tests=593, Result: PASS** (detalle abajo). |
| 4 | Introspección de seguridad | **17 tablas** en `public`, **17 con RLS**; **54 políticas** todas `TO authenticated`, **0** para `anon`/`PUBLIC`, **0** `USING (true)`/`WITH CHECK (true)`, **0** `FOR ALL`; 4 políticas en cada tabla de negocio F02, 2 en `user_profiles` (SELECT/UPDATE) y 1 SELECT en `organization_memberships`, `property_memberships`, `role_assignments` y `security_audit_log`. |
| 5 | Introspección de funciones/objetos | **39 funciones públicas** (3 `SECURITY INVOKER` F02 + 36 `SECURITY DEFINER` F03: 26 helpers, 8 RPCs, 2 procedimientos privilegiados); **24 funciones `app`** (14 `SECURITY DEFINER`); **42 triggers** (41 en `public` + 1 en `auth.users`); **132 constraints**; **63 índices**; **1 secuencia** (`public.security_audit_log_id_seq`, solo `postgres`/`service_role`). `platform_assign_owner`/`platform_revoke_owner` solo `postgres`/`service_role`; `anon`/`PUBLIC` sin privilegios. |
| 6 | Pruebas de seguridad con identidades autenticadas simuladas | **Aislamiento** organización A vs B, propiedad A1/A2/B y departamentos (Governança/Manutenção/Serviço de Quarto); `reception`/`operations_admin` ven los 3 departamentos de su propiedad; `department_admin`/`operator` solo los asignados. **Múltiples asignaciones** (2 propiedades, 2 departamentos), revocaciones y cascadas que retiran acceso. **Escalamiento bloqueado**: `operator` no puede asignarse `department_admin`; `department_admin` no asigna `operations_admin`; `operations_admin` no asigna `organization_admin`; ninguna RPC normal asigna `platform_owner`; usuario no modifica sus asignaciones directamente. **Usuario desactivado** no opera; membresía revocada pierde acceso; `anon` sin acceso a organizaciones/habitaciones/helpers. |
| 7 | `pnpm install --frozen-lockfile` | Correcto: *Lockfile is up to date* (`Already up to date`). |
| 8 | `pnpm typecheck` | Correcto, sin errores. |
| 9 | `pnpm lint` | Correcto, sin errores ni advertencias. |
| 10 | `pnpm build` | Correcto (`✓ Compiled successfully`, TypeScript OK, 7 páginas estáticas + `ƒ Proxy (Middleware)`), **sin variables de entorno**. |
| 11 | `pnpm start --port 3217` + comprobación HTTP (Node `fetch`) | `/`, `/demo/guest`, `/demo/department`, `/demo/reception`, `/manifest.webmanifest` → **200**; `/rota-inexistente` → **404**; `/app` → **307** a `/login?error=auth_not_configured`; `/app/roles?x=1` → **307** a `/login?error=auth_not_configured&next=%2Fapp%2Froles%3Fx%3D1` (redirección fail-closed y `next` saneado). |
| 12 | Revisión de secretos y aislamiento de la demo | Sin `.env`/`.env.local`/`*.pem` (solo `.env.example` con comentarios); sin claves ni `service_role` real en el repo (`service_role` solo se menciona en comentarios/código de rechazo de `src/lib/auth/config.ts` y en migraciones/docs/tests como nombre de rol PostgreSQL); `process.env` solo lee `NEXT_PUBLIC_SUPABASE_URL`/`NEXT_PUBLIC_SUPABASE_ANON_KEY` en `src/lib/auth/config.ts`; ninguna pantalla/componente/módulo demo (`src/app`, `src/components`, `src/modules`, `src/mocks`, `src/lib/repositories`, `src/config`, `src/hooks`) importa `src/lib/auth`, `src/lib/data`, `src/lib/authorization`, `src/lib/navigation` ni `@supabase/*`; no existen páginas `/login` ni `/app/*`. |

### Pruebas pgTAP Ficha 03

Ejecución (resumen):

```text
01_schema_and_constraints.sql .................... ok (51 aserciones)
02_settings_inheritance.sql ...................... ok (39)
03_catalogs_and_articles.sql ..................... ok (60)
04_rls_and_privileges.sql ........................ ok (29)
05_seed_verification.sql ......................... ok (18)
06_security_model_and_privileges.sql ............. ok (60)
07_rbac_rpcs_escalation_and_disabled.sql ......... ok (137)
08_rls_tenant_isolation.sql ...................... ok (199)
All tests successful.
Files=8, Tests=593, Result: PASS
```

| Archivo | Ficha | Qué valida |
| --- | --- | --- |
| `01`–`03`, `05` | F02 | Esquema/constraints/borrado (51), herencia de settings (39), catálogos/artículos (60) y seed (18); sin cambios en F03. |
| `04_rls_and_privileges.sql` | F02→F03 | Actualizado a F03 (29): 17 tablas con RLS y 54 políticas, 0 `anon`/`PUBLIC`, 0 `USING(true)`, privilegios de `authenticated`/`service_role`, denegación `anon`/`PUBLIC`, vistas `security_invoker`, funciones `SECURITY INVOKER` ejecutables por `authenticated`, bloqueo real de DML directo bajo RLS. |
| `06_security_model_and_privileges.sql` | F03 | 60 aserciones: 5 tablas de seguridad, constraints/FKs/índices parciales, roles/alcances válidos e inválidos, alta automática de perfil desde `auth.users`, auditoría append-only, protección de `status`/identidad, `search_path` de `SECURITY DEFINER`, `anon`/`PUBLIC` sin acceso, ausencia de tablas de estancias/códigos/solicitudes/notificaciones. |
| `07_rbac_rpcs_escalation_and_disabled.sql` | F03 | 137 aserciones: helpers de autorización, matriz de autoridad de RPCs, autoasignación/auto-membresía/autoestado bloqueados, escalamiento entre roles, `platform_owner` solo por procedimiento privilegiado, asignaciones múltiples, revocaciones y cascadas, usuario desactivado, protección del último owner y lectura de auditoría por ámbito. |
| `08_rls_tenant_isolation.sql` | F03 | 199 aserciones: aislamiento real con `set local role authenticated` + `request.jwt.claims`: organizaciones A/B, propiedades A1/A2/B, departamentos, escrituras permitidas/denegadas, catálogos/artículos, perfiles/membresías/roles/auditoría, asignaciones múltiples/revocaciones, usuario desactivado y `anon` sin acceso. |

Las pruebas simulan la identidad insertando usuarios en `auth.users` (el trigger `on_auth_user_created` crea el perfil activo) y fijando `request.jwt.claims` + `set local role authenticated` dentro de transacciones con `rollback`; las operaciones privilegiadas se prueban como `service_role`/`postgres`. Procedimiento en [MIGRATIONS.md](database/MIGRATIONS.md#identidades-simuladas-en-pgtap-ficha-03).

### Limitaciones de la validación Ficha 03

- **Sin prueba E2E de Supabase Auth real**: el stack local usado es solo PostgreSQL (`gotrue`/Mailpit excluidos). No se probaron envío real de emails, confirmación, recuperación de contraseña, login, refresh de tokens ni cookies de sesión contra GoTrue. `src/lib/auth/*` y `src/proxy.ts` se validaron con TypeScript, ESLint, build y comprobación HTTP de la redirección fail-closed sin variables; la autorización/RLS/RBAC se validó en PostgreSQL con identidades y claims simulados.
- **Sin UI de login ni panel `/app`**: no existen páginas `/login` ni `/app/*` en F03; `/app` sin configuración redirige a `/login?error=auth_not_configured` (que hoy daría 404 tras el redirect). La demo `/demo/*` sigue abierta y con mocks, sin conectar a Supabase.
- **No hay proyecto remoto ni staging**: no se validó despliegue, SMTP, plantillas de email, rate limits reales ni cabeceras de infraestructura.
- **Auditoría append-only** se garantiza por trigger frente a `UPDATE`/`DELETE`/`TRUNCATE` de roles normales, no frente a superusuario/owner de la base.
- La incidencia de montaje de Docker Desktop bajo `~/Documents` sigue aplicando a `supabase test db` (workaround documentado arriba y en [MIGRATIONS.md](database/MIGRATIONS.md)).
- No se ejecutó la suite E2E de Playwright de F01 contra pantallas nuevas (no las hay); solo se revalidó HTTP que las rutas demo siguen respondiendo 200 y su código no importa módulos de Supabase/auth.

### Cómo reproducir la Ficha 03

```bash
supabase db reset
supabase db lint --schema app,public --fail-on warning

TMPROOT=/private/var/folders/40/jd6bxw3n6bv1mx5v03j3zvnm0000gn/T/opencode
WORK="$TMPROOT/supa-test-workdir"
rm -rf "$WORK" && mkdir -p "$WORK/supabase/tests/database"
cp supabase/config.jsonc "$WORK/supabase/config.jsonc"
cp supabase/tests/database/*.sql "$WORK/supabase/tests/database/"
(cd "$WORK" && supabase test db)

pnpm install --frozen-lockfile
pnpm typecheck
pnpm lint
pnpm build
pnpm start --port 3217
```

---

## Ficha 04 — Experiencia del huésped, grid responsive e iconografía

Validación ejecutada el **31 de diciembre de 2026** sobre la rama `dev` (base `6b499ba`), sin tocar `main`, sin proyecto remoto y sin cambios en SQL/migraciones, auth/RBAC/RLS, Supabase, códigos de acceso, Web Push ni modo DEMO. El alcance es frontend: experiencia `/demo/guest`, iconografía de departamentos/artículos, barra de demo a 360 px, traducciones nuevas, documentación y capturas.

### Entorno Ficha 04

| Elemento | Valor |
| --- | --- |
| Rama / base | `dev` en `6b499ba` (`main` sin cambios) |
| Node.js / pnpm / Next.js | v24.22.2 / 8.15.1 / 16.5.3 |
| Navegador | Google Chrome instalado, controlado con Playwright (`playwright-core` 1.66.1, harness temporal fuera del repositorio) |
| Dependencias nuevas | Ninguna; `lucide-react` 1.96.0 y Tailwind 4 ya estaban instalados |
| Viewports de validación | 360×800, 390×844, 430×932, 480×900, 768×1024, 1024×768 y 1440×900 |
| Datos | Seed mock de la demo (sin backend) |
| Fecha | 2026-12-31 |

### Cambios validados Ficha 04

- **Nuevos**: `src/config/article-icons.ts` (16 claves estables → icono Lucide, respaldo `Package`), `src/components/shared/article-icon.tsx` (`ArticleIcon` reutilizable con `aria-hidden="true"`).
- **Modificados**: `src/components/guest/guest-experience.tsx` (grid responsive por container queries, cabecera de departamento seleccionado, tarjetas de artículo con icono/selección/stepper y movimiento discreto, iconos en revisión), `src/components/demo/demo-bar.tsx` (navegación compacta a 360 px), diccionarios `pt-BR.ts`/`es.ts`/`en.ts` (`guest.selected`), `docs/design/DESIGN_SYSTEM.md`, `docs/screenshots/README.md` y esta sección.
- **Capturas**: actualizadas `03`–`06`, `18` y `20`; nuevas `22`–`25` (tablet y escritorio).

### Comandos y resultados Ficha 04

| # | Comando | Resultado |
| --- | --- | --- |
| 1 | `pnpm install --frozen-lockfile` | Correcto: *Lockfile is up to date* / `Already up to date`; sin dependencias nuevas. |
| 2 | `pnpm typecheck` | Correcto, sin errores. |
| 3 | `pnpm lint` | Correcto, sin errores ni advertencias. |
| 4 | `pnpm build` | Correcto: Next.js 16.5.3, `✓ Compiled successfully`, TypeScript OK, **7 páginas estáticas** + `ƒ Proxy (Middleware)`. |
| 5 | Comprobación unitaria de `article-icons.ts` con Node `--experimental-strip-types` | Correcto: **16 claves estables**, `sparkling_water` → `CupSoda`, claves nuevas/desconocidas y claves de prototipo (`toString`) → respaldo `Package`. |
| 6 | E2E general existente (`e2e.mjs`, harness temporal, build de producción en `:3100`) | **13/13 pasos PASS**, `ISSUES (0)`. |
| 7 | E2E funcional F04 (`f04-functional.mjs`, harness temporal, `:3100`) | **9/9 pasos PASS**, `ISSUES (0)`. |
| 8 | Validación visual F04 (`f04-visual.mjs`, harness temporal, `:3100`) | **7/7 viewports PASS**, `ISSUES (0)`. |
| 9 | Generación de capturas de documentación (`f04-docs-shots.mjs`) | **10 capturas** generadas, `ISSUES (0)`. |

### Pruebas funcionales Ficha 04

Cobertura verificada entre el E2E general (13 pasos) y el E2E funcional F04 (9 pasos), ambos contra el build de producción:

- **Tres departamentos y catálogos**: Governança (6 artículos), Manutenção (5) y Serviço de Quarto (5); cada tarjeta muestra su icono de departamento y cada artículo su icono Lucide esperado (`data-article-icon`). La cabecera del paso de artículos muestra icono, nombre, título y descripción del departamento seleccionado.
- **Cantidades y validación**: añadir, quitar, incrementar y decrementar; límite máximo 20 con botón `+` deshabilitado y sin superar 20; solicitud vacía bloquea `Continuar` y muestra el estado vacío correspondiente.
- **Revisión y envío**: la revisión conserva icono por artículo, nombre y cantidad (`2×`), nota opcional y prioridad urgente; volver a artículos y regresar conserva cantidades, nota y prioridad. Al enviar se genera un protocolo (`SR-…`), aparece en “Minhas solicitações” y se persiste en `localStorage`; recargar mantiene la solicitud.
- **Comunicación huésped ↔ departamento ↔ recepción**: la solicitud creada aparece en Pendientes del departamento; avanzar `pending → preparing → on_the_way → completed` la mueve entre columnas y el E2E general verifica las notificaciones de nueva solicitud y de cambios de estado. Recepción refleja la solicitud y sus estadísticas/filtros; el huésped ve el estado final `Entregue` tras avanzar los estados.
- **i18n PT/ES/EN**: la experiencia completa se traduce, incluido el nuevo texto de selección (`Selecionado` / `Seleccionado` / `Selected`); los iconos no cambian con el idioma; el idioma persiste tras recargar y vuelve a PT-BR.
- **Persistencia y reset**: recargar conserva la solicitud; “Restabelecer dados” restaura las 12 solicitudes del seed en `localStorage` y elimina la solicitud creada de “Minhas solicitações”.
- **Accesibilidad e interacción**: navegación por teclado con `Tab` hasta tarjetas de departamento y botones de cantidad, activación con `Enter`, anillo de foco visible, `aria-label` traducido en botones de cantidad, `aria-hidden="true"` en iconos decorativos y `aria-live="polite"` en la cantidad. Con `prefers-reduced-motion: reduce` las transiciones calculadas quedan anuladas (≤ 20 ms) vía `MotionConfig`/media query.
- **Iconos**: `ArticleIcon` usa el mapa directo `ARTICLE_ICONS` y `FALLBACK_ARTICLE_ICON` en render (evita creación dinámica de componentes); `getArticleIcon` mantiene el respaldo para claves nuevas o de prototipo.

### Validación visual responsive Ficha 04

Mediciones reales de `f04-visual.mjs` (sin scroll horizontal, sin nombres/descripciones recortados, iconos y flechas dentro de las tarjetas, contraste ≥ 4.5:1, controles táctiles contenidos y etiqueta de selección sin truncar):

| Viewport | Departamentos | Artículos | Alturas por tarjeta | Scroll horizontal |
| --- | --- | --- | --- | --- |
| 360×800 | 1 columna (horizontal) | 1 columna | Dept. 122 px · Art. 154 px | 0 (`scrollWidth == innerWidth == 360`) |
| 390×844 | 1 columna (horizontal) | 1 columna | Dept. 102 px · Art. 154 px | 0 |
| 430×932 | 2 columnas (vertical) | 1 columna | Dept. 204 px · Art. 152 px | 0 |
| 480×900 | 2 columnas (vertical) | 1 columna | Dept. 180 px · Art. 135 px | 0 |
| 768×1024 | 2 columnas (vertical) | 2 columnas | Dept. 161 px · Art. 158 px | 0 |
| 1024×768 | 2 columnas (vertical) | 2 columnas | Dept. 161 px · Art. 158 px | 0 |
| 1440×900 | 2 columnas (vertical) | 2 columnas | Dept. 161 px · Art. 158 px | 0 |

Detalles comprobados en los 7 anchos:

- **Grid automático por container queries** (sin toggle manual): departamentos a 1 columna por debajo de 384 px de contenedor y 2 desde 384 px; artículos a 1 columna por debajo de 520 px y 2 desde 520 px. `auto-rows-fr` iguala las alturas de todas las tarjetas de cada grid (los valores de la tabla son uniformes por vista).
- **Departamentos**: en 1 columna la tarjeta es horizontal con icono, texto y flecha a la derecha; en 2 columnas es vertical/compacta con icono arriba y flecha arriba a la derecha. Ningún nombre o descripción se recorta ni solapa icono/flecha; las descripciones hacen wrap.
- **Artículos**: icono alineado con el nombre, nombre y descripción siempre visibles, pie con `Adicionar` (48 px de alto) o estado seleccionado con fondo `primary-soft`, borde `primary`, icono invertido, check + etiqueta textual (`Selecionado`) y stepper `− / cantidad / +` con botones de 44×44 px. El contraste de la descripción seleccionada usa `text-foreground/75` (~6.0:1); la no seleccionada, `muted-foreground` sobre tarjeta (4.97:1).
- **Estados y feedback**: seleccionado vs no seleccionado difiere en fondo, borde e icono (no solo color); el stepper incrementa y decrementa en todos los anchos; el número tiene feedback de escala discreto.
- **Revisión y éxito**: sin desbordes en ningún viewport; la revisión muestra un icono por artículo y conserva nombre/cantidad; éxito contiene protocolo y acciones dentro del viewport.

### Capturas de pantalla Ficha 04

- **Móvil (390×844, DPR 1.5)**: `03-guest-departments-mobile.png`, `04-guest-items-mobile.png`, `05-guest-review-mobile.png`, `06-guest-success-mobile.png`, `18-guest-es-mobile.png`, `20-guest-my-requests-mobile.png`.
- **Tablet (768×1024, DPR 1.5)**: `22-guest-departments-tablet.png`, `23-guest-items-tablet.png`.
- **Escritorio (1440×900, DPR 1.5)**: `24-guest-departments-desktop.png`, `25-guest-items-desktop.png`.
- Galería actualizada a **25 capturas** en [docs/screenshots/README.md](screenshots/README.md), con método de captura limpio (contexto nuevo por viewport, `scrollTo(0, 0)`, viewport expandido a la altura del documento para evitar artefactos de barras sticky). Capturas revisadas visualmente.

### Incidencias detectadas y corregidas durante la validación Ficha 04

1. **`BottleWater` no disponible en `lucide-react` 1.96.0**: se verificó la ausencia del export y se sustituyó por `CupSoda` para `sparkling_water`, documentado en `DESIGN_SYSTEM.md` y en el código.
2. **ESLint `react-hooks/static-components`**: `ArticleIcon` obtenía el componente mediante `getArticleIcon()` durante el render, lo que ESLint rechaza como creación dinámica de componentes. Se resolvió con búsqueda directa en `ARTICLE_ICONS` + `FALLBACK_ARTICLE_ICON`; `getArticleIcon` permanece para usos fuera de render.
3. **Desbordamiento horizontal de 2 px a 360 px**: causado por los enlaces de navegación de `DemoBar` (preexistente al añadir la validación de 360 px). Se compactaron clases base (`px-2`, `text-xs`, `gap-1`) y se restauraron valores mayores desde `sm`; el nuevo test visual confirma `scrollWidth == innerWidth == 360`.
4. **Contraste insuficiente en descripción seleccionada**: `muted-foreground` sobre `primary-soft` daba 4.29:1; se cambió solo en estado seleccionado a `text-foreground/75` (~6.0:1) manteniendo la jerarquía visual.
5. **Objetivos táctiles y equilibrio**: los botones del stepper pasaron de 40 px a `size-11` (44×44 px) con `p-0.5` en el contenedor, y `Adicionar` a `h-12` (48 px); se añadió `auto-rows-fr` a ambos grids para igualar alturas por fila.
6. **Ajustes del harness temporal (no producto)**: se usaron locators `:visible` por las copias ocultas de rutas que mantiene Next.js Activity al navegar entre demos, y se hicieron case-insensitive las aserciones de textos en mayúsculas traducidos. No se modificó código de producto por estos ajustes.

### Limitaciones de la validación Ficha 04

- El harness de Playwright (`playwright-core` + Chrome instalado) es temporal y **no está versionado** en el repositorio; no se añadieron dependencias de test ni una suite E2E permanente. Las pruebas se ejecutaron contra el build de producción local en el puerto 3100.
- **No se ejecutaron pruebas de base de datos, pgTAP ni `supabase db reset`** en F04 porque no hay cambios en SQL/migraciones/RLS ni en la conexión Supabase; el stack local/Docker permaneció detenido. Las validaciones pgTAP de F03 siguen siendo la referencia de base de datos.
- La validación visual se ejecutó en **Chrome headless** en los 7 viewports indicados; no se probó en Safari/Firefox, dispositivos físicos ni con lector de pantalla real. La accesibilidad se comprobó con navegación por teclado, foco visible, atributos ARIA, contraste calculado y `prefers-reduced-motion`, no como auditoría WCAG exhaustiva.
- Las capturas se revisaron manualmente; no hay una suite de regresión visual por comparación de píxeles.
- La sustitución `BottleWater` → `CupSoda` es una decisión visual documentada mientras la versión instalada de `lucide-react` no exporte `BottleWater`.
- La demo sigue siendo mock y sin backend; no se validó despliegue, producción ni persistencia real.

### Cómo reproducir la Ficha 04

```bash
pnpm install --frozen-lockfile
pnpm typecheck
pnpm lint
pnpm build
pnpm start --port 3100
```

Con el servidor en marcha, abrir `http://localhost:3100/demo/guest` y comprobar manualmente en 360, 390, 430, 480, 768, 1024 y 1440 px de ancho: cambio de 1 a 2 columnas, ausencia de scroll horizontal, nombres/descripciones completos, iconos y flechas alineados, estados de selección y stepper. Para repetir las pruebas automatizadas descritas aquí hay que recrear el harness temporal con Playwright/Chrome fuera del repositorio o usar cualquier cliente Playwright contra ese servidor; no está incluido en el entregable.

---

## Ficha 05 — Catálogos, servicios, menús y panel de administración

Validación ejecutada el **2 de enero de 2027** sobre la rama `dev` (sin tocar `main`, sin proyecto remoto ni producción). Cubre el modelo de catálogos extendido (categorías, variantes/complementos, disponibilidad con histórico, imágenes en Storage), sus RPCs/resolvers/RLS, el seed demo con usuarios Auth locales, el panel `/login`, `/app` y `/app/catalogs`, y las pruebas pgTAP/unitarias/E2E. La demo de la Ficha 01 (`/`, `/demo/*`) sigue con mocks y sin importar Supabase.

### Entorno Ficha 05

| Elemento | Valor |
| --- | --- |
| Rama / base | `dev` (F05 añade 3 migraciones incrementales; F02/F03 sin editar) |
| Supabase CLI / Docker | 3.5.0 / 28.0.1 |
| Stack local | **Completo** (`supabase start`): PostgreSQL en `127.0.0.1:54322`, API/PostgREST/Auth/Storage en `http://127.0.0.1:54321` |
| Node.js / pnpm / Next.js | v24.22.2 / 8.15.1 / 16.5.3 |
| Dependencias nuevas | Ninguna (se reutilizan `@supabase/supabase-js` 2.121.0 y `@supabase/ssr` 0.12.7) |
| Configuración local | `.env.local` **no versionado** (ignorado por `.gitignore`) con `NEXT_PUBLIC_SUPABASE_URL=http://127.0.0.1:54321` y la clave `anon` local; nunca `service_role` |
| Servidor de validación | Build de producción en `http://127.0.0.1:3100` (`pnpm build` + `pnpm exec next start -p 3100`) |
| Harness E2E | Playwright temporal fuera del repositorio (`f05-core.mjs`, `f05-content.mjs`, `f05-permissions.mjs`) |
| Fecha | 2027-01-02 |

### Cambios validados Ficha 05

- **Migraciones nuevas** (no se editó ninguna de F02/F03):
  - `supabase/migrations/20261231100000_catalog_domain_extensions.sql` (1542 líneas): columnas i18n/moneda/unidades en `properties`/`catalogs`/`articles`/`catalog_articles`, tablas `catalog_categories`, `article_variant_groups`, `article_variants`, `article_addon_groups`, `article_addons`, `catalog_availability_history`, triggers de integridad/inmutabilidad/histórico, helpers `app.is_valid_i18n_map`, resolvers efectivos `resolve_property_catalog_full`, `resolve_property_categories`, `resolve_article_options` (contrato legado `resolve_property_catalog` intacto).
  - `supabase/migrations/20261231100100_catalog_rpcs_rls_and_grants.sql` (1213 líneas): helpers `can_access_*`/`can_manage_*`/`can_manage_catalog_image_path`, RPCs `save_catalog_article_customization`, `set_catalog_article_availability`, `save_article_option_groups`, `assert_article_selection_valid`, RLS/grants de las tablas nuevas y bucket `catalog-images` con 4 políticas de Storage.
  - `supabase/migrations/20261231100200_catalog_admin_resolvers_and_actions.sql` (901 líneas): resolvers admin, `set_catalog_article_active` y `set_catalog_article_sort_order`.
- **Seed** `supabase/seed.sql`: usuarios Auth locales + identidades, membresías/roles de ejemplo, 6 catálogos (3 org + 3 propiedad), 29 artículos, 33 `catalog_articles`, 8 categorías (7 org + 1 override), 4 grupos de variantes/10 variantes, 2 grupos de complementos/6 complementos, 30 filas de histórico y overrides locales de ejemplo. Doble ejecución idempotente verificada.
- **Backend de administración**: `src/modules/catalogs/admin-types.ts`, `admin-logic.ts` (734 líneas, validadores puros), `admin-repository.ts` (1066 líneas, lecturas vía resolvers admin, escrituras vía RLS/RPCs, `ensurePropertyCatalog`, subida de imágenes a Storage), `admin-error-messages.ts`.
- **UI de staff**: `src/app/login/page.tsx`, `src/app/app/layout.tsx`, `src/app/app/page.tsx`, `src/app/app/catalogs/page.tsx`; `src/components/staff/{login-form,staff-app-shell,staff-overview}.tsx`; `src/components/catalogs/{catalog-admin-workspace,article-dialog,category-dialog,availability-dialog,option-groups-editor,image-field,form-field}.tsx`; `src/components/ui/input.tsx`.
- **Integración**: enlaces de acceso de staff en `site-header.tsx`/`site-footer.tsx`, claves i18n `login.*`, `staff.*` y `catalogAdmin.*` en `pt-BR.ts`/`es.ts`/`en.ts`, `package.json` (`pnpm test` → `node --test 'tests/unit/*.test.mjs'`), `tests/unit/catalog-admin.test.mjs` (15 tests), `supabase/tests/database/09_catalog_system.sql` (98 tests) y tests `04`/`05`/`06` actualizados a las nuevas tablas/funciones/seed.
- **Documentación**: `docs/catalogs/{CATALOGS,INHERITANCE,IMAGES}.md`, actualización de arquitectura, base de datos, seguridad, diseño, `README.md`, `.env.example`, `docs/screenshots/README.md` y esta sección. Capturas nuevas `26`–`38`.

### Comandos y resultados Ficha 05

| # | Comando | Resultado |
| --- | --- | --- |
| 1 | `pnpm install --frozen-lockfile` | Correcto: *Lockfile is up to date* / `Already up to date`; sin dependencias nuevas. |
| 2 | `pnpm typecheck` | Correcto, sin errores. |
| 3 | `pnpm lint` | Correcto, sin errores ni advertencias. |
| 4 | `pnpm build` | Correcto: Next.js 16.5.3, `✓ Compiled successfully`, TypeScript OK; nuevas rutas dinámicas `/login`, `/app` y `/app/catalogs` + `ƒ Proxy (Middleware)`. |
| 5 | `pnpm test` | Correcto: **15/15** tests unitarios (`tests/unit/catalog-admin.test.mjs`). |
| 6 | `supabase db reset` | Correcto: recrea la base, aplica las **13 migraciones** (7 F02 + 3 F03 + 3 F05, sin editar las anteriores) y ejecuta `supabase/seed.sql` sin errores; seed re-ejecutado dos veces sin duplicar filas. |
| 7 | `supabase db lint --schema app,public --fail-on warning` | Correcto: **“No schema errors found”**. |
| 8 | `supabase test db` (workaround de montaje, 9 archivos) | Correcto: **Files=9, Tests=691, Result: PASS** (detalle abajo). |
| 9 | Introspección de esquema/seguridad | **23 tablas** en `public` (todas con RLS), **75 políticas** en `public` (todas `authenticated`, **0 anon/PUBLIC**) + **4 políticas** en `storage.objects`; **61 funciones** públicas (49 `SECURITY DEFINER` / 12 `INVOKER`) y **28** en `app` (15/13); **56 triggers** en `public` + 1 en `auth.users`; **240 constraints**; **89 índices**; **3 vistas**; bucket `catalog-images` público, 2 MiB, JPEG/PNG/WebP/AVIF. |
| 10 | Introspección del seed | 1 organización, 1 propiedad, 3 departamentos, **6 usuarios** Auth con perfil, 6 membresías, 5 membresías de propiedad, 6 roles, 6 catálogos, 29 artículos, 33 `catalog_articles`, 8 categorías, 4 grupos/10 variantes, 2 grupos/6 complementos, 30 filas de histórico. |
| 11 | E2E F05 núcleo (`f05-core.mjs`, harness temporal) | **8/8** pasos PASS: redirección no autenticada a `/login?error=auth_required&next=/app/catalogs`, login, resumen `/app`, selector de propiedad/departamentos, catálogos de Gobernanza/Mantenimiento/Room Service, cambio de departamento y cierre de sesión. |
| 12 | E2E F05 contenido (`f05-content.mjs`, harness temporal) | **8/8** pasos PASS: badges de origen/estado/disponibilidad, alta de artículo/categoría local, edición de artículo heredado sin tocar la plantilla (origen `property_customized`), personalización de categoría (`drinks` → «Bebidas geladas»), variantes/complementos, disponibilidad con motivo y reactivación, filtro/reordenación y subida de imagen; únicos errores esperados: 409 por clave duplicada. |
| 13 | E2E F05 permisos (`f05-permissions.mjs`, harness temporal) | **7/7** pasos PASS: operador en modo solo lectura limitado a su departamento, administradores departamentales acotados, denegación 403 de RPCs/REST fuera de ámbito y éxito en el propio, denegación de subida a Storage no autorizada y éxito autorizado con limpieza, cambio de idioma es → en → pt-BR y verificación de redirects/`next` saneado. |
| 14 | Capturas de documentación (`docs-shots`, harness temporal) | **13 capturas nuevas** (`26`–`38`) sobre build de producción + stack local limpio tras `supabase db reset`, 1440×900 (y 390×844 para la móvil) a DPR 1.5; revisión visual de 26/28/33/38 y del resto en la galería. |
| 15 | Revisión de secretos y branch | Sin `.env`/`.env.local`/claves versionadas (`.env.local` local ignorado); sin `service_role` en `src/` (solo el rechazo explícito en `src/lib/auth/config.ts`); la demo `/` y `/demo/*` no importa módulos de Supabase; el harness QA y el `.env.local` quedan fuera del repositorio; rama `dev`, `main` intacta. |

### Pruebas pgTAP Ficha 05

Ejecución (resumen):

```text
01_schema_and_constraints.sql .................... ok (51 aserciones)
02_settings_inheritance.sql ...................... ok (39)
03_catalogs_and_articles.sql ..................... ok (60)
04_rls_and_privileges.sql ........................ ok (29)
05_seed_verification.sql ......................... ok (18)
06_security_model_and_privileges.sql ............. ok (60)
07_rbac_rpcs_escalation_and_disabled.sql ......... ok (137)
08_rls_tenant_isolation.sql ...................... ok (199)
09_catalog_system.sql ............................ ok (98)
All tests successful.
Files=9, Tests=691, Result: PASS
```

| Archivo | Ficha | Qué valida |
| --- | --- | --- |
| `01`–`03` | F02 | Esquema/constraints/borrado (51), herencia de settings (39), catálogos/artículos base (60); sin cambios. |
| `04_rls_and_privileges.sql` | F02→F05 | Actualizado: 23 tablas públicas con RLS y 75 políticas (+4 Storage en `09`), 0 `anon`/`PUBLIC`, privilegios de tablas nuevas, vistas `security_invoker`. |
| `05_seed_verification.sql` | F02→F05 | Seed ampliado verificado: catálogos/artículos/categorías/opciones/histórico demo, usuarios locales y sus roles. |
| `06_security_model_and_privileges.sql` | F03→F05 | 60 aserciones: modelo de seguridad F03 + conteos de privilegios actualizados para funciones/tablas F05. |
| `07`–`08` | F03 | RBAC/RPCs/escalamiento (137) y aislamiento RLS multi-tenant (199); sin cambios. |
| `09_catalog_system.sql` | F05 | 98 aserciones: columnas/límites/constraints de dominio, i18n (`app.is_valid_i18n_map`), inmutabilidad de `scope`/`key`, categorías y FKs de artículo, overrides de `catalog_articles`, histórico append-only y privilegios, grupos/opciones de variantes y complementos, RPCs de catálogo (`save_catalog_article_customization`, `set_catalog_article_availability`, `set_catalog_article_active`, `set_catalog_article_sort_order`, `save_article_option_groups`, `assert_article_selection_valid`), resolvers efectivos/admin y sus orígenes, RLS/grants de tablas nuevas y bucket/Storage. |

### Pruebas funcionales y permisos Ficha 05

Cobertura verificada con el harness E2E temporal sobre el build de producción y el stack local:

- **Autenticación y navegación**: `/app/catalogs` sin sesión redirige a `/login?error=auth_required&next=%2Fapp%2Fcatalogs`; login con `gestor@hotel-requests.local` lleva a `/app`; el resumen muestra perfil, roles y departamentos; logout limpia la sesión y vuelve a proteger `/app`.
- **Gestión de catálogo**: cambio de propiedad/departamento, categorías heredadas y locales (edición de `drinks` crea override local sin tocar la org), artículos con badges de origen (`Herdado da organização`, `Personalizado pela propriedade`, `Próprio da propriedade`, `Desativado nesta propriedade`), estado activo/inactivo y disponibilidad con/sin fecha; edición de artículo heredado conserva la plantilla de la organización y registra overrides locales; artículo propio de la propiedad no visible en otra; alta con clave duplicada devuelve error de duplicado legible (409 esperado en la prueba).
- **Opciones**: grupos de variantes obligatorios (`min ≥ 1`) y complementos opcionales; validaciones de límites (`min ≤ max`, `max ≤ nº opciones`, grupo activo con al menos una opción, claves únicas) aplicadas tanto en cliente como en RPC; `assert_article_selection_valid` acepta selecciones válidas y rechaza duplicados/fuera de rango/opciones inactivas.
- **Disponibilidad e histórico**: marcar no disponible con motivo y fecha; reactivar limpia motivo/fecha; el resolver efectivo calcula `is_available` con `unavailable_until`; cada cambio inserta fila en `catalog_availability_history` (append-only, solo lectura para el staff de su ámbito).
- **Permisos y multi-tenant**: `operador` (rol `operator` en `room_service`) entra en modo solo lectura y solo ve su departamento; `governanca@`/`manutencao@`/`roomservice@` solo pueden mutar su departamento en la propiedad; RPCs/REST fuera de ámbito devuelven 403 y dentro del ámbito funcionan; `gestor@` (organization admin) puede gestionar la plantilla de la organización; Storage rechaza escrituras no autorizadas y acepta la ruta válida (objeto de prueba eliminado después).
- **Imágenes**: validación cliente de tipo/tamaño, subida a `catalog-images` y URL pública guardada en el artículo; rechazo de `data:` en base de datos y de rutas de otra organización/propiedad/departamento en RLS.
- **i18n**: panel en `pt-BR` por defecto, cambio a `es` y `en` y vuelta a `pt-BR`, con fechas/moneda formateadas por locale.
- **Contenido demo**: Gobernanza 11 artículos org + `slippers` propio + overrides `amenities_kit`/`ironing_board`; Mantenimiento 10 heredados; Room Service 7 con 7 categorías + override `drinks`, `fruit_platter` no disponible, `orange_juice` a 16,00 BRL, menú «Bebidas geladas».

### Capturas de pantalla Ficha 05

- **Escritorio (1440×900, DPR 1.5)**: `26-login-desktop.png`, `27-staff-overview-desktop.png`, `28-catalog-admin-governance-desktop.png`, `29-catalog-admin-maintenance-desktop.png`, `30-catalog-admin-room-service-desktop.png`, `31-catalog-admin-filtered-desktop.png`, `32-catalog-article-dialog-desktop.png`, `33-catalog-options-dialog-desktop.png`, `34-catalog-availability-dialog-desktop.png`, `35-catalog-category-dialog-desktop.png`, `36-catalog-admin-es-desktop.png`, `37-catalog-admin-read-only-desktop.png`.
- **Móvil (390×844, DPR 1.5)**: `38-catalog-admin-mobile.png`.
- Galería actualizada a **38 capturas** en [docs/screenshots/README.md](screenshots/README.md), con sección propia del panel de staff y administración de catálogos y notas de regeneración (stack local completo + `.env.local` no versionado + `supabase db reset` previo).

### Revisión de secretos y alcance Ficha 05

- `.env.local` (URL local + clave `anon` local) existe solo en el entorno de trabajo y está ignorado por `.gitignore`; no se versiona. `.env.example` documenta las variables públicas y advierte de no usar `service_role`.
- Ningún archivo de `src/` usa `SUPABASE_SERVICE_ROLE_KEY`; `service_role` solo aparece como rechazo en `src/lib/auth/config.ts`, en comentarios/docs y en SQL/tests como nombre de rol PostgreSQL. El harness E2E usa la clave `service_role` local solo para limpiar objetos de Storage de prueba y no forma parte del repositorio.
- La demo `/` y `/demo/*` no importa `src/lib/auth`, `src/lib/data`, `src/lib/authorization`, `src/lib/navigation`, `src/modules/catalogs/admin-*` ni `@supabase/*`; sigue funcionando sin variables de entorno. El panel de staff es una ruta separada (`/login`, `/app`, `/app/catalogs`).
- La contraseña demo `HotelRequests#2026` es pública solo para el seed local; la UI de login únicamente muestra la lista de cuentas demo con `NODE_ENV === "development"`.

### Limitaciones de la validación Ficha 05

- Todo es **local**: no hay proyecto Supabase remoto, staging ni producción; no se validaron SMTP/emails reales, refresh tokens de larga duración, CDN de imágenes ni cabeceras de infraestructura.
- No hay UI de registro/recuperación de contraseña ni de administración de usuarios/roles; la gestión de identidades sigue siendo por SQL/seed/RPCs y la UI cubre catálogos.
- El panel de catálogos cubre el flujo de **artículos, categorías, opciones, disponibilidad e imágenes**; no hay aún pantallas para pedidos, estancias, check-in/out, notificaciones ni Web Push (F06+). La tabla `catalog_availability_history` es la única auditoría específica de catálogo; los cambios de artículos/categorías no se registran en `security_audit_log` salvo que una RPC lo haga explícitamente (hoy no).
- `catalog.allow_property_overrides` sigue reservado en settings; la personalización local se controla por RLS/permisos y el catálogo local por propiedad.
- La validación E2E se ejecutó con un harness temporal no versionado (Playwright + Chrome) y un único navegador; no se probó en Safari/Firefox ni con lectores de pantalla reales.
- El workaround de montaje de Docker Desktop para `supabase test db` sigue vigente (ver F02/F03).
- Las capturas se revisaron visualmente; no hay suite de regresión visual por píxeles.

### Cómo reproducir la Ficha 05

```bash
# 1. Stack local completo y base limpia
supabase start
supabase db reset
supabase db lint --schema app,public --fail-on warning

# 2. pgTAP (workaround de montaje)
TMPROOT=/private/var/folders/40/jd6bxw3n6bv1mx5v03j3zvnm0000gn/T/opencode
WORK="$TMPROOT/supa-test-workdir"
rm -rf "$WORK" && mkdir -p "$WORK/supabase/tests/database"
cp supabase/config.jsonc "$WORK/supabase/config.jsonc"
cp supabase/tests/database/*.sql "$WORK/supabase/tests/database/"
(cd "$WORK" && supabase test db)

# 3. Calidad frontend
pnpm install --frozen-lockfile
pnpm typecheck
pnpm lint
pnpm test
pnpm build

# 4. Variables públicas locales (archivo NO versionado)
# Crear .env.local con NEXT_PUBLIC_SUPABASE_URL=http://127.0.0.1:54321
# y NEXT_PUBLIC_SUPABASE_ANON_KEY=<anon-key de `supabase status`>
pnpm exec next start -p 3100
```

Abrir `http://127.0.0.1:3100/login` e iniciar sesión con `gestor@hotel-requests.local` / `HotelRequests#2026`; navegar a `/app/catalogs` y comprobar los tres departamentos, categorías, overrides locales y diálogos. Para el modo solo lectura, usar `operador@hotel-requests.local`. Para el E2E automatizado hay que recrear el harness temporal con Playwright/Chrome fuera del repositorio (no incluido en el entregable) o ejecutar las comprobaciones manualmente contra el servidor.
