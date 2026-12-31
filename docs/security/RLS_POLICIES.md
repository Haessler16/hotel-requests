# Políticas RLS, funciones de autorización y privilegios — Ficha 03

Este documento describe la seguridad efectiva de PostgreSQL/Supabase para **Hotel Requests** tras la Ficha 03. La autoridad final de cada lectura/escritura es la base de datos: **RLS + `GRANT` + RPCs `SECURITY DEFINER` auditadas**. El proxy, los helpers de capability y la navegación del frontend son solo UX y nunca sustituyen estas reglas.

> **Estado**: 17 tablas en `public` con RLS habilitada, **54 políticas** explícitas solo para `authenticated`, **0 políticas** para `anon`/`PUBLIC`, sin `USING (true)` ni `WITH CHECK (true)`. Migraciones: `20261230100000_security_model_and_audit.sql`, `20261230100100_authorization_functions_and_rpcs.sql` y `20261230100200_rls_policies_and_grants.sql`. Todo es local; no hay proyecto remoto ni producción tocada.

## 1. Principios aplicados

1. **Identidad desde `auth.uid()`**: ninguna función de autorización acepta un `user_id` del cliente para decidir acceso. Los parámetros de ámbito (`organization_id`, `property_id`, `property_department_id`) solo se usan para localizar la fila y comprobar la autoridad real del actor.
2. **Perfil activo obligatorio**: todas las funciones parten de `is_active_user()` (`user_profiles.status = 'active'`). Un perfil `disabled` pierde acceso aunque conserve membresías/asignaciones activas.
3. **Membresías y asignaciones activas**: las comprobaciones exigen `organization_memberships.status = 'active'`, `property_memberships.status = 'active'` y `role_assignments.revoked_at IS NULL`, además de `property_departments`/propiedades coherentes.
4. **Sin recursión RLS**: las funciones de autorización son `SECURITY DEFINER`, propiedad de `postgres`, con `search_path = ''` y todos los objetos calificados; consultan membresías/roles sin quedar sujetas a las políticas de esas tablas. Las funciones de trigger de auditoría/cascada también son `SECURITY DEFINER` con `search_path = ''`.
5. **Mínimo privilegio**: `authenticated` solo tiene DML donde hay políticas; membresías, asignaciones y auditoría son **solo lectura** para `authenticated` y se escriben exclusivamente vía RPCs auditadas. `user_profiles` no permite `INSERT`/`DELETE` a `authenticated`; el alta es por trigger de Auth y las actualizaciones tienen trigger de protección.
6. **Denegación total a `anon`/`PUBLIC`**: sin `USAGE` en `public`, sin privilegios de tablas/vistas/secuencias/funciones internas y sin políticas. No hay acceso público a organizaciones, propiedades, habitaciones, perfiles ni tablas internas (preparación de huéspedes sin exposición de datos internos).
7. **`service_role` solo servidor**: conserva acceso administrativo (y bypass RLS de Supabase) para operaciones de confianza/bootstrap; nunca se expone en el navegador ni en variables `NEXT_PUBLIC_*`.

## 2. Funciones de autorización

Todas son `SECURITY DEFINER`, `STABLE`, `search_path = ''`, en `public`, ejecutables por `authenticated` (y `service_role`); `anon`/`PUBLIC` no tienen `EXECUTE`. Devuelven boolean o filas acotadas; no filtran datos de otros tenants.

| Función | Semántica resumida |
| --- | --- |
| `is_active_user()` | `auth.uid()` existe en `user_profiles` con `status = 'active'`. Base de todas las comprobaciones. |
| `is_platform_owner()` | Usuario activo con `role_assignments` activa `role_key = 'platform_owner'`, `scope_type = 'platform'`, todos los ámbitos de tenant `NULL`. |
| `is_organization_member(org)` | Activo y con `organization_memberships` activa en la organización. |
| `has_organization_role(org, role)` | Activo, miembro activo de la org y asignación activa de ese rol con alcance `organization` en la org. |
| `is_property_member(property)` | Activo, con membresía activa de la propiedad y membresía activa de la organización de esa propiedad. |
| `has_property_role(property, role)` | Activo, con membresía activa de la propiedad y asignación activa de ese rol con alcance `property` en la propiedad (y membresía de organización activa). |
| `has_department_role(property_department, role)` | Activo, con membresía activa de propiedad y organización y asignación activa de ese rol en ese `property_department`. |
| `can_access_department(pd)` | Activo y `platform_owner`, `organization_admin` de la org, `operations_admin` o `reception` de la propiedad, o `department_admin`/`operator` asignado a ese `pd`. |
| `can_manage_department(pd)` | Activo y `platform_owner`, `organization_admin` de la org, `operations_admin` de la propiedad o `department_admin` asignado a ese `pd`. (`operator` y `reception` no). |
| `can_manage_department_operators(pd)` | Activo y `platform_owner`, `organization_admin`, `operations_admin`, o `department_admin` de ese `pd` con `can_manage_operators = true`. |
| `can_change_department_priority(pd)` | Activo y `platform_owner`, `organization_admin`, `operations_admin`, `department_admin` del `pd`, o `operator` del `pd` con `can_change_priority = true`. |
| `can_manage_organization(org)` | `platform_owner` o `organization_admin` de la org. |
| `can_manage_property(property)` | Activo y `platform_owner` u `organization_admin` de la org de la propiedad. |
| `can_manage_property_operations(property)` | Activo y `platform_owner`, `organization_admin` de la org u `operations_admin` de la propiedad. |
| `can_manage_property_employees(property)` | Alias de `can_manage_property_operations(property)`. |
| `can_view_property(property)` | Activo y `platform_owner`, `organization_admin` de la org o cualquier miembro activo de la propiedad. |
| `can_view_global_department(department_id)` | Activo y `platform_owner`, `organization_admin`, `operations_admin` activo, o acceso a algún `property_department` de ese departamento global vía `can_access_department`. |
| `can_access_catalog(org, property, department)` | Activo y `platform_owner`/`organization_admin`, o existe `property_department` accesible de esa org/departamento (y propiedad si el catálogo/artículo es local) con `can_access_department`. |
| `can_manage_catalog(org, property, department)` | Activo y `platform_owner`/`organization_admin`, o (`property_id` no nulo y `operations_admin` de la propiedad o `can_manage_department` sobre el `property_department` correspondiente). Los catálogos/artículos compartidos (`property_id IS NULL`) solo los gestionan `platform_owner`/`organization_admin`. |
| `can_access_catalog_row(catalog)` / `can_manage_catalog_row(catalog)` | Resuelven la fila `catalogs` y aplican `can_access_catalog`/`can_manage_catalog`. |
| `can_access_article_row(article)` / `can_manage_article_row(article)` | Resuelven la fila `articles` y aplican `can_access_catalog`/`can_manage_catalog`. |
| `can_view_user_profile(user_id)` | Activo y: propio usuario, `platform_owner`, `organization_admin` con target miembro activo de su org, `operations_admin` con target miembro activo de su propiedad, o `department_admin` con `can_manage_operators` sobre un `operator` activo de su departamento. |
| `can_view_role_assignment(assignment_id)` | Activo y: `platform_owner`, propio usuario, `organization_admin` para asignaciones no-platform de su org, `operations_admin` para asignaciones de propiedad/departamento de su propiedad, o `department_admin` con `can_manage_operators` para `operator` de su departamento. `platform_owner` ajeno nunca es visible. |
| `can_view_audit_log(org, property, pd)` | Activo y `platform_owner`, u `organization_admin` si hay `org`, `operations_admin` si hay `property`, o `department_admin` si hay `pd`. |

`app.write_audit_log(...)` es interna (`SECURITY DEFINER`), con `EXECUTE` revocado de `PUBLIC`/`anon`/`authenticated` y concedido solo a `service_role`; se invoca desde triggers `SECURITY DEFINER`.

## 3. Privilegios de tabla y vistas

Tras `revoke all` para `public`/`anon`, los privilegios de `authenticated` son:

| Objeto | SELECT | INSERT | UPDATE | DELETE |
| --- | --- | --- | --- | --- |
| `organizations`, `properties`, `setting_definitions`, `organization_settings`, `property_settings`, `departments`, `property_departments`, `floors`, `rooms`, `catalogs`, `articles`, `catalog_articles` | Sí (RLS) | Sí (RLS) | Sí (RLS) | Sí (RLS) |
| `user_profiles` | Sí (RLS) | No | Sí (RLS; trigger protege identidad/status) | No |
| `organization_memberships`, `property_memberships`, `role_assignments`, `security_audit_log` | Sí (RLS) | No | No | No |
| Vistas `property_effective_config`, `property_effective_settings`, `property_departments_effective` | Sí (`security_invoker = true`, RLS de tablas base) | — | — | — |

- `authenticated` tiene `USAGE` en `public` y en `app` (para triggers); `anon` no tiene `USAGE` en `public`, `app` ni permisos sobre objetos.
- La única secuencia de `public` es `security_audit_log_id_seq` (columna identity de la auditoría): `USAGE`/`SELECT`/`UPDATE` solo para `postgres` y `service_role`; `authenticated`/`anon`/`PUBLIC` sin privilegios.
- `security_audit_log` solo tiene `SELECT` para `service_role` además de la lectura filtrada de `authenticated`; no hay DML para nadie (append-only por trigger).
- Las funciones de negocio de Ficha 02 (`resolve_property_by_slugs`, `get_effective_setting`, `resolve_property_catalog`) son `SECURITY INVOKER` y ahora tienen `EXECUTE` para `authenticated` (la RLS de las tablas subyacentes sigue aplicando).
- `platform_assign_owner` y `platform_revoke_owner` **no** se conceden a `authenticated`/`anon`; solo `service_role`/`postgres`.
- Las funciones de `app` no son ejecutables por `PUBLIC`/`anon`; las de trigger `SECURITY DEFINER` internas quedan bajo control del propietario.

## 4. Políticas RLS (54)

Todas las políticas son `TO authenticated`. No hay políticas para `anon` ni `PUBLIC`. No existe ninguna política `FOR ALL`: cada operación tiene su propia política.

### 4.1 Tablas de negocio

| Tabla | Comando | Política | Condición |
| --- | --- | --- | --- |
| `organizations` | SELECT | `organizations_select_authorized` | `is_platform_owner() OR is_organization_member(id)` |
| | INSERT | `organizations_insert_platform_owner` | `WITH CHECK is_platform_owner()` |
| | UPDATE | `organizations_update_authorized` | `USING/WITH CHECK is_platform_owner() OR has_organization_role(id, 'organization_admin')` (trigger restringe `status`/`slug`/`id` a `platform_owner`) |
| | DELETE | `organizations_delete_platform_owner` | `USING is_platform_owner()` |
| `properties` | SELECT | `properties_select_authorized` | `is_platform_owner() OR has_organization_role(organization_id, 'organization_admin') OR is_property_member(id)` |
| | INSERT | `properties_insert_organization_managers` | `WITH CHECK is_platform_owner() OR has_organization_role(organization_id, 'organization_admin')` |
| | UPDATE | `properties_update_organization_managers` | `USING/WITH CHECK is_platform_owner() OR has_organization_role(organization_id, 'organization_admin')` |
| | DELETE | `properties_delete_organization_managers` | `USING is_platform_owner() OR has_organization_role(organization_id, 'organization_admin')` |
| `setting_definitions` | SELECT | `setting_definitions_select_active_users` | `is_active_user()` |
| | INSERT | `setting_definitions_insert_platform_owner` | `WITH CHECK is_platform_owner()` |
| | UPDATE | `setting_definitions_update_platform_owner` | `USING/WITH CHECK is_platform_owner()` |
| | DELETE | `setting_definitions_delete_platform_owner` | `USING is_platform_owner()` |
| `organization_settings` | SELECT | `organization_settings_select_organization` | `is_platform_owner() OR is_organization_member(organization_id)` |
| | INSERT | `organization_settings_insert_managers` | `WITH CHECK is_platform_owner() OR has_organization_role(organization_id, 'organization_admin')` |
| | UPDATE | `organization_settings_update_managers` | `USING/WITH CHECK is_platform_owner() OR has_organization_role(organization_id, 'organization_admin')` |
| | DELETE | `organization_settings_delete_managers` | `USING is_platform_owner() OR has_organization_role(organization_id, 'organization_admin')` |
| `property_settings` | SELECT | `property_settings_select_property` | `can_view_property(property_id)` |
| | INSERT | `property_settings_insert_operations` | `WITH CHECK can_manage_property_operations(property_id)` |
| | UPDATE | `property_settings_update_operations` | `USING/WITH CHECK can_manage_property_operations(property_id)` |
| | DELETE | `property_settings_delete_operations` | `USING can_manage_property_operations(property_id)` |
| `departments` | SELECT | `departments_select_authorized` | `can_view_global_department(id)` |
| | INSERT | `departments_insert_platform_owner` | `WITH CHECK is_platform_owner()` |
| | UPDATE | `departments_update_platform_owner` | `USING/WITH CHECK is_platform_owner()` |
| | DELETE | `departments_delete_platform_owner` | `USING is_platform_owner()` |
| `property_departments` | SELECT | `property_departments_select_accessible` | `can_access_department(id)` |
| | INSERT | `property_departments_insert_operations` | `WITH CHECK can_manage_property_operations(property_id)` |
| | UPDATE | `property_departments_update_authorized` | `USING/WITH CHECK can_manage_property_operations(property_id) OR can_manage_department(id)` (trigger impide a `department_admin` cambiar `is_enabled`) |
| | DELETE | `property_departments_delete_operations` | `USING can_manage_property_operations(property_id)` |
| `floors` | SELECT | `floors_select_property` | `can_view_property(property_id)` |
| | INSERT | `floors_insert_operations` | `WITH CHECK can_manage_property_operations(property_id)` |
| | UPDATE | `floors_update_operations` | `USING/WITH CHECK can_manage_property_operations(property_id)` |
| | DELETE | `floors_delete_operations` | `USING can_manage_property_operations(property_id)` |
| `rooms` | SELECT | `rooms_select_property` | `can_view_property(property_id)` |
| | INSERT | `rooms_insert_operations` | `WITH CHECK can_manage_property_operations(property_id)` |
| | UPDATE | `rooms_update_operations` | `USING/WITH CHECK can_manage_property_operations(property_id)` |
| | DELETE | `rooms_delete_operations` | `USING can_manage_property_operations(property_id)` |
| `catalogs` | SELECT | `catalogs_select_accessible` | `can_access_catalog(organization_id, property_id, department_id)` |
| | INSERT | `catalogs_insert_authorized` | `WITH CHECK can_manage_catalog(organization_id, property_id, department_id)` |
| | UPDATE | `catalogs_update_authorized` | `USING/WITH CHECK can_manage_catalog(organization_id, property_id, department_id)` |
| | DELETE | `catalogs_delete_authorized` | `USING can_manage_catalog(organization_id, property_id, department_id)` |
| `articles` | SELECT | `articles_select_accessible` | `can_access_catalog(organization_id, property_id, department_id)` |
| | INSERT | `articles_insert_authorized` | `WITH CHECK can_manage_catalog(organization_id, property_id, department_id)` |
| | UPDATE | `articles_update_authorized` | `USING/WITH CHECK can_manage_catalog(organization_id, property_id, department_id)` |
| | DELETE | `articles_delete_authorized` | `USING can_manage_catalog(organization_id, property_id, department_id)` |
| `catalog_articles` | SELECT | `catalog_articles_select_accessible` | `can_access_catalog_row(catalog_id) AND can_access_article_row(article_id)` |
| | INSERT | `catalog_articles_insert_authorized` | `WITH CHECK can_manage_catalog_row(catalog_id) AND can_access_article_row(article_id)` |
| | UPDATE | `catalog_articles_update_authorized` | `USING/WITH CHECK can_manage_catalog_row(catalog_id) AND can_access_article_row(article_id)` |
| | DELETE | `catalog_articles_delete_authorized` | `USING can_manage_catalog_row(catalog_id) AND can_access_article_row(article_id)` |

> Nota: para `catalog_articles` la comprobación de gestión es sobre el catálogo (`can_manage_catalog_row`) y la de acceso sobre el artículo (`can_access_article_row`); los triggers de coherencia de Ficha 02 siguen validando que catálogo y artículo pertenezcan a la misma organización/departamento y ámbito.

### 4.2 Tablas de seguridad

| Tabla | Comando | Política | Condición |
| --- | --- | --- | --- |
| `user_profiles` | SELECT | `user_profiles_select_scoped` | `can_view_user_profile(id)` |
| | UPDATE | `user_profiles_update_self_or_platform` | `USING/WITH CHECK is_active_user() AND (id = auth.uid() OR is_platform_owner())`; trigger `trg_user_profiles_enforce_rules` bloquea cambio de `id`/`created_at`/`status` no privilegiado y `DELETE`; `UPDATE` de `status` por `platform_owner`/`service_role` se audita |
| `organization_memberships` | SELECT | `organization_memberships_select_scoped` | `is_active_user() AND (is_platform_owner() OR user_id = auth.uid() OR has_organization_role(organization_id, 'organization_admin'))` |
| `property_memberships` | SELECT | `property_memberships_select_scoped` | `is_active_user() AND (is_platform_owner() OR user_id = auth.uid() OR has_organization_role(organization_id, 'organization_admin') OR has_property_role(property_id, 'operations_admin'))` |
| `role_assignments` | SELECT | `role_assignments_select_scoped` | `can_view_role_assignment(id)` |
| `security_audit_log` | SELECT | `security_audit_log_select_scoped` | `can_view_audit_log(organization_id, property_id, property_department_id)` |

**Escrituras de seguridad**: `organization_memberships`, `property_memberships`, `role_assignments` y `security_audit_log` **no** tienen políticas ni `GRANT` de `INSERT`/`UPDATE`/`DELETE` para `authenticated`; las escrituras ocurren dentro de RPCs `SECURITY DEFINER` (`assign_role`, `revoke_role`, `grant_*_membership`, `revoke_*_membership`, `set_user_status`) y triggers internos. Un `UPDATE`/`INSERT` directo de `authenticated` falla por falta de privilegio o por RLS (ver pruebas 07/08).

## 5. Aislamiento y casos límite verificados

- **Organización**: un miembro/admin de la organización A no ve ni modifica organizaciones, propiedades, habitaciones, departamentos, perfiles, membresías, roles, catálogos ni auditoría de B. Solo `platform_owner` tiene lectura/gestión global.
- **Propiedad**: un empleado/`operations_admin` de A1 no ve A2 (misma organización) ni B; `organization_admin` ve todas las propiedades de su organización, no de otra. `properties_insert` de un `organization_admin` de A con `organization_id` de B falla (RLS/trigger de coherencia).
- **Departamento**: `operator` y `department_admin` de Governança solo ven su `property_department`, el departamento global asociado, catálogos/artículos accesibles y auditoría de su ámbito; no ven Manutenção ni Serviço de Quarto. `reception` y `operations_admin` ven los 3 departamentos de su propiedad. `department_admin` de Serviço de Quarto no puede administrar Governança.
- **Múltiples asignaciones**: un usuario con `operator` en dos departamentos conserva acceso a ambos tras revocar una asignación; si se revoca una membresía de propiedad/organización, las asignaciones correspondientes se revocan en cascada y el acceso cesa. Un usuario puede tener roles en dos propiedades/organizaciones simultáneamente.
- **Escalamiento**: `operator` no puede asignarse `department_admin` (autoasignación y autoridad); `department_admin` (aun con `can_manage_operators`) no asigna `operations_admin`; `operations_admin` no asigna `organization_admin`; `organization_admin` no asigna `organization_admin`; ninguna RPC normal asigna `platform_owner`. `authenticated` no puede escribir directamente `role_assignments`/membresías; un usuario no puede cambiar su `status` ni sus asignaciones.
- **Usuario desactivado**: `is_active_user()` falso → 0 filas visibles, helpers falsos, RPCs rechazadas (`42501`), perfil propio oculto; frontend/proxy cierra sesión/redirige.
- **Revocaciones**: membresía revocada deja de otorgar acceso inmediatamente (y cascada); usuario sin rol sigue viendo solo su perfil/membresías propias si está activo, pero no datos operativos.
- **`anon`**: sin `USAGE` en `public`, sin `SELECT`/`INSERT`/`UPDATE`/`DELETE` en tablas/vistas y sin `EXECUTE` en helpers; las pruebas 06/08 verifican 0 acceso.

## 6. Cómo añadir políticas o funciones en el futuro

1. Nueva migración con timestamp posterior; **no** editar migraciones ya aplicadas en entornos compartidos (hoy todas son locales, ver [MIGRATIONS.md](../database/MIGRATIONS.md)).
2. Para cada tabla nueva: `ENABLE ROW LEVEL SECURITY`, `GRANT` explícito a `authenticated` solo por operación necesaria (los defaults de `postgres` en `public` están revocados para `anon`/`authenticated`), y políticas `SELECT`/`INSERT`/`UPDATE`/`DELETE` separadas con `USING` y `WITH CHECK`; sin `USING (true)`.
3. Si la política consulta otra tabla multi-tenant, usar helper `SECURITY DEFINER` con `search_path = ''` (no subconsultas directas que provoquen recursión); incluir `is_active_user()` y membresías activas.
4. No conceder `EXECUTE` a `anon` para funciones internas; revisar `proacl` de funciones `app` (PostgreSQL conserva `PUBLIC` por defecto en funciones nuevas salvo revocación explícita).
5. Actualizar pruebas pgTAP de aislamiento/escalamiento y [VALIDATION.md](../VALIDATION.md).

## 7. Verificación

- `supabase/tests/database/04_rls_and_privileges.sql`: introspección de 17 tablas con RLS, 54 políticas, 0 políticas `anon`/`PUBLIC`, 0 `USING(true)`, privilegios y `SECURITY INVOKER`/`security_invoker`.
- `supabase/tests/database/06_security_model_and_privileges.sql`: modelo, restricciones, triggers, auditoría append-only, privilegios, `SECURITY DEFINER` con `search_path`, ausencia de tablas de guest/stays.
- `supabase/tests/database/07_rbac_rpcs_escalation_and_disabled.sql`: RPCs, escalamiento, desactivación, revocaciones, auditoría.
- `supabase/tests/database/08_rls_tenant_isolation.sql`: aislamiento real con `set local role authenticated` y claims `request.jwt.claims`, incluidas escrituras permitidas/denegadas y `anon`.
- Resultado de la última ejecución completa: **8 archivos, 593 pruebas, PASS**; `supabase db lint --schema app,public --fail-on warning` → “No schema errors found” (sin analizar `extensions`, donde viven las funciones de pgTAP). Ver [VALIDATION.md](../VALIDATION.md).
