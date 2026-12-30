-- ============================================================================
-- Hotel Requests · Ficha 02
-- Seed EXCLUSIVAMENTE para desarrollo local (supabase db reset).
--
-- NO ejecutar en producción. Los datos demo (Hotel Requests Demo / Hotel
-- Curitiba Demo) no son datos reales ni una asunción del producto: el modelo
-- es multi-tenant y multi-propiedad.
--
-- Reproducible e idempotente: UUID deterministas + ON CONFLICT (id) DO UPDATE.
-- Ejecutarlo dos veces deja exactamente las mismas filas.
--
-- Fecha de referencia: 2026-12-29 (Ficha 02).
-- ============================================================================

begin;

-- ---------------------------------------------------------------------------
-- Organización demo (tenant raíz)
-- ---------------------------------------------------------------------------
insert into public.organizations (
  id, name, slug, legal_name, status, default_locale, supported_locales, timezone
)
values (
  'a0000000-0000-4000-8000-000000000001',
  'Hotel Requests Demo',
  'hotel-requests-demo',
  null,
  'active',
  'pt-BR',
  array['pt-BR', 'es', 'en']::text[],
  'UTC'
)
on conflict (id) do update set
  name = excluded.name,
  slug = excluded.slug,
  legal_name = excluded.legal_name,
  status = excluded.status,
  default_locale = excluded.default_locale,
  supported_locales = excluded.supported_locales,
  timezone = excluded.timezone;

-- ---------------------------------------------------------------------------
-- Propiedad demo
-- timezone explícita; default_locale y supported_locales NULL = heredar de
-- la organización (se resuelven en property_effective_config sin copiarse).
-- ---------------------------------------------------------------------------
insert into public.properties (
  id, organization_id, name, slug, code, timezone,
  default_locale, supported_locales, status, address
)
values (
  'a1000000-0000-4000-8000-000000000001',
  'a0000000-0000-4000-8000-000000000001',
  'Hotel Curitiba Demo',
  'curitiba',
  'CWB01',
  'America/Sao_Paulo',
  null,
  null,
  'active',
  'Curitiba, Paraná, Brasil'
)
on conflict (id) do update set
  name = excluded.name,
  slug = excluded.slug,
  code = excluded.code,
  timezone = excluded.timezone,
  default_locale = excluded.default_locale,
  supported_locales = excluded.supported_locales,
  status = excluded.status,
  address = excluded.address;

-- ---------------------------------------------------------------------------
-- Pisos 1, 2 y 3
-- ---------------------------------------------------------------------------
insert into public.floors (
  id, organization_id, property_id, name, floor_number, sort_order
)
values
  ('a2000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', '1º andar', 1, 1),
  ('a2000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', '2º andar', 2, 2),
  ('a2000000-0000-4000-8000-000000000003', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', '3º andar', 3, 3)
on conflict (id) do update set
  name = excluded.name,
  floor_number = excluded.floor_number,
  sort_order = excluded.sort_order;

-- ---------------------------------------------------------------------------
-- Habitaciones 101-103, 201-203, 301-303
-- ---------------------------------------------------------------------------
insert into public.rooms (
  id, organization_id, property_id, floor_id, room_number, room_type, status, metadata
)
values
  ('a3000000-0000-4000-8000-000000000101', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000001', '101', 'standard', 'active', '{}'::jsonb),
  ('a3000000-0000-4000-8000-000000000102', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000001', '102', 'standard', 'active', '{}'::jsonb),
  ('a3000000-0000-4000-8000-000000000103', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000001', '103', 'standard', 'active', '{}'::jsonb),
  ('a3000000-0000-4000-8000-000000000201', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000002', '201', 'superior', 'active', '{}'::jsonb),
  ('a3000000-0000-4000-8000-000000000202', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000002', '202', 'superior', 'active', '{}'::jsonb),
  ('a3000000-0000-4000-8000-000000000203', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000002', '203', 'superior', 'active', '{}'::jsonb),
  ('a3000000-0000-4000-8000-000000000301', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000003', '301', 'deluxe', 'active', '{}'::jsonb),
  ('a3000000-0000-4000-8000-000000000302', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000003', '302', 'deluxe', 'active', '{}'::jsonb),
  ('a3000000-0000-4000-8000-000000000303', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'a2000000-0000-4000-8000-000000000003', '303', 'deluxe', 'active', '{}'::jsonb)
on conflict (id) do update set
  floor_id = excluded.floor_id,
  room_number = excluded.room_number,
  room_type = excluded.room_type,
  status = excluded.status,
  metadata = excluded.metadata;

-- ---------------------------------------------------------------------------
-- Departamentos base del sistema
-- ---------------------------------------------------------------------------
insert into public.departments (id, key, default_name, description, is_system)
values
  ('b0000000-0000-4000-8000-000000000001', 'governance', 'Governança', 'Limpeza, arrumação e amenities dos quartos.', true),
  ('b0000000-0000-4000-8000-000000000002', 'maintenance', 'Manutenção', 'Reparos e assistência técnica nos quartos e áreas do hotel.', true),
  ('b0000000-0000-4000-8000-000000000003', 'room_service', 'Serviço de Quarto', 'Pedidos de alimentos e bebidas entregues no quarto.', true)
on conflict (id) do update set
  default_name = excluded.default_name,
  description = excluded.description,
  is_system = excluded.is_system;

-- ---------------------------------------------------------------------------
-- Departamentos habilitados en Hotel Curitiba Demo
-- ---------------------------------------------------------------------------
insert into public.property_departments (
  id, organization_id, property_id, department_id,
  display_name, description, is_enabled, sort_order, settings
)
values
  ('c0000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'Governança', null, true, 1, '{}'::jsonb),
  ('c0000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000002', 'Manutenção', null, true, 2, '{}'::jsonb),
  ('c0000000-0000-4000-8000-000000000003', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'Serviço de Quarto', null, true, 3, '{}'::jsonb)
on conflict (id) do update set
  display_name = excluded.display_name,
  description = excluded.description,
  is_enabled = excluded.is_enabled,
  sort_order = excluded.sort_order,
  settings = excluded.settings;

-- ---------------------------------------------------------------------------
-- Definiciones de configuración del sistema (necesarias para la resolución
-- de herencia de catálogos). En producción deberán promoverse mediante una
-- migración de datos de referencia controlada, no con este seed.
-- ---------------------------------------------------------------------------
insert into public.setting_definitions (key, value_type, default_value, description)
values
  (
    'catalog.inherit_from_organization',
    'boolean',
    'true'::jsonb,
    'Si es true, la propiedad hereda la plantilla de catálogo de la organización.'
  ),
  (
    'catalog.allow_property_overrides',
    'boolean',
    'true'::jsonb,
    'Permite personalizar artículos y catálogos en el ámbito de la propiedad.'
  )
on conflict (key) do update set
  value_type = excluded.value_type,
  default_value = excluded.default_value,
  description = excluded.description;

commit;
