# Principios de seguridad

Este documento separa capas que no deben confundirse:

1. **Ficha 01 — prototipo demo**: aplicación Next.js con datos mock y persistencia del navegador. **No es un producto seguro para producción** y no pretende serlo.
2. **Ficha 02 — capa de datos local**: esquema PostgreSQL/Supabase multi-tenant con integridad estructural, migraciones, seed de desarrollo y pruebas pgTAP.
3. **Ficha 03 — autenticación, RBAC, RLS y auditoría**: Supabase Auth (staff, email+contraseña), identidades/membresías/asignaciones relacionales, helpers de autorización, RPCs auditadas, 54 políticas RLS y auditoría append-only. **Implementado en PostgreSQL local y utilidades de frontend**; sigue sin haber proyecto remoto, producción ni conexión de la demo a Supabase.
4. **Fichas 04+**: estancias/check-in/check-out, solicitudes, notificaciones/Web Push, UI de auth/panel `/app`, integración del prototipo, operación en producción. Pendiente.

Documentos de detalle de F03: [AUTHENTICATION.md](AUTHENTICATION.md), [ROLES_AND_PERMISSIONS.md](ROLES_AND_PERMISSIONS.md), [RLS_POLICIES.md](RLS_POLICIES.md).

## 1. Alcance real de la demo (Ficha 01)

La demo **no es un producto seguro para producción**:

- **No hay backend conectado, autenticación ni autorización en la app demo.** Los datos son ficticios y viven en memoria y `localStorage`. La capa SQL local de F02/F03 **no** alimenta la UI.
- **Las rutas `/demo/*` no son un control de seguridad.** Cualquiera que abra la URL puede navegar a `/demo/department` o `/demo/reception`, cambiar de departamento, avanzar estados, leer/marcar notificaciones y restablecer datos. No hay login que saltarse porque la demo no tiene login.
- **Los “usuarios” demo no son sesiones.** `DemoUser` (`user-guest`, `user-reception`, `user-housekeeping`…) solo aporta contexto visual.
- **La persistencia es del navegador.** `localStorage["hotel-requests:demo:v1"]` y `localStorage["hotel-requests:locale"]` son editables por cualquiera con acceso a ese navegador/perfil. No guardar datos reales de huéspedes en la demo.
- **No hay sincronización multiusuario real.** Salvo el idioma (evento `storage`), dos pestañas mantienen estados independientes.

Estas limitaciones están visibles en la UI (indicador **DEMO**, textos del centro de notificaciones y diálogo de reset) y en el README.

## 2. Controles presentes en el prototipo (Ficha 01)

| Control | Implementación |
| --- | --- |
| Sin secretos en el repositorio | No hay `.env`, tokens, claves ni credenciales. `.env.example` solo documenta variables públicas comentadas. `.gitignore` excluye `.env`/`.env*.local`; `supabase/.gitignore` excluye `.env.keys`, `.env.local`, `.env.*.local`, `.branches` y `.temp`. |
| Sin `service_role` en frontend | `src/` no contiene ninguna clave privilegiada. `src/lib/auth/config.ts` rechaza incluso una `NEXT_PUBLIC_SUPABASE_ANON_KEY` cuyo JWT tenga rol `service_role`. `service_role` solo aparece como nombre de rol en SQL/tests/docs o como variable de servidor documentada. |
| Sin proveedores externos en la demo | La demo y `/` no llaman a APIs externas; iconos, fuentes e imágenes son locales o generados en build (`next/font/google`). Las únicas dependencias nuevas de F03 (`@supabase/supabase-js`, `@supabase/ssr`) se usan solo en el módulo de auth/panel, no en la demo. |
| Sin HTML crudo | React escapa por defecto; no se usa `dangerouslySetInnerHTML`. |
| Validación de entrada | `createServiceRequestSchema` (Zod) valida forma, nota (≤ 280), cantidades (1–20) y líneas (1–30). `DemoStore` añade reglas de dominio. En F03, las utilidades de auth validan email/contraseña y los DTOs de seguridad se validan con Zod. |
| Validación de estado | `DemoStore.updateStatus` solo acepta la transición siguiente; otro valor lanza `RepositoryError("INVALID_STATUS_TRANSITION")`. |
| Validación de datos persistidos | `isPersistedState` comprueba versión, forma y enums al leer `localStorage`; datos corruptos o de otra versión se descartan. |
| Errores sin detalle interno | `RepositoryError` usa códigos; la UI traduce. `mapAuthError` y `SecurityDataError` devuelven códigos/mensajes seguros sin tokens ni detalles de PostgREST. |
| Resiliencia | Si `localStorage` falla, la demo sigue en memoria. El reset está confirmado por diálogo. |

## 3. Controles de la capa de datos (Fichas 02 y 03)

### 3.1 Integridad multi-tenant e invariantes (Ficha 02)

| Control | Implementación |
| --- | --- |
| Tenant raíz y aislamiento | `organizations` → `properties`; `organization_id` + FKs compuestas `(property_id, organization_id)` y `(floor_id, property_id, organization_id)`; triggers de inmutabilidad de columnas de alcance y unicidad por ámbito. |
| Configuración heredable | `NULL` = heredar; precedencia propiedad > organización > default; triggers validan timezone/locales/tipos y límites JSONB. |
| Catálogos sin contaminación | Artículos compartidos/propios, catálogo de org/local, overrides solo en catálogo local, coherencia organización/departamento/ámbito, resolución por `article_id`. |
| Departamentos | Claves estables e inmutables (`governance`, `maintenance`, `room_service`, extensibles); `is_system` protegido; habilitación independiente por propiedad. |
| Borrado seguro | `RESTRICT` en datos operativos; cascada solo en settings y `catalog_articles`; desactivación lógica; seed local idempotente y no apto para producción. |
| RLS habilitada | 17 tablas de `public` con RLS (12 de negocio F02 + 5 de seguridad F03). |

### 3.2 Identidad, membresías y roles (Ficha 03)

| Control | Implementación | Verificación |
| --- | --- | --- |
| Perfil 1:1 con Auth | `user_profiles.id → auth.users.id`; trigger `on_auth_user_created` crea perfil activo; backfill; sin contraseñas/tokens/secretos | 06 |
| Protección de perfil | Trigger bloquea `DELETE`, cambio de `id`/`created_at` y cambio de `status` no privilegiado; `UPDATE` directo no puede auto-otorgarse estado; solo `platform_owner`/`service_role` cambian estado y se audita | 06, 07 |
| Membresías relacionales | `organization_memberships` (una activa por usuario+org) y `property_memberships` (varias propiedades; FK compuesta org/propiedad; requiere org activa) | 06, 07, 08 |
| Roles relacionales | `role_assignments` con 6 roles, 4 alcances, CHECK de forma/ámbito, flags explícitos, `granted_by`, revocación con historial; sin JSONB de permisos ni rol único | 06, 07 |
| Asignaciones múltiples | Varias filas activas por usuario en organizaciones/propiedades/departamentos distintos; índices únicos parciales solo impiden duplicado exacto | 07, 08 |
| `platform_owner` global | Alcance `platform` sin IDs de tenant; no asignable por `assign_role`/formulario normal; solo `platform_assign_owner`/`platform_revoke_owner` (`service_role`/`postgres`); protección del último owner | 06, 07 |
| Escalamiento bloqueado | Autoasignación, auto-revocación, auto-membresía y autoestado bloqueados; matriz de autoridad por rol; `department_admin` solo `operator` de su departamento con `can_manage_operators`; nadie asigna `platform_owner` por RPC normal | 07 |
| Desactivación y revocación | `is_active_user()` base de todo; perfil `disabled` sin acceso; revocación de membresía en cascada a propiedades/roles; rol revocado deja de contar de inmediato | 07, 08 |
| Auditoría | `security_audit_log` con actor, timestamp, ámbito, target, `old_data`/`new_data` acotados y motivo; eventos `role.assigned`, `role.revoked`, `user.status_changed`, `membership.granted`, `membership.revoked`; append-only (`UPDATE`/`DELETE`/`TRUNCATE` bloqueados); sin secretos | 06, 07, 08 |

### 3.3 Autorización en PostgreSQL y RLS (Ficha 03)

| Control | Implementación | Verificación |
| --- | --- | --- |
| Helpers `SECURITY DEFINER` | `is_platform_owner`, `is_organization_member`, `is_property_member`, `has_organization_role`, `has_property_role`, `has_department_role`, `can_access_department`, `can_manage_department` y helpers de operación/catálogo/perfil/auditoría; `search_path = ''`; identidad solo desde `auth.uid()`; sin recursión RLS | 06, 07 |
| RLS explícita | 54 políticas separadas SELECT/INSERT/UPDATE/DELETE, solo `authenticated`, sin `USING (true)`/`WITH CHECK (true)`; `anon`/`PUBLIC` sin acceso | 04, 06, 08 |
| Escrituras de seguridad controladas | `organization_memberships`, `property_memberships`, `role_assignments` y `security_audit_log`: solo SELECT para `authenticated`; escrituras vía RPCs `SECURITY DEFINER` auditadas | 04, 07 |
| Perfiles | SELECT acotado (propio, platform, managers de ámbito); UPDATE solo propio o platform con trigger de protección; sin INSERT/DELETE para `authenticated` | 07, 08 |
| Funciones privilegiadas | `platform_assign_owner`/`platform_revoke_owner` solo `service_role`/`postgres`; `app.write_audit_log` sin `EXECUTE` para `authenticated`/`anon`/`PUBLIC`; se revocan `EXECUTE` de funciones `app` a `PUBLIC`/`anon` | 06, 07 |
| Aislamiento comprobado | Organización A vs B; propiedad A1/A2/B; departamentos Governança/Manutenção/Serviço de Quarto; catálogos/artículos; perfiles/membresías/roles/auditoría; escrituras cruzadas | 07, 08 |
| `service_role` | Solo servidor; conserva acceso administrativo y se usa para bootstrap/operaciones de confianza; nunca en navegador | Revisión de `src/` |
| Vistas y funciones F02 | Vistas `security_invoker = true`; funciones de negocio `SECURITY INVOKER` con `search_path = ''`; `EXECUTE` concedido a `authenticated` tras validar RLS subyacente | 04 |

## 4. Sesiones y protección de rutas (Ficha 03)

- **Staff**: Supabase Auth email+contraseña con confirmación de email, recuperación, cambio de contraseña, cierre local/global, refresco y rotación de refresh tokens. Sesión en cookies vía `@supabase/ssr` (`SameSite=Lax`, `Secure` en HTTPS), nunca en `localStorage` propio.
- **Validación de identidad**: `getStaffAuthState()` usa `auth.getUser()` (no `getSession()`) y luego `is_active_user()`. Un perfil `disabled` se cierra localmente y el proxy redirige con `account_disabled`.
- **Proxy `/app`**: Next 16 `src/proxy.ts` con matcher solo `/app` y `/app/:path*`; fail-closed a `/login?error=...`; `next` saneado a rutas internas; cookies refrescadas copiadas; `Cache-Control: private, no-store`. No intercepta `/`, `/demo/*`, assets ni manifest.
- **La ruta no es autoridad**: el proxy solo comprueba autenticación/perfil activo. La autorización de negocio sigue en RLS/RPCs. Ocultar navegación o botones con `src/lib/authorization/capabilities.ts` es solo UX.
- **Sin UI de auth/panel todavía**: `/login` y `/app/*` están reservados; no existen páginas. La demo no importa Supabase/Auth.
- **Preparación de huéspedes**: `enable_anonymous_sign_ins: false`; `anon` sin acceso a tablas/vistas/funciones internas; sin tablas de estancias, códigos, check-in/check-out, solicitudes ni notificaciones. El futuro huésped tendrá identidad separada, acceso acotado a su estancia y revocación al checkout.

## 5. Claves, entorno y revisión de secretos

- **`NEXT_PUBLIC_SUPABASE_URL` y `NEXT_PUBLIC_SUPABASE_ANON_KEY`**: únicas variables que pueden llegar al navegador. La `anon` key es pública por diseño; la seguridad depende de RLS. No hay `.env` versionado; la demo y el build funcionan sin variables.
- **`SUPABASE_SERVICE_ROLE_KEY`**: **nunca** en código cliente, variables `NEXT_PUBLIC_*`, repositorio ni logs. Solo servidor/operaciones; si se filtra, rotarla. La configuración de auth rechaza una anon key con rol `service_role`.
- **Secretos de Auth/SMTP/Web Push**: se gestionan en el proveedor; no hay credenciales en el repo. Las claves VAPID privadas (cuando exista Web Push) van en secretos de servidor; solo la pública al cliente.
- **Separación de entornos**: local/staging/producción con proyectos o esquemas distintos; no reutilizar datos reales en staging sin anonimizar.
- **Revisión F03**: sin archivos `.env`/`*.pem`/claves; `process.env` solo se lee en `src/lib/auth/config.ts` para las dos variables públicas nombradas; no hay `service_role` como credencial en `src/`; no hay `supabase link` ni operaciones remotas.

## 6. Riesgos conocidos y aceptados

| Riesgo | Estado / motivo | Mitigación |
| --- | --- | --- |
| Cualquiera accede a paneles y departamentos demo | Demo sin auth por diseño | No usar con datos reales; la futura integración usará `/app` + RLS |
| Datos demo editables desde DevTools | `localStorage` no confiable | Persistencia real solo tras integrar Supabase en fases posteriores |
| Demo y base SQL desconectadas | Alcance F01–F03 | No asumir que editar la demo afecta a la base ni viceversa |
| Sin UI de login/panel ni prueba E2E de Auth | F03 entrega utilidades, proxy y backend | Implementar páginas y probar con GoTrue/Mailpit/SMTP antes de producción |
| Sin proyecto remoto ni SMTP/MFA | Entorno local | Configurar Auth de producción: deshabilitar auto-registro, SMTP propio, MFA para admins, límites de tasa, plantillas |
| `enable_signup: true` local | Facilitar desarrollo | Deshabilitar auto-registro y aprovisionar cuentas administrativamente en producción |
| Sin purga/anonimización de datos personales | F03 solo guarda perfil mínimo (nombre, avatar, locale, estado) | Política de retención/LGPD-GDPR y purga auditada antes de producción |
| Sin rate limiting propio en RPCs de negocio | Límites de Auth locales; RPCs administrativas | Añadir rate limiting/captcha en login/RPCs expuestas y monitoreo |
| Sin CSP/HSTS/headers de seguridad | Sin despliegue objetivo | Configurar en `next.config.ts`/plataforma antes de publicar |
| `security_audit_log` solo protegido por trigger | Evita manipulación por SQL normal, no contra superusuario/owner | Restringir accesos administrativos, backups inmutables, monitoreo y retención |
| Funciones `SECURITY DEFINER` requieren revisión continua | Necesarias para evitar recursión RLS | `search_path = ''`, objetos calificados, `EXECUTE` mínimo, pruebas de escalamiento; revisar cada función nueva |
| Advertencias de peers de ESLint | ESLint 10 vs plugins de `eslint-config-next` | Informativo; no afecta a runtime ni seguridad |
| `supabase test db` bajo `~/Documents` en macOS | Restricción de mount de Docker Desktop | Workaround con workdir temporal documentado en [MIGRATIONS.md](../database/MIGRATIONS.md) |

## 7. Checklist de seguridad antes de exponer datos reales

- [x] RLS habilitada en todas las tablas de `public` (17) con 54 políticas explícitas por operación; sin `USING(true)`/`WITH CHECK(true)`. (F03)
- [x] `anon`/`PUBLIC` sin privilegios ni políticas; `service_role` solo servidor. (F02/F03)
- [x] Identidad desde `auth.uid()`; helpers `SECURITY DEFINER` con `search_path = ''` y sin recursión RLS; perfil activo + membresía + rol + revocación comprobados. (F03)
- [x] Modelo relacional de perfiles, membresías, asignaciones y auditoría; múltiples asignaciones; sin JSONB de permisos. (F03)
- [x] `platform_owner` global solo por procedimiento privilegiado auditado; protección del último owner. (F03)
- [x] RPCs de administración con autoridad, anti-autoasignación, auditoría y sin escritura directa de `authenticated`. (F03)
- [x] Usuario desactivado y membresías/roles revocados pierden acceso; probado con identidades autenticadas simuladas. (F03)
- [x] Invariantes multi-tenant e integridad F02 verificadas con pgTAP. (F02)
- [ ] Estancias/check-in/checkout, solicitudes, estados, notas internas, notificaciones y lecturas con invariantes y RLS propias. (F04)
- [ ] Autenticación de huésped separada (identidad anónima/estancia, alcance a su estancia, revocación en checkout). (F04+)
- [ ] UI de login/recuperación/confirmación y panel `/app` conectados a las utilidades; E2E con GoTrue real. (F04+)
- [ ] Web Push/Edge Functions/secretos de servidor, rate limiting y validación de entorno de producción. (F04+)
- [ ] Buckets de Storage privados si se añaden fotos; Realtime filtrado y respaldado por RLS. (F04+)
- [ ] Datos de referencia de producción (`departments` base, `setting_definitions`) promovidos por migración controlada, no con `seed.sql`.
- [ ] Cabeceras CSP/HSTS/`X-Content-Type-Options`/`Referrer-Policy`/`Permissions-Policy` en despliegue.
- [ ] Gestión de secretos en proveedor, rotación, backups, monitoreo, retención/purga LGPD/GDPR y revisión de dependencias (`pnpm audit`).
- [ ] MFA/SSO para administradores y política de sesiones/expiración revisada.

## 8. Errores y observabilidad

- No devolver mensajes internos de Postgres al cliente; mapear a códigos de dominio (`RepositoryError`, `AuthErrorCode`, `SecurityDataError`) y registrar detalle solo en servidor con identificador de correlación.
- No registrar notas de huéspedes, tokens, contraseñas ni datos personales en logs de analítica.
- Las notificaciones push futuras no deben incluir datos sensibles en el payload visible en pantalla bloqueada.

---

**Resumen**: la demo sigue siendo abierta, local y solo de demostración. La Ficha 02 aportó integridad multi-tenant; la **Ficha 03 implementa autenticación de staff, RBAC relacional, RLS efectiva, RPCs controladas y auditoría append-only**, todo probado en local con identidades simuladas. Producción, UI de auth, integración del prototipo, huéspedes/estancias y operación real quedan para fichas posteriores.
