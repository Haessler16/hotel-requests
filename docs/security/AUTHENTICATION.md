# Autenticación de staff — Ficha 03 + panel F05

Implementación de autenticación de **personal (staff)** con **Supabase Auth + email/contraseña** y sesiones en cookies gestionadas con `@supabase/ssr`. La autorización efectiva (qué puede leer o hacer cada usuario) **no** depende de esta capa: vive en PostgreSQL mediante [RLS y funciones de autorización](RLS_POLICIES.md) y [RBAC](ROLES_AND_PERMISSIONS.md).

> **Estado tras Ficha 05**: la Ficha 03 entregó la configuración local de Auth, las utilidades tipadas de sesión/registro/recuperación/cierre, clientes de navegador y servidor, hook de sesión y la protección del prefijo privado `/app` con `src/proxy.ts`. La Ficha 05 conecta la **UI real**: `/login` (email + contraseña con `signInWithPassword`), `/app` (resumen de staff) y `/app/catalogs` (panel de catálogos) contra el stack local completo de Supabase (Auth/PostgREST/Storage), con usuarios demo en `supabase/seed.sql`. La demo `/demo/*` (F01/F04) sigue aislada y no importa nada de Supabase. No hay proyecto remoto ni producción tocada, y **no hay autenticación de huéspedes**. Siguen sin UI registro, confirmación, recuperación/cambio de contraseña y administración de usuarios/roles.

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

- El stack mínimo de base de datos (`supabase start -x gotrue,...`) **no arranca GoTrue/Mailpit**; para usar `/login` y el panel hay que levantar el stack completo con `supabase start` (API/Auth/PostgREST/Storage en `http://127.0.0.1:54321`). La configuración de Auth de `supabase/config.jsonc` se aplica en ese arranque.
- Las plantillas de email y el SMTP de producción no se configuraron (no hay credenciales ni proveedor). Deben definirse antes de un entorno real.
- `site_url` y `additional_redirect_urls` son de desarrollo; en producción deben apuntar solo al dominio real de la app.

## 2. Variables de entorno

La app **no necesita variables** para la demo (`/`, `/demo/*`) ni para `pnpm build`: la demo no importa Supabase. Las utilidades de Supabase leen la configuración de forma **perezosa** (`getSupabasePublicConfig()`), por lo que sin variables `/`, `/demo/*` y el build funcionan igual. En cambio, **`/login`, `/app` y `/app/catalogs` sí leen estas variables públicas en tiempo de ejecución** (cliente de navegador/servidor y `src/proxy.ts`).

| Variable | Ámbito | Uso |
| --- | --- | --- |
| `NEXT_PUBLIC_SUPABASE_URL` | Pública (cliente/servidor) | URL del stack/proyecto Supabase (`http://127.0.0.1:54321` en local) |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | Pública (cliente/servidor) | Clave `anon`/publishable; su seguridad depende de RLS, no de ocultarla |
| `SUPABASE_SERVICE_ROLE_KEY` | **Solo servidor/operaciones** | **Nunca** en navegador, `NEXT_PUBLIC_*`, repositorio ni logs; la app no la usa |

Controles implementados en `src/lib/auth/config.ts`:

- Si falta URL o key, devuelve `null`: el proxy redirige con `error=auth_not_configured` y las utilidades devuelven errores controlados (`unconfigured`/`not_configured`).
- Solo acepta URLs `http:`/`https:` válidas.
- **Rechaza** una key cuyo JWT tenga `role: "service_role"` (función `isForbiddenSupabaseKey`), evitando exponerla por error en variables públicas.
- Para el panel F05 en local, las variables se colocan en un **`.env.local` no versionado** (ignorado por `.gitignore`), nunca en el repositorio. `.env.example` documenta las variables públicas, el bucket `catalog-images`, los usuarios demo (solo local) y la advertencia sobre `service_role`.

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
| `src/lib/auth/use-staff-session.ts` | Hook cliente `useStaffSession()` para el panel `/app`: carga contexto, `refresh()` y `signOut(scope)`; no se importa en la demo ni en providers globales |
| `src/app/login/page.tsx` + `src/components/staff/login-form.tsx` | **F05**: página y formulario de login de staff (email + contraseña, `signInWithPassword`, errores i18n, `next` saneado, selector de idioma, cuentas demo solo con `NODE_ENV === "development"`) |
| `src/app/app/layout.tsx`, `page.tsx`, `catalogs/page.tsx` + `src/components/staff/staff-app-shell.tsx`, `staff-overview.tsx` | **F05**: shell del panel, resumen de staff (perfil, roles, propiedades y departamentos autorizados) y acceso a catálogos |
| `src/components/catalogs/*` + `src/modules/catalogs/admin-*` | **F05**: panel `/app/catalogs` y capa de administración (lecturas por resolvers admin, escrituras por RLS/RPCs, imágenes por Storage) |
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
- Las redirecciones copian las cookies de sesión refrescadas/eliminadas por `@supabase/ssr`, añaden `Cache-Control: private, no-store` y conservan `next` solo si es una ruta interna `/app…` (se descartan URL absolutas, `//`, barras invertidas y caracteres de control). Verificado en E2E F05: `/app/catalogs` sin sesión redirige a `/login?error=auth_required&next=%2Fapp%2Fcatalogs`; tras login, `next` se respeta solo si es interno.
- **La protección de rutas no es autorización de negocio**: el proxy solo valida autenticación y perfil activo. La autorización de negocio (por org/propiedad/departamento y rol) se evalúa en PostgreSQL (RLS/RPCs/Storage) y el panel de catálogos solo oculta acciones como UX. Un usuario autenticado que fuerce una RPC o REST fuera de su ámbito recibe error `42501`/0 filas (verificado E2E `f05-permissions`).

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

## 6. UI de login y panel de staff (Ficha 05)

### `/login`

- `src/app/login/page.tsx` (Server Component que lee `searchParams`) renderiza `src/components/staff/login-form.tsx` (cliente) con selector de idioma y vuelta al inicio público.
- Formulario email + contraseña (`input type="email"` / `type="password"`, `autoComplete` adecuados); envía con `signInStaff(supabase, { email, password })` (validación Zod de email/contraseña y `signInWithPassword`).
- **Éxito**: `sanitizeStaffNextPath(searchParams.get("next"))` decide el destino; solo se aceptan rutas internas `/app...` (por defecto `/app`). Cualquier URL externa, `//`, barra invertida o esquema raro se descarta.
- **Errores**: mapeo con `mapAuthError`/claves i18n `login.error.*` (`auth_required`, `auth_not_configured`, `account_disabled`, `auth_unavailable`, `invalid_credentials`, `email_not_confirmed`, `rate_limited`, etc.). Los mensajes de Supabase no se muestran en crudo.
- **Cuentas demo**: la lista de usuarios del seed (`gestor@`, `operacoes@`, `governanca@`, `manutencao@`, `roomservice@`, `operador@hotel-requests.local`, contraseña `HotelRequests#2026`) se renderiza **solo si `process.env.NODE_ENV === "development"`**. El build de producción (`next start`) no la incluye; la captura `26-login-desktop.png` muestra solo el formulario por ese motivo.
- El login no crea cuentas ni roles: los usuarios demo ya existen en `auth.users` + `user_profiles` + membresías/roles por el seed local; un usuario sin membresía/rol puede iniciar sesión pero no verá datos (RLS) y el panel mostrará estado sin acceso.

### `/app` y `/app/catalogs`

- `src/app/app/layout.tsx` + `src/components/staff/staff-app-shell.tsx` envuelven el panel con la sesión de staff, cabecera, selector de idioma y cierre de sesión (`signOutStaff`), sin `DemoShell` ni providers mock.
- `/app` (`staff-overview.tsx`) muestra perfil, membresías/roles activos, propiedades accesibles y departamentos autorizados (consultas RLS de `src/lib/data/security-queries.ts`), y enlaza a `/app/catalogs` si el usuario tiene capability de catálogos (con modo solo lectura para `operator`/`reception`).
- `/app/catalogs` (`catalog-admin-workspace.tsx`) usa `src/modules/catalogs/admin-repository.ts` (resolvers admin, RLS/RPCs, Storage). La UI oculta acciones de escritura según capabilities/rol, pero **la autorización real es PostgreSQL/Storage**: las tablas nuevas F05 tienen RLS y las escrituras heredadas pasan por RPCs `SECURITY DEFINER`; las imágenes se suben solo si `can_manage_catalog_image_path` acepta la ruta.
- El panel usa el idioma activo del proveedor i18n (`pt-BR` por defecto, `es`, `en`); los textos de contenido vienen de los mapas `*_translations` con fallback `locale → pt-BR → base`.

### Pruebas E2E F05

- Con el stack local completo y un build de producción (`next start`), el harness temporal verificó: redirección no autenticada a `/login?error=auth_required&next=%2Fapp%2Fcatalogs`, login real (GoTrue) con usuarios del seed, logout y re-protección de `/app`, resumen `/app`, permisos por rol/departamento (`operador` solo lectura en su departamento; `department_admin` acotado; `organization_admin` plantilla org), rechazo `403` de RPCs/REST fuera de ámbito, rechazo/aprobación de subida a Storage y saneado de `next`. Detalle en [VALIDATION.md](../VALIDATION.md#ficha-05--catálogos-servicios-menús-y-panel-de-administración).

## 7. Preparación de huéspedes (sin autenticación todavía)

- `enable_anonymous_sign_ins: false`; `anon` no tiene privilegios ni políticas sobre tablas/vistas/funciones internas (ver [RLS_POLICIES.md](RLS_POLICIES.md)); solo puede leer objetos del bucket público `catalog-images` por la política `catalog_images_select_public`.
- No se crearon tablas de estancias, códigos de acceso, check-in/check-out, solicitudes ni notificaciones (Ficha 06+).
- El diseño futuro debe mantener **separación absoluta** staff/huésped: identidad anónima o ligera de huésped, asociación a una estancia concreta, solicitudes acotadas a esa estancia y revocación al hacer checkout; nunca acceso a `rooms`, `organizations`, `properties`, perfiles internos ni tablas de administración.
- Cualquier política futura para huéspedes debe ser explícita para `anon`/identidad de estancia y no reutilizar los helpers de staff.

## 8. Limitaciones y pruebas

- **UI de autenticación parcial**: existen `/login`, `/app` y `/app/catalogs` con login/logout; **no** hay UI de registro, confirmación de email, recuperación ni cambio de contraseña, ni administración de usuarios/roles en `/app` (las utilidades de F03 para esos flujos están implementadas y tipadas, pero sin pantalla).
- **Usuarios demo solo locales**: el seed F05 crea usuarios Auth con contraseña conocida (`HotelRequests#2026`) para el stack local; nunca deben usarse en un entorno compartido. En producción las cuentas se aprovisionan por procedimiento administrativo (bootstrap de `platform_owner`, RPCs de membresía/rol) y se desaconseja el auto-registro.
- **E2E con GoTrue real solo para login/logout**: el harness temporal F05 validó login con `signInWithPassword` y logout contra Auth local; **no** se probó envío/recepción de emails, confirmación, recuperación, cambio de contraseña ni refresh real de tokens de larga duración. Las pruebas de RLS/RBAC de pgTAP usan identidades simuladas en `auth.users` y claims `request.jwt.claims` (ver [VALIDATION.md](../VALIDATION.md)).
- **Sin MFA** ni SSO; recomendados para administradores antes de producción.
- **`enable_signup: true`** es de desarrollo local; en producción conviene desactivar auto-registro, configurar SMTP propio, plantillas de email y límites de tasa adecuados.
- **Sin caducidad de sesión por inactividad** configurada en la app (depende de `jwt_expiry` y de la configuración de Auth).
- **Sin cifrado/gestión de secretos de producción**: no hay proyecto remoto ni credenciales; `service_role` debe gestionarse en el proveedor y rotarse si se filtra. Nunca se usa en la app; el harness E2E temporal lo usó solo para limpiar objetos de Storage de prueba.
- El build y la demo no requieren variables; `/app` sin configuración redirige de forma fail-closed a `/login?error=auth_not_configured` y `/login` muestra el error correspondiente (ambas rutas ya existen desde F05).
