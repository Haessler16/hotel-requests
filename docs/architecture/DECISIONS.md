# Decisiones de arquitectura (ADRs)

Registro de las decisiones técnicas tomadas para las Fichas 01 y 02, con su contexto y consecuencias. El formato es deliberadamente breve; cada ADR enlaza al código o documento relevante.

- **Ficha 01**: ADR-001 a ADR-014 (prototipo Next.js, dominio, mocks, i18n, PWA, alcance sin backend).
- **Ficha 02**: ADR-015 a ADR-021 (modelo de datos PostgreSQL/Supabase local, multi-tenancy, herencia, catálogos base, departamentos, RLS restrictiva, borrado/seed).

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

**Decisión**: crear migraciones SQL en `supabase/migrations/` (7 archivos con timestamp del 2026-12-29) aplicadas solo en PostgreSQL 17 local (Supabase CLI 3.5.0 + Docker). El esquema `public` contiene las 12 tablas de negocio, 3 vistas y 3 funciones resolutoras; el esquema interno `app` (no expuesto por la API) contiene helpers y funciones de trigger. Todo se prueba con pgTAP y `supabase db lint`.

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

**Contexto**: la Ficha 03 definirá membresías y políticas; antes de eso la base no debe quedar accidentalmente expuesta.

**Decisión**:
- Habilitar RLS en las 12 tablas de `public` sin crear políticas (denegación por defecto).
- Revocar todo privilegio de tablas, secuencias, funciones y `CREATE` de `public` para `PUBLIC`/`anon`/`authenticated`; revocar privilegios por defecto de `postgres` en `public` para `anon`/`authenticated`/`PUBLIC`; mantener `service_role` como único rol con acceso (solo servidor).
- Mantener helpers/triggers en `app` (no expuesto); conceder a `authenticated` y `service_role` solo `USAGE`/`EXECUTE` en `app` para triggers.
- Vistas `security_invoker = true` y funciones de negocio `SECURITY INVOKER` con `search_path = ''`; funciones de negocio ejecutables solo por `service_role` hasta Ficha 03.

**Consecuencias**: ningún usuario final puede leer ni escribir todavía; la app no se conecta. La Ficha 03 deberá añadir `memberships`/roles, helpers de autorización, políticas explícitas y `GRANT` por operación, con pruebas de aislamiento con roles reales. Las migraciones futuras deben conceder permisos explícitamente porque los defaults ya no exponen objetos a `anon`/`authenticated`. Ver [SECURITY_PRINCIPLES.md](../security/SECURITY_PRINCIPLES.md) y [MULTI_TENANCY.md](MULTI_TENANCY.md#diseño-de-rls-y-roles-para-la-ficha-03-propuesta-no-implementada).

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

---

## Preguntas abiertas para revisión

Estas decisiones se tomaron para poder entregar el prototipo y la capa de datos coherentes, pero conviene confirmarlas antes de la Ficha 03:

1. **Tercer departamento**: ¿se confirma `room_service` (Serviço de Quarto / Servicio a la Habitación / Room Service) como departamento operativo, o el catálogo real de departamentos es otro (p. ej. conserjería, spa, restaurante)?
2. **Avance de estados desde recepción**: hoy recepción solo visualiza y filtra; el avance vive en el panel departamental. ¿Debe recepción poder iniciar/avanzar estados o solo el departamento responsable?
3. **Sesión del huésped**: ¿la identificación futura será por enlace/QR por habitación, código corto de estadía o login ligero? Afecta a la creación de solicitudes, a “mis solicitudes” y a RLS.
4. **Alcance de los avisos generales**: ¿los avisos generales del hotel se gestionan por propiedad o por organización (cadena)? Hoy son notificaciones de propiedad visibles para todo el staff.
5. **Política de transiciones**: ¿se mantiene el flujo lineal `pending → preparing → on_the_way → completed` sin retrocesos, o se permiten saltos/retrocesos con rol supervisor y auditoría?
6. **Room service y estados**: la etiqueta final varía por departamento (“Entregue” / “Resolvido” / “Entregado”). ¿Se mantienen estas etiquetas contextuales o se prefiere un estado final único?
7. **Membresías y platform owner**: ¿se confirma `memberships(user_id, organization_id, property_id nullable, role, department_id nullable, is_active)` y una tabla `platform_owners`/`platform_members` fuera de los tenants para el propietario de la plataforma? ¿Qué operaciones puede hacer?
8. **Clave de departamento**: ¿se mantiene `governance` en SQL y se mapea `housekeeping` del mock en la futura capa de repositorios, o se alinea el mock al conectar? ¿Qué otros departamentos base habrá?
9. **Contenido multiidioma**: la UI usa `LocalizedText` y la base guarda `text` por fila. ¿Tabla de traducciones por entidad+locale, columnas por idioma o JSONB validado?
10. **Configuración pendiente**: ¿qué alcance tendrá `catalog.allow_property_overrides`? ¿Se necesita `currency` u otros ajustes como definiciones o columnas? ¿Se normaliza `room_type` en catálogo?
11. **Datos de referencia y purga**: ¿los departamentos base y `setting_definitions` se promueven con migración de datos versionada (recomendado)? ¿Se requiere procedimiento administrativo auditado para purgar una organización suspendida?
12. **Conexión del prototipo**: ¿cuándo y con qué alcance se sustituyen los mocks por Supabase (Ficha 03/04) y cómo se migran los tipos mock a los contratos SQL?
