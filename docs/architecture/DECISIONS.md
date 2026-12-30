# Decisiones de arquitectura (ADRs)

Registro de las decisiones técnicas tomadas para la Ficha 01, con su contexto y consecuencias. El formato es deliberadamente breve; cada ADR enlaza al código o documento relevante.

---

## ADR-001: Next.js App Router con Cache Components y Partial Prefetching

**Contexto**: la ficha pide Next.js moderno (App Router) y la versión instalada por el entorno es Next 16.5.3, que activa por defecto un modelo de renderizado con caché y prerender parcial.

**Decisión**: usar App Router con `cacheComponents: true` y `partialPrefetching: true` en `next.config.ts`. Las páginas son Server Components que renderizan componentes cliente. Todo el árbol de providers va dentro de `<Suspense fallback={<div className="min-h-dvh bg-aurora-wash" />}>` en `src/app/layout.tsx`.

**Motivo**: el prototipo depende de la hora del navegador (`Date.now()`) para sembrar la demo y calcular tiempos relativos. Con Cache Components, leer un valor inestable fuera de `<Suspense>` rompe `next build`. El límite Suspense permite que el HTML base sea prerenderizado (rutas estáticas) mientras el estado de la demo se resuelve en cliente.

**Consecuencias**:
- Las rutas `/`, `/demo/guest`, `/demo/department`, `/demo/reception` y `/manifest.webmanifest` se generan estáticamente.
- Next 16 conserva las rutas visitadas ocultas con `<Activity>`; los filtros y el paso del huésped sobreviven a la navegación. Los stores externos (repositorios e idioma) garantizan datos frescos al volver.
- Las automatizaciones deben filtrar elementos visibles (puede haber DOM oculto de rutas previas).

---

## ADR-002: TypeScript estricto y dominio tipado por módulos

**Contexto**: se necesita una base mantenible para futuras fichas y evitar que la UI dependa de formas ad hoc.

**Decisión**: `strict`, `noUncheckedIndexedAccess` y `noImplicitOverride`. El dominio se organiza en `src/modules/<entidad>` con `types.ts` (sin React), lógica pura y hooks. Las claves de departamento y los estados son uniones literales derivadas de arrays `as const`; los textos de dominio son `LocalizedText = Record<Locale, string>`.

**Consecuencias**: añadir un departamento o estado obliga a actualizar tipos, presentación, diccionarios y seed (el compilador ayuda). No hay `any` en el código de producción.

---

## ADR-003: Repositorios reactivos con `useSyncExternalStore` e inyección de mocks

**Contexto**: la UI debe leer datos que cambian en sesión y, en el futuro, vendrán de Supabase con llamadas asíncronas. No se quiere introducir un gestor de estado externo para un prototipo.

**Decisión**: contratos en `src/modules/*/repository.ts` (y `hotel/types.ts`) con lectura `subscribe` / `getSnapshot` / `getServerSnapshot` y escritura `async`. `RepositoriesProvider` inyecta la implementación; `AppProviders` crea la mock con `createDemoRepositories()`. Los hooks de módulo encapsulan `useSyncExternalStore`.

**Motivo**: `useSyncExternalStore` es la API de React 19 para suscribirse a stores externos, evita desajustes de hidratación con `getServerSnapshot` y no requiere dependencias. Las firmas asíncronas de escritura son idénticas a las que tendrá Supabase.

**Consecuencias**: la UI no cambia al migrar a Supabase: solo se sustituye la fábrica de repositorios. Los snapshots deben ser referencialmente estables (el `DemoStore` reemplaza el estado completo en cada `commit`). Para Supabase, `subscribe` se respaldará con una caché invalidada tras cada mutación (y opcionalmente Realtime).

---

## ADR-004: Store de demo con reglas de dominio, seed relativo, Zod y persistencia versionada

**Contexto**: sin backend, la demo necesita crear solicitudes, avanzar estados, generar notificaciones, sobrevivir recargas y poder restablecerse.

**Decisión**: `DemoStore` (`src/mocks/demo-store.ts`) concentra las reglas simuladas:
- validación de entrada con `createServiceRequestSchema` (Zod) y reglas de dominio (habitación/usuario/departamento/artículo válidos, cantidades, nota);
- secuencia `SR-####` calculada desde el estado;
- transición lineal de estados;
- generación de notificaciones mediante factories;
- persistencia en `localStorage["hotel-requests:demo:v1"]` con `version: 1`, validación estructural al leer y degradación a memoria si el almacenamiento falla;
- `reset()` regenera el seed con fechas relativas a `Date.now()`.

Los errores de dominio usan `RepositoryError` con códigos técnicos (`INVALID_INPUT`, `INVALID_STATUS_TRANSITION`, etc.) que la UI traduce según contexto.

**Consecuencias**: la persistencia es solo del navegador; no hay sincronización entre pestañas ni dispositivos. Cualquier cambio de forma del almacenamiento exige subir `STORAGE_VERSION`. La lógica del store es el contrato de comportamiento que Supabase deberá reproducir (idealmente reforzado en base de datos).

---

## ADR-005: i18n propia tipada (sin librería externa)

**Contexto**: se requiere pt-BR (por defecto), es y en, sin texto visible hardcodeado, con selector persistente.

**Decisión**: diccionarios planos y tipados en `src/lib/i18n/dictionaries/`: `pt-BR.ts` define `TranslationKey` y `es.ts`/`en.ts` se tipan como `Record<TranslationKey, string>`. `formatMessage` interpola `{param}`. El idioma activo vive en un **store externo** dentro de `LanguageProvider` y se consume con `useSyncExternalStore` (no con `useState` en contexto). `getServerSnapshot` devuelve `pt-BR`; un efecto aplica la preferencia guardada tras la hidratación, sincroniza `document.documentElement.lang` y escucha `storage` para otras pestañas. Las notificaciones guardan carga semántica y componen su texto con `buildNotificationCopy()`.

**Motivo**: no añadir dependencias para tres idiomas y un puñado de claves; el tipado cruzado convierte un texto sin traducir en un error de compilación. El store externo es necesario porque Next 16 conserva rutas ocultas con `<Activity>`: un contexto React normal podía quedar con el locale anterior al volver a una pantalla cacheada (bug detectado y corregido durante la validación).

**Consecuencias**:
- El HTML inicial siempre es pt-BR; el cambio de idioma ocurre tras la hidratación (sin parpadeo perceptible en la demo, pero sin SEO multiidioma).
- Los metadatos (`<title>`, `description`, manifest) quedan en pt-BR.
- Añadir un idioma implica crear el diccionario y ampliar `LOCALES`, `LOCALE_LABELS`, `LOCALE_SHORT_LABELS` y `LocalizedText`.
- Las claves no usadas se podaron (21 claves) para mantener los diccionarios ajustados.

---

## ADR-006: Sistema visual propio con Tailwind CSS 4, Radix y Framer Motion

**Contexto**: se pide una UI tipo shadcn/ui con Tailwind, Lucide y Framer Motion, con identidad de hotel boutique.

**Decisión**: Tailwind CSS 4.3.3 cargado con `@tailwindcss/turbopack`; tokens semánticos en `src/styles/tokens.css` expuestos a Tailwind con `@theme inline`. Primitivos propios en `src/components/ui/` sobre Radix (`dialog`, `dropdown-menu`, `label`, `select`, `slot`) con `class-variance-authority`, `clsx` y `tailwind-merge`. Animaciones con Framer Motion respetando `reducedMotion="user"` y `prefers-reduced-motion` en CSS.

**Consecuencias**: no se depende del CLI de shadcn ni de un tema prefijado; los tokens se cambian en un único archivo. La paleta y componentes están documentados en [DESIGN_SYSTEM.md](../design/DESIGN_SYSTEM.md). El estilo de marca (Aurora Boutique Hotel) es parte del prototipo, no un requisito genérico del SaaS.

---

## ADR-007: Catálogos con herencia organización → propiedad

**Contexto**: una cadena necesita plantillas comunes de artículos, pero cada hotel debe poder personalizar su oferta.

**Decisión**: `resolveEffectiveCatalog()` fusiona catálogos activos de organización (`propertyId: null`) y de propiedad por `article.key`; la propiedad sobrescribe u oculta (`isActive: false`) artículos heredados y añade propios; se ordena por `sortOrder`. La función es pura y se usa tanto en la UI (`useEffectiveCatalog`) como en la validación de creación del store.

**Consecuencias**: el catálogo efectivo es siempre derivado (no se persiste duplicado). Los nombres de artículo se copian como snapshot en `RequestItem` para que cambios futuros de catálogo no alteren solicitudes históricas. Ver [MULTI_TENANCY.md](MULTI_TENANCY.md#herencia-de-catálogos).

---

## ADR-008: PWA instalable (sin Service Worker ni Web Push)

**Contexto**: la ficha exige “PWA-ready” y prohíbe expresamente Web Push y notificaciones reales.

**Decisión**: exponer `src/app/manifest.ts` con nombre, iconos 192/512/maskable, `start_url: /demo/guest`, `display: standalone`, `theme_color` y `background_color`; declarar iconos, `appleWebApp` y `viewport.themeColor` en `src/app/layout.tsx`; incluir `public/favicon.ico`. **No** se registra service worker, no hay caché offline ni suscripción push.

**Consecuencias**: la app es instalable en escritorio/móvil compatible, pero requiere conexión y no recibe notificaciones con la app cerrada. Los iconos se generaron para la marca; el manifest declara `lang: pt-BR`. El plan de Web Push está en [NOTIFICATIONS.md](../notifications/NOTIFICATIONS.md).

---

## ADR-009: Centro de notificaciones local con carga semántica y ámbitos

**Contexto**: se requiere un centro de notificaciones local (nuevas solicitudes, cambios de estado, avisos generales; leídas/no leídas) sin Web Push ni Realtime.

**Decisión**: las notificaciones viven en el mismo `DemoStore`, con `audience` lógica (`reception` y/o `departmentKey`), `payload` semántico (sin texto traducido) y `readAt` global de demo. Las factories (`buildNewRequestNotification`, `buildStatusChangeNotification`, `buildGeneralNotification`) se usan en el store y en el seed. La UI filtra por ámbito: recepción ve `reception`; el panel departamental ve el departamento activo; el huésped no ve la campana. “Marcar todas como leídas” actúa solo sobre las no leídas del ámbito visible.

**Consecuencias**: el texto cambia con el idioma sin migrar datos. En producción la lectura debe ser por usuario y la entrega por RLS/Realtime/push. Ver [NOTIFICATIONS.md](../notifications/NOTIFICATIONS.md).

---

## ADR-010: Tres departamentos, incluido `room_service`

**Contexto**: el brief menciona departamentos de hotel sin fijar una lista cerrada; se necesitaba un conjunto realista y manejable.

**Decisión**: `DEPARTMENT_KEYS = ["housekeeping", "maintenance", "room_service"]` (Governança, Manutenção, Serviço de Quarto), con nombre, descripción e icono propios y catálogo de ejemplo cada uno. La etiqueta del estado final varía por departamento (p. ej. “Entregue” en room service).

**Estado**: **decisión provisional**, incluida como pregunta abierta para revisión. Añadir o quitar un departamento es mecánico gracias a las uniones tipadas, pero afecta diccionarios, seed, configuración de propiedad y ámbitos de notificación.

---

## ADR-011: Flujo lineal de estados; el departamento avanza, recepción solo visualiza

**Contexto**: el brief pide kanban departamental con cambio de estado y un panel de recepción.

**Decisión**:
- Estados: `pending → preparing → on_the_way → completed`. `DemoStore.updateStatus` solo acepta el siguiente estado; el resto lanza `INVALID_STATUS_TRANSITION`. Se puede avanzar hasta completar; no se retrocede ni se salta.
- El **panel departamental** muestra 4 columnas y el botón de avance en cada tarjeta activa.
- El **panel de recepción** es de solo lectura: KPIs, distribución por departamento/estado, filtros por departamento, habitación y estado, y listado.
- La UI traduce los errores de transición sin depender del mensaje de error.

**Estado**: el avance de estados desde recepción y la posibilidad de saltos/retrocesos con rol supervisor quedan como preguntas abiertas para revisión.

---

## ADR-012: Alcance de demo sin backend ni autenticación; las rutas no son control de seguridad

**Contexto**: la ficha prohíbe backend real, auth, check-in/out, NFC y códigos de acceso.

**Decisión**: todo corre en el navegador con mocks. Los “usuarios” (`DemoUser`) son etiquetas visuales; no hay sesión ni login. Las rutas `/demo/*` son abiertas y la navegación entre paneles está siempre disponible. Se muestra un indicador discreto **DEMO** en la barra y en el footer de la landing.

**Consecuencias**: la demo no debe desplegarse como producto real sin la capa de autenticación/RLS. El acceso a paneles y departamentos en producción se resolverá con auth + RLS + comprobaciones de servidor (ver [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md)).

---

## ADR-013: Sin secretos ni variables de entorno obligatorias

**Contexto**: la ficha prohíbe secretos, proveedores externos y `service_role` en frontend.

**Decisión**: la aplicación no requiere variables de entorno. `.env.example` contiene solo comentarios que documentan que no hay variables y qué variables públicas tendría una futura integración Supabase (`NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`), además de la advertencia de que `service_role` y las claves VAPID privadas nunca deben ir al cliente. No hay `.env` en el repositorio y `.gitignore` excluye `.env*` (salvo la plantilla).

**Consecuencias**: `pnpm dev`/`pnpm build` funcionan sin configuración. Las fuentes e iconos son locales (`next/font/google` se descarga en build; no hay llamadas a APIs externas en runtime desde el código de la app).

---

## ADR-014: Versionado e instalación

**Contexto**: se necesita un stack reproducible y compatible con el entorno disponible (Node v24.22.2, pnpm 8.15.1).

**Decisión**: fijar las versiones principales y el lockfile (`pnpm-lock.yaml`), con `packageManager: pnpm@8.15.1` y `engines.node >= 20.9.0`:

| Paquete | Versión |
| --- | --- |
| next | 16.5.3 |
| react / react-dom | 19.3.1 |
| typescript | 5.9.3 |
| tailwindcss / @tailwindcss/turbopack | 4.3.3 |
| eslint | 10.17.0 |
| eslint-config-next | 16.5.3 |
| framer-motion | 15.0.3 |
| lucide-react | 1.96.0 |
| zod | 4.6.7 |
| Radix UI (`dialog`/`dropdown-menu`/`label`/`select`/`slot`) | 1.3.8 / 2.3.3 / 2.1.23 / 2.5.3 / 1.5.6 |
| clsx / tailwind-merge / class-variance-authority | 2.1.1 / 3.7.3 / 0.7.1 |

**Nota sobre peers**: `eslint-config-next@16.5.3` trae plugins que declaran peer `eslint <= 9`, mientras el proyecto usa ESLint 10 (lo que instala `create-next-app` en esta versión). `pnpm install` emite advertencias de peer **informativas**; `pnpm lint` se ejecuta sin errores ni advertencias. No se fuerza `overrides` ni se degrada ESLint. Si una actualización futura de `eslint-config-next` declara soporte para ESLint 10, desaparecerán las advertencias sin cambios de código.

**Consecuencias**: la instalación limpia debe hacerse con pnpm 8.15.1 (o compatible con el lockfile) y Node ≥ 20.9. Las versiones exactas instaladas quedan registradas en `pnpm-lock.yaml`.

---

## Preguntas abiertas para revisión

Estas decisiones se tomaron para poder entregar un prototipo coherente, pero conviene confirmarlas antes de la Ficha 02:

1. **Tercer departamento**: ¿se confirma `room_service` (Serviço de Quarto / Servicio a la Habitación / Room Service) como departamento operativo, o el catálogo real de departamentos es otro (p. ej. conserjería, spa, restaurante)?
2. **Avance de estados desde recepción**: hoy recepción solo visualiza y filtra; el avance vive en el panel departamental. ¿Debe recepción poder iniciar/avanzar estados o solo el departamento responsable?
3. **Sesión del huésped**: ¿la identificación futura será por enlace/QR por habitación, código corto de estadía o login ligero? Afecta a la creación de solicitudes, a “mis solicitudes” y a RLS.
4. **Alcance de los avisos generales**: ¿los avisos generales del hotel se gestionan por propiedad o por organización (cadena)? Hoy son notificaciones de propiedad visibles para todo el staff.
5. **Política de transiciones**: ¿se mantiene el flujo lineal `pending → preparing → on_the_way → completed` sin retrocesos, o se permiten saltos/retrocesos con rol supervisor y auditoría?
6. **Room service y estados**: la etiqueta final varía por departamento (“Entregue” / “Resolvido” / “Entregado”). ¿Se mantienen estas etiquetas contextuales o se prefiere un estado final único?
