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

-- ---------------------------------------------------------------------------
-- Catálogos demo (Ficha 05)
-- Plantillas de organización, personalizaciones locales, categorías, productos,
-- variantes y complementos. Datos ficticios solo para desarrollo local.
-- ---------------------------------------------------------------------------
insert into public.catalogs (
  id, organization_id, property_id, department_id, name, description,
  guest_name, name_translations, guest_name_translations, description_translations,
  supported_locales, sort_order, is_active, settings
)
values
  (
    'f1000000-0000-4000-8000-000000000001',
    'a0000000-0000-4000-8000-000000000001', null,
    'b0000000-0000-4000-8000-000000000001',
    'Catálogo de Governança', 'Serviços e artigos de governança compartilhados pela organização.',
    'Governança', $j${"pt-BR":"Catálogo de Governança","es":"Catálogo de Gobernanza","en":"Housekeeping catalog"}$j$::jsonb,
    $j${"pt-BR":"Governança","es":"Gobernanza","en":"Housekeeping"}$j$::jsonb,
    $j${"pt-BR":"Toalhas, roupa de cama, amenities e cuidado com o quarto.","es":"Toallas, ropa de cama, amenities y cuidado de la habitación.","en":"Towels, bed linen, amenities and room care."}$j$::jsonb,
    array['pt-BR', 'es', 'en']::text[], 1, true, '{"roomServiceMenu": false}'::jsonb
  ),
  (
    'f1000000-0000-4000-8000-000000000002',
    'a0000000-0000-4000-8000-000000000001', null,
    'b0000000-0000-4000-8000-000000000002',
    'Catálogo de Manutenção', 'Reportes de mantenimiento y solicitudes de asistencia de la organización.',
    'Manutenção', $j${"pt-BR":"Catálogo de Manutenção","es":"Catálogo de Mantenimiento","en":"Maintenance catalog"}$j$::jsonb,
    $j${"pt-BR":"Manutenção","es":"Mantenimiento","en":"Maintenance"}$j$::jsonb,
    $j${"pt-BR":"Reporte problemas ou peça assistência técnica.","es":"Reporta problemas o pide asistencia técnica.","en":"Report issues or request technical assistance."}$j$::jsonb,
    array['pt-BR', 'es', 'en']::text[], 2, true, '{"roomServiceMenu": false}'::jsonb
  ),
  (
    'f1000000-0000-4000-8000-000000000003',
    'a0000000-0000-4000-8000-000000000001', null,
    'b0000000-0000-4000-8000-000000000003',
    'Menu de Serviço de Quarto', 'Menu compartilhado de alimentos e bebidas para serviço de quarto.',
    'Serviço de Quarto', $j${"pt-BR":"Menu de Serviço de Quarto","es":"Menú de Servicio a la Habitación","en":"Room Service menu"}$j$::jsonb,
    $j${"pt-BR":"Serviço de Quarto","es":"Servicio a la Habitación","en":"Room Service"}$j$::jsonb,
    $j${"pt-BR":"Lanches, pratos, bebidas e cafés servidos no quarto.","es":"Snacks, platos, bebidas y cafés servidos en la habitación.","en":"Snacks, dishes, drinks and coffees served in your room."}$j$::jsonb,
    array['pt-BR', 'es', 'en']::text[], 3, true, '{"roomServiceMenu": true}'::jsonb
  ),
  (
    'f1000000-0000-4000-8000-000000000101',
    'a0000000-0000-4000-8000-000000000001',
    'a1000000-0000-4000-8000-000000000001',
    'b0000000-0000-4000-8000-000000000001',
    'Extras de Governança — Curitiba', 'Personalizações locais de governança da propriedade demo.',
    'Governança', $j${"pt-BR":"Extras de Governança","es":"Extras de Gobernanza","en":"Housekeeping extras"}$j$::jsonb,
    $j${"pt-BR":"Governança","es":"Gobernanza","en":"Housekeeping"}$j$::jsonb,
    $j${"pt-BR":"Personalizações do Hotel Curitiba Demo.","es":"Personalizaciones del Hotel Curitiba Demo.","en":"Hotel Curitiba Demo local customizations."}$j$::jsonb,
    array['pt-BR', 'es', 'en']::text[], 1, true, '{"roomServiceMenu": false}'::jsonb
  ),
  (
    'f1000000-0000-4000-8000-000000000102',
    'a0000000-0000-4000-8000-000000000001',
    'a1000000-0000-4000-8000-000000000001',
    'b0000000-0000-4000-8000-000000000002',
    'Manutenção — Curitiba', 'Personalizações locais de manutenção da propriedade demo.',
    'Manutenção', $j${"pt-BR":"Manutenção — Curitiba","es":"Mantenimiento — Curitiba","en":"Maintenance — Curitiba"}$j$::jsonb,
    $j${"pt-BR":"Manutenção","es":"Mantenimiento","en":"Maintenance"}$j$::jsonb,
    $j${"pt-BR":"Reporte problemas ou peça assistência técnica.","es":"Reporta problemas o pide asistencia técnica.","en":"Report issues or request technical assistance."}$j$::jsonb,
    array['pt-BR', 'es', 'en']::text[], 2, true, '{"roomServiceMenu": false}'::jsonb
  ),
  (
    'f1000000-0000-4000-8000-000000000103',
    'a0000000-0000-4000-8000-000000000001',
    'a1000000-0000-4000-8000-000000000001',
    'b0000000-0000-4000-8000-000000000003',
    'Menu de Serviço de Quarto — Curitiba', 'Preços e disponibilidade locais do serviço de quarto.',
    'Serviço de Quarto', $j${"pt-BR":"Menu de Serviço de Quarto","es":"Menú de Servicio a la Habitación","en":"Room Service menu"}$j$::jsonb,
    $j${"pt-BR":"Serviço de Quarto","es":"Servicio a la Habitación","en":"Room Service"}$j$::jsonb,
    $j${"pt-BR":"Preços e disponibilidade do Hotel Curitiba Demo.","es":"Precios y disponibilidad del Hotel Curitiba Demo.","en":"Hotel Curitiba Demo prices and availability."}$j$::jsonb,
    array['pt-BR', 'es', 'en']::text[], 3, true, '{"roomServiceMenu": true}'::jsonb
  )
on conflict (id) do update set
  name = excluded.name,
  description = excluded.description,
  guest_name = excluded.guest_name,
  name_translations = excluded.name_translations,
  guest_name_translations = excluded.guest_name_translations,
  description_translations = excluded.description_translations,
  supported_locales = excluded.supported_locales,
  sort_order = excluded.sort_order,
  is_active = excluded.is_active,
  settings = excluded.settings;

-- Categorías de organización (Room Service) y override local de bebidas -------
insert into public.catalog_categories (
  id, organization_id, property_id, department_id, key, internal_name, name,
  name_translations, description, description_translations, sort_order, is_active
)
values
  ('f2000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'starters', 'Entradas', 'Entradas', $j${"pt-BR":"Entradas","es":"Entrantes","en":"Starters"}$j$::jsonb, 'Para começar bem.', $j${"pt-BR":"Para começar bem.","es":"Para empezar bien.","en":"A good way to start."}$j$::jsonb, 1, true),
  ('f2000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'mains', 'Pratos principais', 'Pratos principais', $j${"pt-BR":"Pratos principais","es":"Platos principales","en":"Main dishes"}$j$::jsonb, 'Refeições completas preparadas na hora.', $j${"pt-BR":"Refeições completas preparadas na hora.","es":"Comidas completas preparadas al momento.","en":"Full meals prepared to order."}$j$::jsonb, 2, true),
  ('f2000000-0000-4000-8000-000000000003', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'sandwiches', 'Sanduíches', 'Sanduíches', $j${"pt-BR":"Sanduíches","es":"Sándwiches","en":"Sandwiches"}$j$::jsonb, 'Leves e saborosos.', $j${"pt-BR":"Leves e saborosos.","es":"Ligeros y sabrosos.","en":"Light and tasty."}$j$::jsonb, 3, true),
  ('f2000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'salads', 'Saladas', 'Saladas', $j${"pt-BR":"Saladas","es":"Ensaladas","en":"Salads"}$j$::jsonb, 'Folhas frescas e ingredientes selecionados.', $j${"pt-BR":"Folhas frescas e ingredientes selecionados.","es":"Hojas frescas e ingredientes seleccionados.","en":"Fresh leaves and selected ingredients."}$j$::jsonb, 4, true),
  ('f2000000-0000-4000-8000-000000000005', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'desserts', 'Sobremesas', 'Sobremesas', $j${"pt-BR":"Sobremesas","es":"Postres","en":"Desserts"}$j$::jsonb, 'Um doce para fechar a refeição.', $j${"pt-BR":"Um doce para fechar a refeição.","es":"Un dulce para cerrar la comida.","en":"A sweet treat to finish."}$j$::jsonb, 5, true),
  ('f2000000-0000-4000-8000-000000000006', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'drinks', 'Bebidas', 'Bebidas', $j${"pt-BR":"Bebidas","es":"Bebidas","en":"Drinks"}$j$::jsonb, 'Bebidas geladas e sucos naturais.', $j${"pt-BR":"Bebidas geladas e sucos naturais.","es":"Bebidas frías y zumos naturales.","en":"Chilled drinks and fresh juices."}$j$::jsonb, 6, true),
  ('f2000000-0000-4000-8000-000000000007', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'coffees', 'Cafés e chás', 'Cafés e chás', $j${"pt-BR":"Cafés e chás","es":"Cafés e infusiones","en":"Coffees and teas"}$j$::jsonb, 'Para qualquer hora do dia.', $j${"pt-BR":"Para qualquer hora do dia.","es":"Para cualquier momento del día.","en":"For any time of day."}$j$::jsonb, 7, true),
  ('f2000000-0000-4000-8000-000000000106', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000003', 'drinks', 'Bebidas', 'Bebidas geladas', $j${"pt-BR":"Bebidas geladas","es":"Bebidas frías","en":"Chilled drinks"}$j$::jsonb, 'Sempre bem geladas no Hotel Curitiba Demo.', $j${"pt-BR":"Sempre bem geladas no Hotel Curitiba Demo.","es":"Siempre bien frías en el Hotel Curitiba Demo.","en":"Always well chilled at Hotel Curitiba Demo."}$j$::jsonb, 6, true)
on conflict (id) do update set
  internal_name = excluded.internal_name,
  name = excluded.name,
  name_translations = excluded.name_translations,
  description = excluded.description,
  description_translations = excluded.description_translations,
  sort_order = excluded.sort_order,
  is_active = excluded.is_active;

-- Artículos de organización ---------------------------------------------------
insert into public.articles (
  id, organization_id, property_id, department_id, key, name, guest_name,
  name_translations, guest_name_translations, description, description_translations,
  staff_description, item_type, unit, min_quantity, max_quantity, price_amount,
  category_id, prep_minutes, guest_info, is_active, sort_order, is_available,
  unavailable_reason, unavailable_until
)
values
  -- Governança
  ('f3000000-0000-4000-8000-000000000101', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'extra_towels', 'Toalhas extras', 'Toalhas extras', $j${"pt-BR":"Toalhas extras","es":"Toallas extra","en":"Extra towels"}$j$::jsonb, $j${"pt-BR":"Toalhas extras","es":"Toallas extra","en":"Extra towels"}$j$::jsonb, 'Toalhas de banho extras, macias e quentinhas.', $j${"pt-BR":"Toalhas de banho extras, macias e quentinhas.","es":"Toallas de baño extra, suaves y calentitas.","en":"Extra bath towels, soft and warm."}$j$::jsonb, 'Enviar em sacola fechada; conferir quantidade.', 'service', 'unit', 1, 6, null, null, null, null, true, 1, true, null, null),
  ('f3000000-0000-4000-8000-000000000102', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'amenities_kit', 'Kit de amenities', 'Kit de amenities', $j${"pt-BR":"Kit de amenities","es":"Kit de amenities","en":"Amenities kit"}$j$::jsonb, $j${"pt-BR":"Kit de amenities","es":"Kit de amenities","en":"Amenities kit"}$j$::jsonb, 'Sabonete, shampoo e condicionador para a sua estadia.', $j${"pt-BR":"Sabonete, shampoo e condicionador para a sua estadia.","es":"Jabón, champú y acondicionador para tu estancia.","en":"Soap, shampoo and conditioner for your stay."}$j$::jsonb, 'Kit padrão da organização.', 'service', 'kit', 1, 3, null, null, null, null, true, 2, true, null, null),
  ('f3000000-0000-4000-8000-000000000103', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'bed_linen_change', 'Troca de roupa de cama', 'Troca de roupa de cama', $j${"pt-BR":"Troca de roupa de cama","es":"Cambio de ropa de cama","en":"Bed linen change"}$j$::jsonb, $j${"pt-BR":"Troca de roupa de cama","es":"Cambio de ropa de cama","en":"Bed linen change"}$j$::jsonb, 'Roupas de cama limpas e levemente perfumadas.', $j${"pt-BR":"Roupas de cama limpas e levemente perfumadas.","es":"Ropa de cama limpia y ligeramente perfumada.","en":"Fresh, lightly scented bed linen."}$j$::jsonb, 'Serviço completo de troca de roupa de cama.', 'service', 'unit', 1, 1, null, null, null, null, true, 3, true, null, null),
  ('f3000000-0000-4000-8000-000000000104', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'room_cleaning', 'Limpeza do quarto', 'Limpeza do quarto', $j${"pt-BR":"Limpeza do quarto","es":"Limpieza de la habitación","en":"Room cleaning"}$j$::jsonb, $j${"pt-BR":"Limpeza do quarto","es":"Limpieza de la habitación","en":"Room cleaning"}$j$::jsonb, 'Arrumação completa do quarto no horário que preferir.', $j${"pt-BR":"Arrumação completa do quarto no horário que preferir.","es":"Limpieza completa de la habitación cuando mejor te venga.","en":"Full room tidying at a time that suits you."}$j$::jsonb, 'Confirmar preferência de horário com o hóspede.', 'service', 'unit', 1, 1, null, null, null, null, true, 4, true, null, null),
  ('f3000000-0000-4000-8000-000000000105', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'extra_pillows', 'Travesseiros extras', 'Travesseiros extras', $j${"pt-BR":"Travesseiros extras","es":"Almohadas extra","en":"Extra pillows"}$j$::jsonb, $j${"pt-BR":"Travesseiros extras","es":"Almohadas extra","en":"Extra pillows"}$j$::jsonb, 'Travesseiros macios ou firmes, como você preferir.', $j${"pt-BR":"Travesseiros macios ou firmes, como você preferir.","es":"Almohadas suaves o firmes, como prefieras.","en":"Soft or firm pillows, just as you like them."}$j$::jsonb, 'Perguntar preferência de firmeza.', 'service', 'unit', 1, 4, null, null, null, null, true, 5, true, null, null),
  ('f3000000-0000-4000-8000-000000000106', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'bathrobe', 'Roupão de banho', 'Roupão de banho', $j${"pt-BR":"Roupão de banho","es":"Albornoz","en":"Bathrobe"}$j$::jsonb, $j${"pt-BR":"Roupão de banho","es":"Albornoz","en":"Bathrobe"}$j$::jsonb, 'Roupão felpudo de algodão, entregue embrulhado.', $j${"pt-BR":"Roupão felpudo de algodão, entregue embrulhado.","es":"Albornoz de algodón, entregado envuelto.","en":"Plush cotton bathrobe, delivered wrapped."}$j$::jsonb, 'Tamanhos disponíveis sob consulta.', 'service', 'unit', 1, 2, null, null, null, null, true, 6, true, null, null),
  ('f3000000-0000-4000-8000-000000000107', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'blankets', 'Cobertores', 'Cobertores', $j${"pt-BR":"Cobertores","es":"Mantas","en":"Blankets"}$j$::jsonb, $j${"pt-BR":"Cobertores","es":"Mantas","en":"Blankets"}$j$::jsonb, 'Cobertor extra de microfibra para noites mais frias.', $j${"pt-BR":"Cobertor extra de microfibra para noites mais frias.","es":"Manta extra de microfibra para noches más frías.","en":"Extra microfibre blanket for cooler nights."}$j$::jsonb, 'Entregar dobrado na embalagem.', 'service', 'unit', 1, 3, null, null, null, null, true, 7, true, null, null),
  ('f3000000-0000-4000-8000-000000000108', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'dental_kit', 'Kit dental', 'Kit dental', $j${"pt-BR":"Kit dental","es":"Kit dental","en":"Dental kit"}$j$::jsonb, $j${"pt-BR":"Kit dental","es":"Kit dental","en":"Dental kit"}$j$::jsonb, 'Escova, creme dental e fio dental descartáveis.', $j${"pt-BR":"Escova, creme dental e fio dental descartáveis.","es":"Cepillo, pasta y hilo dental desechables.","en":"Disposable toothbrush, toothpaste and floss."}$j$::jsonb, 'Kit individual lacrado.', 'service', 'kit', 1, 2, null, null, null, null, true, 8, true, null, null),
  ('f3000000-0000-4000-8000-000000000109', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'hygiene_kit', 'Kit de higiene', 'Kit de higiene', $j${"pt-BR":"Kit de higiene","es":"Kit de higiene","en":"Hygiene kit"}$j$::jsonb, $j${"pt-BR":"Kit de higiene","es":"Kit de higiene","en":"Hygiene kit"}$j$::jsonb, 'Algodão, cotonetes, lixa e touca descartável.', $j${"pt-BR":"Algodão, cotonetes, lixa e touca descartável.","es":"Algodón, bastoncillos, lima y gorro desechable.","en":"Cotton, swabs, nail file and disposable cap."}$j$::jsonb, 'Kit individual de higiene pessoal.', 'service', 'kit', 1, 2, null, null, null, null, true, 9, true, null, null),
  ('f3000000-0000-4000-8000-000000000110', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'iron', 'Ferro de passar', 'Ferro de passar', $j${"pt-BR":"Ferro de passar","es":"Plancha","en":"Iron"}$j$::jsonb, $j${"pt-BR":"Ferro de passar","es":"Plancha","en":"Iron"}$j$::jsonb, 'Ferro de passar roupa a vapor para empréstimo.', $j${"pt-BR":"Ferro de passar roupa a vapor para empréstimo.","es":"Plancha a vapor en préstamo.","en":"Steam iron available on loan."}$j$::jsonb, 'Empréstimo; recolher ao final da estadia.', 'service', 'unit', 1, 1, null, null, null, null, true, 10, true, null, null),
  ('f3000000-0000-4000-8000-000000000111', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000001', 'ironing_board', 'Tábua de passar', 'Tábua de passar', $j${"pt-BR":"Tábua de passar","es":"Tabla de planchar","en":"Ironing board"}$j$::jsonb, $j${"pt-BR":"Tábua de passar","es":"Tabla de planchar","en":"Ironing board"}$j$::jsonb, 'Tábua de passar roupa dobrável para empréstimo.', $j${"pt-BR":"Tábua de passar roupa dobrável para empréstimo.","es":"Tabla de planchar plegable en préstamo.","en":"Foldable ironing board available on loan."}$j$::jsonb, 'Empréstimo; verificar estado da capa.', 'service', 'unit', 1, 1, null, null, null, null, true, 11, true, null, null),
  -- Manutenção
  ('f3000000-0000-4000-8000-000000000201', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'air_conditioning', 'Ar-condicionado com problema', 'Ar-condicionado com problema', $j${"pt-BR":"Ar-condicionado com problema","es":"Aire acondicionado con problema","en":"Air conditioning issue"}$j$::jsonb, $j${"pt-BR":"Ar-condicionado com problema","es":"Aire acondicionado con problema","en":"Air conditioning issue"}$j$::jsonb, 'O ar não gela, faz barulho ou não liga.', $j${"pt-BR":"O ar não gela, faz barulho ou não liga.","es":"No enfría, hace ruido o no enciende.","en":"Not cooling, noisy or not turning on."}$j$::jsonb, 'Reporte de manutenção.', 'maintenance', 'unit', 1, 1, null, null, null, null, true, 1, true, null, null),
  ('f3000000-0000-4000-8000-000000000202', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'leaking_faucet', 'Torneira vazando', 'Torneira vazando', $j${"pt-BR":"Torneira vazando","es":"Grifo goteando","en":"Leaking faucet"}$j$::jsonb, $j${"pt-BR":"Torneira vazando","es":"Grifo goteando","en":"Leaking faucet"}$j$::jsonb, 'Vazamento no banheiro ou na pia.', $j${"pt-BR":"Vazamento no banheiro ou na pia.","es":"Fuga en el baño o en el lavabo.","en":"Leak in the bathroom or sink."}$j$::jsonb, 'Reporte de manutenção.', 'maintenance', 'unit', 1, 1, null, null, null, null, true, 2, true, null, null),
  ('f3000000-0000-4000-8000-000000000203', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'light_bulb', 'Lâmpada queimada', 'Lâmpada queimada', $j${"pt-BR":"Lâmpada queimada","es":"Bombilla fundida","en":"Burnt-out bulb"}$j$::jsonb, $j${"pt-BR":"Lâmpada queimada","es":"Bombilla fundida","en":"Burnt-out bulb"}$j$::jsonb, 'Troca de lâmpada no quarto ou no banheiro.', $j${"pt-BR":"Troca de lâmpada no quarto ou no banheiro.","es":"Cambio de bombilla en la habitación o el baño.","en":"Bulb replacement in the room or bathroom."}$j$::jsonb, 'Reporte de manutenção.', 'maintenance', 'unit', 1, 1, null, null, null, null, true, 3, true, null, null),
  ('f3000000-0000-4000-8000-000000000204', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'tv_signal', 'TV sem sinal', 'TV sem sinal', $j${"pt-BR":"TV sem sinal","es":"TV sin señal","en":"TV with no signal"}$j$::jsonb, $j${"pt-BR":"TV sem sinal","es":"TV sin señal","en":"TV with no signal"}$j$::jsonb, 'Canais fora do ar ou controle sem resposta.', $j${"pt-BR":"Canais fora do ar ou controle sem resposta.","es":"Canales sin señal o mando sin respuesta.","en":"Channels unavailable or remote not responding."}$j$::jsonb, 'Reporte de manutenção.', 'maintenance', 'unit', 1, 1, null, null, null, null, true, 4, true, null, null),
  ('f3000000-0000-4000-8000-000000000205', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'door_lock', 'Fechadura eletrônica com falha', 'Fechadura eletrônica com falha', $j${"pt-BR":"Fechadura eletrônica com falha","es":"Cerradura electrónica con fallo","en":"Electronic lock issue"}$j$::jsonb, $j${"pt-BR":"Fechadura eletrônica com falha","es":"Cerradura electrónica con fallo","en":"Electronic lock issue"}$j$::jsonb, 'O cartão não destranca a porta ou a trava não responde.', $j${"pt-BR":"O cartão não destranca a porta ou a trava não responde.","es":"La tarjeta no abre la puerta o el pestillo no responde.","en":"Key card won't unlock the door or the latch won't respond."}$j$::jsonb, 'Reporte crítico de manutenção.', 'maintenance', 'unit', 1, 1, null, null, null, null, true, 5, true, null, null),
  ('f3000000-0000-4000-8000-000000000206', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'shower_issue', 'Problema no chuveiro', 'Problema no chuveiro', $j${"pt-BR":"Problema no chuveiro","es":"Problema en la ducha","en":"Shower issue"}$j$::jsonb, $j${"pt-BR":"Problema no chuveiro","es":"Problema en la ducha","en":"Shower issue"}$j$::jsonb, 'Água fria, pressão baixa ou ralo entupido.', $j${"pt-BR":"Água fria, pressão baixa ou ralo entupido.","es":"Agua fría, poca presión o desagüe atascado.","en":"Cold water, low pressure or blocked drain."}$j$::jsonb, 'Reporte de manutenção.', 'maintenance', 'unit', 1, 1, null, null, null, null, true, 6, true, null, null),
  ('f3000000-0000-4000-8000-000000000207', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'electrical_issue', 'Problema elétrico', 'Problema elétrico', $j${"pt-BR":"Problema elétrico","es":"Problema eléctrico","en":"Electrical issue"}$j$::jsonb, $j${"pt-BR":"Problema elétrico","es":"Problema eléctrico","en":"Electrical issue"}$j$::jsonb, 'Tomada sem energia, disjuntor desarmado ou faísca.', $j${"pt-BR":"Tomada sem energia, disjuntor desarmado ou faísca.","es":"Enchufe sin corriente, diferencial saltado o chispa.","en":"Dead socket, tripped breaker or sparking."}$j$::jsonb, 'Reporte de manutenção.', 'maintenance', 'unit', 1, 1, null, null, null, null, true, 7, true, null, null),
  ('f3000000-0000-4000-8000-000000000208', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'internet_issue', 'Problema de internet', 'Problema de internet', $j${"pt-BR":"Problema de internet","es":"Problema de internet","en":"Internet issue"}$j$::jsonb, $j${"pt-BR":"Problema de internet","es":"Problema de internet","en":"Internet issue"}$j$::jsonb, 'Wi-Fi lento, sem conexão ou senha não funciona.', $j${"pt-BR":"Wi-Fi lento, sem conexão ou senha não funciona.","es":"Wi-Fi lento, sin conexión o la clave no funciona.","en":"Slow Wi-Fi, no connection or password not working."}$j$::jsonb, 'Reporte de manutenção.', 'maintenance', 'unit', 1, 1, null, null, null, null, true, 8, true, null, null),
  ('f3000000-0000-4000-8000-000000000209', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'extra_bed', 'Solicitação de cama extra', 'Solicitação de cama extra', $j${"pt-BR":"Solicitação de cama extra","es":"Solicitud de cama extra","en":"Extra bed request"}$j$::jsonb, $j${"pt-BR":"Solicitação de cama extra","es":"Solicitud de cama extra","en":"Extra bed request"}$j$::jsonb, 'Cama dobrável extra para o quarto, sujeita à disponibilidade.', $j${"pt-BR":"Cama dobrável extra para o quarto, sujeita à disponibilidade.","es":"Cama plegable extra para la habitación, sujeta a disponibilidad.","en":"Extra foldaway bed, subject to availability."}$j$::jsonb, 'Solicitud de servicio de manutenção.', 'service', 'unit', 1, 1, null, null, null, null, true, 9, true, null, null),
  ('f3000000-0000-4000-8000-000000000210', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000002', 'crib', 'Solicitação de berço', 'Solicitação de berço', $j${"pt-BR":"Solicitação de berço","es":"Solicitud de cuna","en":"Crib request"}$j$::jsonb, $j${"pt-BR":"Solicitação de berço","es":"Solicitud de cuna","en":"Crib request"}$j$::jsonb, 'Berço com roupa de cama infantil, sujeito à disponibilidade.', $j${"pt-BR":"Berço com roupa de cama infantil, sujeito à disponibilidade.","es":"Cuna con ropa de cama infantil, sujeta a disponibilidad.","en":"Crib with children's bedding, subject to availability."}$j$::jsonb, 'Solicitud de servicio de manutenção.', 'service', 'unit', 1, 1, null, null, null, null, true, 10, true, null, null),
  -- Serviço de Quarto
  ('f3000000-0000-4000-8000-000000000301', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'fruit_platter', 'Tábua de frutas', 'Tábua de frutas', $j${"pt-BR":"Tábua de frutas","es":"Tabla de frutas","en":"Fruit platter"}$j$::jsonb, $j${"pt-BR":"Tábua de frutas","es":"Tabla de frutas","en":"Fruit platter"}$j$::jsonb, 'Frutas frescas da estação, cortadas na hora.', $j${"pt-BR":"Frutas frescas da estação, cortadas na hora.","es":"Frutas frescas de temporada, cortadas al momento.","en":"Fresh seasonal fruit, sliced to order."}$j$::jsonb, 'Montar com frutas da estação.', 'service', 'serving', 1, 2, 24.00, 'f2000000-0000-4000-8000-000000000005', 10, 'Serve 1 a 2 pessoas.', true, 1, true, null, null),
  ('f3000000-0000-4000-8000-000000000302', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'natural_sandwich', 'Sanduíche natural', 'Sanduíche natural', $j${"pt-BR":"Sanduíche natural","es":"Sándwich natural","en":"Natural sandwich"}$j$::jsonb, $j${"pt-BR":"Sanduíche natural","es":"Sándwich natural","en":"Natural sandwich"}$j$::jsonb, 'Pão integral, frango desfiado e salada fresca.', $j${"pt-BR":"Pão integral, frango desfiado e salada fresca.","es":"Pan integral, pollo desmenuzado y ensalada fresca.","en":"Wholegrain bread, shredded chicken and fresh salad."}$j$::jsonb, 'Montar na hora; confirmar pão e adicionais.', 'service', 'serving', 1, 3, 28.00, 'f2000000-0000-4000-8000-000000000003', 12, 'Acompanha chips de batata.', true, 2, true, null, null),
  ('f3000000-0000-4000-8000-000000000303', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'orange_juice', 'Suco de laranja', 'Suco de laranja', $j${"pt-BR":"Suco de laranja","es":"Zumo de naranja","en":"Orange juice"}$j$::jsonb, $j${"pt-BR":"Suco de laranja","es":"Zumo de naranja","en":"Orange juice"}$j$::jsonb, 'Suco natural espremido na hora.', $j${"pt-BR":"Suco natural espremido na hora.","es":"Zumo natural recién exprimido.","en":"Freshly squeezed orange juice."}$j$::jsonb, 'Espremer na hora do pedido.', 'service', 'bottle', 1, 4, 14.00, 'f2000000-0000-4000-8000-000000000006', 5, 'Sem adição de açúcar.', true, 3, true, null, null),
  ('f3000000-0000-4000-8000-000000000304', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'tea_and_cookies', 'Chá e biscoitos', 'Chá e biscoitos', $j${"pt-BR":"Chá e biscoitos","es":"Té y galletas","en":"Tea and cookies"}$j$::jsonb, $j${"pt-BR":"Chá e biscoitos","es":"Té y galletas","en":"Tea and cookies"}$j$::jsonb, 'Chá à escolha com biscoitos de manteiga.', $j${"pt-BR":"Chá à escolha com biscoitos de manteiga.","es":"Té a elegir con galletas de mantequilla.","en":"Your choice of tea with butter cookies."}$j$::jsonb, 'Perguntar sabor do chá e acompanhamentos.', 'service', 'serving', 1, 2, 18.00, 'f2000000-0000-4000-8000-000000000007', 8, 'Serve 1 pessoa.', true, 4, true, null, null),
  ('f3000000-0000-4000-8000-000000000305', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'sparkling_water', 'Água com gás', 'Água com gás', $j${"pt-BR":"Água com gás","es":"Agua con gas","en":"Sparkling water"}$j$::jsonb, $j${"pt-BR":"Água com gás","es":"Agua con gas","en":"Sparkling water"}$j$::jsonb, 'Garrafa de água com gás bem gelada.', $j${"pt-BR":"Garrafa de água com gás bem gelada.","es":"Botella de agua con gas bien fría.","en":"Chilled bottle of sparkling water."}$j$::jsonb, 'Servir gelada.', 'service', 'bottle', 1, 6, 9.50, 'f2000000-0000-4000-8000-000000000006', 1, 'Garrafa 330 ml.', true, 5, true, null, null),
  ('f3000000-0000-4000-8000-000000000306', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'house_salad', 'Salada da casa', 'Salada da casa', $j${"pt-BR":"Salada da casa","es":"Ensalada de la casa","en":"House salad"}$j$::jsonb, $j${"pt-BR":"Salada da casa","es":"Ensalada de la casa","en":"House salad"}$j$::jsonb, 'Mix de folhas, tomate, pepino e molho cítrico.', $j${"pt-BR":"Mix de folhas, tomate, pepino e molho cítrico.","es":"Mix de hojas, tomate, pepino y aliño cítrico.","en":"Leaf mix, tomato, cucumber and citrus dressing."}$j$::jsonb, 'Molho separado.', 'service', 'serving', 1, 3, 26.00, 'f2000000-0000-4000-8000-000000000004', 10, null, true, 6, true, null, null),
  ('f3000000-0000-4000-8000-000000000307', 'a0000000-0000-4000-8000-000000000001', null, 'b0000000-0000-4000-8000-000000000003', 'chocolate_mousse', 'Mousse de chocolate', 'Mousse de chocolate', $j${"pt-BR":"Mousse de chocolate","es":"Mousse de chocolate","en":"Chocolate mousse"}$j$::jsonb, $j${"pt-BR":"Mousse de chocolate","es":"Mousse de chocolate","en":"Chocolate mousse"}$j$::jsonb, 'Mousse cremoso de chocolate meio amargo.', $j${"pt-BR":"Mousse cremoso de chocolate meio amargo.","es":"Mousse cremoso de chocolate semiamargo.","en":"Creamy dark chocolate mousse."}$j$::jsonb, 'Manter refrigerado.', 'service', 'serving', 1, 2, 18.00, 'f2000000-0000-4000-8000-000000000005', 5, 'Contém lactose.', true, 7, true, null, null),
  -- Artículo propio de la propiedad demo
  ('f3000000-0000-4000-8000-000000000190', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000001', 'slippers', 'Chinelos', 'Chinelos', $j${"pt-BR":"Chinelos","es":"Zapatillas","en":"Slippers"}$j$::jsonb, $j${"pt-BR":"Chinelos","es":"Zapatillas","en":"Slippers"}$j$::jsonb, 'Chinelos confortáveis de uso interno, lacrados.', $j${"pt-BR":"Chinelos confortáveis de uso interno, lacrados.","es":"Zapatillas cómodas de uso interno, precintadas.","en":"Comfortable indoor slippers, sealed."}$j$::jsonb, 'Artículo exclusivo del Hotel Curitiba Demo.', 'service', 'unit', 1, 2, null, null, null, null, true, 12, true, null, null)
on conflict (id) do update set
  name = excluded.name,
  guest_name = excluded.guest_name,
  name_translations = excluded.name_translations,
  guest_name_translations = excluded.guest_name_translations,
  description = excluded.description,
  description_translations = excluded.description_translations,
  staff_description = excluded.staff_description,
  item_type = excluded.item_type,
  unit = excluded.unit,
  min_quantity = excluded.min_quantity,
  max_quantity = excluded.max_quantity,
  price_amount = excluded.price_amount,
  category_id = excluded.category_id,
  prep_minutes = excluded.prep_minutes,
  guest_info = excluded.guest_info,
  is_active = excluded.is_active,
  sort_order = excluded.sort_order,
  is_available = excluded.is_available,
  unavailable_reason = excluded.unavailable_reason,
  unavailable_until = excluded.unavailable_until;

-- Membresías catálogo ↔ artículo ---------------------------------------------
insert into public.catalog_articles (
  catalog_id, article_id, name_override, guest_name_override,
  description_override, description_translations_override,
  sort_order_override, is_active_override, is_available_override,
  unavailable_reason_override, unavailable_until_override,
  price_override_amount, category_id_override, min_quantity_override, max_quantity_override
)
values
  -- Plantillas de organización
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000101', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000102', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000103', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000104', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000105', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000106', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000107', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000108', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000109', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000110', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000001', 'f3000000-0000-4000-8000-000000000111', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000201', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000202', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000203', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000204', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000205', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000206', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000207', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000208', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000209', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000002', 'f3000000-0000-4000-8000-000000000210', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000003', 'f3000000-0000-4000-8000-000000000301', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000003', 'f3000000-0000-4000-8000-000000000302', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000003', 'f3000000-0000-4000-8000-000000000303', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000003', 'f3000000-0000-4000-8000-000000000304', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000003', 'f3000000-0000-4000-8000-000000000305', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000003', 'f3000000-0000-4000-8000-000000000306', null, null, null, null, null, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000003', 'f3000000-0000-4000-8000-000000000307', null, null, null, null, null, null, null, null, null, null, null, null, null),
  -- Personalizaciones de la propiedad demo (Governança)
  ('f1000000-0000-4000-8000-000000000101', 'f3000000-0000-4000-8000-000000000102', null, 'Kit de amenities Aurora', 'Sabonete, shampoo, condicionador e hidratante da linha Aurora.', $j${"pt-BR":"Sabonete, shampoo, condicionador e hidratante da linha Aurora.","es":"Jabón, champú, acondicionador e hidratante de la línea Aurora.","en":"Soap, shampoo, conditioner and body lotion from the Aurora line."}$j$::jsonb, 2, null, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000101', 'f3000000-0000-4000-8000-000000000111', null, null, null, null, null, false, null, null, null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000101', 'f3000000-0000-4000-8000-000000000190', null, null, null, null, null, null, null, null, null, null, null, null, null),
  -- Personalizaciones de la propiedad demo (Room Service)
  ('f1000000-0000-4000-8000-000000000103', 'f3000000-0000-4000-8000-000000000301', null, null, null, null, null, null, false, 'Sem frutas frescas hoje', null, null, null, null, null),
  ('f1000000-0000-4000-8000-000000000103', 'f3000000-0000-4000-8000-000000000303', null, null, null, null, null, null, null, null, null, 16.00, null, null, null)
on conflict (catalog_id, article_id) do update set
  name_override = excluded.name_override,
  guest_name_override = excluded.guest_name_override,
  description_override = excluded.description_override,
  description_translations_override = excluded.description_translations_override,
  sort_order_override = excluded.sort_order_override,
  is_active_override = excluded.is_active_override,
  is_available_override = excluded.is_available_override,
  unavailable_reason_override = excluded.unavailable_reason_override,
  unavailable_until_override = excluded.unavailable_until_override,
  price_override_amount = excluded.price_override_amount,
  category_id_override = excluded.category_id_override,
  min_quantity_override = excluded.min_quantity_override,
  max_quantity_override = excluded.max_quantity_override;

-- Grupos de variantes (organización) -----------------------------------------
insert into public.article_variant_groups (
  id, organization_id, property_id, article_id, key, name, name_translations,
  description, is_required, min_selections, max_selections, sort_order, is_active
)
values
  ('f4000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001', null, 'f3000000-0000-4000-8000-000000000302', 'bread', 'Tipo de pão', $j${"pt-BR":"Tipo de pão","es":"Tipo de pan","en":"Bread type"}$j$::jsonb, 'Escolha o pão do sanduíche.', true, 1, 1, 1, true),
  ('f4000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', null, 'f3000000-0000-4000-8000-000000000303', 'size', 'Tamanho', $j${"pt-BR":"Tamanho","es":"Tamaño","en":"Size"}$j$::jsonb, 'Escolha o tamanho do suco.', true, 1, 1, 1, true),
  ('f4000000-0000-4000-8000-000000000003', 'a0000000-0000-4000-8000-000000000001', null, 'f3000000-0000-4000-8000-000000000304', 'tea', 'Tipo de chá', $j${"pt-BR":"Tipo de chá","es":"Tipo de té","en":"Tea type"}$j$::jsonb, 'Escolha o chá para acompanhar os biscoitos.', true, 1, 1, 1, true),
  ('f4000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000001', null, 'f3000000-0000-4000-8000-000000000301', 'platter_size', 'Porção', $j${"pt-BR":"Porção","es":"Porción","en":"Serving size"}$j$::jsonb, 'Escolha o tamanho da tábua.', true, 1, 1, 1, true)
on conflict (id) do update set
  name = excluded.name,
  name_translations = excluded.name_translations,
  description = excluded.description,
  is_required = excluded.is_required,
  min_selections = excluded.min_selections,
  max_selections = excluded.max_selections,
  sort_order = excluded.sort_order,
  is_active = excluded.is_active;

insert into public.article_variants (
  id, group_id, key, name, name_translations, description, price_adjustment,
  is_available, sort_order, is_active
)
values
  ('f5000000-0000-4000-8000-000000000101', 'f4000000-0000-4000-8000-000000000001', 'wholegrain', 'Integral', $j${"pt-BR":"Integral","es":"Integral","en":"Wholegrain"}$j$::jsonb, null, 0, true, 1, true),
  ('f5000000-0000-4000-8000-000000000102', 'f4000000-0000-4000-8000-000000000001', 'white', 'Branco', $j${"pt-BR":"Branco","es":"Blanco","en":"White"}$j$::jsonb, null, 0, true, 2, true),
  ('f5000000-0000-4000-8000-000000000103', 'f4000000-0000-4000-8000-000000000001', 'gluten_free', 'Sem glúten', $j${"pt-BR":"Sem glúten","es":"Sin gluten","en":"Gluten-free"}$j$::jsonb, 'Pão sem glúten certificado.', 4.50, true, 3, true),
  ('f5000000-0000-4000-8000-000000000201', 'f4000000-0000-4000-8000-000000000002', 'small', 'Pequeno (300 ml)', $j${"pt-BR":"Pequeno (300 ml)","es":"Pequeño (300 ml)","en":"Small (300 ml)"}$j$::jsonb, null, 0, true, 1, true),
  ('f5000000-0000-4000-8000-000000000202', 'f4000000-0000-4000-8000-000000000002', 'large', 'Grande (500 ml)', $j${"pt-BR":"Grande (500 ml)","es":"Grande (500 ml)","en":"Large (500 ml)"}$j$::jsonb, null, 6.00, true, 2, true),
  ('f5000000-0000-4000-8000-000000000301', 'f4000000-0000-4000-8000-000000000003', 'black', 'Preto', $j${"pt-BR":"Preto","es":"Negro","en":"Black"}$j$::jsonb, null, 0, true, 1, true),
  ('f5000000-0000-4000-8000-000000000302', 'f4000000-0000-4000-8000-000000000003', 'chamomile', 'Camomila', $j${"pt-BR":"Camomila","es":"Manzanilla","en":"Chamomile"}$j$::jsonb, null, 0, true, 2, true),
  ('f5000000-0000-4000-8000-000000000303', 'f4000000-0000-4000-8000-000000000003', 'green', 'Verde', $j${"pt-BR":"Verde","es":"Verde","en":"Green"}$j$::jsonb, null, 0, true, 3, true),
  ('f5000000-0000-4000-8000-000000000401', 'f4000000-0000-4000-8000-000000000004', 'individual', 'Individual', $j${"pt-BR":"Individual","es":"Individual","en":"Individual"}$j$::jsonb, null, 0, true, 1, true),
  ('f5000000-0000-4000-8000-000000000402', 'f4000000-0000-4000-8000-000000000004', 'sharing', 'Para compartilhar', $j${"pt-BR":"Para compartilhar","es":"Para compartir","en":"To share"}$j$::jsonb, 'Serve 2 a 3 pessoas.', 14.00, true, 2, true)
on conflict (id) do update set
  name = excluded.name,
  name_translations = excluded.name_translations,
  description = excluded.description,
  price_adjustment = excluded.price_adjustment,
  is_available = excluded.is_available,
  sort_order = excluded.sort_order,
  is_active = excluded.is_active;

-- Grupos de complementos (organización) --------------------------------------
insert into public.article_addon_groups (
  id, organization_id, property_id, article_id, key, name, name_translations,
  description, is_required, min_selections, max_selections, sort_order, is_active
)
values
  ('f4100000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001', null, 'f3000000-0000-4000-8000-000000000302', 'extras', 'Adicionais', $j${"pt-BR":"Adicionais","es":"Adicionales","en":"Extras"}$j$::jsonb, 'Até dois adicionais para o sanduíche.', false, 0, 2, 1, true),
  ('f4100000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', null, 'f3000000-0000-4000-8000-000000000304', 'tea_extras', 'Acompanhamentos', $j${"pt-BR":"Acompanhamentos","es":"Acompañamientos","en":"Accompaniments"}$j$::jsonb, 'Opcionais para o chá.', false, 0, 2, 1, true)
on conflict (id) do update set
  name = excluded.name,
  name_translations = excluded.name_translations,
  description = excluded.description,
  is_required = excluded.is_required,
  min_selections = excluded.min_selections,
  max_selections = excluded.max_selections,
  sort_order = excluded.sort_order,
  is_active = excluded.is_active;

insert into public.article_addons (
  id, group_id, key, name, name_translations, description, price_amount,
  is_available, sort_order, is_active
)
values
  ('f5100000-0000-4000-8000-000000000101', 'f4100000-0000-4000-8000-000000000001', 'extra_cheese', 'Queijo extra', $j${"pt-BR":"Queijo extra","es":"Queso extra","en":"Extra cheese"}$j$::jsonb, null, 4.00, true, 1, true),
  ('f5100000-0000-4000-8000-000000000102', 'f4100000-0000-4000-8000-000000000001', 'extra_chicken', 'Frango extra', $j${"pt-BR":"Frango extra","es":"Pollo extra","en":"Extra chicken"}$j$::jsonb, null, 6.00, true, 2, true),
  ('f5100000-0000-4000-8000-000000000103', 'f4100000-0000-4000-8000-000000000001', 'avocado', 'Abacate', $j${"pt-BR":"Abacate","es":"Aguacate","en":"Avocado"}$j$::jsonb, null, 5.50, true, 3, true),
  ('f5100000-0000-4000-8000-000000000201', 'f4100000-0000-4000-8000-000000000002', 'honey', 'Mel', $j${"pt-BR":"Mel","es":"Miel","en":"Honey"}$j$::jsonb, null, 2.50, true, 1, true),
  ('f5100000-0000-4000-8000-000000000202', 'f4100000-0000-4000-8000-000000000002', 'lemon', 'Limão', $j${"pt-BR":"Limão","es":"Limón","en":"Lemon"}$j$::jsonb, null, 0, true, 2, true),
  ('f5100000-0000-4000-8000-000000000203', 'f4100000-0000-4000-8000-000000000002', 'extra_cookies', 'Biscoitos extras', $j${"pt-BR":"Biscoitos extras","es":"Galletas extra","en":"Extra cookies"}$j$::jsonb, null, 4.00, true, 3, true)
on conflict (id) do update set
  name = excluded.name,
  name_translations = excluded.name_translations,
  description = excluded.description,
  price_amount = excluded.price_amount,
  is_available = excluded.is_available,
  sort_order = excluded.sort_order,
  is_active = excluded.is_active;

-- ---------------------------------------------------------------------------
-- Usuarios demo de staff (Ficha 05) — SOLO desarrollo local
-- Contraseña común: HotelRequests#2026
-- ---------------------------------------------------------------------------
insert into auth.users (
  id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
  confirmation_token, recovery_token, email_change_token_new, email_change,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
values
  ('d0000000-0000-4000-8000-000000000001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'gestor@hotel-requests.local', extensions.crypt('HotelRequests#2026', extensions.gen_salt('bf')), now(), '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"display_name":"Marina Gestora","locale":"pt-BR"}'::jsonb, now(), now()),
  ('d0000000-0000-4000-8000-000000000002', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'operacoes@hotel-requests.local', extensions.crypt('HotelRequests#2026', extensions.gen_salt('bf')), now(), '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"display_name":"Rafael Operações","locale":"pt-BR"}'::jsonb, now(), now()),
  ('d0000000-0000-4000-8000-000000000003', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'governanca@hotel-requests.local', extensions.crypt('HotelRequests#2026', extensions.gen_salt('bf')), now(), '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"display_name":"Bianca Governança","locale":"pt-BR"}'::jsonb, now(), now()),
  ('d0000000-0000-4000-8000-000000000004', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'manutencao@hotel-requests.local', extensions.crypt('HotelRequests#2026', extensions.gen_salt('bf')), now(), '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"display_name":"Carlos Manutenção","locale":"es"}'::jsonb, now(), now()),
  ('d0000000-0000-4000-8000-000000000005', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'roomservice@hotel-requests.local', extensions.crypt('HotelRequests#2026', extensions.gen_salt('bf')), now(), '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"display_name":"Sofia Room Service","locale":"en"}'::jsonb, now(), now()),
  ('d0000000-0000-4000-8000-000000000006', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'operador@hotel-requests.local', extensions.crypt('HotelRequests#2026', extensions.gen_salt('bf')), now(), '', '', '', '', '{"provider":"email","providers":["email"]}'::jsonb, '{"display_name":"João Operador","locale":"pt-BR"}'::jsonb, now(), now())
on conflict (id) do update set
  encrypted_password = excluded.encrypted_password,
  email_confirmed_at = excluded.email_confirmed_at,
  confirmation_token = excluded.confirmation_token,
  recovery_token = excluded.recovery_token,
  email_change_token_new = excluded.email_change_token_new,
  email_change = excluded.email_change,
  raw_app_meta_data = excluded.raw_app_meta_data,
  raw_user_meta_data = excluded.raw_user_meta_data,
  updated_at = excluded.updated_at;

insert into auth.identities (
  provider_id, user_id, identity_data, provider, last_sign_in_at, created_at, updated_at
)
values
  ('d0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001', '{"sub":"d0000000-0000-4000-8000-000000000001","email":"gestor@hotel-requests.local","email_verified":true}'::jsonb, 'email', now(), now(), now()),
  ('d0000000-0000-4000-8000-000000000002', 'd0000000-0000-4000-8000-000000000002', '{"sub":"d0000000-0000-4000-8000-000000000002","email":"operacoes@hotel-requests.local","email_verified":true}'::jsonb, 'email', now(), now(), now()),
  ('d0000000-0000-4000-8000-000000000003', 'd0000000-0000-4000-8000-000000000003', '{"sub":"d0000000-0000-4000-8000-000000000003","email":"governanca@hotel-requests.local","email_verified":true}'::jsonb, 'email', now(), now(), now()),
  ('d0000000-0000-4000-8000-000000000004', 'd0000000-0000-4000-8000-000000000004', '{"sub":"d0000000-0000-4000-8000-000000000004","email":"manutencao@hotel-requests.local","email_verified":true}'::jsonb, 'email', now(), now(), now()),
  ('d0000000-0000-4000-8000-000000000005', 'd0000000-0000-4000-8000-000000000005', '{"sub":"d0000000-0000-4000-8000-000000000005","email":"roomservice@hotel-requests.local","email_verified":true}'::jsonb, 'email', now(), now(), now()),
  ('d0000000-0000-4000-8000-000000000006', 'd0000000-0000-4000-8000-000000000006', '{"sub":"d0000000-0000-4000-8000-000000000006","email":"operador@hotel-requests.local","email_verified":true}'::jsonb, 'email', now(), now(), now())
on conflict (provider_id, provider) do update set
  identity_data = excluded.identity_data,
  updated_at = excluded.updated_at;

insert into public.organization_memberships (id, organization_id, user_id) values
  ('d1000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001'),
  ('d1000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000002'),
  ('d1000000-0000-4000-8000-000000000003', 'a0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000003'),
  ('d1000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000004'),
  ('d1000000-0000-4000-8000-000000000005', 'a0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000005'),
  ('d1000000-0000-4000-8000-000000000006', 'a0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000006')
on conflict (id) do nothing;

insert into public.property_memberships (id, organization_id, property_id, user_id) values
  ('d2000000-0000-4000-8000-000000000002', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000002'),
  ('d2000000-0000-4000-8000-000000000003', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000003'),
  ('d2000000-0000-4000-8000-000000000004', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000004'),
  ('d2000000-0000-4000-8000-000000000005', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000005'),
  ('d2000000-0000-4000-8000-000000000006', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000006')
on conflict (id) do nothing;

insert into public.role_assignments (
  id, user_id, role_key, scope_type, organization_id, property_id,
  property_department_id, granted_by
) values
  ('d3000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001', 'organization_admin', 'organization', 'a0000000-0000-4000-8000-000000000001', null, null, 'd0000000-0000-4000-8000-000000000006'),
  ('d3000000-0000-4000-8000-000000000002', 'd0000000-0000-4000-8000-000000000002', 'operations_admin', 'property', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', null, 'd0000000-0000-4000-8000-000000000001'),
  ('d3000000-0000-4000-8000-000000000003', 'd0000000-0000-4000-8000-000000000003', 'department_admin', 'department', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000001'),
  ('d3000000-0000-4000-8000-000000000004', 'd0000000-0000-4000-8000-000000000004', 'department_admin', 'department', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000002', 'd0000000-0000-4000-8000-000000000001'),
  ('d3000000-0000-4000-8000-000000000005', 'd0000000-0000-4000-8000-000000000005', 'department_admin', 'department', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000003', 'd0000000-0000-4000-8000-000000000001'),
  ('d3000000-0000-4000-8000-000000000006', 'd0000000-0000-4000-8000-000000000006', 'operator', 'department', 'a0000000-0000-4000-8000-000000000001', 'a1000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000003', 'd0000000-0000-4000-8000-000000000001')
on conflict (id) do nothing;


commit;
