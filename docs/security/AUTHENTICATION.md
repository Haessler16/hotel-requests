# Autenticación de staff — Ficha 03

Implementación de autenticación de **personal (staff)** con **Supabase Auth + email/contraseña** y sesiones en cookies gestionadas con `@supabase/ssr`. La autorización efectiva (qué puede leer o hacer cada usuario) **no** depende de esta capa: vive en PostgreSQL mediante [RLS y funciones de autorización](RLS_POLICIES.md) y [RBAC](ROLES_AND_PERMISSIONS.md).

> **Estado**: Ficha 03 entrega configuración local de Auth, utilidades tipadas de sesión/registro/recuperación/cierre, clientes de navegador y servidor, hook de sesión y protección del prefijo privado `/app` con `src/proxy.ts`. **No hay páginas de login ni panel `/app` todavía** (se implementarán en una ficha de integración/UI posterior). La demo `/demo/*` sigue siendo independiente y no importa nada de Supabase. No hay proyecto remoto ni producción tocada, y **no hay autenticación de huéspedes**.

## 1. Configuración local de Supabase Auth

Archivo: `supabase/config.jsonc` (solo entorno local; no hay `supabase link`).

| Ajuste | Valor | Motivo |
| --- | --- | --- |
| `site_url` | `http://localhost:3000` | URL base de la app local |
| `additional_redirect_urls` | `http://127.0.0.1:3000`, `http://127.0.0.1:3000/**`, `http://localhost:3000/**` | Retornos de confirmación/recuperación solo a orígenes locales de desarrollo |
| `jwt_expiry` | `3600` s | Vida corta del access token (1 h) |
| `enable_refresh_token_rotation` | `true` | Rotación de refresh tokens |
| `refresh_token_reuse_interval` | `10` s | Margen acotado de reutilización tras rotación |
| `enable_signup` | `true` | Solo para desarrollo local; en producción se recomienda deshabilitar el auto-registro y aprovisionar cuentas administrativamente |
| `enable_anonymous_sign_ins` | `false` | Sin identidades anónimas todavía; preparación de huéspedes separada |
| `enable_manual_linking` | `false` | Sin vinculación manual de cuentas |
| `minimum_password_length` | `8` | Contraseña mínima de 8 caracteres (límite de la utilidad: 8–72) |
| `password_requirements` | `lower_upper_letters_digits` | Mayúscula, minúscula y dígito |
| `auth.email.enable_confirmations` | `true` | Confirmación de email obligatoria antes de iniciar sesión |
| `auth.email.secure_password_change` | `true` | Reautenticación reciente para cambiar contraseña |
| `auth.email.double_confirm_changes` | `true` | Confirmación en email antiguo y nuevo |
| `auth.email.max_frequency` / `otp_expiry` | `1s` / `3600` s | Frecuencia mínima de envío y caducidad de OTP |
| Límites de tasa (`auth.rate_limit`) | `email_sent: 2/h`, `sign_in_sign_ups: 30/5 min`, `token_refresh: 150/5 min`, etc. | Límites locales por defecto de Supabase |

Notas:

- El stack mínimo de base de datos (`supabase start -x gotrue,...`) **no arranca GoTrue/Mailpit**; la configuración de Auth queda lista para cuando se levante el stack completo o un proyecto real.
- Las plantillas de email y el SMTP de producción no se configuraron (no hay credenciales ni proveedor). Deben definirse antes de un entorno real.
- `site_url` y `additional_redirect_urls` son de desarrollo; en producción deben apuntar solo al dominio real de la app.

## 2. Variables de entorno

La app **no necesita variables** para la demo ni para `pnpm build`. Las utilidades de Supabase leen la configuración de forma **perezosa** (`getSupabasePublicConfig()`), por lo que sin variables `/`, `/demo/*` y el build funcionan igual.

| Variable | Ámbito | Uso |
| --- | --- | --- |
| `NEXT_PUBLIC_SUPABASE_URL` | Pública (cliente/servidor) | URL del proyecto Supabase (`https://…` o `http://` local) |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | Pública (cliente/servidor) | Clave `anon`/publishable; su seguridad depende de RLS, no de ocultarla |
| `SUPABASE_SERVICE_ROLE_KEY` | **Solo servidor/operaciones** | **Nunca** en navegador, `NEXT_PUBLIC_*`, repositorio ni logs |

Controles implementados en `src/lib/auth/config.ts`:

- Si falta URL o key, devuelve `null`: el proxy redirige con `error=auth_not_configured` y las utilidades devuelven errores controlados (`unconfigured`/`not_configured`).
- Solo acepta URLs `http:`/`https:` válidas.
- **Rechaza** una key cuyo JWT tenga `role: "service_role"` (función `isForbiddenSupabaseKey`), evitando exponerla por error en variables públicas.
- No existe ningún `.env` versionado; `.env.example` documenta las variables públicas y la advertencia sobre `service_role`.

## 3. Utilidades implementadas

| Archivo | Responsabilidad |
| --- | --- |
| `src/lib/auth/config.ts` | Lectura perezosa y validación de URL/anon key; rechazo de `service_role`; `SupabaseNotConfiguredError` |
| `src/lib/auth/types.ts` | `StaffAuthUser`, `StaffIdentity`, `StaffAuthState`, `StaffSessionState`, `AuthErrorCode`, `SignOutScope`, códigos de error de ruta |
| `src/lib/auth/errors.ts` | `mapAuthError()`: traduce errores de Supabase Auth a códigos estables sin exponer mensajes internos |
| `src/lib/auth/supabase-browser.ts` | Cliente de navegador perezoso con `createBrowserClient`; cookies `path=/`, `SameSite=Lax`, `Secure` si la URL es HTTPS; `null` en servidor o sin configuración |
| `src/lib/auth/supabase-server.ts` | `server-only`; cliente nuevo por petición con `createServerClient` y cookies de `next/headers`; nunca se reutiliza entre usuarios |
| `src/lib/auth/session.ts` | `getStaffAuthState`, `signInStaff`, `signUpStaff`, `resendStaffConfirmation`, `requestStaffPasswordReset`, `updateStaffPassword`, `signOutStaff`, `refreshStaffSession` |
| `src/lib/auth/route-policy.ts` | Prefijo privado `/app`, login `/login`, `sanitizeStaffNextPath()` (solo rutas internas `/app`), `buildLoginRedirectUrl()` |
| `src/lib/auth/use-staff-session.ts` | Hook cliente `useStaffSession()` para el futuro panel `/app`: carga contexto, `refresh()` y `signOut(scope)`; no se importa en la demo ni en providers globales |
| `src/lib/data/types.ts` + `security-queries.ts` | DTOs Zod y consultas RLS (perfil, membresías activas, roles activos, organizaciones, propiedades, departamentos autorizados) |
| `src/lib/authorization/*` | Contexto de autorización, estados y helpers puros de capability (solo UX/navegación) |
| `src/lib/navigation/staff-navigation.ts` | Catálogo tipado de navegación `/app/*` filtrado por capabilities |
| `src/proxy.ts` | Protección de `/app` y `/app/*` (autenticación + perfil activo; fail-closed) |

### Flujos de sesión

1. **Registro (`signUpStaff`)**: valida email (normalizado, ≤ 254) y contraseña (8–72) con Zod; llama `auth.signUp` con `emailRedirectTo` opcional. Con confirmación de email activa devuelve `confirmation_required` y no deja sesión; si el backend devolviera sesión, la cierra localmente y devuelve `session_created`. El alta **no otorga permisos**: sin membresía/asignación el usuario no ve datos por RLS.
2. **Reenvío de confirmación (`resendStaffConfirmation`)**: `auth.resend({ type: "signup" })`.
3. **Inicio de sesión (`signInStaff`)**: `signInWithPassword`; luego consulta la RPC `is_active_user()`. Si el perfil no está activo o la comprobación falla, cierra la sesión local y devuelve `disabled_account`/`unknown`.
4. **Estado de sesión (`getStaffAuthState`)**: usa **`auth.getUser()`** (valida el access token contra Supabase Auth; no confía en `getSession()` ni en cookies sin verificar) y después la RPC `is_active_user()`. Devuelve `authenticated`, `unauthenticated`, `disabled` o `error`.
5. **Recuperación de contraseña (`requestStaffPasswordReset`)**: `resetPasswordForEmail` con `redirectTo`. La respuesta es `ok` aunque el email no exista (salvo fallo operativo o `rate_limited`) para no filtrar cuentas.
6. **Cambio de contraseña (`updateStaffPassword`)**: `updateUser({ password })`; requiere sesión y reautenticación reciente si `secure_password_change` está activo.
7. **Refresco (`refreshStaffSession`)**: fuerza `refreshSession()`; el cliente de navegador también refresca automáticamente.
8. **Cierre de sesión (`signOutStaff`)**: `auth.signOut({ scope })` con alcance `local` (por defecto) o `global`.

### Manejo de usuario deshabilitado

`user_profiles.status ∈ { active, disabled }`. Todas las funciones de autorización de PostgreSQL exigen `is_active_user()` (perfil `active`), por lo que un usuario `disabled` pierde acceso aunque conserve asignaciones activas.

- `getStaffAuthState()` detecta `is_active_user() !== true`, cierra la sesión local y devuelve `{ status: "disabled" }`.
- El proxy redirige `/app/*` a `/login?error=account_disabled`.
- En la base, un `disabled` no ve ni siquiera su propio perfil por RLS (`is_active_user()` es falso).
- La reactivación/desactivación solo puede hacerla un `platform_owner` con `set_user_status()` (auditada); un usuario no puede cambiar su propio `status` por RLS ni por trigger (`user_profiles_status_protected`).

## 4. Sesiones y cookies

- La sesión se guarda en cookies mediante `@supabase/ssr` (`path=/`, `SameSite=Lax`, `Secure` cuando la URL de Supabase es HTTPS). **No se guardan tokens en `localStorage` propio** ni en estado global de React.
- `createSupabaseServerClient()` es `server-only` y crea un cliente nuevo por petición; en Server Components las cookies son de solo lectura y el refresco lo hace el proxy antes de renderizar.
- El proxy (`src/proxy.ts`) se ejecuta en `matcher: ["/app", "/app/:path*"]`: no intercepta `/`, `/demo/*`, assets ni `/manifest.webmanifest`. Por tanto, **la demo nunca invoca Supabase**.
- Comportamiento fail-closed en `/app*`:
  - Sin configuración → `/login?error=auth_not_configured`.
  - Sin sesión válida → `/login?error=auth_required`.
  - Perfil deshabilitado → `/login?error=account_disabled`.
  - Error comprobando sesión/backend → `/login?error=auth_unavailable`.
- Las redirecciones copian las cookies de sesión refrescadas/eliminadas por `@supabase/ssr`, añaden `Cache-Control: private, no-store` y conservan `next` solo si es una ruta interna `/app…` (se descartan URL absolutas, `//`, barras invertidas y caracteres de control).
- **La protección de rutas no es autorización de negocio**: el proxy solo valida autenticación y perfil activo. Un usuario autenticado que navegue a `/app/roles` o `/app/audit` sin permiso seguirá viendo 0 filas/errores de RLS/RPC; la UI y la navegación solo ayudan a no ofrecer acciones prohibidas.

## 5. Ciclo de vida de usuarios y bootstrap de `platform_owner`

### Creación automática del perfil

- Trigger `on_auth_user_created` (`AFTER INSERT ON auth.users`) ejecuta `app.handle_new_auth_user()` (`SECURITY DEFINER`, `search_path = ''`).
- Crea `public.user_profiles` con el mismo `id`, `status = 'active'`, `display_name` desde `raw_user_meta_data.display_name` o prefijo del email (o `User`) y `locale` desde `raw_user_meta_data.locale` si cumple formato (si no, `pt-BR`).
- No copia contraseñas, tokens ni metadatos sensibles. También se hizo backfill de usuarios existentes en la migración.
- `supabase_auth_admin` y `service_role` pueden ejecutar la función de trigger; `authenticated`/`anon`/`PUBLIC` no.

### Bootstrap manual privilegiado (primer `platform_owner`)

`platform_owner` **no** puede asignarse por el formulario/RPC normal ni por autoasignación. El procedimiento documentado es:

1. Crear/confirmar el usuario en Supabase Auth (panel/API administrativa o flujo de registro con confirmación) y verificar que exista su `user_profiles` activo.
2. Con una conexión de servidor/operaciones (`service_role` o `postgres`, nunca navegador/`authenticated`), ejecutar:

   ```sql
   select public.platform_assign_owner(
     '<auth-user-uuid>'::uuid,
     'bootstrap inicial de platform owner'
   );
   ```

   La función `public.platform_assign_owner(uuid, text)` es `SECURITY DEFINER`, `search_path = ''`, y solo se concede a `service_role`/`postgres` (revocada de `PUBLIC`, `anon`, `authenticated`). Verifica que el objetivo esté activo, inserta la asignación global con `granted_by = NULL` y deja auditoría `role.assigned` con motivo.

3. Verificar la auditoría:

   ```sql
   select occurred_at, actor_role, target_user_id, new_data, reason
   from public.security_audit_log
   where event_type = 'role.assigned'
     and new_data ->> 'role_key' = 'platform_owner'
   order by occurred_at desc;
   ```

4. A partir de ahí, el `platform_owner` autenticado puede gestionar organizaciones, propiedades, `organization_admin`, usuarios y el resto de roles mediante las RPC auditadas. Para designar a otro owner se usa el mismo procedimiento privilegiado; para revocarlo, `public.platform_revoke_owner(assignment_id, reason)` (solo `service_role`/`postgres`), que **impide revocar el último owner activo** (`23514`).

> En producción, el bootstrap debe hacerse desde una consola/operación administrativa controlada y auditada fuera de la app pública. Nunca debe exponerse `service_role` al navegador ni ejecutarse estas funciones desde el cliente.

### Membresías y asignaciones

Un usuario de Auth recién creado **no pertenece a ninguna organización ni tiene roles**. El alta de acceso se hace por RPC controladas y auditadas (`grant_organization_membership`, `grant_property_membership`, `assign_role`); ver [ROLES_AND_PERMISSIONS.md](ROLES_AND_PERMISSIONS.md). Un `organization_admin` no puede asignar `organization_admin`; solo `platform_owner`. Un `department_admin` solo puede asignar `operator` en su departamento y con `can_manage_operators = true`.

## 6. Preparación de huéspedes (sin autenticación todavía)

- `enable_anonymous_sign_ins: false`; `anon` no tiene privilegios ni políticas sobre tablas/vistas/funciones internas (ver [RLS_POLICIES.md](RLS_POLICIES.md)).
- No se crearon tablas de estancias, códigos de acceso, check-in/check-out, solicitudes ni notificaciones (Ficha 04).
- El diseño futuro debe mantener **separación absoluta** staff/huésped: identidad anónima o ligera de huésped, asociación a una estancia concreta, solicitudes acotadas a esa estancia y revocación al hacer checkout; nunca acceso a `rooms`, `organizations`, `properties`, perfiles internos ni tablas de administración.
- Cualquier política futura para huéspedes debe ser explícita para `anon`/identidad de estancia y no reutilizar los helpers de staff.

## 7. Limitaciones y pruebas

- **Sin UI de autenticación**: no existen páginas `/login`, `/app`, recuperación, confirmación ni formularios; las utilidades están listas para conectarlas.
- **Sin prueba E2E con GoTrue real**: el stack local usado es solo PostgreSQL; no se probó envío/recepción de emails, confirmación, recuperación ni refresh real de tokens. La lógica de sesión se validó con TypeScript/build y las pruebas de identidad/RLS/pruebas de escalamiento se hicieron con identidades simuladas en `auth.users` y claims `request.jwt.claims` (ver [VALIDATION.md](../VALIDATION.md)).
- **Sin MFA** ni SSO; recomendados para administradores antes de producción.
- **`enable_signup: true`** es de desarrollo local; en producción conviene desactivar auto-registro, configurar SMTP propio, plantillas de email y límites de tasa adecuados.
- **Sin caducidad de sesión por inactividad** configurada en la app (depende de `jwt_expiry` y de la configuración de Auth).
- **Sin cifrado/gestión de secretos de producción**: no hay proyecto remoto ni credenciales; `service_role` debe gestionarse en el proveedor y rotarse si se filtra.
- El build y la demo no requieren variables; `/app` sin configuración redirige de forma fail-closed a `/login?error=auth_not_configured` (ruta aún no implementada, por lo que hoy mostraría 404 tras el redirect).
