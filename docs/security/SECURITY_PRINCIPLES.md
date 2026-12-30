# Principios de seguridad

Este documento separa dos cosas que no deben confundirse:

1. **Qué garantiza (y qué no) la Ficha 01**, que es un prototipo sin backend ni autenticación.
2. **Qué principios y controles deberá cumplir la integración real con Supabase**, para que el equipo no herede supuestos inseguros del prototipo.

## 1. Alcance real de la demo

La Ficha 01 **no es un producto seguro para producción** y no pretende serlo. Es una demostración local:

- **No hay backend, base de datos, autenticación ni autorización.** Todos los datos son ficticios y viven en memoria y `localStorage`.
- **Las rutas `/demo/*` no son un control de seguridad.** Cualquiera que abra la URL puede navegar a `/demo/department` o `/demo/reception`, cambiar de departamento, avanzar estados, leer y marcar notificaciones y restablecer los datos. No hay login que saltarse porque no hay login.
- **Los “usuarios” demo no son sesiones.** `DemoUser` (`user-guest`, `user-reception`, `user-housekeeping`…) solo aporta contexto visual; no autentican ni autorizan.
- **La persistencia es del navegador.** `localStorage["hotel-requests:demo:v1"]` y `localStorage["hotel-requests:locale"]` son legibles y editables por cualquiera con acceso a ese navegador/perfil. No guardar datos reales de huéspedes en la demo. La persistencia puede perderse al limpiar el almacenamiento o cambiar de dispositivo.
- **No hay sincronización ni multiusuario real.** Salvo el idioma (evento `storage`), dos pestañas mantienen estados independientes; el reset de una no afecta a la otra.

Estas limitaciones están visibles en la UI (indicador **DEMO**, texto en el centro de notificaciones y diálogo de reset) y en el README.

## 2. Controles presentes en el prototipo

Aunque el prototipo no es un sistema de seguridad, sí aplica higiene básica que debe conservarse:

| Control | Implementación |
| --- | --- |
| Sin secretos en el repositorio | No hay `.env`, tokens, claves ni credenciales. `.env.example` es solo documentación comentada. `.gitignore` excluye `.env` y `.env*.local` (no `.env.example`). |
| Sin `service_role` en frontend | No existe integración con Supabase ni clave privilegiada alguna. La advertencia queda documentada en `.env.example` y en este documento. |
| Sin proveedores externos | No hay llamadas a APIs de terceros en runtime desde el código de la app; iconos, fuentes e imágenes son locales o generados en build (`next/font/google`). |
| Sin HTML crudo | React escapa por defecto; no se usa `dangerouslySetInnerHTML`. |
| Validación de entrada | `createServiceRequestSchema` (Zod) valida forma, longitud de nota (≤ 280), cantidad por línea (1–20) y número de líneas (1–30). `DemoStore` añade reglas de dominio: habitación/usuario existentes, departamento activo y habilitado, artículo activo del catálogo efectivo y suma de cantidades ≤ 20 por artículo. |
| Validación de estado | `DemoStore.updateStatus` solo acepta la transición siguiente; cualquier otro valor lanza `RepositoryError("INVALID_STATUS_TRANSITION")`. |
| Validación de datos persistidos | `isPersistedState` comprueba versión, forma y enums al leer `localStorage`; datos corruptos o de otra versión se descartan y se usa el seed. |
| Errores sin detalle interno | `RepositoryError` usa códigos técnicos; la UI traduce el error según contexto en lugar de mostrar mensajes internos. |
| Resiliencia | Si `localStorage` falla (lleno, bloqueado, modo privado), la demo sigue en memoria. El reset está confirmado por diálogo para evitar pérdidas accidentales. |
| Dependencias acotadas | Stack mínimo y versionado con lockfile; sin librerías de terceros para estado, i18n, fechas o UI pesada. |

### Revisión de secretos y entorno (Ficha 01)

- `git ls-files`/búsqueda en el repo: sin archivos `.env`, `*.pem`, claves `sk_`, `service_role`, `SUPABASE_`, tokens ni URLs de webhooks.
- `process.env` no se usa en `src/`; no hay variables obligatorias ni opcionales activas.
- No hay `fetch` a servicios externos en `src/`; las peticiones de red son las propias de Next.js para servir la app y el manifest.
- Los datos demo son ficticios (nombres de huéspedes y personal inventados, habitaciones y marcas de ejemplo). No incluir datos reales de un hotel en los mocks.

## 3. Riesgos conocidos y aceptados en la demo

| Riesgo | Motivo | Mitigación futura |
| --- | --- | --- |
| Cualquiera accede a paneles y departamentos | No hay auth en la ficha | Auth real + RLS + comprobaciones de servidor (Ficha 02) |
| Datos de demo editables desde DevTools | `localStorage` no es confiable | Persistencia en Postgres con RLS y validación en servidor |
| Suplantación de usuario demo | Los usuarios son etiquetas visuales | Sesión de staff con Supabase Auth y sesión de huésped firmada |
| Sin límite de tasa / abuso | Mock local | Rate limiting en RPC/Edge Functions y captcha si aplica |
| Sin auditoría | Fuera de alcance | Tabla de eventos/auditoría de solicitudes y accesos |
| Sin cabeceras CSP/HSTS configuradas | No hay despliegue objetivo | Añadir cabeceras en `next.config.ts`/plataforma antes de publicar |
| Advertencias de peers de ESLint | ESLint 10 vs plugins de `eslint-config-next` | Informativo; no afecta a runtime ni a seguridad |

## 4. Principios para la futura integración Supabase

### 4.1 Claves y entorno

- **`NEXT_PUBLIC_SUPABASE_URL` y `NEXT_PUBLIC_SUPABASE_ANON_KEY`** son las únicas variables que pueden llegar al navegador. La clave `anon` está diseñada para ser pública: su seguridad depende de RLS, no de ocultarla.
- **`SUPABASE_SERVICE_ROLE_KEY` nunca debe estar en código cliente, variables `NEXT_PUBLIC_*`, repositorio ni logs.** Solo puede usarse en servidor (Edge Functions, Route Handlers, scripts) para operaciones administrativas o de confianza (crear notificaciones, Web Push, tareas programadas). Si se filtra, rotarla de inmediato.
- Las claves de VAPID privadas para Web Push (si se implementa) van en secretos de servidor; solo la clave pública llega al cliente.
- Separar entornos (local/staging/producción) con proyectos o esquemas distintos; no reutilizar datos reales en staging sin anonimizar.
- Validar el entorno con un esquema (p. ej. Zod) al arrancar el código de servidor; fallar rápido si falta una variable.

### 4.2 Autenticación y sesión

- **Staff**: Supabase Auth con enlaces mágicos/SSO corporativo o contraseña fuerte; MFA para administradores. La sesión se refresca con cookies httpOnly gestionadas por `@supabase/ssr` en el servidor; no guardar tokens en `localStorage` propio.
- **Huésped**: decidir mecanismo (enlace/QR firmado por habitación y estadía, código corto de un solo uso o login ligero). El enlace debe tener caducidad, alcance a una propiedad/habitación y no exponer identificadores internos adivinables. Evitar que el huésped pueda fijar `roomId`, `propertyId`, `organizationId` o `status` desde el cliente.
- **Sesiones de huésped** son de mínimo privilegio: crear solicitudes de su habitación y ver las suyas. No leer solicitudes de otras habitaciones ni notificaciones internas.
- Los middleware de Next.js solo sirven para redirecciones UX; **la autorización real se aplica en RLS y en el servidor**, no en el middleware ni en la ocultación de botones.

### 4.3 RLS y base de datos

Checklist mínimo antes de exponer datos reales (detalle de esquema en [MULTI_TENANCY.md](../architecture/MULTI_TENANCY.md)):

- [ ] RLS habilitado en **todas** las tablas del esquema `public` (o mover tablas internas a un esquema no expuesto). Sin política = denegado.
- [ ] Políticas por operación (`select`, `insert`, `update`, `delete`) revisadas una a una; evitar políticas `FOR ALL` con `USING (true)` accidentales.
- [ ] Helpers `security definer` con `search_path` fijado y sin recursión sobre `memberships`; probar que un usuario de otra organización/propiedad no lee ni modifica nada.
- [ ] El cliente solo usa la clave `anon` y operaciones permitidas por RLS; las operaciones privilegiadas pasan por RPC/Edge Functions con validación de rol.
- [ ] Invariantes en base de datos además de la UI: transiciones válidas, inmutabilidad de `organization_id`/`property_id`/`room_id` en una solicitud, cantidades 1–20, nota ≤ 280, código `SR-####` generado en servidor, `status = 'pending'` al crear.
- [ ] `notification_reads` por usuario (`user_id = auth.uid()`); nunca permitir leer notificaciones de otra propiedad o de un ámbito que no corresponde al rol.
- [ ] Funciones `security definer` no expuestas innecesariamente; `revoke execute` de `public`/`anon` y `grant` solo a roles necesarios.
- [ ] Buckets de Storage (si se añaden fotos) privados con políticas por propiedad y URLs firmadas; límite de tamaño y tipo MIME.
- [ ] Realtime: la suscripción se filtra por `property_id` **y** RLS sigue siendo la frontera; no asumir que el filtro de canal protege datos.

### 4.4 Pruebas y operación

- [ ] Suite de pruebas de aislamiento: dos organizaciones, dos propiedades de la misma organización, staff de distintos departamentos, huésped de otra habitación; intentos de lectura/escritura cruzada deben fallar.
- [ ] Pruebas de regresión de políticas RLS en CI (pgTAP o proyecto de test con usuarios reales).
- [ ] Registro de auditoría (quién cambió qué estado y cuándo) y trazabilidad de accesos administrativos.
- [ ] Rate limiting en creación de solicitudes y login; protección contra fuerza bruta en códigos cortos.
- [ ] Cabeceras de seguridad (CSP, HSTS, `X-Content-Type-Options`, `Referrer-Policy`, `Permissions-Policy`) configuradas en el despliegue.
- [ ] Gestión de secretos en el proveedor (no en archivos `.env` versionados); rotación documentada.
- [ ] Minimización de datos personales: solo lo necesario para la estancia; política de retención y borrado; cumplimiento LGPD/GDPR según mercado.
- [ ] Revisión de dependencias (`pnpm audit`) y actualizaciones periódicas; resolver las advertencias de peers cuando `eslint-config-next` lo permita.

### 4.5 Errores y observabilidad

- No devolver mensajes internos de Postgres al cliente; mapear errores a códigos de dominio (como `RepositoryError`) y registrar el detalle en servidor con identificador de correlación.
- No registrar notas de huéspedes, tokens ni datos personales en logs de analítica.
- Las notificaciones push no deben incluir datos sensibles en el payload visible en la pantalla de bloqueo; usar título genérico y detalle en la app.

---

**Resumen**: en la Ficha 01 la seguridad se limita a higiene de prototipo (sin secretos, validación de entrada, sin HTML crudo, dependencias acotadas) y a documentar con honestidad que las rutas y datos demo son abiertos. La seguridad real empieza en la Ficha 02 con auth, RLS y validación en servidor.
