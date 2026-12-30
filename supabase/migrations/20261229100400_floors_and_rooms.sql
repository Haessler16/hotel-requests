-- ============================================================================
-- Hotel Requests · Ficha 02
-- 005 · floors y rooms
--
-- - Cada piso pertenece a una propiedad (y organización) mediante FK compuesta.
-- - La numeración de pisos es libre por propiedad (no se asume 1..N igual en
--   todos los hoteles).
-- - Cada habitación pertenece a una propiedad y, opcionalmente, a un piso de
--   ESA misma propiedad/organización (FK compuesta triple).
-- - `room_number` es único dentro de una propiedad; el mismo número puede
--   existir en otra propiedad sin colisión.
-- - Sin `stays` todavía (Ficha 04). Las FK usan RESTRICT para no borrar
--   propiedades/pisos con datos operativos.
-- ============================================================================

create table public.floors (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid not null,
  name text not null,
  floor_number integer not null,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_floors_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_floors_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  constraint uq_floors_property_floor_number unique (property_id, floor_number),
  -- Objetivo de la FK compuesta de rooms: garantiza que el piso pertenezca a
  -- la misma propiedad y organización que la habitación.
  constraint uq_floors_id_property_organization unique (id, property_id, organization_id),
  constraint floors_name_not_blank
    check (length(btrim(name)) between 1 and 80),
  constraint floors_floor_number_range
    check (floor_number between -10 and 200),
  constraint floors_sort_order_range
    check (sort_order between 0 and 10000)
);

comment on table public.floors is
  'Pisos de una propiedad; la numeración y el orden son libres por hotel.';
comment on column public.floors.floor_number is
  'Número de piso tal como lo usa el hotel (p. ej. 1, 2, 3, 0, -1).';

create index idx_floors_organization_id on public.floors (organization_id);

create trigger trg_floors_set_updated_at
  before update on public.floors
  for each row execute function app.set_updated_at();

create trigger trg_floors_immutable_tenant
  before update on public.floors
  for each row execute function app.enforce_immutable_columns('organization_id', 'property_id');

-- ---------------------------------------------------------------------------
-- Habitaciones
-- ---------------------------------------------------------------------------

create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  property_id uuid not null,
  floor_id uuid,
  room_number text not null,
  room_type text,
  status text not null default 'active',
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint fk_rooms_organization
    foreign key (organization_id) references public.organizations (id)
    on update restrict on delete restrict,
  constraint fk_rooms_property_tenant
    foreign key (property_id, organization_id) references public.properties (id, organization_id)
    on update restrict on delete restrict,
  -- MATCH SIMPLE: si floor_id es NULL la FK no se comprueba; si no es NULL,
  -- exige que (floor_id, property_id, organization_id) exista en floors.
  constraint fk_rooms_floor_tenant
    foreign key (floor_id, property_id, organization_id)
    references public.floors (id, property_id, organization_id)
    on update restrict on delete restrict,
  constraint uq_rooms_property_room_number unique (property_id, room_number),
  constraint rooms_room_number_format
    check (
      room_number = btrim(room_number)
      and length(room_number) between 1 and 20
      and room_number ~ '^[A-Za-z0-9][A-Za-z0-9._-]*$'
    ),
  constraint rooms_room_type_not_blank
    check (room_type is null or length(btrim(room_type)) between 1 and 80),
  constraint rooms_status_check
    check (status in ('active', 'inactive')),
  constraint rooms_metadata_object
    check (jsonb_typeof(metadata) = 'object' and octet_length(metadata::text) <= 2048)
);

comment on table public.rooms is
  'Habitaciones físicas de una propiedad. Las estancias (stays) se añadirán en la Ficha 04.';
comment on column public.rooms.floor_id is
  'Piso de la habitación (opcional), obligatoriamente de la misma propiedad y organización.';
comment on column public.rooms.room_type is
  'Tipo de habitación opcional y libre (p. ej. standard, superior, deluxe).';
comment on column public.rooms.status is
  'Ciclo de vida lógico: active | inactive (preferido frente a DELETE).';
comment on column public.rooms.metadata is
  'Información complementaria acotada (objeto JSON ≤ 2048 bytes); no sustituye relaciones.';

create index idx_rooms_organization_id on public.rooms (organization_id);
-- Soporte a búsquedas/listados por piso dentro de la propiedad y a la FK
-- compuesta (floor_id, property_id, organization_id) en borrados/updates.
create index idx_rooms_floor_tenant
  on public.rooms (floor_id, property_id, organization_id)
  where floor_id is not null;
-- uq_rooms_property_room_number ya cubre (property_id, room_number): búsqueda
-- exacta de habitación por propiedad y listado ordenado por número.

create trigger trg_rooms_set_updated_at
  before update on public.rooms
  for each row execute function app.set_updated_at();

create trigger trg_rooms_immutable_tenant
  before update on public.rooms
  for each row execute function app.enforce_immutable_columns('organization_id', 'property_id');
