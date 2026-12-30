# Galería de capturas

21 capturas tomadas sobre el build de producción (`pnpm build` + `pnpm start`) con Chrome headless vía Playwright, en escritorio (1440×900) y móvil (390×844), con datos del seed en pt-BR salvo las capturas en español e inglés. Los datos mostrados son ficticios.

> Las capturas son de la Ficha 01 (datos mock). Para regenerarlas se usó un script temporal de QA fuera del repositorio; no forma parte del entregable.

## Landing pública

| | |
| --- | --- |
| ![Landing de escritorio](01-landing-desktop.png) | ![Landing móvil](02-landing-mobile.png) |
| **01 · Landing (escritorio)** — propuesta de valor y acceso a las tres experiencias. | **02 · Landing (móvil)** — adaptación a una columna. |

## Experiencia de huésped (mobile-first)

| | |
| --- | --- |
| ![Huésped · selección de departamento](03-guest-departments-mobile.png) | ![Huésped · selección de artículos](04-guest-items-mobile.png) |
| **03 · Huésped · departamento** — cabecera del hotel demo y selección entre Governança, Manutenção y Serviço de Quarto. | **04 · Huésped · artículos** — catálogo efectivo del departamento con cantidades. |
| ![Huésped · revisión](05-guest-review-mobile.png) | ![Huésped · confirmación](06-guest-success-mobile.png) |
| **05 · Huésped · revisión** — resumen de ítems, nota opcional, prioridad urgente y envío. | **06 · Huésped · confirmación** — protocolo generado (`SR-1053`), estado inicial y acceso al seguimiento. |
| ![Huésped · mis solicitudes en español](18-guest-es-mobile.png) | ![Huésped · mis solicitudes](20-guest-my-requests-mobile.png) |
| **18 · Huésped en español** — el mismo flujo con el idioma cambiado a ES. | **20 · Huésped · minhas solicitações** — solicitudes de la habitación 304 con barra de progreso. |

## Panel departamental

| | |
| --- | --- |
| ![Departamento · pendientes](07-department-pending-desktop.png) | ![Departamento · a camino](08-department-on-the-way-desktop.png) |
| **07 · Departamento · Governança** — pestañas por departamento, contadores activos/concluidas y kanban de 4 columnas. | **08 · Departamento · tarjeta en curso** — detalle de tarjeta con ítems, nota y acción siguiente (*Marcar a caminho*). |
| ![Departamento · servicio de habitación](09-department-room-service-desktop.png) | ![Departamento · móvil](10-department-mobile.png) |
| **09 · Departamento · Serviço de Quarto** — etiquetas de estado propias del departamento (*Entregue*). | **10 · Departamento en móvil** — pestañas y columnas apiladas. |
| ![Departamento en inglés](19-department-en-desktop.png) | |
| **19 · Departamento en inglés** — interfaz y nombres de dominio en EN. | |

## Centro de notificaciones

| | |
| --- | --- |
| ![Notificaciones en móvil](11-notifications-mobile.png) | ![Notificaciones en escritorio](12-notifications-desktop.png) |
| **11 · Notificaciones (móvil)** — sheet lateral con filtro Todas/No leídas y acción *Marcar todas como leídas*. | **12 · Notificaciones (recepción, escritorio)** — eventos de nuevas solicitudes, cambios de estado y avisos generales del hotel. |

## Panel de recepción

| | |
| --- | --- |
| ![Recepción · visión general](13-reception-overview-desktop.png) | ![Recepción · filtros sin resultados](14-reception-filters-empty-desktop.png) |
| **13 · Recepción · visión general** — KPIs, distribución por departamento y listado completo. | **14 · Recepción · filtros sin resultados** — estado vacío al combinar filtros. |
| ![Recepción · filtros aplicados](15-reception-filtered-desktop.png) | ![Recepción en español](17-reception-es-desktop.png) |
| **15 · Recepción · filtros aplicados** — departamento, habitación y estado combinados con contador de resultados. | **17 · Recepción en español** — KPIs, distribución y listado con el idioma en ES. |
| ![Recepción · móvil](16-reception-mobile.png) | |
| **16 · Recepción (móvil)** — KPIs en rejilla y listado adaptado a pantalla pequeña. | |

## Marco de demo

| | |
| --- | --- |
| ![Diálogo de confirmación de reset](21-reset-dialog-desktop.png) | |
| **21 · Restablecer datos demo** — diálogo de confirmación del reset; barra superior con navegación, indicador DEMO, selector de idioma, campana y reset. | |

## Cómo se generaron

1. `pnpm build && pnpm start -- -p 3200` (build de producción).
2. Playwright (Chromium/Chrome instalado) con viewport de escritorio o móvil según la captura, `deviceScaleFactor: 1`, `fullPage: true` y `scrollTo(0, 0)` antes de capturar para evitar artefactos de cabecera sticky.
3. Para las capturas en ES/EN se cambió el idioma desde el selector de la barra de demo antes de capturar; para la captura del reset se abrió el diálogo sin confirmar.

Ver también [VALIDATION.md](../VALIDATION.md), [DESIGN_SYSTEM.md](../design/DESIGN_SYSTEM.md) y el [README](../../README.md).
