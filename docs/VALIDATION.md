# Validación — Ficha 01

Registro de la validación ejecutada el **29 de diciembre de 2026** sobre la rama `dev` (partiendo de `main` en `479b589`), con datos mock y sin backend.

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
