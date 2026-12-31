# Sistema de diseño

Dirección visual de la Ficha 01: **Aurora Boutique Hotel**, una marca cálida de hotel boutique que da identidad al prototipo sin acoplar la arquitectura a un hotel concreto. Los tokens y componentes son reutilizables para el SaaS multi-tenant.

## Dirección visual

- **Paleta cálida y editorial**: porcelana (`#f6f2eb`), verde botánico (`#1f4d3f`), terracota (`#c26a4a`) y dorado (`#c19754`), con acentos de estado azul, ámbar, violeta y verde.
- **Tipografías**: *Fraunces* (serif variable) para títulos y display; *Manrope* (sans) para UI y cuerpo, cargadas con `next/font/google` y expuestas como `--font-fraunces` / `--font-manrope` → `font-display` / `font-sans`.
- **Sensación**: hotel boutique sereno, con fondos `bg-aurora-wash` (halos radiales cálidos), grano sutil opcional (`bg-grain`), tarjetas claras `bg-card` con sombras suaves y bordes redondeados generosos.
- **Iconografía**: Lucide, trazo fino, iconos decorativos con `aria-hidden="true"`. Los departamentos se configuran en `src/config/departments.ts` y los artículos en `src/config/article-icons.ts`; ambos se renderizan con componentes compartidos (`DepartmentIcon`/`ArticleIcon`).

## Tokens

Definidos en `src/styles/tokens.css` y expuestos a Tailwind 4 en `src/app/globals.css` mediante `@theme inline`. Los componentes usan clases semánticas (`bg-background`, `text-foreground`, `bg-primary`, `text-muted-foreground`, `border-border`…) o variables CSS (`var(--dept-…)`, `var(--status-…)`).

### Superficie y marca

| Token | Valor | Uso |
| --- | --- | --- |
| `--background` | `#f6f2eb` | Fondo de página (porcelana) |
| `--foreground` | `#1e2a26` | Texto principal (verde tinta) |
| `--card` / `--popover` | `#fffdf9` | Tarjetas, menús, sheets |
| `--primary` | `#1f4d3f` | Acciones primarias, navegación activa, foco |
| `--primary-foreground` | `#fbf8f1` | Texto sobre primario |
| `--primary-soft` | `#e5efe9` | Fondos suaves de marca |
| `--secondary` | `#ece5d9` | Superficies secundarias |
| `--muted` / `--muted-foreground` | `#f0ebe2` / `#68716b` | Fondos y texto atenuado |
| `--accent` / `--accent-foreground` | `#f4e2d7` / `#8a4429` | Terracota suave |
| `--terracotta` / `--gold` | `#c26a4a` / `#c19754` | Acentos de marca |
| `--destructive` / `--destructive-foreground` | `#b4432f` / `#fff8f4` | Acciones destructivas (reset) |
| `--border` / `--input` / `--ring` | `#e5ded2` / `#dcd4c6` / `#1f4d3f` | Bordes, campos, foco |
| `--success` / `--warning` / `--info` | `#2f7d5b` / `#b87a22` / `#3f6f9e` | Soporte (con variantes `-soft`) |

### Departamentos

Cada departamento tiene color propio, fondo suave y tinta accesible. `src/config/departments.ts` mapea el `DepartmentKey` a icono y clases.

| Departamento | Icono | Base | Fondo | Tinta |
| --- | --- | --- | --- | --- |
| `housekeeping` · Governança | `Sparkles` | `#2f7259` | `#e4efe8` | `#21513f` |
| `maintenance` · Manutenção | `Wrench` | `#b1762c` | `#f7ead7` | `#7a4d16` |
| `room_service` · Serviço de Quarto | `ConciergeBell` | `#b65f42` | `#f7e4da` | `#7c3c28` |

Estos iconos son la única fuente visual de departamento: se reutilizan en la tarjeta inicial, en la cabecera del paso de artículos, en la revisión y en “Minhas solicitações”, siempre dentro de una ficha con el fondo suave y la tinta semántica del departamento.

### Iconografía de artículos

`src/config/article-icons.ts` asocia la **clave estable** del artículo (`article.key`) con un icono Lucide; no depende de `id`, nombre ni texto traducido, por lo que las sobrescrituras de una propiedad conservan el icono y los artículos personalizados nuevos funcionan con el respaldo `Package`. Los registros de negocio (`src/mocks/data/articles.ts`, `src/modules/catalogs/*`) no contienen componentes ni datos visuales.

| Departamento | Claves → icono |
| --- | --- |
| Governança | `extra_towels` → `Bath`, `amenities_kit` → `Sparkles`, `bed_linen_change` → `Bed`, `room_cleaning` → `SprayCan`, `extra_pillows` → `BedSingle`, `bathrobe` → `Shirt` |
| Manutenção | `air_conditioning` → `AirVent`, `leaking_faucet` → `Droplets`, `light_bulb` → `Lightbulb`, `tv_signal` → `Tv`, `door_lock` → `LockKeyhole` |
| Serviço de Quarto | `fruit_platter` → `Apple`, `natural_sandwich` → `Sandwich`, `orange_juice` → `GlassWater`, `tea_and_cookies` → `Coffee`, `sparkling_water` → `CupSoda` |

> `BottleWater` no existe en `lucide-react` 1.96.0 (versión instalada); `sparkling_water` usa `CupSoda` como equivalente visual documentado. Cualquier clave desconocida devuelve `Package`.

`ArticleIcon` (`src/components/shared/article-icon.tsx`) encapsula la ficha del icono (`aria-hidden="true"`, fondo neutro o de selección) y acepta `className` e `iconClassName` para ajustar tamaño y presentación. En las tarjetas de artículos el icono nunca sustituye al nombre ni a la descripción.

### Estados de solicitud

`src/config/status.ts` mapea estado y prioridad a clases (`softClass`, `textClass`, `dotClass`, `barClass`).

| Estado | Color | Fondo |
| --- | --- | --- |
| `pending` | `#a97020` | `#f8edd9` |
| `preparing` | `#3f6f9e` | `#e5eef7` |
| `on_the_way` | `#6b5ba8` | `#ece8f8` |
| `completed` | `#2f7d5b` | `#e2f1e9` |

| Prioridad | Color | Fondo |
| --- | --- | --- |
| `low` | `#6c7871` | `#edf0ec` |
| `normal` | `#3e6377` | `#e7eff3` |
| `high` | `#b5652c` | `#f8e8da` |
| `urgent` | `#b33f31` | `#f9e3df` |

Las tarjetas urgentes usan además un acento visual (borde/barra) para que destaquen en el kanban sin depender solo del color del badge.

### Radios, elevación y superficies

- `--radius: 1rem` → `rounded-lg` = 1rem, `xl` = 1.25rem, `2xl` = 1.5rem, `3xl` = 2rem; píldoras con `rounded-full`.
- Sombras: `shadow-soft` (elementos discretos), `shadow-card` (tarjetas), `shadow-float` (diálogos, toast, sheets).
- Fondo ambiental: `bg-aurora-wash`; textura opcional `bg-grain`; scroll fino `scrollbar-subtle`; carruseles de pestañas sin scrollbar visible `no-scrollbar`.

## Componentes

### Primitivos (`src/components/ui/`)

Estilo shadcn/ui sobre Radix, sin dependencia del CLI:

| Componente | Base | Notas |
| --- | --- | --- |
| `button.tsx` | CVA + Radix Slot | Variantes `default`, `secondary`, `outline`, `ghost`, `destructive`, `link`; tamaños `sm`, `default`, `lg`, `icon`; `asChild` |
| `card.tsx` | HTML | `Card`, `CardHeader`, `CardTitle`, `CardDescription`, `CardContent`, `CardFooter` |
| `badge.tsx` | CVA | Variantes de color suave |
| `dialog.tsx` | `@radix-ui/react-dialog` | Overlay con blur, animación de entrada, botón de cierre con `closeLabel` traducible |
| `sheet.tsx` | `@radix-ui/react-dialog` | Panel lateral (notificaciones), animación `sheet-in`, cierre con etiqueta traducible |
| `dropdown-menu.tsx` | `@radix-ui/react-dropdown-menu` | Selector de idioma y menús |
| `select.tsx` | `@radix-ui/react-select` | Filtros de recepción accesibles por teclado |
| `label.tsx` | `@radix-ui/react-label` | Etiquetas de formulario |
| `textarea.tsx` | HTML | Nota del huésped, contador de caracteres |

### Compartidos (`src/components/shared/`)

`BrandMark`, `DemoPill` (insignia discreta DEMO), `DepartmentIcon`/`DepartmentGlyph`, `ArticleIcon`, `LanguageSelector`, `PriorityBadge`, `StatusBadge`, `TimeText` (`RelativeTimeText`, `DateTimeText`), `UserChip`, `AppProviders`.

### Experiencias

- **Landing** (`components/public/`): header, hero, tarjetas de las tres experiencias y pilares técnicos, footer. Fondo `bg-aurora-wash` + ilustración SVG de arcos.
- **Huésped** (`components/guest/`): flujo por pasos (departamento → artículos y cantidades → revisión con nota/urgente → éxito con protocolo), barra de progreso y lista “Minhas solicitações”. El contenido usa un contenedor centrado `max-w-xl sm:max-w-2xl` y **container queries** (Tailwind 4 `@container`) para adaptarse al ancho disponible sin selector manual:
  - **Departamentos**: rejilla de 1 columna por debajo de 384 px de contenedor (360 y 390 px) y 2 columnas desde 384 px (430, 480, tablet y escritorio). En 1 columna la tarjeta es horizontal (icono, texto, flecha a la derecha); en 2 columnas es vertical/compacta (icono arriba, flecha arriba a la derecha, nombre y descripción debajo). `auto-rows-fr` iguala alturas por fila.
  - **Artículos**: rejilla de 1 columna por debajo de 520 px de contenedor (360–480 px) y 2 columnas desde 520 px (tablet/escritorio). Cada tarjeta muestra icono, nombre, descripción y pie con `Adicionar` (48 px de alto) o, si está seleccionada, fondo/borde diferenciados, etiqueta textual `Selecionado` con check y stepper `− / cantidad / +` (botones de 44 px). `auto-rows-fr` equilibra alturas entre filas y el pie queda anclado con `mt-auto`.
  - **Paso de artículos**: cabecera del departamento seleccionado con su icono, nombre, título `Escolha os itens` y descripción del departamento; se conserva el botón `Trocar departamento`.
  - **Revisión**: conserva departamento, icono por artículo, nombre y cantidad (`2×`) en una lista clara; no duplica iconos innecesarios.
  - En móvil el paso activo se desplaza a la vista al cambiar de paso.
- **Departamento** (`components/department/`): pestañas por departamento con contadores activos/concluidas; kanban de 4 columnas con cabecera, hint, contador y estado vacío; tarjetas con habitación, código, badges, ítems (con cantidades), nota, tiempo relativo y botón de avance con estado de carga/error. Animaciones de layout con Framer Motion.
- **Recepción** (`components/reception/`): 4 KPIs (total, pendientes, urgentes activas, concluidas), tarjetas de distribución por departamento con barra apilada por estado, leyenda y contadores; filtros (departamento, habitación, estado) con Radix Select; contador de resultados, limpiar filtros, estado vacío y listado responsive (tabla/lista según breakpoint).
- **Notificaciones** (`components/notifications/`): Sheet lateral con filtros, lista, estados vacíos y pie de modo demo.
- **Marco demo** (`components/demo/`): `DemoBar` (logo, DEMO, nav de 3 experiencias, idioma, campana, reset), `DemoShell` (skip link, toast de reset, providers de ámbito), `ResetDemoDialog`, `StaffDepartmentProvider`.

### Marcos de página

- **Ancho**: contenedor `max-w-7xl` con padding `px-4 sm:px-8`; la experiencia huésped usa una columna centrada de hasta `max-w-2xl` (672 px) en tablet/escritorio y `max-w-xl` en móvil.
- **Mobile-first**: la experiencia huésped prioriza 360–390 px (1 columna), pasa a 2 columnas de departamentos desde 430 px y a 2 columnas de artículos en tablet/escritorio (≥768 px); los paneles de staff pasan de una columna a varias según breakpoint (`sm`, `lg`).
- **Barra de demo**: sticky superior con `backdrop-blur`, navegación en píldora; en pantallas pequeñas la navegación ocupa una fila propia y los controles se alinean a la derecha. En 360 px los enlaces usan `text-xs`, `px-2` y `gap-1` (desde `sm` recuperan `text-[13px]`, `px-2.5` y `gap-1.5`) para evitar scroll horizontal.

## Movimiento

- **Framer Motion** para transiciones de paso del huésped, entrada discreta y escalonada de tarjetas de departamento/artículo, feedback de cantidad (el número escala ligeramente al cambiar), tarjetas del kanban (`layout`), notificaciones (entrada/salida), toast y aparición de contenido. `MotionConfig reducedMotion="user"` respeta la preferencia del sistema.
- **CSS** en `tokens.css`: keyframes `hr-overlay-in`, `hr-sheet-in`, `hr-dialog-in`, `hr-pop-in`, `hr-toast-in`, `hr-pulse-ring`, expuestos como `animate-*`.
- **Regla `prefers-reduced-motion`**: duraciones reducidas a ~0 y `scroll-behavior: auto`.
- El movimiento es informativo (entrada/salida, cambio de estado), nunca imprescindible para entender la UI ni bloqueante para la interacción.

## Accesibilidad

- HTML semántico (`header`, `nav`, `main`, `footer`, `ul/li`), `aria-current="page"` en la navegación activa, `aria-label` traducidos en botones icono (campana, reset, cerrar), `aria-pressed` en filtros de notificaciones y `role="group"` con etiqueta.
- Skip link “Saltar para o conteúdo” en el marco demo; foco visible con `:focus-visible` y anillo de foco en todos los controles.
- Diálogos y sheets Radix con manejo de foco, `Escape` y cierre por overlay; títulos y descripciones asociados.
- Cambios dinámicos relevantes anunciados con `aria-live="polite"` (toast de reset) y texto `sr-only` para el punto de no leída.
- Contraste: textos principales sobre fondos claros; colores de estado y prioridad acompañados siempre de etiqueta textual (no solo color). En la tarjeta de artículo seleccionada la descripción usa `text-foreground/75` sobre `primary-soft` (contraste ≥ 4.5:1) en lugar de `muted-foreground`; la selección combina fondo, borde, icono, check y la etiqueta `Selecionado`/`Seleccionado`/`Selected`.
- Formularios: `Label` asociado, contador de caracteres con límite visible, mensajes de error e invalidación junto al campo.
- Toque: objetivos táctiles de al menos ~36–40 px en controles principales; en la experiencia huésped los botones del stepper miden 44×44 px, `Adicionar` 48 px de alto y el botón de cantidad usa `aria-live="polite"`.
- Iconos decorativos de departamento y artículo llevan `aria-hidden="true"` y siempre van acompañados de texto visible; los botones de cantidad usan `aria-label` traducido (`Aumentar/Diminuir quantidade de …`).
- `lang` del documento sincronizado con el idioma activo.

## Convenciones al extender la UI

1. Usar tokens/clases semánticas antes que hex sueltos; si un color nuevo es recurrente, añadirlo a `tokens.css` y a `@theme inline`.
2. Todo texto visible o `aria-label` pasa por `t()`/`localize()` en los tres idiomas.
3. Reutilizar primitivos de `ui/` y compartidos de `shared/` antes de crear variantes locales.
4. Nuevas animaciones con `prefers-reduced-motion` y sin bloquear la interacción.
5. Mantener los `data-testid` existentes y añadir nuevos con el patrón `área-elemento` en kebab-case.
6. Probar la experiencia huésped en 360, 390, 430, 480, 768, 1024 y 1440 px de ancho; usar container queries para la composición interna y evitar scroll horizontal en todos los anchos. Los paneles de staff deben funcionar en móvil y escritorio.
