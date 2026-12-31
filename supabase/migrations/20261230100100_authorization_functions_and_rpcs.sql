-- ============================================================================
-- Hotel Requests · Ficha 03
-- 009 · Funciones de autorización y RPCs controladas de administración
--
-- Todas las funciones de autorización:
--   - Son SECURITY DEFINER para consultar membresías/roles sin recursión RLS.
--   - Fijan search_path = '' y califican todos los objetos.
--   - Obtienen la identidad exclusivamente de auth.uid().
--   - Exigen user_profiles.status = 'active' además de membresía/asignación
--     activa (revocaciones y usuarios desactivados pierden acceso).
--   - Devuelven boolean o filas acotadas; no exponen datos de otros tenants.
--
-- Las escrituras sobre membresías/roles NO se conceden a authenticated:
-- solo se realizan mediante RPC SECURITY DEFINER con comprobación de
-- autoridad del actor, bloqueo de autoasignación y auditoría.
--
-- `platform_owner` solo puede concederse/revocarse con las funciones
-- privilegiadas platform_assign_owner/platform_revoke_owner, cuya ejecución
-- queda reservada a service_role/postgres (nunca authenticated/anon).
-- ============================================================================

-- ---------------------------------------------------------------------------
-- Funciones base de identidad y autorización
-- ---------------------------------------------------------------------------

create or replace function public.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_profiles up
    where up.id = auth.uid()
      and up.status = 'active'
  );
$$;

comment on function public.is_active_user() is
  'True si auth.uid() corresponde a un user_profiles activo. Base de todas las comprobaciones.';

create or replace function public.is_platform_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.role_assignments ra
      where ra.user_id = auth.uid()
        and ra.role_key = 'platform_owner'
        and ra.scope_type = 'platform'
        and ra.organization_id is null
        and ra.property_id is null
        and ra.property_department_id is null
        and ra.revoked_at is null
    );
$$;

comment on function public.is_platform_owner() is
  'True si el usuario activo tiene una asignación global activa de platform_owner.';

create or replace function public.is_organization_member(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.organization_memberships om
      where om.organization_id = p_organization_id
        and om.user_id = auth.uid()
        and om.status = 'active'
    );
$$;

create or replace function public.has_organization_role(p_organization_id uuid, p_role_key text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.organization_memberships om
      where om.organization_id = p_organization_id
        and om.user_id = auth.uid()
        and om.status = 'active'
    )
    and exists (
      select 1
      from public.role_assignments ra
      where ra.user_id = auth.uid()
        and ra.role_key = p_role_key
        and ra.scope_type = 'organization'
        and ra.organization_id = p_organization_id
        and ra.revoked_at is null
    );
$$;

create or replace function public.is_property_member(p_property_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.property_memberships pm
      join public.organization_memberships om
        on om.organization_id = pm.organization_id
       and om.user_id = pm.user_id
       and om.status = 'active'
      where pm.property_id = p_property_id
        and pm.user_id = auth.uid()
        and pm.status = 'active'
    );
$$;

create or replace function public.has_property_role(p_property_id uuid, p_role_key text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.property_memberships pm
      where pm.property_id = p_property_id
        and pm.user_id = auth.uid()
        and pm.status = 'active'
    )
    and exists (
      select 1
      from public.role_assignments ra
      join public.properties p on p.id = ra.property_id
      join public.organization_memberships om
        on om.organization_id = p.organization_id
       and om.user_id = ra.user_id
       and om.status = 'active'
      where ra.user_id = auth.uid()
        and ra.role_key = p_role_key
        and ra.scope_type = 'property'
        and ra.property_id = p_property_id
        and ra.revoked_at is null
    );
$$;

create or replace function public.has_department_role(p_property_department_id uuid, p_role_key text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.role_assignments ra
      join public.property_departments pd on pd.id = ra.property_department_id
      join public.property_memberships pm
        on pm.property_id = pd.property_id
       and pm.user_id = ra.user_id
       and pm.status = 'active'
      join public.organization_memberships om
        on om.organization_id = pd.organization_id
       and om.user_id = ra.user_id
       and om.status = 'active'
      where ra.user_id = auth.uid()
        and ra.role_key = p_role_key
        and ra.scope_type = 'department'
        and ra.property_department_id = p_property_department_id
        and ra.revoked_at is null
    );
$$;

create or replace function public.can_access_department(p_property_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.property_departments pd
      where pd.id = p_property_department_id
        and (
          public.is_platform_owner()
          or public.has_organization_role(pd.organization_id, 'organization_admin')
          or public.has_property_role(pd.property_id, 'operations_admin')
          or public.has_property_role(pd.property_id, 'reception')
          or public.has_department_role(pd.id, 'department_admin')
          or public.has_department_role(pd.id, 'operator')
        )
    );
$$;

create or replace function public.can_manage_department(p_property_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.property_departments pd
      where pd.id = p_property_department_id
        and (
          public.is_platform_owner()
          or public.has_organization_role(pd.organization_id, 'organization_admin')
          or public.has_property_role(pd.property_id, 'operations_admin')
          or public.has_department_role(pd.id, 'department_admin')
        )
    );
$$;

create or replace function public.can_manage_department_operators(p_property_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.property_departments pd
      where pd.id = p_property_department_id
        and (
          public.is_platform_owner()
          or public.has_organization_role(pd.organization_id, 'organization_admin')
          or public.has_property_role(pd.property_id, 'operations_admin')
          or exists (
            select 1
            from public.role_assignments ra
            join public.property_memberships pm
              on pm.property_id = pd.property_id
             and pm.user_id = ra.user_id
             and pm.status = 'active'
            join public.organization_memberships om
              on om.organization_id = pd.organization_id
             and om.user_id = ra.user_id
             and om.status = 'active'
            where ra.user_id = auth.uid()
              and ra.role_key = 'department_admin'
              and ra.scope_type = 'department'
              and ra.property_department_id = pd.id
              and ra.revoked_at is null
              and ra.can_manage_operators
          )
        )
    );
$$;

create or replace function public.can_change_department_priority(p_property_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.property_departments pd
      where pd.id = p_property_department_id
        and (
          public.is_platform_owner()
          or public.has_organization_role(pd.organization_id, 'organization_admin')
          or public.has_property_role(pd.property_id, 'operations_admin')
          or public.has_department_role(pd.id, 'department_admin')
          or exists (
            select 1
            from public.role_assignments ra
            join public.property_memberships pm
              on pm.property_id = pd.property_id
             and pm.user_id = ra.user_id
             and pm.status = 'active'
            join public.organization_memberships om
              on om.organization_id = pd.organization_id
             and om.user_id = ra.user_id
             and om.status = 'active'
            where ra.user_id = auth.uid()
              and ra.role_key = 'operator'
              and ra.scope_type = 'department'
              and ra.property_department_id = pd.id
              and ra.revoked_at is null
              and ra.can_change_priority
          )
        )
    );
$$;

create or replace function public.can_manage_organization(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_platform_owner()
    or public.has_organization_role(p_organization_id, 'organization_admin');
$$;

create or replace function public.can_manage_property(p_property_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.properties p
      where p.id = p_property_id
        and (
          public.is_platform_owner()
          or public.has_organization_role(p.organization_id, 'organization_admin')
        )
    );
$$;

create or replace function public.can_manage_property_operations(p_property_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.properties p
      where p.id = p_property_id
        and (
          public.is_platform_owner()
          or public.has_organization_role(p.organization_id, 'organization_admin')
          or public.has_property_role(p.id, 'operations_admin')
        )
    );
$$;

create or replace function public.can_manage_property_employees(p_property_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.can_manage_property_operations(p_property_id);
$$;

create or replace function public.can_view_property(p_property_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and exists (
      select 1
      from public.properties p
      where p.id = p_property_id
        and (
          public.is_platform_owner()
          or public.has_organization_role(p.organization_id, 'organization_admin')
          or public.is_property_member(p.id)
        )
    );
$$;

create or replace function public.can_view_global_department(p_department_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and (
      public.is_platform_owner()
      or exists (
        select 1
        from public.role_assignments ra
        join public.organization_memberships om
          on om.organization_id = ra.organization_id
         and om.user_id = ra.user_id
         and om.status = 'active'
        where ra.user_id = auth.uid()
          and ra.role_key = 'organization_admin'
          and ra.scope_type = 'organization'
          and ra.revoked_at is null
      )
      or exists (
        select 1
        from public.role_assignments ra
        join public.property_memberships pm
          on pm.property_id = ra.property_id
         and pm.user_id = ra.user_id
         and pm.status = 'active'
        join public.organization_memberships om
          on om.organization_id = ra.organization_id
         and om.user_id = ra.user_id
         and om.status = 'active'
        where ra.user_id = auth.uid()
          and ra.role_key = 'operations_admin'
          and ra.scope_type = 'property'
          and ra.revoked_at is null
      )
      or exists (
        select 1
        from public.property_departments pd
        where pd.department_id = p_department_id
          and public.can_access_department(pd.id)
      )
    );
$$;

create or replace function public.can_access_catalog(
  p_organization_id uuid,
  p_property_id uuid,
  p_department_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and (
      public.is_platform_owner()
      or public.has_organization_role(p_organization_id, 'organization_admin')
      or exists (
        select 1
        from public.property_departments pd
        where pd.organization_id = p_organization_id
          and pd.department_id = p_department_id
          and (p_property_id is null or pd.property_id = p_property_id)
          and public.can_access_department(pd.id)
      )
    );
$$;

create or replace function public.can_manage_catalog(
  p_organization_id uuid,
  p_property_id uuid,
  p_department_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and (
      public.is_platform_owner()
      or public.has_organization_role(p_organization_id, 'organization_admin')
      or (
        p_property_id is not null
        and (
          public.has_property_role(p_property_id, 'operations_admin')
          or exists (
            select 1
            from public.property_departments pd
            where pd.organization_id = p_organization_id
              and pd.property_id = p_property_id
              and pd.department_id = p_department_id
              and public.can_manage_department(pd.id)
          )
        )
      )
    );
$$;

create or replace function public.can_access_catalog_row(p_catalog_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.catalogs c
    where c.id = p_catalog_id
      and public.can_access_catalog(c.organization_id, c.property_id, c.department_id)
  );
$$;

create or replace function public.can_manage_catalog_row(p_catalog_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.catalogs c
    where c.id = p_catalog_id
      and public.can_manage_catalog(c.organization_id, c.property_id, c.department_id)
  );
$$;

create or replace function public.can_access_article_row(p_article_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.articles a
    where a.id = p_article_id
      and public.can_access_catalog(a.organization_id, a.property_id, a.department_id)
  );
$$;

create or replace function public.can_manage_article_row(p_article_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.articles a
    where a.id = p_article_id
      and public.can_manage_catalog(a.organization_id, a.property_id, a.department_id)
  );
$$;

create or replace function public.can_view_user_profile(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and (
      p_user_id = auth.uid()
      or public.is_platform_owner()
      or exists (
        select 1
        from public.role_assignments ra
        join public.organization_memberships actor_om
          on actor_om.organization_id = ra.organization_id
         and actor_om.user_id = ra.user_id
         and actor_om.status = 'active'
        join public.organization_memberships target_om
          on target_om.organization_id = ra.organization_id
         and target_om.user_id = p_user_id
         and target_om.status = 'active'
        where ra.user_id = auth.uid()
          and ra.role_key = 'organization_admin'
          and ra.scope_type = 'organization'
          and ra.revoked_at is null
      )
      or exists (
        select 1
        from public.role_assignments ra
        join public.property_memberships actor_pm
          on actor_pm.property_id = ra.property_id
         and actor_pm.user_id = ra.user_id
         and actor_pm.status = 'active'
        join public.organization_memberships actor_om
          on actor_om.organization_id = ra.organization_id
         and actor_om.user_id = ra.user_id
         and actor_om.status = 'active'
        join public.property_memberships target_pm
          on target_pm.property_id = ra.property_id
         and target_pm.user_id = p_user_id
         and target_pm.status = 'active'
        where ra.user_id = auth.uid()
          and ra.role_key = 'operations_admin'
          and ra.scope_type = 'property'
          and ra.revoked_at is null
      )
      or exists (
        select 1
        from public.role_assignments actor_ra
        join public.property_memberships actor_pm
          on actor_pm.property_id = actor_ra.property_id
         and actor_pm.user_id = actor_ra.user_id
         and actor_pm.status = 'active'
        join public.organization_memberships actor_om
          on actor_om.organization_id = actor_ra.organization_id
         and actor_om.user_id = actor_ra.user_id
         and actor_om.status = 'active'
        join public.role_assignments target_ra
          on target_ra.property_department_id = actor_ra.property_department_id
         and target_ra.user_id = p_user_id
         and target_ra.role_key = 'operator'
         and target_ra.scope_type = 'department'
         and target_ra.revoked_at is null
        where actor_ra.user_id = auth.uid()
          and actor_ra.role_key = 'department_admin'
          and actor_ra.scope_type = 'department'
          and actor_ra.revoked_at is null
          and actor_ra.can_manage_operators
      )
    );
$$;

create or replace function public.can_view_role_assignment(p_assignment_id uuid)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r public.role_assignments%rowtype;
begin
  if not public.is_active_user() then
    return false;
  end if;

  select * into r
    from public.role_assignments ra
   where ra.id = p_assignment_id;

  if not found then
    return false;
  end if;

  if public.is_platform_owner() or r.user_id = auth.uid() then
    return true;
  end if;

  if r.scope_type = 'platform' then
    return false;
  end if;

  if public.has_organization_role(r.organization_id, 'organization_admin') then
    return true;
  end if;

  if r.scope_type in ('property', 'department')
     and r.property_id is not null
     and public.has_property_role(r.property_id, 'operations_admin') then
    return true;
  end if;

  if r.scope_type = 'department'
     and r.role_key = 'operator'
     and r.property_department_id is not null
     and public.can_manage_department_operators(r.property_department_id) then
    return true;
  end if;

  return false;
end;
$$;

create or replace function public.can_view_audit_log(
  p_organization_id uuid,
  p_property_id uuid,
  p_property_department_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_active_user()
    and (
      public.is_platform_owner()
      or (
        p_organization_id is not null
        and public.has_organization_role(p_organization_id, 'organization_admin')
      )
      or (
        p_property_id is not null
        and public.has_property_role(p_property_id, 'operations_admin')
      )
      or (
        p_property_department_id is not null
        and public.has_department_role(p_property_department_id, 'department_admin')
      )
    );
$$;

-- ---------------------------------------------------------------------------
-- RPC: assign_role
-- ---------------------------------------------------------------------------

create or replace function public.assign_role(
  p_user_id uuid,
  p_role_key text,
  p_organization_id uuid default null,
  p_property_id uuid default null,
  p_property_department_id uuid default null,
  p_can_manage_operators boolean default false,
  p_can_change_priority boolean default false,
  p_reason text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_reason text;
  v_property_org uuid;
  v_pd_org uuid;
  v_pd_property uuid;
  v_id uuid;
begin
  if v_actor is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user required';
  end if;

  if p_user_id is null or p_role_key is null then
    raise exception using errcode = '22023', message = 'user and role_key are required';
  end if;

  if p_user_id = v_actor then
    raise exception using errcode = '42501', message = 'self role assignment is not allowed';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  if p_can_manage_operators is null then
    p_can_manage_operators := false;
  end if;
  if p_can_change_priority is null then
    p_can_change_priority := false;
  end if;

  if p_role_key = 'platform_owner' then
    raise exception using
      errcode = '42501',
      message = 'platform_owner cannot be assigned through normal role administration';
  end if;

  if p_role_key not in (
    'organization_admin', 'operations_admin', 'reception',
    'department_admin', 'operator'
  ) then
    raise exception using errcode = '22023', message = 'invalid role_key';
  end if;

  if p_role_key = 'organization_admin' then
    if p_organization_id is null
       or p_property_id is not null
       or p_property_department_id is not null
       or p_can_manage_operators
       or p_can_change_priority then
      raise exception using errcode = '22023', message = 'invalid scope for organization_admin';
    end if;

    if not public.is_platform_owner() then
      raise exception using errcode = '42501', message = 'insufficient privileges to assign organization_admin';
    end if;

    if not exists (select 1 from public.organizations o where o.id = p_organization_id) then
      raise exception using errcode = '22023', message = 'organization not found';
    end if;

  elsif p_role_key in ('operations_admin', 'reception') then
    if p_organization_id is null
       or p_property_id is null
       or p_property_department_id is not null
       or p_can_manage_operators
       or p_can_change_priority then
      raise exception using errcode = '22023', message = 'invalid scope for property role';
    end if;

    select p.organization_id into v_property_org
      from public.properties p
     where p.id = p_property_id;

    if not found then
      raise exception using errcode = '22023', message = 'property not found';
    end if;

    if v_property_org <> p_organization_id then
      raise exception using errcode = '22023', message = 'property does not belong to organization';
    end if;

    if p_role_key = 'operations_admin' then
      if not (
        public.is_platform_owner()
        or public.has_organization_role(p_organization_id, 'organization_admin')
      ) then
        raise exception using errcode = '42501', message = 'insufficient privileges to assign operations_admin';
      end if;
    else
      if not (
        public.is_platform_owner()
        or public.has_organization_role(p_organization_id, 'organization_admin')
        or public.has_property_role(p_property_id, 'operations_admin')
      ) then
        raise exception using errcode = '42501', message = 'insufficient privileges to assign reception';
      end if;
    end if;

  elsif p_role_key in ('department_admin', 'operator') then
    if p_organization_id is null
       or p_property_id is null
       or p_property_department_id is null then
      raise exception using
        errcode = '22023',
        message = 'department roles require organization, property and property_department';
    end if;

    select pd.organization_id, pd.property_id
      into v_pd_org, v_pd_property
      from public.property_departments pd
     where pd.id = p_property_department_id;

    if not found then
      raise exception using errcode = '22023', message = 'property department not found';
    end if;

    if v_pd_org <> p_organization_id or v_pd_property <> p_property_id then
      raise exception using errcode = '22023', message = 'property department does not match organization/property';
    end if;

    if p_can_change_priority and p_role_key <> 'operator' then
      raise exception using errcode = '22023', message = 'can_change_priority only applies to operator';
    end if;

    if p_can_manage_operators and p_role_key <> 'department_admin' then
      raise exception using errcode = '22023', message = 'can_manage_operators only applies to department_admin';
    end if;

    if p_role_key = 'department_admin' then
      if not (
        public.is_platform_owner()
        or public.has_organization_role(p_organization_id, 'organization_admin')
        or public.has_property_role(p_property_id, 'operations_admin')
      ) then
        raise exception using errcode = '42501', message = 'insufficient privileges to assign department_admin';
      end if;
    else
      if not public.can_manage_department_operators(p_property_department_id) then
        raise exception using errcode = '42501', message = 'insufficient privileges to assign operator';
      end if;
    end if;
  end if;

  if not exists (
    select 1
    from public.user_profiles up
    where up.id = p_user_id
      and up.status = 'active'
  ) then
    raise exception using errcode = '22023', message = 'target user is not active';
  end if;

  if p_role_key = 'organization_admin' then
    if not exists (
      select 1
      from public.organization_memberships om
      where om.organization_id = p_organization_id
        and om.user_id = p_user_id
        and om.status = 'active'
    ) then
      raise exception using errcode = '22023', message = 'target user has no active organization membership';
    end if;
  else
    if not exists (
      select 1
      from public.property_memberships pm
      where pm.property_id = p_property_id
        and pm.user_id = p_user_id
        and pm.status = 'active'
    ) or not exists (
      select 1
      from public.organization_memberships om
      where om.organization_id = p_organization_id
        and om.user_id = p_user_id
        and om.status = 'active'
    ) then
      raise exception using errcode = '22023', message = 'target user has no active property membership';
    end if;
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  insert into public.role_assignments (
    user_id, role_key, scope_type,
    organization_id, property_id, property_department_id,
    can_manage_operators, can_change_priority, granted_by
  )
  values (
    p_user_id, p_role_key,
    case
      when p_role_key = 'organization_admin' then 'organization'
      when p_role_key in ('operations_admin', 'reception') then 'property'
      else 'department'
    end,
    p_organization_id, p_property_id, p_property_department_id,
    p_can_manage_operators, p_can_change_priority, v_actor
  )
  returning id into v_id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return v_id;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

comment on function public.assign_role(uuid, text, uuid, uuid, uuid, boolean, boolean, text) is
  'RPC controlada para asignar roles según autoridad del actor; bloquea platform_owner, autoasignación y ámbitos inválidos; audita.';

-- ---------------------------------------------------------------------------
-- RPC: revoke_role
-- ---------------------------------------------------------------------------

create or replace function public.revoke_role(
  p_assignment_id uuid,
  p_reason text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_reason text;
  r public.role_assignments%rowtype;
  v_allowed boolean := false;
begin
  if v_actor is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user required';
  end if;

  if p_assignment_id is null then
    raise exception using errcode = '22023', message = 'assignment id is required';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  select * into r
    from public.role_assignments ra
   where ra.id = p_assignment_id
   for update;

  if not found then
    raise exception using errcode = '42501', message = 'insufficient privileges';
  end if;

  if r.user_id = v_actor then
    raise exception using errcode = '42501', message = 'self role revocation is not allowed';
  end if;

  if r.role_key = 'platform_owner' then
    raise exception using errcode = '42501', message = 'platform_owner can only be revoked by privileged procedure';
  elsif r.role_key = 'organization_admin' then
    v_allowed := public.is_platform_owner();
  elsif r.role_key = 'operations_admin' then
    v_allowed := public.is_platform_owner()
      or public.has_organization_role(r.organization_id, 'organization_admin');
  elsif r.role_key in ('reception', 'department_admin') then
    v_allowed := public.is_platform_owner()
      or public.has_organization_role(r.organization_id, 'organization_admin')
      or public.has_property_role(r.property_id, 'operations_admin');
  elsif r.role_key = 'operator' then
    v_allowed := public.can_manage_department_operators(r.property_department_id);
  end if;

  if not v_allowed then
    raise exception using errcode = '42501', message = 'insufficient privileges to revoke role';
  end if;

  if r.revoked_at is not null then
    raise exception using errcode = '22023', message = 'role assignment is already revoked';
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  update public.role_assignments
     set revoked_at = now(),
         revoked_by = v_actor,
         revocation_reason = v_reason
   where id = r.id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

comment on function public.revoke_role(uuid, text) is
  'RPC controlada para revocar asignaciones según autoridad del actor; bloquea auto-revocación, platform_owner y audita.';

-- ---------------------------------------------------------------------------
-- RPC: list_role_assignments
-- ---------------------------------------------------------------------------

create or replace function public.list_role_assignments(
  p_user_id uuid default null,
  p_organization_id uuid default null,
  p_property_id uuid default null,
  p_property_department_id uuid default null,
  p_include_revoked boolean default false
)
returns table (
  id uuid,
  user_id uuid,
  role_key text,
  scope_type text,
  organization_id uuid,
  property_id uuid,
  property_department_id uuid,
  can_manage_operators boolean,
  can_change_priority boolean,
  granted_by uuid,
  created_at timestamptz,
  revoked_at timestamptz,
  revoked_by uuid,
  revocation_reason text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_include_revoked boolean := coalesce(p_include_revoked, false);
begin
  if v_actor is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user required';
  end if;

  return query
  select
    ra.id,
    ra.user_id,
    ra.role_key,
    ra.scope_type,
    ra.organization_id,
    ra.property_id,
    ra.property_department_id,
    ra.can_manage_operators,
    ra.can_change_priority,
    ra.granted_by,
    ra.created_at,
    ra.revoked_at,
    ra.revoked_by,
    ra.revocation_reason
  from public.role_assignments ra
  where (p_user_id is null or ra.user_id = p_user_id)
    and (p_organization_id is null or ra.organization_id = p_organization_id)
    and (p_property_id is null or ra.property_id = p_property_id)
    and (p_property_department_id is null or ra.property_department_id = p_property_department_id)
    and (v_include_revoked or ra.revoked_at is null)
    and (
      public.is_platform_owner()
      or ra.user_id = v_actor
      or (
        ra.scope_type <> 'platform'
        and ra.organization_id is not null
        and public.has_organization_role(ra.organization_id, 'organization_admin')
      )
      or (
        ra.scope_type in ('property', 'department')
        and ra.property_id is not null
        and public.has_property_role(ra.property_id, 'operations_admin')
      )
      or (
        ra.scope_type = 'department'
        and ra.role_key = 'operator'
        and ra.property_department_id is not null
        and public.can_manage_department_operators(ra.property_department_id)
      )
    )
  order by ra.created_at desc, ra.id;
end;
$$;

comment on function public.list_role_assignments(uuid, uuid, uuid, uuid, boolean) is
  'Lista asignaciones visibles para el actor según su autoridad; nunca incluye platform_owner salvo al propio platform_owner o al usuario afectado.';

-- ---------------------------------------------------------------------------
-- RPCs de membresías
-- ---------------------------------------------------------------------------

create or replace function public.grant_organization_membership(
  p_organization_id uuid,
  p_user_id uuid,
  p_reason text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_reason text;
  v_id uuid;
begin
  if v_actor is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user required';
  end if;

  if p_organization_id is null or p_user_id is null then
    raise exception using errcode = '22023', message = 'organization and user are required';
  end if;

  if p_user_id = v_actor then
    raise exception using errcode = '42501', message = 'self membership grant is not allowed';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  if not (
    public.is_platform_owner()
    or public.has_organization_role(p_organization_id, 'organization_admin')
  ) then
    raise exception using errcode = '42501', message = 'insufficient privileges to grant organization membership';
  end if;

  if not exists (select 1 from public.organizations o where o.id = p_organization_id) then
    raise exception using errcode = '22023', message = 'organization not found';
  end if;

  if not exists (
    select 1 from public.user_profiles up
    where up.id = p_user_id and up.status = 'active'
  ) then
    raise exception using errcode = '22023', message = 'target user is not active';
  end if;

  if exists (
    select 1 from public.organization_memberships om
    where om.organization_id = p_organization_id
      and om.user_id = p_user_id
      and om.status = 'active'
  ) then
    raise exception using errcode = '23505', message = 'user already has an active organization membership';
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  insert into public.organization_memberships (organization_id, user_id, status)
  values (p_organization_id, p_user_id, 'active')
  returning id into v_id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return v_id;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

create or replace function public.revoke_organization_membership(
  p_membership_id uuid,
  p_reason text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_reason text;
  r public.organization_memberships%rowtype;
begin
  if v_actor is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user required';
  end if;

  if p_membership_id is null then
    raise exception using errcode = '22023', message = 'membership id is required';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  select * into r
    from public.organization_memberships om
   where om.id = p_membership_id
   for update;

  if not found then
    raise exception using errcode = '42501', message = 'insufficient privileges';
  end if;

  if r.user_id = v_actor then
    raise exception using errcode = '42501', message = 'self membership revocation is not allowed';
  end if;

  if not (
    public.is_platform_owner()
    or public.has_organization_role(r.organization_id, 'organization_admin')
  ) then
    raise exception using errcode = '42501', message = 'insufficient privileges to revoke organization membership';
  end if;

  if r.status <> 'active' then
    raise exception using errcode = '22023', message = 'organization membership is already revoked';
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  update public.organization_memberships
     set status = 'revoked'
   where id = r.id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

create or replace function public.grant_property_membership(
  p_organization_id uuid,
  p_property_id uuid,
  p_user_id uuid,
  p_reason text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_reason text;
  v_property_org uuid;
  v_id uuid;
begin
  if v_actor is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user required';
  end if;

  if p_organization_id is null or p_property_id is null or p_user_id is null then
    raise exception using errcode = '22023', message = 'organization, property and user are required';
  end if;

  if p_user_id = v_actor then
    raise exception using errcode = '42501', message = 'self membership grant is not allowed';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  select p.organization_id into v_property_org
    from public.properties p
   where p.id = p_property_id;

  if not found then
    raise exception using errcode = '22023', message = 'property not found';
  end if;

  if v_property_org <> p_organization_id then
    raise exception using errcode = '22023', message = 'property does not belong to organization';
  end if;

  if not (
    public.is_platform_owner()
    or public.has_organization_role(p_organization_id, 'organization_admin')
    or public.has_property_role(p_property_id, 'operations_admin')
  ) then
    raise exception using errcode = '42501', message = 'insufficient privileges to grant property membership';
  end if;

  if not exists (
    select 1 from public.user_profiles up
    where up.id = p_user_id and up.status = 'active'
  ) then
    raise exception using errcode = '22023', message = 'target user is not active';
  end if;

  if not exists (
    select 1 from public.organization_memberships om
    where om.organization_id = p_organization_id
      and om.user_id = p_user_id
      and om.status = 'active'
  ) then
    raise exception using errcode = '22023', message = 'target user has no active organization membership';
  end if;

  if exists (
    select 1 from public.property_memberships pm
    where pm.property_id = p_property_id
      and pm.user_id = p_user_id
      and pm.status = 'active'
  ) then
    raise exception using errcode = '23505', message = 'user already has an active property membership';
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  insert into public.property_memberships (
    organization_id, property_id, user_id, status
  )
  values (p_organization_id, p_property_id, p_user_id, 'active')
  returning id into v_id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return v_id;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

create or replace function public.revoke_property_membership(
  p_membership_id uuid,
  p_reason text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_reason text;
  r public.property_memberships%rowtype;
begin
  if v_actor is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user required';
  end if;

  if p_membership_id is null then
    raise exception using errcode = '22023', message = 'membership id is required';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  select * into r
    from public.property_memberships pm
   where pm.id = p_membership_id
   for update;

  if not found then
    raise exception using errcode = '42501', message = 'insufficient privileges';
  end if;

  if r.user_id = v_actor then
    raise exception using errcode = '42501', message = 'self membership revocation is not allowed';
  end if;

  if not (
    public.is_platform_owner()
    or public.has_organization_role(r.organization_id, 'organization_admin')
    or public.has_property_role(r.property_id, 'operations_admin')
  ) then
    raise exception using errcode = '42501', message = 'insufficient privileges to revoke property membership';
  end if;

  if r.status <> 'active' then
    raise exception using errcode = '22023', message = 'property membership is already revoked';
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  update public.property_memberships
     set status = 'revoked'
   where id = r.id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

-- ---------------------------------------------------------------------------
-- RPC: set_user_status (solo platform_owner, auditado)
-- ---------------------------------------------------------------------------

create or replace function public.set_user_status(
  p_user_id uuid,
  p_status text,
  p_reason text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := auth.uid();
  v_reason text;
begin
  if v_actor is null or not public.is_active_user() then
    raise exception using errcode = '42501', message = 'active authenticated user required';
  end if;

  if not public.is_platform_owner() then
    raise exception using errcode = '42501', message = 'only platform owner can change user status';
  end if;

  if p_user_id is null or p_status is null then
    raise exception using errcode = '22023', message = 'user and status are required';
  end if;

  if p_user_id = v_actor then
    raise exception using errcode = '42501', message = 'platform owner cannot change own status';
  end if;

  if p_status not in ('active', 'disabled') then
    raise exception using errcode = '22023', message = 'invalid user status';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  if not exists (select 1 from public.user_profiles up where up.id = p_user_id) then
    raise exception using errcode = '22023', message = 'user profile not found';
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  update public.user_profiles
     set status = p_status
   where id = p_user_id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

comment on function public.set_user_status(uuid, text, text) is
  'Solo platform_owner: activa/desactiva un perfil; un perfil disabled pierde todo acceso por RLS/helpers; auditado.';

-- ---------------------------------------------------------------------------
-- Procedimientos privilegiados para platform_owner (solo service_role/postgres)
-- ---------------------------------------------------------------------------

create or replace function public.platform_assign_owner(
  p_user_id uuid,
  p_reason text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reason text;
  v_id uuid;
begin
  if auth.role() is not null and auth.role() not in ('service_role') then
    raise exception using errcode = '42501', message = 'privileged procedure only';
  end if;

  if p_user_id is null then
    raise exception using errcode = '22023', message = 'user is required';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  if not exists (
    select 1 from public.user_profiles up
    where up.id = p_user_id and up.status = 'active'
  ) then
    raise exception using errcode = '22023', message = 'target user is not active';
  end if;

  if exists (
    select 1 from public.role_assignments ra
    where ra.user_id = p_user_id
      and ra.role_key = 'platform_owner'
      and ra.scope_type = 'platform'
      and ra.revoked_at is null
  ) then
    raise exception using errcode = '23505', message = 'user is already an active platform owner';
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  insert into public.role_assignments (
    user_id, role_key, scope_type, granted_by
  )
  values (p_user_id, 'platform_owner', 'platform', null)
  returning id into v_id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return v_id;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

create or replace function public.platform_revoke_owner(
  p_assignment_id uuid,
  p_reason text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reason text;
  r public.role_assignments%rowtype;
  v_active_count integer;
begin
  if auth.role() is not null and auth.role() not in ('service_role') then
    raise exception using errcode = '42501', message = 'privileged procedure only';
  end if;

  if p_assignment_id is null then
    raise exception using errcode = '22023', message = 'assignment id is required';
  end if;

  v_reason := nullif(btrim(coalesce(p_reason, '')), '');
  if length(v_reason) > 500 then
    raise exception using errcode = '22023', message = 'reason is too long';
  end if;

  select * into r
    from public.role_assignments ra
   where ra.id = p_assignment_id
   for update;

  if not found
     or r.role_key <> 'platform_owner'
     or r.scope_type <> 'platform' then
    raise exception using errcode = '22023', message = 'platform owner assignment not found';
  end if;

  if r.revoked_at is not null then
    raise exception using errcode = '22023', message = 'platform owner assignment is already revoked';
  end if;

  select count(*)::integer into v_active_count
    from public.role_assignments ra
   where ra.role_key = 'platform_owner'
     and ra.scope_type = 'platform'
     and ra.revoked_at is null;

  if v_active_count <= 1 then
    raise exception using errcode = '23514', message = 'cannot revoke the last active platform owner';
  end if;

  perform pg_catalog.set_config('app.audit_reason', coalesce(v_reason, ''), true);

  update public.role_assignments
     set revoked_at = now(),
         revoked_by = null,
         revocation_reason = v_reason
   where id = r.id;

  perform pg_catalog.set_config('app.audit_reason', '', true);
  return;
exception when others then
  perform pg_catalog.set_config('app.audit_reason', '', true);
  raise;
end;
$$;

comment on function public.platform_assign_owner(uuid, text) is
  'Procedimiento privilegiado (service_role/postgres) para designar platform_owner; auditado; no disponible para authenticated/anon.';
comment on function public.platform_revoke_owner(uuid, text) is
  'Procedimiento privilegiado (service_role/postgres) para revocar platform_owner; impide revocar el último owner; auditado.';

-- ---------------------------------------------------------------------------
-- Privilegios de ejecución de funciones públicas
-- ---------------------------------------------------------------------------

revoke all on all functions in schema public from public, anon, authenticated;
grant execute on all functions in schema public to service_role;

-- Funciones de negocio de Ficha 02: ahora disponibles para staff autenticado
-- (la RLS de las tablas subyacentes sigue aplicando porque son SECURITY INVOKER).
grant execute on function public.resolve_property_by_slugs(text, text) to authenticated;
grant execute on function public.get_effective_setting(uuid, text) to authenticated;
grant execute on function public.resolve_property_catalog(uuid, text) to authenticated;

-- Helpers de autorización y RPCs controladas para authenticated
grant execute on function public.is_active_user() to authenticated;
grant execute on function public.is_platform_owner() to authenticated;
grant execute on function public.is_organization_member(uuid) to authenticated;
grant execute on function public.has_organization_role(uuid, text) to authenticated;
grant execute on function public.is_property_member(uuid) to authenticated;
grant execute on function public.has_property_role(uuid, text) to authenticated;
grant execute on function public.has_department_role(uuid, text) to authenticated;
grant execute on function public.can_access_department(uuid) to authenticated;
grant execute on function public.can_manage_department(uuid) to authenticated;
grant execute on function public.can_manage_department_operators(uuid) to authenticated;
grant execute on function public.can_change_department_priority(uuid) to authenticated;
grant execute on function public.can_manage_organization(uuid) to authenticated;
grant execute on function public.can_manage_property(uuid) to authenticated;
grant execute on function public.can_manage_property_operations(uuid) to authenticated;
grant execute on function public.can_manage_property_employees(uuid) to authenticated;
grant execute on function public.can_view_property(uuid) to authenticated;
grant execute on function public.can_view_global_department(uuid) to authenticated;
grant execute on function public.can_access_catalog(uuid, uuid, uuid) to authenticated;
grant execute on function public.can_manage_catalog(uuid, uuid, uuid) to authenticated;
grant execute on function public.can_access_catalog_row(uuid) to authenticated;
grant execute on function public.can_manage_catalog_row(uuid) to authenticated;
grant execute on function public.can_access_article_row(uuid) to authenticated;
grant execute on function public.can_manage_article_row(uuid) to authenticated;
grant execute on function public.can_view_user_profile(uuid) to authenticated;
grant execute on function public.can_view_role_assignment(uuid) to authenticated;
grant execute on function public.can_view_audit_log(uuid, uuid, uuid) to authenticated;

grant execute on function public.assign_role(uuid, text, uuid, uuid, uuid, boolean, boolean, text) to authenticated;
grant execute on function public.revoke_role(uuid, text) to authenticated;
grant execute on function public.list_role_assignments(uuid, uuid, uuid, uuid, boolean) to authenticated;
grant execute on function public.grant_organization_membership(uuid, uuid, text) to authenticated;
grant execute on function public.revoke_organization_membership(uuid, text) to authenticated;
grant execute on function public.grant_property_membership(uuid, uuid, uuid, text) to authenticated;
grant execute on function public.revoke_property_membership(uuid, text) to authenticated;
grant execute on function public.set_user_status(uuid, text, text) to authenticated;

-- platform_assign_owner/platform_revoke_owner NO se conceden a authenticated/anon:
-- quedan solo para service_role/postgres (propietario) por el revoke/grant anterior.
