# Principios de seguridad

Este documento separa tres capas que no deben confundirse:

1. **Ficha 01 — prototipo**: aplicación Next.js sin backend conectado, datos mock y persistencia del navegador.
2. **Ficha 02 — capa de datos local**: esquema PostgreSQL/Supabase con RLS restrictiva (0 políticas), privilegios revocados, integridad multi-tenant y seed solo de desarrollo. **No hay acceso de usuarios reales todavía.**
3. **Fichas 03+ — integración real**: autenticación, membresías/roles, políticas RLS efectivas, RPC/Edge Functions y operación en producción. Es un checklist a cumplir, no una descripción de lo ya implementado.

## 1. Alcance real de la demo (Ficha 01)

La Ficha 01 **no es un producto seguro para producción** y no pretende serlo. Es una demostración local:

- **No hay backend conectado, autenticación ni autorización en la app.** Todos los datos son ficticios y viven en memoria y `localStorage`. (La Ficha 02 añade una base SQL local, pero la app **no** la consulta.)
- **Las rutas `/demo/*` no son un control de seguridad.** Cualquiera que abra la URL puede navegar a `/demo/department` o `/demo/reception`, cambiar de departamento, avanzar estados, leer y marcar notificaciones y restablecer los datos. No hay login que saltarse porque no hay login.
- **Los “usuarios” demo no son sesiones.** `DemoUser` (`user-guest`, `user-reception`, `user-housekeeping`…) solo aporta contexto visual; no autentican ni autorizan.
- **La persistencia es del navegador.** `localStorage["hotel-requests:demo:v1"]` y `localStorage["hotel-requests:locale"]` son legibles y editables por cualquiera con acceso a ese navegador/perfil. No guardar datos reales de huéspedes en la demo. La persistencia puede perderse al limpiar el almacenamiento o cambiar de dispositivo.
- **No hay sincronización ni multiusuario real.** Salvo el idioma (evento `storage`), dos pestañas mantienen estados independientes; el reset de una no afecta a la otra.

Estas limitaciones están visibles en la UI (indicador **DEMO**, texto en el centro de notificaciones y diálogo de reset) y en el README.

## 2. Controles presentes en el prototipo (Ficha 01)

Aunque el prototipo no es un sistema de seguridad, sí aplica higiene básica que debe conservarse:

| Control | Implementación |
| --- | --- |
| Sin secretos en el repositorio | No hay `.env`, tokens, claves ni credenciales. `.env.example` es solo documentación comentada. `.gitignore` excluye `.env` y `.env*.local` (no `.env.example`); `supabase/.gitignore` excluye `.env.keys`, `.env.local`, `.env.*.local`, `.branches` y `.temp`. |
| Sin `service_role` en frontend | No existe integración con Supabase ni clave privilegiada alguna en `src/`. La advertencia queda documentada en `.env.example` y en este documento. `service_role` solo aparece como nombre de rol en migraciones/tests/documentación, sin credencial. |
| Sin proveedores externos | No hay llamadas a APIs de terceros en runtime desde el código de la app; iconos, fuentes e imágenes son locales o generados en build (`next/font/google`). |
| Sin HTML crudo | React escapa por defecto; no se usa `dangerouslySetInnerHTML`. |
| Validación de entrada | `createServiceRequestSchema` (Zod) valida forma, longitud de nota (≤ 280), cantidad por línea (1–20) y número de líneas (1–30). `DemoStore` añade reglas de dominio: habitación/usuario existentes, departamento activo y habilitado, artículo activo del catálogo efectivo y suma de cantidades ≤ 20 por artículo. |
| Validación de estado | `DemoStore.updateStatus` solo acepta la transición siguiente; cualquier otro valor lanza `RepositoryError("INVALID_STATUS_TRANSITION")`. |
| Validación de datos persistidos | `isPersistedState` comprueba versión, forma y enums al leer `localStorage`; datos corruptos o de otra versión se descartan y se usa el seed. |
| Errores sin detalle interno | `RepositoryError` usa códigos técnicos; la UI traduce el error según contexto en lugar de mostrar mensajes internos. |
| Resiliencia | Si `localStorage` falla (lleno, bloqueado, modo privado), la demo sigue en memoria. El reset está confirmado por diálogo para evitar pérdidas accidentales. |
| Dependencias acotadas | Stack mínimo y versionado con lockfile; sin librerías de terceros para estado, i18n, fechas o UI pesada. |

### Revisión de secretos y entorno (Fichas 01 y 02)

- `git ls-files`/búsqueda en el repo: sin archivos `.env`, `*.pem`, claves `sk_`, claves de API, tokens, URLs de webhooks ni proyectos Supabase remotos.
- `process.env` no se usa en `src/`; no hay variables obligatorias ni opcionales activas.
- No hay `fetch` a servicios externos en `src/`; las peticiones de red son las propias de Next.js para servir la app y el manifest.
- En `supabase/`: solo configuración local (`config.jsonc` con `project_id: "hotel_request"` y puertos por defecto), migraciones, seed y tests. No hay `supabase link`, ni `project-ref` remoto, ni claves `anon`/`service_role`/JWT. La cadena `service_role` aparece únicamente como nombre de rol de PostgreSQL en SQL/docs/tests.
- La conexión local `127.0.0.1:54322` con usuario `postgres` y contraseña por defecto de Supabase CLI es **solo de desarrollo**; no debe confundirse con credenciales de producción.
- `supabase/.temp/` y `supabase/.branches/` están ignorados por git; no contienen secretos (solo metadatos de la CLI).
- Los datos demo son ficticios (nombres de huéspedes y personal inventados, habitaciones y marcas de ejemplo). El seed local *Hotel Curitiba Demo* también es ficticio y no debe usarse en producción.

## 3. Controles de la capa de datos (Ficha 02)

La Ficha 02 **no abre acceso a usuarios finales**. Su postura es de denegación por defecto y de integridad estructural:

| Control | Implementación | Verificación |
| --- | --- | --- |
| RLS habilitada en todas las tablas | `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` en las 12 tablas de `public` | `04_rls_and_privileges.sql` |
| Cero políticas (deny-by-default) | No se creó ninguna política; con `anon`/`authenticated` toda lectura devuelve 0 filas y toda escritura falla o no afecta filas | Test de RLS con grant temporal: SELECT 0 filas, INSERT rechazado, UPDATE 0 filas |
| Sin privilegios para roles de cliente | `REVOKE ALL` de tablas, secuencias, funciones y `CREATE` de `public` para `PUBLIC`/`anon`/`authenticated` | Consulta de grants + test |
| Privilegios por defecto revocados | `ALTER DEFAULT PRIVILEGES IN SCHEMA public` revoca tablas/secuencias/funciones para `anon`/`authenticated` (y funciones para `PUBLIC`) en objetos futuros de `postgres`; `service_role` conserva los suyos | Introspección de `pg_default_acl` en la validación |
| `service_role` solo servidor | Es el único rol con acceso a tablas/vistas/funciones de `public`; nunca se expone en cliente | `04_rls_and_privileges.sql` |
| Esquema interno separado | Helpers y triggers en `app`, no expuesto en la API (`public`/`graphql_public`); `anon` sin acceso; `authenticated`/`service_role` solo `USAGE`/`EXECUTE` para triggers | `04_rls_and_privileges.sql` |
| Vistas y funciones con contexto del invocador | Vistas con `security_invoker = true`; funciones de negocio `SECURITY INVOKER` con `search_path = ''`; helpers `app` con `search_path = ''` y sin `SECURITY DEFINER` | `04_rls_and_privileges.sql` |
| Integridad multi-tenant | `organization_id` + FKs compuestas `(property_id, organization_id)` y `(floor_id, property_id, organization_id)`, unicidad por ámbito y triggers de inmutabilidad de columnas de alcance | `01_schema_and_constraints.sql`, `03_catalogs_and_articles.sql` |
| Validación de datos | `CHECK` de formato/rango, tipos de setting contra definición, límites de JSONB (≤ 2048/4096 bytes), triggers de coherencia de locales/timezone y de claves de catálogo | Tests 01–03 |
| Catálogos sin contaminación cruzada | Overrides solo en catálogo de propiedad; artículo de otra organización/propiedad/departamento rechazado; resolución por `article_id` con `is_active_override` | `03_catalogs_and_articles.sql` |
| Borrado seguro | `RESTRICT` en datos operativos; cascada solo en configuración (`organization_settings`, `property_settings`) y membresías (`catalog_articles`); departamentos `is_system` protegidos | `01_schema_and_constraints.sql`, `03_catalogs_and_articles.sql` |
| Seed aislado de producción | `supabase/seed.sql` solo se ejecuta en `supabase db reset` local; idempotente; documentado como no apto para producción | `05_seed_verification.sql`, idempotencia manual |
| Sin proyecto remoto | No hay `supabase link`, `db push` ni `--remote`; todo se probó en `127.0.0.1:54322` | Configuración y comandos ejecutados |

**Qué NO garantiza la Ficha 02**

- No hay autenticación ni sesiones (Supabase Auth no está configurado; el stack se arrancó solo con base de datos).
- No hay políticas RLS efectivas ni acceso de `authenticated`/`anon`; la app no puede leer ni escribir la base todavía.
- No hay funciones `SECURITY DEFINER` de autorización ni tablas de membresías/roles; esas decisiones son de la Ficha 03 (propuesta en [MULTI_TENANCY.md](../architecture/MULTI_TENANCY.md)).
- No hay gestión de secretos remotos, backups, auditoría de accesos, rate limiting ni protección de datos personales en producción; son requisitos operativos de fichas posteriores.
- La contraseña local por defecto de Supabase (`postgres`) no es una credencial de producción y no debe reutilizarse.

## 4. Riesgos conocidos y aceptados (Fichas 01 y 02)

| Riesgo | Motivo | Mitigación futura |
| --- | --- | --- |
| Cualquiera accede a paneles y departamentos demo | No hay auth en el prototipo | Auth real + RLS + comprobaciones de servidor (Ficha 03) |
| Datos de demo editables desde DevTools | `localStorage` no es confiable | Persistencia en Postgres con RLS y validación en servidor |
| Suplantación de usuario demo | Los usuarios son etiquetas visuales | Sesión de staff con Supabase Auth y sesión de huésped firmada |
| Base local sin acceso para usuarios | RLS con 0 políticas por diseño | Políticas y grants explícitos por operación en Ficha 03 |
| Credenciales locales por defecto de Supabase | Entorno de desarrollo | No usar en remoto; secretos gestionados por el proveedor en producción |
| Sin límite de tasa / abuso | Mock local / sin API expuesta | Rate limiting en RPC/Edge Functions y captcha si aplica |
| Sin auditoría | Fuera de alcance | Tabla de eventos/auditoría de solicitudes, accesos y acciones de platform owner |
| Sin cabeceras CSP/HSTS configuradas | No hay despliegue objetivo | Añadir cabeceras en `next.config.ts`/plataforma antes de publicar |
| Advertencias de peers de ESLint | ESLint 10 vs plugins de `eslint-config-next` | Informativo; no afecta a runtime ni a seguridad |
| Copia temporal de `config.jsonc` y tests a un workdir para `supabase test db` | Restricción de montaje de Docker Desktop en macOS | Solo copia configuración local y tests (sin secretos); borrar el workdir tras usarlo |

## 5. Principios para la integración real (Fichas 03+)

### 5.1 Claves y entorno

- **`NEXT_PUBLIC_SUPABASE_URL` y `NEXT_PUBLIC_SUPABASE_ANON_KEY`** son las únicas variables que pueden llegar al navegador. La clave `anon` está diseñada para ser pública: su seguridad depende de RLS, no de ocultarla. **Aún no están en uso** en la app.
- **`SUPABASE_SERVICE_ROLE_KEY` nunca debe estar en código cliente, variables `NEXT_PUBLIC_*`, repositorio ni logs.** Solo puede usarse en servidor (Edge Functions, Route Handlers, scripts) para operaciones administrativas o de confianza (crear notificaciones, Web Push, tareas programadas). Si se filtra, rotarla de inmediato.
- Las claves de VAPID privadas para Web Push (si se implementa) van en secretos de servidor; solo la clave pública llega al cliente.
- Separar entornos (local/staging/producción) con proyectos o esquemas distintos; no reutilizar datos reales en staging sin anonimizar.
- Validar el entorno con un esquema (p. ej. Zod) al arrancar el código de servidor; fallar rápido si falta una variable.

### 5.2 Autenticación y sesión

- **Staff**: Supabase Auth con enlaces mágicos/SSO corporativo o contraseña fuerte; MFA para administradores. La sesión se refresca con cookies httpOnly gestionadas por `@supabase/ssr` en el servidor; no guardar tokens en `localStorage` propio.
- **Huésped**: decidir mecanismo (enlace/QR firmado por habitación y estancia, código corto de un solo uso o login ligero). El enlace debe tener caducidad, alcance a una propiedad/habitación y no exponer identificadores internos adivinables. Evitar que el huésped pueda fijar `room_id`, `property_id`, `organization_id` o `status` desde el cliente.
- **Sesiones de huésped** son de mínimo privilegio: crear solicitudes de su habitación y ver las suyas. No leer solicitudes de otras habitaciones ni notificaciones internas.
- **Cómo se determina organización/propiedad/acceso**: identidad desde `auth.uid()`; permisos desde `memberships` (organización, propiedad opcional, rol, departamento opcional, `is_active`), nunca desde `user_metadata` editable. La propiedad activa elegida en la UI se valida contra las membresías en RLS/servidor. El **platform owner** se modela fuera de los tenants (propuesta: tabla `platform_owners`/`platform_members` con helper `is_platform_owner()`), con acciones auditadas y alta solo operativa; ver [MULTI_TENANCY.md](../architecture/MULTI_TENANCY.md#diseño-de-rls-y-roles-para-la-ficha-03-propuesta-no-implementada).
- Los middleware de Next.js solo sirven para redirecciones UX; **la autorización real se aplica en RLS y en el servidor**, no en el middleware ni en la ocultación de botones.

### 5.3 Checklist de base de datos y RLS antes de exponer datos reales

- [x] RLS habilitado en **todas** las tablas de `public`; helpers/triggers en esquema `app` no expuesto. (Ficha 02)
- [x] Sin políticas = denegado; `anon`/`authenticated` sin privilegios y privilegios por defecto revocados. (Ficha 02)
- [x] Vistas con `security_invoker = true`; funciones de negocio `SECURITY INVOKER` con `search_path = ''`. (Ficha 02)
- [x] Invariantes estructurales en base de datos: FK compuestas multi-tenant, inmutabilidad de columnas de alcance, unicidad por ámbito, tipos/límites JSONB, coherencia de catálogo. (Ficha 02)
- [ ] Crear `memberships`/roles y políticas RLS por operación (`select`, `insert`, `update`, `delete`) revisadas una a una; evitar `FOR ALL` con `USING (true)` accidentales. (Ficha 03)
- [ ] Helpers de autorización `security definer` con `search_path` fijado, sin recursión sobre `memberships`; probar que un usuario de otra organización/propiedad no lee ni modifica nada. (Ficha 03)
- [ ] Determinar y documentar platform owner; operaciones auditadas y separadas de roles de tenant. (Ficha 03)
- [ ] Conceder `GRANT` explícitos solo junto con sus políticas; no depender de la exposición automática de objetos nuevos. (Ficha 03)
- [ ] Conceder `EXECUTE` a `authenticated` sobre funciones de negocio solo tras validar que los parámetros (p. ej. `p_property_id`) pertenecen a propiedades accesibles o que la RLS subyacente lo garantiza; revisar `resolve_property_by_slugs`/`get_effective_setting`/`resolve_property_catalog`. (Ficha 03)
- [ ] Invariantes de solicitudes en base de datos: transiciones válidas, inmutabilidad de `organization_id`/`property_id`/`room_id`, cantidades 1–20, nota ≤ 280, código `SR-####` generado en servidor, `status = 'pending'` al crear. (Ficha 04)
- [ ] `notification_reads` por usuario (`user_id = auth.uid()`); nunca permitir leer notificaciones de otra propiedad o de un ámbito que no corresponde al rol. (Ficha 04)
- [ ] Operaciones privilegiadas (crear notificaciones, generar códigos, Web Push) en RPC/Edge Functions con validación de rol y `service_role` solo servidor.
- [ ] Buckets de Storage (si se añaden fotos) privados con políticas por propiedad y URLs firmadas; límite de tamaño y tipo MIME.
- [ ] Realtime: la suscripción se filtra por `property_id` **y** RLS sigue siendo la frontera; no asumir que el filtro de canal protege datos.
- [ ] Datos de referencia de producción (`departments` base, `setting_definitions`) promovidos por migración controlada, no con `supabase/seed.sql`.

### 5.4 Pruebas y operación

- [x] Suite SQL local con pgTAP: 191 aserciones sobre esquema, constraints, aislamiento entre organizaciones/propiedades, herencia, catálogos, RLS/privilegios y seed. (Ficha 02)
- [ ] Suite de pruebas de aislamiento con usuarios/roles reales: dos organizaciones, dos propiedades de la misma organización, staff de distintos departamentos, huésped de otra habitación, platform owner; intentos de lectura/escritura cruzada deben fallar. (Ficha 03)
- [ ] Pruebas de regresión de políticas RLS en CI (pgTAP o proyecto de test con usuarios reales).
- [ ] Registro de auditoría (quién cambió qué estado y cuándo) y trazabilidad de accesos administrativos.
- [ ] Rate limiting en creación de solicitudes y login; protección contra fuerza bruta en códigos cortos.
- [ ] Cabeceras de seguridad (CSP, HSTS, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`) configuradas en el despliegue.
- [ ] Gestión de secretos en el proveedor (no en archivos `.env` versionados); rotación documentada.
- [ ] Minimización de datos personales: solo lo necesario para la estancia; política de retención y borrado; cumplimiento LGPD/GDPR según mercado.
- [ ] Revisión de dependencias (`pnpm audit`) y actualizaciones periódicas; resolver las advertencias de peers cuando `eslint-config-next` lo permita.

### 5.5 Errores y observabilidad

- No devolver mensajes internos de Postgres al cliente; mapear errores a códigos de dominio (como `RepositoryError`) y registrar el detalle en servidor con identificador de correlación.
- No registrar notas de huéspedes, tokens ni datos personales en logs de analítica.
- Las notificaciones push no deben incluir datos sensibles en el payload visible en la pantalla de bloqueo; usar título genérico y detalle en la app.

---

**Resumen**: la Ficha 01 es un prototipo abierto con higiene básica (sin secretos, validación de entrada, sin HTML crudo). La Ficha 02 añade una capa de datos local multi-tenant con integridad fuerte, RLS restrictiva sin políticas y privilegios revocados; **todavía no hay acceso de usuarios reales**. La seguridad de acceso efectiva (auth, membresías, RLS con políticas, platform owner y auditoría) empieza en la Ficha 03.
