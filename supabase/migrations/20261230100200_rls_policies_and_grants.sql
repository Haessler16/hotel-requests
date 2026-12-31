-- ============================================================================
-- Hotel Requests · Ficha 03
-- 010 · Políticas RLS y privilegios explícitos
--
-- - RLS habilitado en las 17 tablas de public (12 de Ficha 02 + 5 de Ficha 03).
-- - Políticas SELECT/INSERT/UPDATE/DELETE separadas por tabla y rol efectivo;
--   ninguna política usa USING (true) / WITH CHECK (true).
-- - authenticated solo recibe los privilegios de tabla necesarios; las
--   escrituras de membresías/roles/auditoría no tienen policy de escritura:
--   se realizan exclusivamente mediante RPCs SECURITY DEFINER auditadas.
-- - anon/PUBLIC quedan sin acceso a esquema, tablas, vistas ni funciones de
--   negocio; no hay políticas para anon (preparación de huéspedes sin acceso
--   público a datos internos).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- Privilegios de esquema y tablas
-- ---------------------------------------------------------------------------

revoke all on schema public from public, anon;
grant usage on schema public to authenticated, service_role;

revoke all on all tables in schema public from public, anon;
revoke all on all sequences in schema public from public, anon;

-- Tablas de negocio existentes y nuevas con operaciones concedidas solo donde
-- existe política específica. RLS sigue siendo la autoridad final.
grant select, insert, update, delete on public.organizations to authenticated;
grant select, insert, update, delete on public.properties to authenticated;
grant select, insert, update, delete on public.setting_definitions to authenticated;
grant select, insert, update, delete on public.organization_settings to authenticated;
grant select, insert, update, delete on public.property_settings to authenticated;
grant select, insert, update, delete on public.departments to authenticated;
grant select, insert, update, delete on public.property_departments to authenticated;
grant select, insert, update, delete on public.floors to authenticated;
grant select, insert, update, delete on public.rooms to authenticated;
grant select, insert, update, delete on public.catalogs to authenticated;
grant select, insert, update, delete on public.articles to authenticated;
grant select, insert, update, delete on public.catalog_articles to authenticated;

-- Perfiles: el usuario actualiza su propio perfil (campos no privilegiados por
-- trigger); no hay INSERT/DELETE para authenticated (alta vía Auth trigger).
grant select, update on public.user_profiles to authenticated;

-- Membresías, asignaciones y auditoría: solo lectura filtrada por RLS.
-- Las escrituras solo ocurren dentro de funciones SECURITY DEFINER auditadas.
grant select on public.organization_memberships to authenticated;
grant select on public.property_memberships to authenticated;
grant select on public.role_assignments to authenticated;
grant select on public.security_audit_log to authenticated;

-- Vistas SECURITY INVOKER: la RLS de las tablas subyacentes se aplica al lector.
grant select on public.property_effective_config to authenticated;
grant select on public.property_effective_settings to authenticated;
grant select on public.property_departments_effective to authenticated;

-- ---------------------------------------------------------------------------
-- organizations
-- ---------------------------------------------------------------------------

create policy organizations_select_authorized
  on public.organizations for select to authenticated
  using (
    public.is_platform_owner()
    or public.is_organization_member(id)
  );

create policy organizations_insert_platform_owner
  on public.organizations for insert to authenticated
  with check (public.is_platform_owner());

create policy organizations_update_authorized
  on public.organizations for update to authenticated
  using (
    public.is_platform_owner()
    or public.has_organization_role(id, 'organization_admin')
  )
  with check (
    public.is_platform_owner()
    or public.has_organization_role(id, 'organization_admin')
  );

create policy organizations_delete_platform_owner
  on public.organizations for delete to authenticated
  using (public.is_platform_owner());

-- ---------------------------------------------------------------------------
-- properties
-- ---------------------------------------------------------------------------

create policy properties_select_authorized
  on public.properties for select to authenticated
  using (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
    or public.is_property_member(id)
  );

create policy properties_insert_organization_managers
  on public.properties for insert to authenticated
  with check (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
  );

create policy properties_update_organization_managers
  on public.properties for update to authenticated
  using (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
  )
  with check (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
  );

create policy properties_delete_organization_managers
  on public.properties for delete to authenticated
  using (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
  );

-- ---------------------------------------------------------------------------
-- setting_definitions
-- ---------------------------------------------------------------------------

create policy setting_definitions_select_active_users
  on public.setting_definitions for select to authenticated
  using (public.is_active_user());

create policy setting_definitions_insert_platform_owner
  on public.setting_definitions for insert to authenticated
  with check (public.is_platform_owner());

create policy setting_definitions_update_platform_owner
  on public.setting_definitions for update to authenticated
  using (public.is_platform_owner())
  with check (public.is_platform_owner());

create policy setting_definitions_delete_platform_owner
  on public.setting_definitions for delete to authenticated
  using (public.is_platform_owner());

-- ---------------------------------------------------------------------------
-- organization_settings
-- ---------------------------------------------------------------------------

create policy organization_settings_select_organization
  on public.organization_settings for select to authenticated
  using (
    public.is_platform_owner()
    or public.is_organization_member(organization_id)
  );

create policy organization_settings_insert_managers
  on public.organization_settings for insert to authenticated
  with check (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
  );

create policy organization_settings_update_managers
  on public.organization_settings for update to authenticated
  using (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
  )
  with check (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
  );

create policy organization_settings_delete_managers
  on public.organization_settings for delete to authenticated
  using (
    public.is_platform_owner()
    or public.has_organization_role(organization_id, 'organization_admin')
  );

-- ---------------------------------------------------------------------------
-- property_settings
-- ---------------------------------------------------------------------------

create policy property_settings_select_property
  on public.property_settings for select to authenticated
  using (public.can_view_property(property_id));

create policy property_settings_insert_operations
  on public.property_settings for insert to authenticated
  with check (public.can_manage_property_operations(property_id));

create policy property_settings_update_operations
  on public.property_settings for update to authenticated
  using (public.can_manage_property_operations(property_id))
  with check (public.can_manage_property_operations(property_id));

create policy property_settings_delete_operations
  on public.property_settings for delete to authenticated
  using (public.can_manage_property_operations(property_id));

-- ---------------------------------------------------------------------------
-- departments (catálogo global)
-- ---------------------------------------------------------------------------

create policy departments_select_authorized
  on public.departments for select to authenticated
  using (public.can_view_global_department(id));

create policy departments_insert_platform_owner
  on public.departments for insert to authenticated
  with check (public.is_platform_owner());

create policy departments_update_platform_owner
  on public.departments for update to authenticated
  using (public.is_platform_owner())
  with check (public.is_platform_owner());

create policy departments_delete_platform_owner
  on public.departments for delete to authenticated
  using (public.is_platform_owner());

-- ---------------------------------------------------------------------------
-- property_departments
-- ---------------------------------------------------------------------------

create policy property_departments_select_accessible
  on public.property_departments for select to authenticated
  using (public.can_access_department(id));

create policy property_departments_insert_operations
  on public.property_departments for insert to authenticated
  with check (public.can_manage_property_operations(property_id));

create policy property_departments_update_authorized
  on public.property_departments for update to authenticated
  using (
    public.can_manage_property_operations(property_id)
    or public.can_manage_department(id)
  )
  with check (
    public.can_manage_property_operations(property_id)
    or public.can_manage_department(id)
  );

create policy property_departments_delete_operations
  on public.property_departments for delete to authenticated
  using (public.can_manage_property_operations(property_id));

-- ---------------------------------------------------------------------------
-- floors
-- ---------------------------------------------------------------------------

create policy floors_select_property
  on public.floors for select to authenticated
  using (public.can_view_property(property_id));

create policy floors_insert_operations
  on public.floors for insert to authenticated
  with check (public.can_manage_property_operations(property_id));

create policy floors_update_operations
  on public.floors for update to authenticated
  using (public.can_manage_property_operations(property_id))
  with check (public.can_manage_property_operations(property_id));

create policy floors_delete_operations
  on public.floors for delete to authenticated
  using (public.can_manage_property_operations(property_id));

-- ---------------------------------------------------------------------------
-- rooms
-- ---------------------------------------------------------------------------

create policy rooms_select_property
  on public.rooms for select to authenticated
  using (public.can_view_property(property_id));

create policy rooms_insert_operations
  on public.rooms for insert to authenticated
  with check (public.can_manage_property_operations(property_id));

create policy rooms_update_operations
  on public.rooms for update to authenticated
  using (public.can_manage_property_operations(property_id))
  with check (public.can_manage_property_operations(property_id));

create policy rooms_delete_operations
  on public.rooms for delete to authenticated
  using (public.can_manage_property_operations(property_id));

-- ---------------------------------------------------------------------------
-- catalogs
-- ---------------------------------------------------------------------------

create policy catalogs_select_accessible
  on public.catalogs for select to authenticated
  using (public.can_access_catalog(organization_id, property_id, department_id));

create policy catalogs_insert_authorized
  on public.catalogs for insert to authenticated
  with check (public.can_manage_catalog(organization_id, property_id, department_id));

create policy catalogs_update_authorized
  on public.catalogs for update to authenticated
  using (public.can_manage_catalog(organization_id, property_id, department_id))
  with check (public.can_manage_catalog(organization_id, property_id, department_id));

create policy catalogs_delete_authorized
  on public.catalogs for delete to authenticated
  using (public.can_manage_catalog(organization_id, property_id, department_id));

-- ---------------------------------------------------------------------------
-- articles
-- ---------------------------------------------------------------------------

create policy articles_select_accessible
  on public.articles for select to authenticated
  using (public.can_access_catalog(organization_id, property_id, department_id));

create policy articles_insert_authorized
  on public.articles for insert to authenticated
  with check (public.can_manage_catalog(organization_id, property_id, department_id));

create policy articles_update_authorized
  on public.articles for update to authenticated
  using (public.can_manage_catalog(organization_id, property_id, department_id))
  with check (public.can_manage_catalog(organization_id, property_id, department_id));

create policy articles_delete_authorized
  on public.articles for delete to authenticated
  using (public.can_manage_catalog(organization_id, property_id, department_id));

-- ---------------------------------------------------------------------------
-- catalog_articles
-- ---------------------------------------------------------------------------

create policy catalog_articles_select_accessible
  on public.catalog_articles for select to authenticated
  using (
    public.can_access_catalog_row(catalog_id)
    and public.can_access_article_row(article_id)
  );

create policy catalog_articles_insert_authorized
  on public.catalog_articles for insert to authenticated
  with check (
    public.can_manage_catalog_row(catalog_id)
    and public.can_access_article_row(article_id)
  );

create policy catalog_articles_update_authorized
  on public.catalog_articles for update to authenticated
  using (
    public.can_manage_catalog_row(catalog_id)
    and public.can_access_article_row(article_id)
  )
  with check (
    public.can_manage_catalog_row(catalog_id)
    and public.can_access_article_row(article_id)
  );

create policy catalog_articles_delete_authorized
  on public.catalog_articles for delete to authenticated
  using (
    public.can_manage_catalog_row(catalog_id)
    and public.can_access_article_row(article_id)
  );

-- ---------------------------------------------------------------------------
-- user_profiles
-- ---------------------------------------------------------------------------

create policy user_profiles_select_scoped
  on public.user_profiles for select to authenticated
  using (public.can_view_user_profile(id));

create policy user_profiles_update_self_or_platform
  on public.user_profiles for update to authenticated
  using (
    public.is_active_user()
    and (id = auth.uid() or public.is_platform_owner())
  )
  with check (
    public.is_active_user()
    and (id = auth.uid() or public.is_platform_owner())
  );

-- ---------------------------------------------------------------------------
-- organization_memberships (solo SELECT; escrituras por RPC)
-- ---------------------------------------------------------------------------

create policy organization_memberships_select_scoped
  on public.organization_memberships for select to authenticated
  using (
    public.is_active_user()
    and (
      public.is_platform_owner()
      or user_id = auth.uid()
      or public.has_organization_role(organization_id, 'organization_admin')
    )
  );

-- ---------------------------------------------------------------------------
-- property_memberships (solo SELECT; escrituras por RPC)
-- ---------------------------------------------------------------------------

create policy property_memberships_select_scoped
  on public.property_memberships for select to authenticated
  using (
    public.is_active_user()
    and (
      public.is_platform_owner()
      or user_id = auth.uid()
      or public.has_organization_role(organization_id, 'organization_admin')
      or public.has_property_role(property_id, 'operations_admin')
    )
  );

-- ---------------------------------------------------------------------------
-- role_assignments (solo SELECT; escrituras por RPC)
-- ---------------------------------------------------------------------------

create policy role_assignments_select_scoped
  on public.role_assignments for select to authenticated
  using (public.can_view_role_assignment(id));

-- ---------------------------------------------------------------------------
-- security_audit_log (solo SELECT; append-only)
-- ---------------------------------------------------------------------------

create policy security_audit_log_select_scoped
  on public.security_audit_log for select to authenticated
  using (
    public.can_view_audit_log(organization_id, property_id, property_department_id)
  );

-- ---------------------------------------------------------------------------
-- Comentarios de estado
-- ---------------------------------------------------------------------------

comment on table public.organizations is
  'Tenant raíz del SaaS: cadena hotelera u hotel independiente. RLS activa (Ficha 03): acceso por platform_owner o membresía activa.';
comment on table public.properties is
  'Hotel físico de una organización. RLS activa: platform_owner, organization_admin de su organización o property_members activos.';

-- Reforzar que las tablas nuevas tampoco expongan privilegios a anon/PUBLIC.
revoke all on all tables in schema public from public, anon;
revoke all on all sequences in schema public from public, anon;
revoke all on all functions in schema public from public, anon;
-- Las funciones de app (triggers internos) no deben ser ejecutables por
-- PUBLIC/anon. PostgreSQL conserva EXECUTE para PUBLIC en funciones nuevas
-- pese a los default privileges, por lo que se revoca explícitamente.
revoke all on all functions in schema app from public, anon;
grant usage on schema public to authenticated, service_role;
