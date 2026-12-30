-- ============================================================================
-- Hotel Requests · Ficha 02
-- 004 · departments y property_departments
--
-- - `departments` es el catálogo global de departamentos con clave estable
--   (`governance`, `maintenance`, `room_service`, …). La clave no cambia
--   aunque cambie el nombre visible; se pueden añadir departamentos nuevos.
-- - `property_departments` indica qué departamentos ofrece cada propiedad,
--   con nombre/descripción propios opcionales (NULL = heredar los del
--   departamento) y configuración complementaria acotada.
-- - Un departamento no puede repetirse dentro de una propiedad; dos
--   propiedades pueden habilitar/deshabilitar departamentos de forma
--   independiente.
-- ============================================================================

create table public.departments (
  id uuid primary key default gen_random_uuid(),
  key text not null,
  default_name text not null,
  description text,
  is_system boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint uq_departments_key unique (key),
  constraint departments_key_format
    check (key = btrim(key) and key ~ '^[a-z][a-z0-9_]{1,39}$'),
  constraint departments_default_name_not_blank
    check (length(btrim(default_name)) between 1 and 120),
  constraint departments_description_size
    check (description is null or length(description) <= 500)
);

comment on table public.departments is
  'Catálogo global de departamentos operativos con clave estable (no traducida).';
comment on column public.departments.key is
  'Clave estable e inmutable (p. ej. governance, maintenance, room_service).';
comment on column public.departments.default_name is
  'Nombre visible por defecto; cada propiedad puede sobrescribirlo en property_departments.';
comment on column public.departments.is_system is
  'Departamento base del sistema: no se puede eliminar ni dejar de ser system.';

create or replace function app.enforce_department_rules()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if new.key <> old.key then
      raise exception using
        errcode = '23514',
        message = 'department key is immutable',
        constraint = 'departments_key_immutable';
    end if;

    if old.is_system and not new.is_system then
      raise exception using
        errcode = '23514',
        message = 'system department cannot be demoted to non-system',
        constraint = 'departments_system_immutable';
    end if;

    return new;
  elsif tg_op = 'DELETE' then
    if old.is_system then
      raise exception using
        errcode = '23514',
        message = 'system departments cannot be deleted',
        constraint = 'departments_system_no_delete';
    end if;

    return old;
  end if;

  return new;
end;
$$;

create trigger trg_departments_set_updated_at
  before update on public.departments
  for each row execute function app.set_updated_at();

create trigger trg_departments_enforce_rules
  before insert or update or delete on public.departments
  for each row execute function app.enforce_department_rules();

-- ---------------------------------------------------------------------------
-- Departamentos habilitados por propiedad
-- ---------------------------------------------------------------------------

create table public.property_departments (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid not null,
  department_id uuid not null,
  display_name text,
  description text,
  is_enabled boolean not null default true,
  sort_order integer not null default 0,
  settings jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_property_departments_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_property_departments_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint fk_property_departments_department
    foreign key (department_id) references public.departments (id)
    on update restrict on delete restrict,
  constraint uq_property_departments_property_department
    unique (property_id, department_id),
  constraint property_departments_display_name_not_blank
    check (display_name is null or length(btrim(display_name)) between 1 and 120),
  constraint property_departments_description_size
    check (description is null or length(description) <= 500),
  constraint property_departments_sort_order_range
    check (sort_order between 0 and 10000),
  constraint property_departments_settings_object
    check (jsonb_typeof(settings) = 'object' and octet_length(settings::text) <= 4096)
);

comment on table public.property_departments is
  'Departamentos disponibles en una propiedad, con personalización local y activación independiente.';
comment on column public.property_departments.display_name is
  'Nombre visible en la propiedad. NULL = heredar departments.default_name.';
comment on column public.property_departments.description is
  'Descripción para la propiedad. NULL = heredar departments.description.';
comment on column public.property_departments.is_enabled is
  'Permite desactivar un departamento en una propiedad sin afectar a otras.';
comment on column public.property_departments.settings is
  'Configuración complementaria acotada del departamento en la propiedad (objeto JSON ≤ 4096 bytes).';

create index idx_property_departments_organization_id
  on public.property_departments (organization_id);
create index idx_property_departments_department_id
  on public.property_departments (department_id);

create trigger trg_property_departments_set_updated_at
  before update on public.property_departments
  for each row execute function app.set_updated_at();

create trigger trg_property_departments_immutable_tenant
  before update on public.property_departments
  for each row execute function app.enforce_immutable_columns(
    'organization_id',
    'property_id',
    'department_id'
  );

-- Vista de lectura: nombre/descripción efectivos con origen explícito.
create view public.property_departments_effective
with (security_invoker = true)
as
select
  pd.id,
  pd.organization_id,
  pd.property_id,
  pd.department_id,
  d.key as department_key,
  coalesce(pd.display_name, d.default_name) as display_name,
  case when pd.display_name is null then 'department' else 'property' end as display_name_source,
  coalesce(pd.description, d.description) as description,
  case
    when pd.description is not null then 'property'
    when d.description is not null then 'department'
    else null
  end as description_source,
  pd.is_enabled,
  pd.sort_order,
  pd.settings
from public.property_departments pd
join public.departments d on d.id = pd.department_id;

comment on view public.property_departments_effective is
  'Departamentos por propiedad con nombre/descripción efectivos (property > department).';
