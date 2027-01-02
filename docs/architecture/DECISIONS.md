# Decisiones de arquitectura (ADRs)

Registro de las decisiones técnicas tomadas para las Fichas 01–05, con su contexto y consecuencias. El formato es deliberadamente breve; cada ADR enlaza al código o documento relevante.

- **Ficha 01**: ADR-001 a ADR-014 (prototipo Next.js, dominio, mocks, i18n, PWA, alcance sin backend).
- **Ficha 02**: ADR-015 a ADR-021 (modelo de datos PostgreSQL/Supabase local, multi-tenancy, herencia, catálogos base, departamentos, RLS restrictiva, borrado/seed).
- **Ficha 03**: ADR-022 a ADR-027 (Supabase Auth + sesión SSR/proxy, identidades/membresías/roles relacionales y platform owner privilegiado, helpers/RPCs de autorización auditadas, 54 políticas RLS + auditoría append-only, separación frontend auth/autorización/navegación/datos, preparación de huéspedes).
- **Ficha 04**: ADR-028 (mejora visual de la experiencia de huésped: grid responsive por container queries, iconografía de departamentos/artículos y accesibilidad de selección).
- **Ficha 05**: ADR-029 a ADR-036 (dominio de catálogos, i18n JSONB validado, precios/unidades, categorías y opciones, disponibilidad con histórico append-only, imágenes en Storage, RLS/RPCs de catálogo y panel `/login` + `/app` + `/app/catalogs` con Supabase local).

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

**Consecuencias**: el catálogo efectivo es siempre derivado (no se persiste duplicado). Los nombres de artículo se copian como snapshot en `RequestItem` para que cambios futuros de catálogo no alteren solicitudes históricas. Ver [MULTI_TENANCY.md](MULTI_TENANCY.md#relación-con-el-prototipo-mock-vs-base-de-datos).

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

## ADR-015: Esquema PostgreSQL/Supabase local con migraciones versionadas y esquema interno `app`

**Contexto**: la Ficha 02 pide el primer modelo de datos completo y multi-tenant, con constraints, índices, triggers, RLS preliminar y pruebas, sin tocar producción ni conectar la app.

**Decisión**: crear migraciones SQL en `supabase/migrations/` (7 archivos con timestamp del 2026-12-29) aplicadas solo en PostgreSQL 17 local (Supabase CLI 3.5.0 + Docker). El esquema `public` contiene las 12 tablas de negocio, 3 vistas y 3 funciones resolutoras; el esquema interno `app` (no expuesto por la API) contiene helpers y funciones de trigger. Todo se prueba con pgTAP y `supabase db lint` (filtrando los esquemas propios `app,public`).

**Consecuencias**: el modelo es reproducible con `supabase db reset`; los cambios futuros deben ir en nuevas migraciones. No hay proyecto remoto ni `supabase link`. El prototipo no se conecta a la base. Ver [MIGRATIONS.md](../database/MIGRATIONS.md).

---

## ADR-016: Aislamiento multi-tenant con `organization_id`, FKs compuestas y columnas de alcance inmutables

**Contexto**: una cadena puede tener varias propiedades y varios hoteles independientes pueden compartir el SaaS; las relaciones no deben poder cruzar organización/propiedad por error de aplicación.

**Decisión**: `organizations` es el tenant raíz y `properties` la unidad operativa. Las tablas hijas llevan `organization_id` y FKs compuestas contra claves únicas del padre: `(property_id, organization_id) → properties(id, organization_id)` y `(floor_id, property_id, organization_id) → floors(id, property_id, organization_id)` en `rooms`. Las columnas de alcance (`organization_id`, `property_id`, `department_id`, `key` según tabla) son inmutables mediante triggers (`app.enforce_immutable_columns` o específicos). La resolución de URL usa `resolve_property_by_slugs(org_slug, property_slug)` para evitar colisiones de slug entre tenants.

**Consecuencias**: la integridad multi-tenant no depende solo de la aplicación; mover una entidad de tenant/propiedad exige crear una nueva. Los tests cubren aislamiento de habitaciones, departamentos, settings y catálogos entre organizaciones y propiedades hermanas. Ver [RELATIONSHIPS.md](../database/RELATIONSHIPS.md).

---

## ADR-017: Configuración heredable con precedencia propiedad > organización > default del sistema

**Contexto**: se pide que las propiedades hereden configuración de la organización sin copiarla a cada propiedad, y que solo los overrides se guarden localmente, sin versionado complejo.

**Decisión**:
- Columnas de idioma/zona horaria en `properties` nullable (`NULL` = heredar de `organizations`), con vista `property_effective_config` y sus orígenes (`property` \| `organization`).
- Tablas `setting_definitions` (tipo + default del sistema), `organization_settings` y `property_settings` (solo overrides); resolución con `get_effective_setting()` y vista `property_effective_settings` con origen (`property` \| `organization` \| `system_default`).
- Triggers validan tipos de valor, límites de 4096 bytes, timezone IANA y coherencia de locales efectivos (incluido impedir cambios de organización que dejen propiedades heredadas inconsistentes).

**Consecuencias**: cambiar un valor heredado en la organización afecta a todas las propiedades que lo heredan sin migración de datos; un override local nunca afecta a la organización ni a propiedades hermanas. La definición `catalog.allow_property_overrides` queda reservada sin aplicar todavía. Ver [SCHEMA.md](../database/SCHEMA.md) y [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#herencia-y-precedencia).

---

## ADR-018: Catálogos base sin duplicar artículos; overrides por ítem local y resolución derivada

**Contexto**: el mock duplica artículos por propiedad y fusiona por `key`; para la base se pide una estructura base de catálogos con artículos compartidos/propios, overrides y sin duplicación ni modificación accidental entre hoteles (la funcionalidad completa llega en Ficha 05).

**Decisión**:
- `articles` con `property_id NULL` = compartido por la organización; `NOT NULL` = propio de esa propiedad; `key` única por ámbito con índices parciales y trigger anti-colisión entre ámbitos de la misma organización+departamento.
- `catalogs`: plantilla de organización (`property_id NULL`, máx. 1 por departamento) o catálogo local (`property_id NOT NULL`, máx. 1 por departamento), único con `NULLS NOT DISTINCT`.
- `catalog_articles`: membresía con overrides (`name`, `description`, `image_url`, `sort_order`, `is_active`, `availability`); prohibidos en catálogo de organización; en catálogo local solo artículos compartidos o propios de esa propiedad.
- `resolve_property_catalog(property_id, department_key)` fusiona por `article_id` (no por `key`), aplica overrides locales, permite ocultar con `is_active_override = false`, excluye inactivos y respeta el setting `catalog.inherit_from_organization` (precedencia propiedad → organización → default).

**Consecuencias**: no se duplican artículos compartidos; modificar un override de una propiedad no altera el artículo compartido ni a otras propiedades. La UI mock sigue con su propio modelo y resolver; la conciliación será en la ficha de integración. `catalog.allow_property_overrides` está definido/sembrado pero no aplicado. Ver [SCHEMA.md](../database/SCHEMA.md) y [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#4-catálogos-y-artículos-articles--catalogs--catalog_articles).

---

## ADR-019: Departamentos globales con clave estable (`governance`, `maintenance`, `room_service`) y habilitación por propiedad

**Contexto**: los departamentos base deben tener claves estables y el modelo debe extenderse a nuevos departamentos; cada hotel decide qué departamentos ofrece. El prototipo usaba `housekeeping` como clave de Governança.

**Decisión**: `departments` es un catálogo global con `key` única e inmutable (`^[a-z][a-z0-9_]{1,39}$`), `default_name`, `description` e `is_system` (no eliminable ni degradable si es sistema). Claves base: `governance`, `maintenance`, `room_service`. `property_departments` asocia departamento ↔ propiedad con `display_name`/`description` opcionales (`NULL` = heredar), `is_enabled`, `sort_order` y `settings` JSONB acotado; ÚNICO `(property_id, department_id)`. La vista `property_departments_effective` resuelve el nombre efectivo.

**Consecuencias**: la UI mock **no se modifica** y conserva `housekeeping`; el mapeo `housekeeping (mock) ↔ governance (SQL)` queda documentado en [MULTI_TENANCY.md](MULTI_TENANCY.md#relación-con-el-prototipo-mock-vs-base-de-datos). Añadir un departamento en SQL no requiere migración de esquema; el prototipo seguirá requiriendo actualización de sus uniones tipadas cuando se conecte.

---

## ADR-020: RLS restrictiva por defecto en Ficha 02 (0 políticas, sin privilegios de cliente, `service_role` solo servidor)

**Contexto**: la Ficha 03 definió membresías y políticas; antes de eso la base no debía quedar accidentalmente expuesta.

**Decisión**:
- Habilitar RLS en las 12 tablas de `public` sin crear políticas (denegación por defecto).
- Revocar todo privilegio de tablas, secuencias, funciones y `CREATE` de `public` para `PUBLIC`/`anon`/`authenticated`; revocar privilegios por defecto de `postgres` en `public` para `anon`/`authenticated`/`PUBLIC`; mantener `service_role` como único rol con acceso (solo servidor).
- Mantener helpers/triggers en `app` (no expuesto); conceder a `authenticated` y `service_role` solo `USAGE`/`EXECUTE` en `app` para triggers.
- Vistas `security_invoker = true` y funciones de negocio `SECURITY INVOKER` con `search_path = ''`; en F02 las funciones de negocio quedaron ejecutables solo por `service_role` (en F03 se conceden a `authenticated` bajo RLS).

**Consecuencias**: ningún usuario final podía leer ni escribir en F02 y la app no se conecta. La Ficha 03 añadió `memberships`/roles, helpers de autorización, 54 políticas explícitas y `GRANT` por operación, con pruebas de aislamiento con identidades simuladas (ADR-023 a ADR-025). Las migraciones futuras deben conceder permisos explícitamente porque los defaults ya no exponen objetos a `anon`/`authenticated`. Ver [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md), [RLS_POLICIES.md](../security/RLS_POLICIES.md) y [MULTI_TENANCY.md](MULTI_TENANCY.md#seguridad-multi-tenant-implementada-ficha-03).

---

## ADR-021: Borrado seguro (`RESTRICT` + desactivación lógica), timestamps por trigger y seed local idempotente

**Contexto**: se pide evitar cascadas destructivas sobre datos futuros (estancias, solicitudes), preferir desactivación lógica, mantener `created_at`/`updated_at` coherentes y tener un seed de desarrollo reproducible sin datos de producción.

**Decisión**:
- FKs `ON DELETE RESTRICT` por defecto en entidades operativas; excepciones acotadas: `CASCADE` solo en configuración (`organization_settings`, `property_settings`) y membresías (`catalog_articles` al borrar un catálogo).
- Desactivación lógica: `organizations.status`/`properties.status` (`active` \| `suspended`), `rooms.status` (`active` \| `inactive`), `property_departments.is_enabled`, `catalogs.is_active`, `articles.is_active`, `catalog_articles.is_active_override`. No existe procedimiento de borrado de organización con propiedades.
- Trigger `app.set_updated_at()` en las 12 tablas con `updated_at`.
- `supabase/seed.sql`: solo desarrollo local, transaccional, UUID deterministas, `ON CONFLICT DO UPDATE`; datos *Hotel Requests Demo* / *Hotel Curitiba Demo* (3 pisos, 9 habitaciones, 3 departamentos, 3 `property_departments`, 2 definiciones). Los datos de referencia de producción deberán ir por migración controlada.
- El seed y el esquema no se conectan al prototipo: los mocks de la Ficha 01 se conservan intactos.

**Consecuencias**: eliminar organización/propiedad/piso con datos falla en base de datos; las entidades se suspenden/desactivan. Los tests verifican la idempotencia del seed (ejecutado dos veces mantiene los conteos) y las restricciones de borrado. Ver [RELATIONSHIPS.md](../database/RELATIONSHIPS.md#borrado-y-desactivación) y [MIGRATIONS.md](../database/MIGRATIONS.md).

**Estado**: la parte de RLS restrictiva sin políticas fue **superada por la Ficha 03** (ADR-025): se mantienen las revocaciones por defecto y la Denegación a `anon`/`PUBLIC`, pero ahora existen 54 políticas explícitas por operación para `authenticated`. Ver [RLS_POLICIES.md](../security/RLS_POLICIES.md).

---

## ADR-022: Autenticación de staff con Supabase Auth email+contraseña, sesión en cookies SSR y proxy `/app` fail-closed

**Contexto**: la Ficha 03 exige autenticación de personal con confirmación de email, recuperación de contraseña, cierre de sesión, sesiones seguras, refresco de tokens, protección de rutas privadas y manejo de usuarios deshabilitados, sin autenticación de huéspedes ni conexión de la demo.

**Decisión**:
- Usar **Supabase Auth** solo para staff con email+contraseña. `supabase/config.jsonc` local fija confirmación de email, política de contraseña (8+, mayúscula/minúscula/dígito), `jwt_expiry` 3600 s, rotación de refresh tokens, `enable_signup: true` (solo local), `enable_anonymous_sign_ins: false` y `site_url`/redirects de desarrollo. No hay proyecto remoto ni credenciales.
- Utilidades tipadas en `src/lib/auth/`: `getStaffAuthState()` valida con **`auth.getUser()`** (no `getSession()`) y luego con la RPC `is_active_user()`; un perfil `disabled` se cierra localmente y se reporta como `disabled`. Flujos separados para registro, reenvío de confirmación, recuperación (respuesta uniforme para no enumerar cuentas), cambio de contraseña, cierre local/global y refresco.
- Sesión en cookies con `@supabase/ssr` (`SameSite=Lax`, `Secure` en HTTPS), cliente server `server-only` por petición y cliente browser perezoso. Sin tokens en `localStorage` propio.
- `src/proxy.ts` (Next 16) con matcher **solo** `["/app", "/app/:path*"]`; no intercepta `/`, `/demo/*` ni assets, de modo que la demo nunca invoca Supabase. Redirige fail-closed a `/login?error=auth_not_configured|auth_required|account_disabled|auth_unavailable`, copia cookies refrescadas y sanea `next` a rutas internas `/app…`.
- `src/lib/auth/config.ts` lee `NEXT_PUBLIC_SUPABASE_URL`/`NEXT_PUBLIC_SUPABASE_ANON_KEY` de forma perezosa, rechaza URLs inválidas y rechaza una key cuyo JWT tenga `role: "service_role"`. `service_role` nunca va al navegador.
- **No se crean páginas `/login` ni `/app/*`** en F03; el prefijo queda reservado y protegido para la integración/UI posterior. La protección de ruta **no** es autorización de negocio.

**Consecuencias**: la demo y `pnpm build` siguen funcionando sin variables de entorno; `/app*` sin configuración redirige a `/login` (aún 404 tras el redirect en F03). La autorización real sigue en PostgreSQL. Flujos reales de email/confirmación/refresh requieren levantar GoTrue/SMTP y no se probaron E2E en F03 (documentado en [VALIDATION.md](../VALIDATION.md)). Ver [AUTHENTICATION.md](../security/AUTHENTICATION.md).

**Estado**: la Ficha 05 implementó `/login`, `/app` y `/app/catalogs` sobre las utilidades de F03 y añadió usuarios Auth demo al seed para probar el login contra el stack local completo (ADR-035/036). Siguen sin UI registro/confirmación/recuperación/cambio de contraseña.

---

## ADR-023: Identidades, membresías y roles relacionales con múltiples asignaciones; `platform_owner` global solo por procedimiento privilegiado

**Contexto**: se pide un modelo relacional sin JSONB de permisos ni rol único, que soporte varios roles/ámbitos simultáneos, separe acceso de plataforma del de tenants y permita auditar/revocar sin perder historial.

**Decisión**:
- `user_profiles` 1:1 con `auth.users` (sin contraseñas/tokens; `display_name`, `avatar_url` opcional, `locale`, `status active|disabled`, timestamps). Alta automática por trigger `on_auth_user_created`; el usuario no puede modificar su `status` ni identidad.
- `organization_memberships` y `property_memberships` con FK compuesta propiedad↔organización, una activa por usuario+org/propiedad, estados `active|revoked`, sin `DELETE`. Revocar membresía de org/propiedad revoca en cascada las asignaciones afectadas.
- `role_assignments` con 6 roles (`platform_owner`, `organization_admin`, `operations_admin`, `reception`, `department_admin`, `operator`), 4 alcances (`platform`, `organization`, `property`, `department`), ámbitos obligatorios/NULL según rol con CHECK y FKs compuestas, flags explícitos en columnas (`can_manage_operators` solo `department_admin`; `can_change_priority` solo `operator`), `granted_by`, `created_at`, revocación con `revoked_at/by/reason`, índices únicos parciales solo para evitar duplicado exacto activo y CHECK anti-autoasignación. No hay `DELETE`; solo `active → revoked`.
- `platform_owner` es una asignación global (`scope_type = 'platform'`, ámbitos de tenant `NULL`) **fuera** de la jerarquía de tenants. No se concede por la administración normal: solo `platform_assign_owner`/`platform_revoke_owner` (ADR-024), con `granted_by = NULL`, ejecutables únicamente por `service_role`/`postgres`, auditados y con bloqueo de revocar el último owner activo.
- `security_audit_log` append-only (`UPDATE`/`DELETE`/`TRUNCATE` bloqueados por trigger) con actor, rol de sesión, timestamp, target, ámbito, `old_data`/`new_data` acotados y motivo; sin contraseñas, tokens, códigos ni secretos.

**Consecuencias**: un usuario puede tener simultáneamente `operator` en dos departamentos y `reception` en otra propiedad; revocar una asignación o membresía elimina acceso de inmediato y conserva historial. Desactivar un perfil bloquea todo acceso sin borrar asignaciones. Ver [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md).

---

## ADR-024: Helpers de autorización `SECURITY DEFINER` desde `auth.uid()` y RPCs administrativas auditadas (sin escritura directa de `authenticated`)

**Contexto**: las políticas RLS necesitan consultar membresías/roles sin recursión y sin confiar en IDs enviados por el frontend; las escrituras de seguridad deben validar autoridad, impedir escalamiento y quedar auditadas.

**Decisión**:
- Helpers `public.is_active_user`, `is_platform_owner`, `is_organization_member`, `has_organization_role`, `is_property_member`, `has_property_role`, `has_department_role`, `can_access_department`, `can_manage_department` y helpers de operación/catálogo/perfil/auditoría, todos `SECURITY DEFINER`, `STABLE`, `search_path = ''`, propiedad de `postgres`, identidad exclusivamente desde `auth.uid()`; exigen perfil `active` + membresía/asignación activas + propiedad/departamento coherentes. `can_access_department`/`can_manage_department` resumen la matriz de roles.
- `authenticated` solo tiene `SELECT` sobre membresías, asignaciones y auditoría; las escrituras se hacen mediante RPCs `SECURITY DEFINER` auditadas: `assign_role`, `revoke_role`, `list_role_assignments`, `grant/revoke_organization_membership`, `grant/revoke_property_membership`, `set_user_status` (solo `platform_owner`, no a sí mismo). Cada RPC valida autoridad del actor según rol objetivo (p. ej. `organization_admin` solo en su org; `operations_admin` roles operativos en su propiedad; `department_admin` solo `operator` de su departamento con `can_manage_operators`), bloquea autoasignación/autorevocación, ámbitos cruzados, targets inactivos y `platform_owner`; escribe motivo y auditoría.
- `EXECUTE` de funciones de `public` se revoca de `PUBLIC`/`anon` y se concede según uso; `app.write_audit_log` y `platform_*_owner` solo `service_role`/`postgres`; funciones de `app` sin `EXECUTE` para `PUBLIC`/`anon`.
- Los triggers de reglas/auditoría/cascada/protección de F03 son `SECURITY DEFINER` con `search_path = ''` para mantener invariantes aunque el invocador sea `authenticated`/`service_role`.

**Consecuencias**: no hay escalamiento por manipular parámetros del cliente; la autoridad efectiva y las revocaciones se evalúan siempre en base de datos. `platform_owner` queda acotado a operaciones auditadas y sin secretos. Ver [RLS_POLICIES.md](../security/RLS_POLICIES.md) y [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md).

---

## ADR-025: 54 políticas RLS explícitas por operación solo para `authenticated`, mínimo privilegio y auditoría append-only

**Contexto**: la Ficha 02 dejó RLS habilitada sin políticas; la F03 debe hacer operativa la autorización multi-tenant sin exponer datos a `anon`/`PUBLIC` ni abrir políticas amplias.

**Decisión**:
- **54 políticas** `TO authenticated` repartidas en las 17 tablas, con `SELECT`/`INSERT`/`UPDATE`/`DELETE` separados (nunca `FOR ALL`), `USING`/`WITH CHECK` basados en los helpers, **sin** `USING (true)`/`WITH CHECK (true)`.
- Tablas de negocio F02: lectura/escritura según ámbito (organización/propiedad/departamento) y rol; `organizations` restringida a `platform_owner`/`organization_admin` (trigger protege `status`/`slug`/`id` a `platform_owner`); `setting_definitions` y `departments` con escritura solo `platform_owner`; `property_departments` y operación por `operations_admin`/`department_admin` con protección de `is_enabled`; catálogos/artículos acotados por ámbito (plantillas compartidas solo `organization_admin`/`platform_owner`).
- Seguridad: `user_profiles` SELECT acotado y UPDATE propio o `platform_owner` (trigger protege `status`/identidad); membresías, asignaciones y auditoría **solo SELECT** vía RLS; `anon`/`PUBLIC` sin `USAGE` ni privilegios ni políticas.
- `service_role` conserva acceso administrativo/bypass RLS solo en servidor; nunca en navegador.
- Auditoría append-only por trigger (incluidas conexiones administrativas normales); no es inmutable frente a superusuario/owner (documentado como riesgo).

**Consecuencias**: el acceso efectivo queda probado con identidades autenticadas simuladas en pgTAP (aislamiento org/propiedad/departamento, múltiples asignaciones, revocaciones, desactivación, escalamiento y denegación a `anon`). Las funciones nuevas de `app` obligan a `REVOKE ... FROM PUBLIC, anon` explícito. Ver [RLS_POLICIES.md](../security/RLS_POLICIES.md) y [VALIDATION.md](../VALIDATION.md).

---

## ADR-026: Frontend de seguridad separado en auth / autorización / navegación / datos; demo aislada y sin UI de login todavía

**Contexto**: se piden utilidades tipadas para usuario, roles, propiedades disponibles, departamentos autorizados, permisos de navegación y estados de sesión, manteniendo la demo F01 independiente y sin conectar el prototipo a Supabase; ocultar UI no es seguridad.

**Decisión**:
- Separar capas: `src/lib/auth/*` (config, errores, clientes, sesión, proxy, hook), `src/lib/data/*` (DTOs Zod + consultas RLS: perfil, membresías activas, roles activos, organizaciones/propiedades/departamentos accesibles), `src/lib/authorization/*` (contexto y helpers puros de capability), `src/lib/navigation/staff-navigation.ts` (catálogo tipado de navegación `/app/*` filtrado por capability).
- `src/lib/data/security-queries.ts` valida con Zod y devuelve `SecurityDataError` saneado; todo se lee bajo RLS con el cliente de sesión.
- `src/lib/authorization/capabilities.ts` replica la matriz de permisos solo para UX/navegación; **la autorización real es PostgreSQL**.
- La demo `/demo/*` y los providers/global layout no importan `src/lib/auth`, `src/lib/data`, `src/lib/authorization` ni Supabase; no se conectó ningún repositorio mock a Supabase.
- No se crean páginas `/login` ni `/app`; `useStaffSession` queda listo para el futuro panel.

**Consecuencias**: ocultar un enlace o botón nunca concede ni protege datos; las pruebas de seguridad son de base de datos, no de UI. La UI de auth/panel y la integración de repositorios quedan para una ficha posterior. Ver [OVERVIEW.md](OVERVIEW.md), [AUTHENTICATION.md](../security/AUTHENTICATION.md) y [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md).

**Estado**: la separación de capas se mantiene; en F05 se añadieron `/login`, `/app` y `/app/catalogs` y la capa `src/modules/catalogs/admin-*` (ADR-036). La demo sigue sin importar esas capas y los repositorios mock siguen sin conectar.

---

## ADR-027: Preparación de huéspedes sin autenticación anónima ni tablas de estancia/solicitud en F03

**Contexto**: la F03 pide dejar preparada la separación huésped/staff (identidad anónima o ligera futura, asociación a estancia, solicitudes acotadas, revocación en checkout) sin implementar aún estancias, códigos, check-in/out, solicitudes ni notificaciones.

**Decisión**:
- `enable_anonymous_sign_ins: false`; `anon` sin `USAGE` en `public`/`app`, sin privilegios ni políticas sobre tablas/vistas/funciones internas.
- No se crean tablas de `stays`, códigos de acceso, solicitudes, notificaciones ni Web Push; no hay flujos de check-in/checkout.
- Los helpers de autorización son exclusivos de staff y no se reutilizarán para huéspedes; cualquier futura política de huésped será explícita para su identidad de estancia y no dará acceso a `rooms`, `organizations`, `properties`, perfiles ni tablas de administración.

**Consecuencias**: la F04 deberá diseñar identidad/estancia, RLS propia de huésped, revocación al checkout y aislamiento absoluto frente a staff antes de exponer solicitudes. Ver [AUTHENTICATION.md](../security/AUTHENTICATION.md#6-preparación-de-huéspedes-sin-autenticación-todavía) y [RLS_POLICIES.md](../security/RLS_POLICIES.md).

---

## ADR-028: Experiencia de huésped showcase con grid responsive por container queries, iconografía y accesibilidad de selección (Ficha 04)

**Contexto**: la demo de huésped de la Ficha 01 tenía una rejilla fija y sin iconos por artículo; la Ficha 04 pide mejorar la presentación responsive sin tocar mocks, dominio ni backend.

**Decisión**:
- Grid de departamentos (1 columna horizontal por debajo de 384 px de contenedor, 2 verticales desde 384 px) y de artículos (1 columna por debajo de 520 px, 2 desde 520 px) mediante **container queries** y `auto-rows-fr` para igualar alturas, sin toggle manual.
- `src/config/article-icons.ts` mapea 16 claves estables de artículo a iconos Lucide con respaldo `Package`; `src/components/shared/article-icon.tsx` renderiza con búsqueda directa del mapa (sin crear componentes en render, para cumplir `react-hooks/static-components`).
- Estados de selección no dependen solo del color: fondo/borde/icono invertido, check + etiqueta textual (`Selecionado`/`Seleccionado`/`Selected`), stepper con botones de 44×44 px y `aria-live="polite"`. Descripción seleccionada con contraste ≥4.5:1.
- `DemoBar` se compacta a 360 px; `article-icons.ts` solo se usa en la demo (los catálogos F05 tienen su propio icono de presentación).

**Consecuencias**: validado en 7 viewports (360, 390, 430, 480, 768, 1024, 1440) sin scroll horizontal; sin cambios en SQL, Supabase, auth ni mocks de dominio. Ver [VALIDATION.md](../VALIDATION.md#ficha-04--experiencia-del-huésped-grid-responsive-e-iconografía), [DESIGN_SYSTEM.md](../design/DESIGN_SYSTEM.md) y [OVERVIEW.md](OVERVIEW.md).

---

## ADR-029: Dominio de catálogos extendido en migraciones incrementales, con categorías y opciones propias de organización o propiedad

**Contexto**: la Ficha 02 modeló `catalogs`, `articles` y `catalog_articles` con lo mínimo (nombre, descripción, imagen, disponibilidad JSONB, overrides de nombre/descripción/imagen/orden/estado). La Ficha 05 pide un sistema real de catálogos, servicios y menús: categorías (secciones de menú), artículos con tipo/unidad/cantidades/precio/tiempos/info al huésped, variantes y complementos, disponibilidad con motivo/fecha e imágenes.

**Decisión**:
- **Solo migraciones incrementales F05** (`20261231100000`, `...100100`, `...100200`); no se editó ninguna migración de F02/F03. Se conserva la jerarquía `organizations → properties → departments → property_departments` y el contrato legado `resolve_property_catalog(uuid, text)`.
- Columnas nuevas en tablas existentes: `properties.currency`; en `catalogs` `guest_name`, mapas JSONB de traducción, `supported_locales`, `sort_order`, `settings`, `scope` generado; en `articles` `guest_name`, traducciones, `staff_description`, `item_type` (`service|maintenance`), `unit` (`unit|serving|bottle|person|kit`), `min_quantity`/`max_quantity` (1–999 ordenados), `price_amount numeric(12,2)` opcional (0–9 999 999,99), `prep_minutes` (0–1440), `guest_info`, `is_available` (default true), `unavailable_reason` (≤200), `unavailable_until`, `category_id` (`ON DELETE SET NULL`); en `catalog_articles` overrides equivalentes (incluido `category_id_override`, pares min/max ambos-o-ninguno) y `is_available_override`/motivo/fecha. Los overrides solo existen en filas locales; las filas de plantilla de la organización no admiten overrides.
- Nuevas tablas: `catalog_categories` (org o propiedad; `key` `^[a-z][a-z0-9_]{1,59}$`, `internal_name`, nombre/traducciones, descripción ≤500, `image_url` ≤500, `sort_order` 0–10000, `is_active`, `metadata` ≤2048; única `(organization_id, property_id, department_id, key)` `NULLS NOT DISTINCT`; `key`/`scope` inmutables); `article_variant_groups`/`article_variants` y `article_addon_groups`/`article_addons` (org o propiedad; `key` única por grupo/artículo; flags `is_required`, `min_selections` 0–50, `max_selections` 1–50 con `max >= min`; variantes con `price_adjustment` firmado ±9 999 999,99, complementos con `price_amount` nullable 0–9 999 999,99; `is_active`/`is_available`; `scope` generado e inmutable); `catalog_availability_history` (append-only).
- Triggers de integridad: categoría de artículo en la misma org y departamento y no de otra propiedad (`trg_articles_enforce_catalog_rules`); coherencia de `catalog_articles` y `category_id_override` (`trg_catalog_articles_enforce_rules`); grupos de org solo sobre artículos compartidos y grupos locales solo de su propiedad (`trg_article_variant_groups_rules`/`trg_article_addon_groups_rules`); inmutabilidad de `scope`/`key` en categorías, artículos y grupos/opciones.
- `catalog.inherit_from_organization` (setting efectivo de F02) decide si la propiedad mezcla la plantilla de la org; `catalog.allow_property_overrides` sigue reservado.

**Consecuencias**: las categorías y opciones amplían el catálogo sin duplicar la plantilla; la propiedad puede tener categorías/grupos propios (misma `key` reemplaza a la de org al resolver) y ocultar/desactivar localmente sin tocar la org. Ver [CATALOGS.md](../catalogs/CATALOGS.md), [SCHEMA.md](../database/SCHEMA.md) y `09_catalog_system.sql`.

---

## ADR-030: Contenido multiidioma con mapas JSONB `*_translations` validados y `pt-BR` base

**Contexto**: la Ficha 02 dejó el contenido multiidioma como pregunta abierta (columna `text` por fila; `LocalizedText` en el mock). La Ficha 05 exige catálogos multiidioma (`pt-BR` por defecto, `es`, `en`) y que los textos de huésped/equipo se puedan traducir sin crear una tabla EAV por campo.

**Decisión**:
- Mantener el texto base en columnas `name`/`guest_name`/`description`/`staff_description` (idioma principal `pt-BR`) y añadir mapas JSONB `*_translations` (`name_translations`, `guest_name_translations`, `description_translations`, `name_translations_override`, etc.) con claves permitidas exclusivamente `pt-BR`, `es`, `en`.
- Validar cada mapa en base de datos con `app.is_valid_i18n_map(value jsonb, max_len int)`: objeto JSON, claves solo de la lista, valores string no vacíos tras `btrim` y ≤`max_len`, tamaño total ≤4096 bytes. Aplicado en CHECK de `catalogs`, `articles`, `catalog_categories`, grupos/opciones y columnas override de `catalog_articles`.
- Resolución en lectura con fallback: `locale` pedido → `pt-BR` del mapa → texto base. El panel usa `buildTranslationMap`/`resolveLocalized`; los resolvers devuelven tanto el texto base como los mapas.
- `supported_locales text[]` en `catalogs` (subconjunto de `{pt-BR,es,en}`, 1–3) queda como metadato del catálogo; la UI permite editar es/en además del base pt-BR.

**Consecuencias**: no se necesita tabla de traducciones para F05 y el coste de escritura es una fila; el límite de 3 idiomas y el validador evitan JSONB arbitrario. Si en el futuro se añaden más idiomas habrá que ampliar la función/CHECK en migración nueva. Ver [CATALOGS.md](../catalogs/CATALOGS.md) y [SCHEMA.md](../database/SCHEMA.md).

---

## ADR-031: Precio y moneda por propiedad; variantes con ajuste firmado y complementos con precio opcional

**Contexto**: los catálogos incluyen servicios/menús con precios (p. ej. room service) y opciones que modifican el precio o se añaden. El mock no modelaba precios y la Ficha 02 no tenía moneda.

**Decisión**:
- `properties.currency text NOT NULL DEFAULT 'BRL'` con CHECK `^[A-Z]{3}$`; la moneda es de la propiedad y los resolvers la devuelven junto a cada artículo. No se almacena moneda por artículo.
- `articles.price_amount numeric(12,2)` opcional (0–9 999 999,99, hasta 2 decimales) y `price_override_amount` local del mismo tipo; los importes se manejan como string decimal en la UI y se formatean con `Intl.NumberFormat(locale, { style: "currency", currency })`.
- Variantes: `article_variants.price_adjustment numeric(12,2) NOT NULL DEFAULT 0` con rango firmado ±9 999 999,99 (puede restar o sumar). Complementos: `article_addons.price_amount numeric(12,2)` nullable 0–9 999 999,99.
- Límites de selección en grupo: `is_required ⇒ min_selections ≥ 1`, `NOT is_required ⇒ min_selections = 0`, `1 ≤ max_selections ≤ 50`, `max ≥ min`; CHECK en tabla más validación en RPC y cliente (`validateSelectionLimits`): grupo activo requiere ≥1 opción y `max_selections ≤ nº opciones`. El precio final de un pedido futuro se calculará en servidor (F06), no en el cliente.

**Consecuencias**: los precios son exactos en `numeric`, no en float; la UI valida formato/límites antes de enviar y la base/RPC son la autoridad. El importe total del pedido y la validación de selección (`assert_article_selection_valid`) quedan preparados para F06. Ver [CATALOGS.md](../catalogs/CATALOGS.md#4-rpcs-transaccionales-escritura).

---

## ADR-032: Disponibilidad con motivo/fecha, histórico append-only y escritura exclusiva por triggers `SECURITY DEFINER`

**Contexto**: la Ficha 02 tenía `articles.availability` JSONB sin reglas ni historial. La Ficha 05 pide separar activo (catálogo) de disponible (pedidos), permitir no disponible temporal o programada y mantener trazabilidad sin exponer escritura directa.

**Decisión**:
- Campos de disponibilidad: `is_available` (default true), `unavailable_reason` ≤200, `unavailable_until timestamptz`; override local equivalente en `catalog_articles` (`is_available_override`, `unavailable_reason_override`, `unavailable_until_override`). Efectivo: `disponible = flag AND (unavailable_until IS NULL OR unavailable_until <= now())`.
- Al reactivar (`is_available = true`) se limpian motivo y fecha; una fecha pasada se rechaza en RPC.
- `catalog_availability_history` (id, org, property nullable, article, catalog nullable, `scope organization|property`, `is_available`, `reason`, `unavailable_until`, `changed_by`, `created_at`) registra cada cambio mediante triggers `AFTER INSERT/UPDATE` (`app.log_catalog_availability_change`, `SECURITY DEFINER`) sobre `articles` y `catalog_articles`; si los overrides son NULL se registra la disponibilidad efectiva del artículo. `EXECUTE` de la función de trigger es solo de `service_role`.
- La tabla es **append-only**: `authenticated` solo tiene política `SELECT` acotada por `can_access_availability_history(article, property)`; no hay privilegios de INSERT/UPDATE/DELETE ni política anon.
- La RPC `set_catalog_article_availability(catalog, article, is_available, reason, until)` encapsula el cambio según ámbito (org: artículo compartido; artículo propio; heredado: override local) y activa/desactiva sin sobrescribir otras personalizaciones. `set_catalog_article_active` y `set_catalog_article_sort_order` se separan para no pisar overrides.

**Consecuencias**: el histórico no se puede falsificar ni modificar desde la API; los cambios de disponibilidad de la org y de una propiedad quedan diferenciados por `scope`/`property_id`. La UI muestra `Indisponível até {date}`. Ver [CATALOGS.md](../catalogs/CATALOGS.md), [INHERITANCE.md](../catalogs/INHERITANCE.md#25-disponibilidad-e-histórico) y `09_catalog_system.sql`.

---

## ADR-033: Imágenes de catálogo opcionales en Supabase Storage (bucket público de lectura, rutas por tenant/departamento), nunca Base64 en PostgreSQL

**Contexto**: los artículos y categorías aceptan imagen opcional. Guardar binarios/Base64 en tablas degrada la base y complica CDN/caché; la Ficha 05 exige validar tipo/tamaño y respetar el aislamiento multi-tenant.

**Decisión**:
- `image_url` (y overrides) ≤500 caracteres, no vacío y sin prefijo `data:` (CHECK en base de datos y validación cliente). Se admite URL externa `https://…` o URL pública de Storage.
- Bucket local `catalog-images` creado en migración: `public = true` (lectura pública necesaria para mostrar imágenes de catálogo), `file_size_limit = 2097152` (2 MiB), MIME `image/jpeg`, `image/png`, `image/webp`, `image/avif`.
- 4 políticas en `storage.objects`: `catalog_images_select_public` (`SELECT TO public` con `bucket_id = 'catalog-images'`); `catalog_images_insert_authorized`, `catalog_images_update_authorized`, `catalog_images_delete_authorized` (`TO authenticated`) con `bucket_id = 'catalog-images'` y `can_manage_catalog_image_path(name)`.
- Ruta obligatoria `org/{organization_uuid}/property/{property_uuid|shared}/department/{department_key}/{uuid}.{ext}`; `can_manage_catalog_image_path` parsea la ruta, valida UUID/segmentos y exige usuario activo + `can_manage_catalog` del ámbito; `property/shared` solo para administradores de la organización.
- El panel valida en cliente (`validateImageFile`: tipo/tamaño) antes de subir con `upload(..., { upsert: false, cacheControl: "31536000" })`, obtiene la URL pública y la guarda en el formulario/campo `image_url`.

**Consecuencias**: PostgreSQL solo almacena URLs; las imágenes quedan aisladas por ruta y rol de escritura, con lectura pública deliberada para catálogo. En producción habrá que revisar CDN, retención y posibles imágenes huérfanas al reemplazar una URL (no se borra el objeto automáticamente). Ver [IMAGES.md](../catalogs/IMAGES.md) y [RLS_POLICIES.md](../security/RLS_POLICIES.md).

---

## ADR-034: RPCs transaccionales, resolvers efectivos/admin y RLS específica para el dominio de catálogos

**Contexto**: la personalización de artículos heredados, las opciones, la disponibilidad y el orden tienen que ser atómicas, respetar la herencia y no depender de múltiples escrituras del cliente. A la vez, la UI necesita leer también inactivos/deshabilitados para poder reactivarlos.

**Decisión**:
- **Resolvers** (lectura): se mantiene `resolve_property_catalog(uuid,text)`; se añaden `resolve_property_catalog_full` (campos completos, `is_available` calculado, `currency`, `options` jsonb, `origin`, `is_customized`), `resolve_property_categories` y `resolve_article_options` (efectivos, excluyen inactivos); y variantes de administración `resolve_property_catalog_admin`, `resolve_organization_catalog_admin`, `resolve_property_categories_admin`, `resolve_organization_categories_admin`, `resolve_article_options_admin` (incluyen inactivos y orígenes `property_disabled`).
- **RPCs de escritura** (`SECURITY DEFINER`, `search_path = ''`, `EXECUTE` solo `authenticated`/`service_role`): `save_catalog_article_customization` (upsert de 22 overrides locales, nunca sobre catálogo de org ni artículo/categoría de otra propiedad, valida min/max y fecha futura), `set_catalog_article_availability`, `set_catalog_article_active`, `set_catalog_article_sort_order`, `save_article_option_groups` (reemplazo transaccional de grupos/opciones por ámbito con validación de límites/duplicados), `assert_article_selection_valid` (`SECURITY INVOKER`, para pedidos futuros).
- **Helpers de autorización**: `can_access_catalog_article_scope`, `can_manage_catalog_article_scope`, `can_access_variant_group`, `can_manage_variant_group`, `can_access_addon_group`, `can_manage_addon_group`, `can_access_availability_history`, `can_manage_catalog_image_path`.
- **RLS**: 4 políticas por tabla en `catalog_categories`, `article_variant_groups`, `article_variants`, `article_addon_groups`, `article_addons` (lectura/escritura separadas, `TO authenticated`, según ámbito org/propiedad/departamento); 1 política `SELECT` en `catalog_availability_history`. Todas las funciones nuevas `public` se revocan de `PUBLIC`/`anon` y se conceden explícitamente; las funciones `app` nuevas quedan sin `EXECUTE` para `PUBLIC`/`anon`.
- El editor (`catalog-admin-workspace.tsx` + `admin-repository.ts`) asegura el catálogo local (`ensurePropertyCatalog`) antes de mutar un artículo heredado, conserva la instantánea de disponibilidad y traduce errores a códigos legibles.

**Consecuencias**: las escrituras de catálogo son atómicas y auditables por ámbito; la plantilla de la organización no se modifica al personalizar una propiedad. La RLS cubre todas las tablas nuevas (75 políticas en `public` + 4 en Storage) y se prueba con pgTAP (`09`) y E2E de permisos. Ver [CATALOGS.md](../catalogs/CATALOGS.md) y [RLS_POLICIES.md](../security/RLS_POLICIES.md).

---

## ADR-035: Seed de desarrollo con usuarios Auth locales y catálogos demo idempotentes

**Contexto**: para probar E2E el login y el panel `/app/catalogs` contra el stack local completo hace falta un conjunto demo reproducible con usuarios reales de GoTrue, perfiles, membresías, roles y catálogos de ejemplo, sin afectar a producción ni a la demo mock.

**Decisión**:
- `supabase/seed.sql` crea 6 usuarios `auth.users` con UUID deterministas (`d0000000-…0001..0006`), identidades en `auth.identities` y contraseña común `HotelRequests#2026`; las columnas de token (`confirmation_token`, `recovery_token`, `email_change_token_new`, `email_change`, `email_change_token_current`, `phone_change`, `phone_change_token`, `reauthentication_token`) se escriben explícitamente como `''` porque GoTrue v2.199 falla el login si son `NULL`.
- Reparte roles: `gestor` → `organization_admin`; `operacoes` → `operations_admin`; `governanca`/`manutencao`/`roomservice` → `department_admin` de su departamento en Curitiba (`can_manage_operators = false`); `operador` → `operator` en `room_service` (`can_change_priority = false`).
- Enlaza los IDs deterministas de la propiedad, departamentos y catálogos (`f1000000-…0001..0003` org; `…0101..0103` propiedad) con 29 artículos (28 org + `slippers` propio), 8 categorías (7 org de room service + override `drinks`), 4 grupos/10 variantes, 2 grupos/6 complementos, 30 filas de histórico y overrides locales (`amenities_kit` guest_name, `ironing_board` desactivado, `fruit_platter` no disponible con motivo, `orange_juice` a 16,00 BRL).
- El seed es transaccional e idempotente (`ON CONFLICT DO UPDATE`/`DO NOTHING`), verificado con doble ejecución; los catálogos demo son solo de desarrollo.

**Consecuencias**: el login funciona en local sin SMTP ni alta manual; el panel tiene contenido realista para capturas/E2E. La contraseña demo es pública solo para el stack local; nunca debe usarse en entornos compartidos/producción y el seed de producción deberá separarse. Ver [MIGRATIONS.md](../database/MIGRATIONS.md) y [VALIDATION.md](../VALIDATION.md#ficha-05--catálogos-servicios-menús-y-panel-de-administración).

---

## ADR-036: Panel de staff `/login` + `/app` + `/app/catalogs` con capa de administración separada

**Contexto**: la Ficha 05 pide una UI real de administración de catálogos con flujo propiedad → departamento → catálogo → artículo, badges de origen, diálogos de edición, variantes/complementos, disponibilidad, imágenes y RBAC backend, sin conectar la demo mock.

**Decisión**:
- Rutas nuevas: `/login` (formulario email+contraseña, `signInWithPassword`, selector de idioma, `next` saneado a `/app...`; lista de cuentas demo solo con `NODE_ENV === "development"`), `/app` (resumen: perfil, roles activos, propiedades y departamentos autorizados, acceso a catálogos o modo lectura) y `/app/catalogs` (workspace).
- `src/lib/auth`, `src/lib/data`, `src/lib/authorization` y `src/proxy.ts` se reutilizan; `src/proxy.ts` sigue siendo la única protección de `/app*` (autenticación + perfil activo). `/app` no es zona demo: no usa `DemoShell` ni `AppProviders` de mocks.
- `src/modules/catalogs/admin-types.ts`/`admin-logic.ts`/`admin-repository.ts`/`admin-error-messages.ts` separan tipos, lógica pura testeable, acceso a Supabase (lecturas por resolvers admin, escrituras por RLS/RPCs, imágenes por Storage) y mapeo de errores. Los componentes `components/staff/*` y `components/catalogs/*` consumen solo esa capa; no llaman a Supabase directamente.
- UI: selector de propiedad y pestañas de departamento con contadores; filtro de categoría (`all`/`__none__`/clave); sección de categorías con editar/activar/reordenar/añadir; lista de artículos con badges de origen (`Herdado da organização`, `Personalizado pela propriedade`, `Próprio da propriedade`, `Desativado nesta propriedade`), estado y disponibilidad; acciones editar, disponibilidad, activar/desactivar y mover arriba/abajo; diálogos modales para artículo, categoría, disponibilidad y opciones; editor de grupos de variantes/complementos con `slugifyKey` automático; `ImageField` con subida/URL/preview; `Input` como nuevo primitivo en `components/ui`.
- Toda la UI añade claves i18n en `login.*`, `staff.*` y `catalogAdmin.*` en los tres diccionarios; formato de moneda/fecha por locale. `SiteHeader`/`SiteFooter` enlazan al acceso de staff.
- Enlaces `/demo/*` permanecen intactos y sin auth; el panel tampoco importa mocks de la demo.

**Consecuencias**: la UI de catálogos es funcional contra el stack local y respeta RBAC/RLS; la demo sigue siendo un escaparate mock independiente. Fuera de alcance quedan registro/recuperación de contraseña, administración de usuarios/roles en UI y los módulos de pedidos/estancias. Ver [CATALOGS.md](../catalogs/CATALOGS.md#5-panel-de-administración-appcatalogs), [AUTHENTICATION.md](../security/AUTHENTICATION.md), [DESIGN_SYSTEM.md](../design/DESIGN_SYSTEM.md) y [VALIDATION.md](../VALIDATION.md#ficha-05--catálogos-servicios-menús-y-panel-de-administración).

---

## Preguntas abiertas para revisión (tras Ficha 05)

Estas decisiones se tomaron para poder entregar las fichas coherentes; las resueltas se indican y se mantienen las pendientes para revisión antes de F06:

1. **Tercer departamento**: ¿se confirma `room_service` como departamento operativo, o el catálogo real de departamentos es otro?
2. **Avance de estados desde recepción**: ¿recepción puede iniciar/avanzar estados o solo el departamento responsable? (F06).
3. **Sesión del huésped**: enlace/QR por habitación/estancia, código corto o login ligero (F06).
4. **Alcance de los avisos generales**: ¿por propiedad u organización? (F06+).
5. **Política de transiciones**: ¿flujo lineal sin retrocesos o saltos con rol supervisor y auditoría? (F06).
6. **Room service y estados**: ¿etiquetas contextuales por departamento o estado final único?
7. **Membresías y platform owner** — *resuelta en F03*: modelo relacional + `platform_owner` solo privilegiado. Queda abierto si `platform_owner` necesita operaciones adicionales (impersonación auditada, suscripciones, soporte con datos personales).
8. **Clave de departamento** — *parcialmente resuelta en F05*: SQL mantiene `governance` (también en catálogos y panel) y el mock `housekeeping`; el panel mapea a la presentación con `toPresentationDepartmentKey`. Queda abierto cuándo se alinea el mock o se conectan repositorios.
9. **Contenido multiidioma** — *resuelta en F05*: mapas JSONB `*_translations` validados (`pt-BR`, `es`, `en`) con fallback (ADR-030). Queda abierto si se traducen también descripciones de propiedad/unidad u otros textos.
10. **Configuración pendiente**: `catalog.allow_property_overrides` sigue reservado sin aplicarse (F05 controla por RLS y `catalog.inherit_from_organization`); `currency` ya es columna de `properties` (ADR-031). ¿Se normaliza `room_type`? ¿Se elimina o aplica `allow_property_overrides`?
11. **Datos de referencia y purga** — *parcialmente resuelta en F05*: el seed local incluye usuarios/catálogos demo (ADR-035) y sigue siendo solo de desarrollo. Queda abierto cómo se promueven departamentos/`setting_definitions` a producción (migración versionada recomendada), la retención de imágenes públicas/histórico y si se requiere purga administrativa auditada.
12. **Conexión del prototipo** — *parcialmente resuelta en F05*: existen `/login`, `/app` y `/app/catalogs` para staff/catálogos (ADR-036), pero la demo `/demo/*` sigue con mocks y no hay repositorios Supabase para solicitudes/notificaciones. Queda abierto cuándo se sustituyen los mocks de la demo y cómo se migran `LocalizedText`/`PropertySettings`/`housekeeping`.
13. **UI de autenticación restante** — *nuevo*: definir alcance y prioridad de registro, confirmación de email, recuperación/cambio de contraseña y administración de usuarios/roles en el panel.
14. **Imágenes y almacenamiento** — *nuevo*: política de reemplazo/limpieza de imágenes huérfanas al cambiar una URL y requisitos de CDN/retención en producción (ADR-033).
