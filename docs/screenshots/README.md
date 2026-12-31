# Galería de capturas

25 capturas tomadas sobre el build de producción (`pnpm build` + `pnpm start`) con Chrome headless vía Playwright, en móvil (390×844), tablet (768×1024) y escritorio (1440×900), con datos del seed en pt-BR salvo las capturas en español e inglés. Los datos mostrados son ficticios.

> Las capturas de la **experiencia de huésped** (03–06, 18, 20 y 22–25) se regeneraron en la Ficha 04 con el grid responsive, la iconografía de departamentos/artículos y los estados de selección; el resto corresponde a la Ficha 01 (datos mock). Para regenerarlas se usó un script temporal de QA fuera del repositorio; no forma parte del entregable.

## Landing pública

| | |
| --- | --- |
| ![Landing de escritorio](01-landing-desktop.png) | ![Landing móvil](02-landing-mobile.png) |
| **01 · Landing (escritorio)** — propuesta de valor y acceso a las tres experiencias. | **02 · Landing (móvil)** — adaptación a una columna. |

## Experiencia de huésped (mobile-first)

| | |
| --- | --- |
| ![Huésped · selección de departamento](03-guest-departments-mobile.png) | ![Huésped · selección de artículos](04-guest-items-mobile.png) |
| **03 · Huésped · departamento (390 px)** — 1 columna con tarjetas horizontales, icono y color semántico por departamento. | **04 · Huésped · artículos (390 px)** — cabecera del departamento seleccionado; tarjetas con icono, nombre, descripción, `Selecionado` y stepper `− cantidad +`. |
| ![Huésped · revisión](05-guest-review-mobile.png) | ![Huésped · confirmación](06-guest-success-mobile.png) |
| **05 · Huésped · revisión** — departamento, icono por artículo, nombre y cantidad (`2×`), nota opcional, prioridad urgente y envío. | **06 · Huésped · confirmación** — protocolo generado (`SR-1053`), estado inicial y acceso al seguimiento. |
| ![Huésped · artículos en español](18-guest-es-mobile.png) | ![Huésped · minhas solicitações](20-guest-my-requests-mobile.png) |
| **18 · Huésped en español** — paso de artículos con la misma iconografía y textos traducidos (`Seleccionado`, `Añadir`, `Elegir`...). | **20 · Huésped · minhas solicitações** — de vuelta en el paso de departamento, la nueva solicitud `SR-1053` aparece en la lista con barra de progreso. |

### Huésped en tablet y escritorio

| | |
| --- | --- |
| ![Huésped · departamentos en tablet](22-guest-departments-tablet.png) | ![Huésped · artículos en tablet](23-guest-items-tablet.png) |
| **22 · Huésped · departamento (768 px)** — 2 columnas con tarjetas verticales (icono arriba, flecha arriba a la derecha) y alturas equilibradas. | **23 · Huésped · artículos (768 px)** — 2 columnas de artículos con el mismo patrón de icono, descripción y controles de cantidad. |
| ![Huésped · departamentos en escritorio](24-guest-departments-desktop.png) | ![Huésped · artículos en escritorio](25-guest-items-desktop.png) |
| **24 · Huésped · departamento (1440 px)** — contenedor centrado de hasta 672 px con grid de 2 columnas. | **25 · Huésped · artículos (1440 px)** — grid de 2 columnas con estados seleccionados y no seleccionados diferenciados sin depender solo del color. |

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
2. Playwright (Chromium/Chrome instalado) con viewport de móvil, tablet o escritorio según la captura y `deviceScaleFactor: 1.5` para las capturas de huésped de la Ficha 04, `scrollTo(0, 0)` y expansión del viewport a la altura completa del documento antes de capturar, para que las barras sticky (demo y resumen del pedido) queden en su posición natural sin artefactos de costura.
3. Para las capturas en ES/EN se cambió el idioma desde el selector de la barra de demo antes de capturar; para la captura del reset se abrió el diálogo sin confirmar.

Ver también [VALIDATION.md](../VALIDATION.md), [DESIGN_SYSTEM.md](../design/DESIGN_SYSTEM.md) y el [README](../../README.md).
