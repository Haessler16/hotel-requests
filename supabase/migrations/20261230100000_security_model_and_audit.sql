-- ============================================================================
-- Hotel Requests · Ficha 03
-- 008 · Modelo relacional de identidades, membresías, roles y auditoría
--
-- Decisiones principales:
--   - `user_profiles` se vincula 1:1 con `auth.users.id` y nunca guarda
--     contraseñas, tokens ni credenciales. Un trigger sobre auth.users crea el
--     perfil automáticamente (también se backfillean usuarios existentes).
--   - Membresías y asignaciones son relacionales, con alcance explícito y
--     múltiples filas por usuario. No hay JSONB de permisos ni rol único.
--   - Los roles y alcances se restringen con CHECK + FKs compuestas; las
--     asignaciones revocadas se conservan como historial y no se borran.
--   - `role_assignments.can_manage_operators` (solo department_admin) y
--     `role_assignments.can_change_priority` (solo operator) modelan permisos
--     explícitos adicionales sin blob JSONB.
--   - `security_audit_log` es append-only para todos los roles (trigger);
--     guarda solo datos acotados del cambio, nunca secretos.
--   - Las funciones de trigger privilegiadas (auditoría/cascadas) son
--     SECURITY DEFINER con search_path = '' y pertenecen a postgres; se
--     ejecutan dentro de RPCs controladas o triggers, no desde la API.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- Objetivo de FK compuesta para roles departamentales
-- ---------------------------------------------------------------------------

alter table public.property_departments
  add constraint uq_property_departments_id_property_organization
  unique (id, property_id, organization_id);

-- ---------------------------------------------------------------------------
-- user_profiles
-- ---------------------------------------------------------------------------

create table public.user_profiles (
  id uuid primary key references auth.users (id) on delete restrict on update restrict,
  display_name text not null,
  avatar_url text,
  locale text not null default 'pt-BR',
  status text not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint user_profiles_display_name_not_blank
    check (length(btrim(display_name)) between 1 and 160),
  constraint user_profiles_avatar_url_size
    check (avatar_url is null or (length(avatar_url) <= 500 and length(btrim(avatar_url)) >= 1)),
  constraint user_profiles_locale_format
    check (locale ~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'),
  constraint user_profiles_status_check
    check (status in ('active', 'disabled'))
);

comment on table public.user_profiles is
  'Perfil de staff vinculado a auth.users. Sin contraseñas, tokens ni credenciales.';
comment on column public.user_profiles.status is
  'active | disabled. Un perfil disabled pierde acceso aunque conserve membresías/asignaciones.';

-- ---------------------------------------------------------------------------
-- organization_memberships
-- ---------------------------------------------------------------------------

create table public.organization_memberships (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  user_id uuid not null,
  status text not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_organization_memberships_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_organization_memberships_user
    foreign key (user_id) references public.user_profiles (id)
    on update restrict on delete restrict,
  constraint organization_memberships_status_check
    check (status in ('active', 'revoked'))
);

comment on table public.organization_memberships is
  'Membresía de un usuario en una organización. Una activa por usuario+organización; revocar conserva historial.';

create unique index uq_organization_memberships_active_user_org
  on public.organization_memberships (organization_id, user_id)
  where status = 'active';
create index idx_organization_memberships_user_id
  on public.organization_memberships (user_id);
create index idx_organization_memberships_organization_id
  on public.organization_memberships (organization_id);

-- ---------------------------------------------------------------------------
-- property_memberships
-- ---------------------------------------------------------------------------

create table public.property_memberships (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid not null,
  user_id uuid not null,
  status text not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_property_memberships_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_property_memberships_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_property_memberships_user
    foreign key (user_id) references public.user_profiles (id)
    on update restrict on delete restrict,
  constraint property_memberships_status_check
    check (status in ('active', 'revoked'))
);

comment on table public.property_memberships is
  'Membresía de un usuario en una propiedad; la FK compuesta valida propiedad↔organización.';

create unique index uq_property_memberships_active_user_property
  on public.property_memberships (property_id, user_id)
  where status = 'active';
create index idx_property_memberships_user_id
  on public.property_memberships (user_id);
create index idx_property_memberships_organization_id
  on public.property_memberships (organization_id);
create index idx_property_memberships_property_id
  on public.property_memberships (property_id);

-- ---------------------------------------------------------------------------
-- role_assignments
-- ---------------------------------------------------------------------------

create table public.role_assignments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  role_key text not null,
  scope_type text not null,
  organization_id uuid,
  property_id uuid,
  property_department_id uuid,
  can_manage_operators boolean not null default false,
  can_change_priority boolean not null default false,
  granted_by uuid,
  created_at timestamptz not null default now(),
  revoked_at timestamptz,
  revoked_by uuid,
  revocation_reason text,

  constraint fk_role_assignments_user
    foreign key (user_id) references public.user_profiles (id)
    on update restrict on delete restrict,
  constraint fk_role_assignments_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_role_assignments_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_role_assignments_department_tenant
    foreign key (property_department_id, property_id, organization_id)
    references public.property_departments (id, property_id, organization_id)
    on update restrict on delete restrict,
  constraint fk_role_assignments_granted_by
    foreign key (granted_by) references public.user_profiles (id)
    on update restrict on delete restrict,
  constraint fk_role_assignments_revoked_by
    foreign key (revoked_by) references public.user_profiles (id)
    on update restrict on delete restrict,

  constraint role_assignments_role_key_check
    check (role_key in (
      'platform_owner', 'organization_admin', 'operations_admin',
      'reception', 'department_admin', 'operator'
    )),
  constraint role_assignments_scope_type_check
    check (scope_type in ('platform', 'organization', 'property', 'department')),

  -- Cada rol solo admite su alcance exacto, sin combinaciones ambiguas.
  constraint role_assignments_scope_shape_check
    check (
      (
        role_key = 'platform_owner'
        and scope_type = 'platform'
        and organization_id is null
        and property_id is null
        and property_department_id is null
        and not can_manage_operators
        and not can_change_priority
      )
      or (
        role_key = 'organization_admin'
        and scope_type = 'organization'
        and organization_id is not null
        and property_id is null
        and property_department_id is null
        and not can_manage_operators
        and not can_change_priority
      )
      or (
        role_key in ('operations_admin', 'reception')
        and scope_type = 'property'
        and organization_id is not null
        and property_id is not null
        and property_department_id is null
        and not can_manage_operators
        and not can_change_priority
      )
      or (
        role_key in ('department_admin', 'operator')
        and scope_type = 'department'
        and organization_id is not null
        and property_id is not null
        and property_department_id is not null
      )
    ),

  constraint role_assignments_explicit_permissions_check
    check (
      (can_manage_operators = false or role_key = 'department_admin')
      and (can_change_priority = false or role_key = 'operator')
    ),

  constraint role_assignments_no_self_grant
    check (granted_by is null or granted_by <> user_id),
  constraint role_assignments_revoked_shape
    check (
      (revoked_at is null and revoked_by is null and revocation_reason is null)
      or revoked_at is not null
    ),
  constraint role_assignments_revoked_after_created
    check (revoked_at is null or revoked_at >= created_at),
  constraint role_assignments_revocation_reason_size
    check (revocation_reason is null or length(revocation_reason) <= 500)
);

comment on table public.role_assignments is
  'Asignaciones RBAC con alcance exacto (platform|organization|property|department). Revocación lógica auditada; nunca DELETE.';
comment on column public.role_assignments.can_manage_operators is
  'Solo department_admin: autorización explícita para asignar/revocar operators de su departamento.';
comment on column public.role_assignments.can_change_priority is
  'Solo operator: autorización explícita para modificar prioridad de solicitudes de su departamento.';

create unique index uq_role_assignments_active_platform
  on public.role_assignments (user_id, role_key)
  where revoked_at is null and scope_type = 'platform';
create unique index uq_role_assignments_active_organization
  on public.role_assignments (user_id, role_key, organization_id)
  where revoked_at is null and scope_type = 'organization';
create unique index uq_role_assignments_active_property
  on public.role_assignments (user_id, role_key, property_id)
  where revoked_at is null and scope_type = 'property';
create unique index uq_role_assignments_active_department
  on public.role_assignments (user_id, role_key, property_department_id)
  where revoked_at is null and scope_type = 'department';

create index idx_role_assignments_user_id on public.role_assignments (user_id);
create index idx_role_assignments_role_key on public.role_assignments (role_key);
create index idx_role_assignments_organization_id on public.role_assignments (organization_id);
create index idx_role_assignments_property_id on public.role_assignments (property_id);
create index idx_role_assignments_property_department_id
  on public.role_assignments (property_department_id);
create index idx_role_assignments_active_user
  on public.role_assignments (user_id)
  where revoked_at is null;

-- ---------------------------------------------------------------------------
-- security_audit_log
-- ---------------------------------------------------------------------------

create table public.security_audit_log (
  id bigint generated always as identity primary key,
  occurred_at timestamptz not null default now(),
  event_type text not null,
  resource_type text not null,
  resource_id uuid,
  actor_user_id uuid,
  actor_role text not null default 'system',
  target_user_id uuid,
  organization_id uuid,
  property_id uuid,
  property_department_id uuid,
  old_data jsonb not null default '{}'::jsonb,
  new_data jsonb not null default '{}'::jsonb,
  reason text,

  constraint security_audit_log_event_type_not_blank
    check (length(btrim(event_type)) between 1 and 80),
  constraint security_audit_log_resource_type_not_blank
    check (length(btrim(resource_type)) between 1 and 80),
  constraint security_audit_log_actor_role_not_blank
    check (length(btrim(actor_role)) between 1 and 60),
  constraint security_audit_log_reason_size
    check (reason is null or length(reason) <= 500),
  constraint security_audit_log_old_data_object
    check (jsonb_typeof(old_data) = 'object' and octet_length(old_data::text) <= 8192),
  constraint security_audit_log_new_data_object
    check (jsonb_typeof(new_data) = 'object' and octet_length(new_data::text) <= 8192)
);

comment on table public.security_audit_log is
  'Auditoría append-only de cambios sensibles (roles, membresías, desactivación). Sin secretos ni credenciales.';
comment on column public.security_audit_log.actor_role is
  'Rol efectivo del actor según el JWT (authenticated, service_role) o system en tareas privilegiadas directas.';

create index idx_security_audit_log_occurred_at
  on public.security_audit_log (occurred_at desc);
create index idx_security_audit_log_actor_user_id
  on public.security_audit_log (actor_user_id);
create index idx_security_audit_log_target_user_id
  on public.security_audit_log (target_user_id);
create index idx_security_audit_log_organization_id
  on public.security_audit_log (organization_id);
create index idx_security_audit_log_property_id
  on public.security_audit_log (property_id);
create index idx_security_audit_log_property_department_id
  on public.security_audit_log (property_department_id);

-- ---------------------------------------------------------------------------
-- RLS habilitado desde ya en las 5 tablas nuevas (políticas en migración 010)
-- ---------------------------------------------------------------------------

alter table public.user_profiles enable row level security;
alter table public.organization_memberships enable row level security;
alter table public.property_memberships enable row level security;
alter table public.role_assignments enable row level security;
alter table public.security_audit_log enable row level security;

-- ---------------------------------------------------------------------------
-- Auditoría: función interna de escritura (solo invocada por triggers definer)
-- ---------------------------------------------------------------------------

create or replace function app.write_audit_log(
  p_event_type text,
  p_resource_type text,
  p_resource_id uuid,
  p_actor_user_id uuid,
  p_actor_role text,
  p_target_user_id uuid,
  p_organization_id uuid,
  p_property_id uuid,
  p_property_department_id uuid,
  p_old_data jsonb,
  p_new_data jsonb,
  p_reason text
)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.security_audit_log (
    event_type, resource_type, resource_id,
    actor_user_id, actor_role, target_user_id,
    organization_id, property_id, property_department_id,
    old_data, new_data, reason
  )
  values (
    p_event_type, p_resource_type, p_resource_id,
    p_actor_user_id, coalesce(nullif(btrim(p_actor_role), ''), 'system'), p_target_user_id,
    p_organization_id, p_property_id, p_property_department_id,
    coalesce(p_old_data, '{}'::jsonb), coalesce(p_new_data, '{}'::jsonb),
    nullif(btrim(coalesce(p_reason, '')), '')
  );
$$;

comment on function app.write_audit_log(text, text, uuid, uuid, text, uuid, uuid, uuid, uuid, jsonb, jsonb, text) is
  'Inserción interna en security_audit_log. SECURITY DEFINER; EXECUTE revocado a authenticated/anon.';

revoke all on function app.write_audit_log(text, text, uuid, uuid, text, uuid, uuid, uuid, uuid, jsonb, jsonb, text)
  from public, anon, authenticated;
grant execute on function app.write_audit_log(text, text, uuid, uuid, text, uuid, uuid, uuid, uuid, jsonb, jsonb, text)
  to service_role;

-- ---------------------------------------------------------------------------
-- Perfil automático al crear usuario en Supabase Auth
-- ---------------------------------------------------------------------------

create or replace function app.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_display_name text;
  v_locale text;
begin
  v_display_name := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'display_name', '')), '');
  if v_display_name is null then
    v_display_name := nullif(btrim(pg_catalog.split_part(coalesce(new.email, ''), '@', 1)), '');
  end if;
  if v_display_name is null then
    v_display_name := 'User';
  end if;

  v_locale := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'locale', '')), '');
  if v_locale is null or v_locale !~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$' then
    v_locale := 'pt-BR';
  end if;

  insert into public.user_profiles (id, display_name, locale)
  values (new.id, pg_catalog.left(v_display_name, 160), v_locale)
  on conflict (id) do nothing;

  return new;
end;
$$;

comment on function app.handle_new_auth_user() is
  'Crea user_profiles al insertar auth.users; no copia contraseñas ni metadatos sensibles.';

revoke all on function app.handle_new_auth_user() from public, anon, authenticated;
grant execute on function app.handle_new_auth_user() to supabase_auth_admin, service_role;

-- Backfill de usuarios de Auth existentes antes de activar el trigger.
insert into public.user_profiles (id, display_name, locale)
select
  u.id,
  coalesce(
    nullif(btrim(coalesce(u.raw_user_meta_data ->> 'display_name', '')), ''),
    nullif(btrim(pg_catalog.split_part(coalesce(u.email, ''), '@', 1)), ''),
    'User'
  ),
  case
    when nullif(btrim(coalesce(u.raw_user_meta_data ->> 'locale', '')), '') ~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'
      then btrim(u.raw_user_meta_data ->> 'locale')
    else 'pt-BR'
  end
from auth.users u
on conflict (id) do nothing;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function app.handle_new_auth_user();

-- ---------------------------------------------------------------------------
-- Trigger: updated_at
-- ---------------------------------------------------------------------------

create trigger trg_user_profiles_set_updated_at
  before update on public.user_profiles
  for each row execute function app.set_updated_at();

create trigger trg_organization_memberships_set_updated_at
  before update on public.organization_memberships
  for each row execute function app.set_updated_at();

create trigger trg_property_memberships_set_updated_at
  before update on public.property_memberships
  for each row execute function app.set_updated_at();

-- ---------------------------------------------------------------------------
-- Trigger: protección de user_profiles
-- ---------------------------------------------------------------------------

create or replace function app.enforce_user_profile_rules()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    raise exception using
      errcode = '42501',
      message = 'user profiles are disabled, not deleted',
      constraint = 'user_profiles_no_delete';
  end if;

  if tg_op = 'INSERT' then
    if new.status <> 'active' then
      raise exception using
        errcode = '23514',
        message = 'user profiles must be created active',
        constraint = 'user_profiles_initial_status';
    end if;
    return new;
  end if;

  if new.id <> old.id or new.created_at <> old.created_at then
    raise exception using
      errcode = '42501',
      message = 'user profile identity and created_at are immutable',
      constraint = 'user_profiles_identity_immutable';
  end if;

  if new.status is distinct from old.status then
    if not (
      public.is_platform_owner()
      or coalesce(auth.role(), '') = 'service_role'
    ) then
      raise exception using
        errcode = '42501',
        message = 'only platform owner can change user status through audited administration',
        constraint = 'user_profiles_status_protected';
    end if;
  end if;

  return new;
end;
$$;

create or replace function app.audit_user_profile_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    perform app.write_audit_log(
      'user.status_changed',
      'user_profile',
      new.id,
      auth.uid(),
      coalesce(auth.role(), 'system'),
      new.id,
      null, null, null,
      jsonb_build_object('status', old.status),
      jsonb_build_object('status', new.status),
      current_setting('app.audit_reason', true)
    );
  end if;
  return new;
end;
$$;

create trigger trg_user_profiles_enforce_rules
  before insert or update or delete on public.user_profiles
  for each row execute function app.enforce_user_profile_rules();

create trigger trg_user_profiles_audit_status
  after update of status on public.user_profiles
  for each row execute function app.audit_user_profile_status();

-- ---------------------------------------------------------------------------
-- Triggers: organization_memberships (reglas, auditoría, cascada)
-- ---------------------------------------------------------------------------

create or replace function app.enforce_organization_membership_rules()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    raise exception using
      errcode = '42501',
      message = 'organization memberships are revoked, not deleted',
      constraint = 'organization_memberships_no_delete';
  end if;

  if tg_op = 'INSERT' then
    if new.status <> 'active' then
      raise exception using
        errcode = '23514',
        message = 'organization memberships must be created active',
        constraint = 'organization_memberships_initial_status';
    end if;
    return new;
  end if;

  if new.id <> old.id
     or new.organization_id <> old.organization_id
     or new.user_id <> old.user_id
     or new.created_at <> old.created_at then
    raise exception using
      errcode = '42501',
      message = 'organization membership identity is immutable',
      constraint = 'organization_memberships_identity_immutable';
  end if;

  if old.status = 'revoked' then
    raise exception using
      errcode = '23514',
      message = 'revoked organization membership is immutable',
      constraint = 'organization_memberships_revoked_immutable';
  end if;

  if new.status <> 'revoked' then
    raise exception using
      errcode = '23514',
      message = 'organization membership can only transition from active to revoked',
      constraint = 'organization_memberships_status_transition';
  end if;

  return new;
end;
$$;

create or replace function app.audit_organization_membership()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform app.write_audit_log(
      'membership.granted',
      'organization_membership',
      new.id,
      auth.uid(),
      coalesce(auth.role(), 'system'),
      new.user_id,
      new.organization_id,
      null, null,
      '{}'::jsonb,
      jsonb_build_object('status', new.status),
      current_setting('app.audit_reason', true)
    );
  elsif tg_op = 'UPDATE' and new.status = 'revoked' and old.status = 'active' then
    perform app.write_audit_log(
      'membership.revoked',
      'organization_membership',
      new.id,
      auth.uid(),
      coalesce(auth.role(), 'system'),
      new.user_id,
      new.organization_id,
      null, null,
      jsonb_build_object('status', old.status),
      jsonb_build_object('status', new.status),
      current_setting('app.audit_reason', true)
    );
  end if;
  return new;
end;
$$;

create or replace function app.cascade_organization_membership_revocation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Revocar primero las membresías de propiedad (su cascada revoca roles de propiedad/departamento).
  update public.property_memberships
     set status = 'revoked'
   where organization_id = new.organization_id
     and user_id = new.user_id
     and status = 'active';

  -- Revocar asignaciones de alcance organización (y las que hayan quedado activas por cualquier motivo).
  update public.role_assignments
     set revoked_at = pg_catalog.now(),
         revoked_by = coalesce(auth.uid(), revoked_by),
         revocation_reason = coalesce(
           nullif(current_setting('app.audit_reason', true), ''),
           'Cascaded from organization membership revocation'
         )
   where organization_id = new.organization_id
     and user_id = new.user_id
     and revoked_at is null;

  return new;
end;
$$;

create trigger trg_organization_memberships_enforce_rules
  before insert or update or delete on public.organization_memberships
  for each row execute function app.enforce_organization_membership_rules();

create trigger trg_organization_memberships_audit
  after insert or update on public.organization_memberships
  for each row execute function app.audit_organization_membership();

create trigger trg_organization_memberships_cascade_revocation
  after update of status on public.organization_memberships
  for each row
  when (old.status = 'active' and new.status = 'revoked')
  execute function app.cascade_organization_membership_revocation();

-- ---------------------------------------------------------------------------
-- Triggers: property_memberships (reglas, auditoría, cascada)
-- ---------------------------------------------------------------------------

create or replace function app.enforce_property_membership_rules()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    raise exception using
      errcode = '42501',
      message = 'property memberships are revoked, not deleted',
      constraint = 'property_memberships_no_delete';
  end if;

  if tg_op = 'INSERT' then
    if new.status <> 'active' then
      raise exception using
        errcode = '23514',
        message = 'property memberships must be created active',
        constraint = 'property_memberships_initial_status';
    end if;

    if not exists (
      select 1
      from public.organization_memberships om
      where om.organization_id = new.organization_id
        and om.user_id = new.user_id
        and om.status = 'active'
    ) then
      raise exception using
        errcode = '23514',
        message = 'property membership requires an active organization membership',
        constraint = 'property_memberships_requires_active_org_membership';
    end if;

    return new;
  end if;

  if new.id <> old.id
     or new.organization_id <> old.organization_id
     or new.property_id <> old.property_id
     or new.user_id <> old.user_id
     or new.created_at <> old.created_at then
    raise exception using
      errcode = '42501',
      message = 'property membership identity is immutable',
      constraint = 'property_memberships_identity_immutable';
  end if;

  if old.status = 'revoked' then
    raise exception using
      errcode = '23514',
      message = 'revoked property membership is immutable',
      constraint = 'property_memberships_revoked_immutable';
  end if;

  if new.status <> 'revoked' then
    raise exception using
      errcode = '23514',
      message = 'property membership can only transition from active to revoked',
      constraint = 'property_memberships_status_transition';
  end if;

  return new;
end;
$$;

create or replace function app.audit_property_membership()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform app.write_audit_log(
      'membership.granted',
      'property_membership',
      new.id,
      auth.uid(),
      coalesce(auth.role(), 'system'),
      new.user_id,
      new.organization_id,
      new.property_id,
      null,
      '{}'::jsonb,
      jsonb_build_object('status', new.status),
      current_setting('app.audit_reason', true)
    );
  elsif tg_op = 'UPDATE' and new.status = 'revoked' and old.status = 'active' then
    perform app.write_audit_log(
      'membership.revoked',
      'property_membership',
      new.id,
      auth.uid(),
      coalesce(auth.role(), 'system'),
      new.user_id,
      new.organization_id,
      new.property_id,
      null,
      jsonb_build_object('status', old.status),
      jsonb_build_object('status', new.status),
      current_setting('app.audit_reason', true)
    );
  end if;
  return new;
end;
$$;

create or replace function app.cascade_property_membership_revocation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.role_assignments
     set revoked_at = pg_catalog.now(),
         revoked_by = coalesce(auth.uid(), revoked_by),
         revocation_reason = coalesce(
           nullif(current_setting('app.audit_reason', true), ''),
           'Cascaded from property membership revocation'
         )
   where property_id = new.property_id
     and user_id = new.user_id
     and revoked_at is null;

  return new;
end;
$$;

create trigger trg_property_memberships_enforce_rules
  before insert or update or delete on public.property_memberships
  for each row execute function app.enforce_property_membership_rules();

create trigger trg_property_memberships_audit
  after insert or update on public.property_memberships
  for each row execute function app.audit_property_membership();

create trigger trg_property_memberships_cascade_revocation
  after update of status on public.property_memberships
  for each row
  when (old.status = 'active' and new.status = 'revoked')
  execute function app.cascade_property_membership_revocation();

-- ---------------------------------------------------------------------------
-- Triggers: role_assignments (reglas, auditoría)
-- ---------------------------------------------------------------------------

create or replace function app.enforce_role_assignment_rules()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    raise exception using
      errcode = '42501',
      message = 'role assignments are revoked, not deleted',
      constraint = 'role_assignments_no_delete';
  end if;

  if tg_op = 'INSERT' then
    if new.revoked_at is not null
       or new.revoked_by is not null
       or new.revocation_reason is not null then
      raise exception using
        errcode = '23514',
        message = 'role assignments must be created active',
        constraint = 'role_assignments_initial_active';
    end if;

    if not exists (
      select 1
      from public.user_profiles up
      where up.id = new.user_id
        and up.status = 'active'
    ) then
      raise exception using
        errcode = '23514',
        message = 'target user profile is not active',
        constraint = 'role_assignments_target_active';
    end if;

    if new.role_key = 'platform_owner' then
      if new.granted_by is not null then
        raise exception using
          errcode = '23514',
          message = 'platform_owner can only be granted by the privileged bootstrap procedure',
          constraint = 'role_assignments_platform_privileged_only';
      end if;
    else
      if new.granted_by is null then
        raise exception using
          errcode = '23514',
          message = 'granted_by is required for role assignments',
          constraint = 'role_assignments_granted_by_required';
      end if;
      if not exists (
        select 1
        from public.user_profiles up
        where up.id = new.granted_by
          and up.status = 'active'
      ) then
        raise exception using
          errcode = '23514',
          message = 'granting actor profile is not active',
          constraint = 'role_assignments_grantor_active';
      end if;
    end if;

    if new.role_key = 'organization_admin' then
      if not exists (
        select 1
        from public.organization_memberships om
        where om.organization_id = new.organization_id
          and om.user_id = new.user_id
          and om.status = 'active'
      ) then
        raise exception using
          errcode = '23514',
          message = 'organization role requires an active organization membership',
          constraint = 'role_assignments_requires_org_membership';
      end if;
    elsif new.role_key in ('operations_admin', 'reception', 'department_admin', 'operator') then
      if not exists (
        select 1
        from public.property_memberships pm
        where pm.property_id = new.property_id
          and pm.user_id = new.user_id
          and pm.status = 'active'
      ) or not exists (
        select 1
        from public.organization_memberships om
        where om.organization_id = new.organization_id
          and om.user_id = new.user_id
          and om.status = 'active'
      ) then
        raise exception using
          errcode = '23514',
          message = 'property/department role requires active organization and property memberships',
          constraint = 'role_assignments_requires_property_membership';
      end if;
    end if;

    return new;
  end if;

  -- UPDATE: solo se permite la transición de revocación.
  if old.revoked_at is not null then
    raise exception using
      errcode = '23514',
      message = 'revoked role assignment is immutable',
      constraint = 'role_assignments_revoked_immutable';
  end if;

  if new.id <> old.id
     or new.user_id <> old.user_id
     or new.role_key <> old.role_key
     or new.scope_type <> old.scope_type
     or new.organization_id is distinct from old.organization_id
     or new.property_id is distinct from old.property_id
     or new.property_department_id is distinct from old.property_department_id
     or new.can_manage_operators <> old.can_manage_operators
     or new.can_change_priority <> old.can_change_priority
     or new.granted_by is distinct from old.granted_by
     or new.created_at <> old.created_at then
    raise exception using
      errcode = '42501',
      message = 'role assignment scope, role and permission flags are immutable',
      constraint = 'role_assignments_identity_immutable';
  end if;

  if new.revoked_at is null then
    raise exception using
      errcode = '23514',
      message = 'only revocation is allowed on role_assignments',
      constraint = 'role_assignments_only_revocation';
  end if;

  if new.revoked_at < old.created_at then
    raise exception using
      errcode = '23514',
      message = 'revocation timestamp cannot precede creation',
      constraint = 'role_assignments_revoked_after_created';
  end if;

  return new;
end;
$$;

create or replace function app.audit_role_assignment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform app.write_audit_log(
      'role.assigned',
      'role_assignment',
      new.id,
      auth.uid(),
      coalesce(auth.role(), 'system'),
      new.user_id,
      new.organization_id,
      new.property_id,
      new.property_department_id,
      '{}'::jsonb,
      jsonb_build_object(
        'role_key', new.role_key,
        'scope_type', new.scope_type,
        'can_manage_operators', new.can_manage_operators,
        'can_change_priority', new.can_change_priority,
        'granted_by', new.granted_by
      ),
      current_setting('app.audit_reason', true)
    );
  elsif tg_op = 'UPDATE' and old.revoked_at is null and new.revoked_at is not null then
    perform app.write_audit_log(
      'role.revoked',
      'role_assignment',
      new.id,
      auth.uid(),
      coalesce(auth.role(), 'system'),
      new.user_id,
      new.organization_id,
      new.property_id,
      new.property_department_id,
      jsonb_build_object(
        'role_key', old.role_key,
        'scope_type', old.scope_type,
        'can_manage_operators', old.can_manage_operators,
        'can_change_priority', old.can_change_priority
      ),
      jsonb_build_object(
        'revoked_at', new.revoked_at,
        'revoked_by', new.revoked_by,
        'revocation_reason', new.revocation_reason
      ),
      current_setting('app.audit_reason', true)
    );
  end if;
  return new;
end;
$$;

create trigger trg_role_assignments_enforce_rules
  before insert or update or delete on public.role_assignments
  for each row execute function app.enforce_role_assignment_rules();

create trigger trg_role_assignments_audit
  after insert or update on public.role_assignments
  for each row execute function app.audit_role_assignment();

-- ---------------------------------------------------------------------------
-- Auditoría append-only (UPDATE/DELETE/TRUNCATE bloqueados para todos)
-- ---------------------------------------------------------------------------

create or replace function app.prevent_audit_tampering()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception using
    errcode = '42501',
    message = 'security_audit_log is append-only',
    constraint = 'security_audit_log_append_only';
end;
$$;

create trigger trg_security_audit_log_no_update_delete
  before update or delete on public.security_audit_log
  for each row execute function app.prevent_audit_tampering();

create trigger trg_security_audit_log_no_truncate
  before truncate on public.security_audit_log
  for each statement execute function app.prevent_audit_tampering();

-- ---------------------------------------------------------------------------
-- Triggers de protección de columnas privilegiadas en tablas de negocio
-- ---------------------------------------------------------------------------

create or replace function app.enforce_organization_update_privileges()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if auth.uid() is not null and not public.is_platform_owner() then
      if new.id <> old.id
         or new.slug <> old.slug
         or new.status <> old.status
         or new.created_at <> old.created_at then
        raise exception using
          errcode = '42501',
          message = 'only platform owner can change organization status, slug or identity',
          constraint = 'organizations_platform_only_columns';
      end if;
    end if;
  end if;
  return new;
end;
$$;

create trigger trg_organizations_enforce_update_privileges
  before update on public.organizations
  for each row execute function app.enforce_organization_update_privileges();

create or replace function app.enforce_property_department_update_privileges()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if auth.uid() is not null
       and not (
         public.is_platform_owner()
         or public.has_organization_role(old.organization_id, 'organization_admin')
         or public.has_property_role(old.property_id, 'operations_admin')
       ) then
      if new.is_enabled is distinct from old.is_enabled then
        raise exception using
          errcode = '42501',
          message = 'department admin cannot enable or disable a property department',
          constraint = 'property_departments_enable_privileged';
      end if;
    end if;
  end if;
  return new;
end;
$$;

create trigger trg_property_departments_enforce_update_privileges
  before update on public.property_departments
  for each row execute function app.enforce_property_department_update_privileges();

-- ---------------------------------------------------------------------------
-- Privilegios base de las tablas nuevas (authenticated se concede en 010)
-- ---------------------------------------------------------------------------

revoke all on public.user_profiles from public, anon, authenticated;
revoke all on public.organization_memberships from public, anon, authenticated;
revoke all on public.property_memberships from public, anon, authenticated;
revoke all on public.role_assignments from public, anon, authenticated;
revoke all on public.security_audit_log from public, anon, authenticated, service_role;

grant all on public.user_profiles to service_role;
grant all on public.organization_memberships to service_role;
grant all on public.property_memberships to service_role;
grant all on public.role_assignments to service_role;
grant select on public.security_audit_log to service_role;

grant usage, select on all sequences in schema public to service_role;
revoke all on all sequences in schema public from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Comentarios de funciones de trigger SECURITY DEFINER
-- ---------------------------------------------------------------------------

comment on function app.enforce_user_profile_rules() is
  'SECURITY DEFINER: protege identidad/status de perfiles; bloquea cambios de status no privilegiados.';
comment on function app.audit_user_profile_status() is
  'SECURITY DEFINER: escribe auditoría de cambios de status de usuario.';
comment on function app.enforce_organization_membership_rules() is
  'SECURITY DEFINER: inmutabilidad y transición active→revoked de membresías de organización.';
comment on function app.audit_organization_membership() is
  'SECURITY DEFINER: audita concesión/revocación de membresía de organización.';
comment on function app.cascade_organization_membership_revocation() is
  'SECURITY DEFINER: al revocar membresía de organización revoca membresías de propiedad y roles del usuario en la organización.';
comment on function app.enforce_property_membership_rules() is
  'SECURITY DEFINER: inmutabilidad, transición y membresía organizacional activa para membresías de propiedad.';
comment on function app.audit_property_membership() is
  'SECURITY DEFINER: audita concesión/revocación de membresía de propiedad.';
comment on function app.cascade_property_membership_revocation() is
  'SECURITY DEFINER: al revocar membresía de propiedad revoca roles del usuario en la propiedad.';
comment on function app.enforce_role_assignment_rules() is
  'SECURITY DEFINER: valida alcance, perfil/membresías activas, self-grant y solo revocación; bloquea DELETE.';
comment on function app.audit_role_assignment() is
  'SECURITY DEFINER: audita asignación y revocación de roles con alcance afectado.';
comment on function app.prevent_audit_tampering() is
  'Bloquea UPDATE/DELETE/TRUNCATE sobre security_audit_log.';
comment on function app.enforce_organization_update_privileges() is
  'SECURITY DEFINER: limita status/slug/identidad de organización al platform owner.';
comment on function app.enforce_property_department_update_privileges() is
  'SECURITY DEFINER: impide que department_admin active/desactive property_departments.';
