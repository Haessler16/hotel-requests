# Multi-tenancy

Hotel Requests está pensado como un SaaS para cadenas hoteleras y hoteles independientes. Este documento describe el modelo conceptual, cómo se refleja (y se limita) en la Ficha 01 y el esquema/RLS propuestos para la futura integración con Supabase.

> **Nada de lo descrito como “futuro” está implementado en esta ficha**: no hay migraciones, tablas, RLS, auth ni backend. Es una propuesta de diseño para revisión.

## Modelo conceptual

```text
Organization (tenant raíz: cadena hotelera u hotel independiente)
└─ Property (hotel / propiedad física)
   ├─ Rooms (habitaciones)
   ├─ Departments (departamentos operativos de la propiedad)
   ├─ Catalogs / Articles (catálogo efectivo = plantilla de organización + ajustes de propiedad)
   ├─ Memberships (usuarios con rol en la propiedad u organización)
   └─ Service Requests (solicitudes de habitaciones de la propiedad)
      └─ Request Items (líneas con snapshot del artículo)
Notifications (por propiedad, con audiencia lógica)
```

- **Tenant = organización**. Una propiedad siempre pertenece a una organización.
- **Aislamiento operativo = propiedad**. Dos hoteles de la misma cadena no comparten solicitudes, habitaciones ni personal; sí pueden compartir plantillas de catálogo y configuración de organización.
- **Claves estables**: `departments.key` (`housekeeping`, `maintenance`, `room_service`) y `articles.key` no se traducen ni se renombran; los nombres visibles viven en campos localizados.
- **Datos localizados**: nombres/descripciones de propiedades, departamentos, tipos de habitación, catálogos y artículos son `LocalizedText` (`pt-BR`, `es`, `en`).

## Cómo se representa en la Ficha 01

La demo es **single-tenant y single-property**, con datos estáticos en `src/mocks/data/`:

| Entidad | Valor demo |
| --- | --- |
| Organización | `org-grupo-aurora` · Grupo Aurora Hotéis |
| Propiedad | `prop-aurora-rio` · Aurora Boutique Hotel (Río de Janeiro, BR) |
| Habitaciones | 108, 201, 210, 304, 305, 412 |
| Departamento demo | `room-304` (Suíte Aurora) |
| Departamentos | `housekeeping`, `maintenance`, `room_service` |
| Usuarios | huésped `user-guest`; staff de recepción y un responsable por departamento (`src/mocks/data/users.ts`) |

Aun siendo estáticos, los tipos ya incluyen `organizationId` y `propertyId` en propiedades, departamentos, catálogos, solicitudes y notificaciones, y el seed los rellena. Los usuarios demo (`DemoUser`) tienen `role`, `propertyId` y `departmentKey` para dar contexto visual; **no autentican ni autorizan**.

Limitaciones actuales:

- No hay selector de organización/propiedad ni forma de crear otra.
- Un único catálogo y una única propiedad; no se puede desactivar un departamento desde UI.
- Las rutas `/demo/department` y `/demo/reception` no exigen rol ni autenticación: cualquiera puede abrirlas y operar. Son una demo, no un control de acceso.

## Herencia de catálogos

Regla implementada en `src/modules/catalogs/resolve-catalog.ts` (`resolveEffectiveCatalog`) y consumida por `useEffectiveCatalog()` y por la validación de creación:

1. Si `property.settings.inheritCatalogsFromOrganization` es `true`, se toman los catálogos activos de la organización (`source: "organization"`, `propertyId: null`) del departamento.
2. Se añaden los catálogos activos propios de la propiedad (`source: "property"`, `propertyId` coincidente).
3. Se fusionan por `article.key`: un artículo de la propiedad **reemplaza** al heredado con la misma clave; el resultado conserva la clave pero usa nombre/descripción/orden de la propiedad. Un artículo con `isActive: false` queda oculto (permite “borrar” un heredado sin tocar la plantilla).
4. Se excluyen artículos inactivos y se ordena por `sortOrder` (desempate por `key`).

Ejemplo de la demo (Governança): la plantilla de organización aporta `extra_towels`, `amenities_kit`, `bed_linen_change`, `room_cleaning`, `extra_pillows`. La propiedad añade `bathrobe` y sobrescribe `amenities_kit` → *Kit de amenities Aurora*. El catálogo efectivo queda con 6 artículos y `source: "merged"`.

Los demás departamentos usan solo la plantilla de organización (`source: "organization"`). En Supabase, la misma función puede aplicarse sobre las filas obtenidas por consulta o sustituirse por una vista SQL equivalente sin cambiar a los consumidores.

## Esquema propuesto para Supabase

Esquema orientativo (PostgreSQL). No se incluye como migración en esta ficha; está pensado para revisarse antes de implementar.

```sql
-- Tenants y propiedades
create table organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  default_locale text not null default 'pt-BR',
  settings jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table properties (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references organizations(id) on delete cascade,
  name text not null,
  slug text not null,
  city text,
  country text,
  description jsonb not null default '{}'::jsonb,   -- LocalizedText
  settings jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (organization_id, slug)
);

-- Membresías: quién pertenece a qué tenant/propiedad y con qué rol
create table memberships (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  organization_id uuid not null references organizations(id) on delete cascade,
  property_id uuid references properties(id) on delete cascade, -- null = alcance organización
  role text not null check (role in ('org_admin','property_manager','reception','housekeeping','maintenance','room_service')),
  department_key text check (department_key in ('housekeeping','maintenance','room_service')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (user_id, organization_id, property_id, role, department_key)
);

-- Habitaciones y departamentos
create table rooms (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references properties(id) on delete cascade,
  number text not null,
  floor int,
  type jsonb not null default '{}'::jsonb,
  is_active boolean not null default true,
  unique (property_id, number)
);

create table departments (
  id uuid primary key default gen_random_uuid(),
  property_id uuid not null references properties(id) on delete cascade,
  key text not null check (key in ('housekeeping','maintenance','room_service')),
  name jsonb not null,
  description jsonb not null default '{}'::jsonb,
  is_active boolean not null default true,
  sort_order int not null default 0,
  unique (property_id, key)
);

-- Catálogos: plantillas de organización y ajustes de propiedad
create table articles (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references organizations(id) on delete cascade,
  property_id uuid references properties(id) on delete cascade, -- null = artículo de organización
  key text not null,
  name jsonb not null,
  description jsonb not null default '{}'::jsonb,
  is_active boolean not null default true,
  sort_order int not null default 0
);
-- Unicidad de key por ámbito (organización o propiedad)
create unique index articles_org_key_uniq on articles (organization_id, key) where property_id is null;
create unique index articles_prop_key_uniq on articles (organization_id, property_id, key) where property_id is not null;

create table catalogs (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references organizations(id) on delete cascade,
  property_id uuid references properties(id) on delete cascade, -- null = plantilla de organización
  department_key text not null check (department_key in ('housekeeping','maintenance','room_service')),
  name jsonb not null,
  is_active boolean not null default true,
  unique (organization_id, property_id, department_key)
);

create table catalog_items (
  catalog_id uuid not null references catalogs(id) on delete cascade,
  article_id uuid not null references articles(id) on delete cascade,
  primary key (catalog_id, article_id)
);

-- Solicitudes
create table service_requests (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references organizations(id) on delete cascade,
  property_id uuid not null references properties(id) on delete cascade,
  code text not null,
  room_id uuid not null references rooms(id),
  room_number text not null,
  department_key text not null check (department_key in ('housekeeping','maintenance','room_service')),
  status text not null default 'pending' check (status in ('pending','preparing','on_the_way','completed')),
  priority text not null default 'normal' check (priority in ('low','normal','high','urgent')),
  note text check (char_length(note) <= 280),
  created_by uuid,                      -- auth.users.id del huésped/staff, o null si sesión ligera
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz,
  unique (property_id, code)
);

create index service_requests_property_created_idx
  on service_requests (property_id, created_at desc);
create index service_requests_property_dept_status_idx
  on service_requests (property_id, department_key, status);
create index service_requests_property_room_idx
  on service_requests (property_id, room_id, created_at desc);

create table service_request_items (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references service_requests(id) on delete cascade,
  article_id uuid,
  article_key text not null,
  name jsonb not null,                  -- snapshot del nombre al crear
  quantity int not null check (quantity between 1 and 20),
  constraint service_request_items_quantity_rule check (quantity <= 20)
);

-- Notificaciones
create table notifications (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references organizations(id) on delete cascade,
  property_id uuid not null references properties(id) on delete cascade,
  request_id uuid references service_requests(id) on delete cascade,
  type text not null check (type in ('new_request','status_change','general')),
  audience text[] not null,             -- ['reception','housekeeping',…]
  payload jsonb not null,
  created_at timestamptz not null default now()
);

create index notifications_property_created_idx
  on notifications (property_id, created_at desc);

create table notification_reads (
  notification_id uuid not null references notifications(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (notification_id, user_id)
);
```

Notas de diseño:

- **Código secuencial por propiedad** (`SR-####`): en producción conviene una secuencia por propiedad o una función transaccional (`next_request_code(property_id)`) para evitar carreras. El mock lo resuelve con un contador en memoria.
- **Snapshot de artículos**: `service_request_items` guarda `article_key` y `name` para que cambiar el catálogo no reescriba el histórico. `article_id` es referencia débil (puede quedar nulo si se elimina el artículo).
- **`audience` como array** simplifica la consulta local; en SQL conviene una tabla `notification_audiences(notification_id, audience_key)` con índice para RLS y Realtime, o mantener el array con índice GIN. La propuesta usa array para brevedad; la variante normalizada es preferible si la audiencia crece.
- **Lectura por usuario**: en la demo `readAt` es global por notificación (demo de un solo usuario). En producción debe ser por usuario (`notification_reads`) para que la lectura de recepción no marque como leída la del departamento.
- Las notificaciones generales pueden tener `request_id = null`.
- `settings` jsonb de organización/propiedad replica `Organization.settings` y `PropertySettings` (`locale`, `timezone`, `currency`, `enabledDepartments`, `inheritCatalogsFromOrganization`).

## Roles y permisos previstos

| Rol | Alcance | Capacidades esperadas |
| --- | --- | --- |
| Huésped | Habitación / estadía | Crear solicitudes de su habitación y ver las suyas. Sin acceso a paneles. |
| `reception` | Propiedad | Ver todas las solicitudes y notificaciones de recepción; avance de estados (decisión pendiente). |
| `housekeeping` / `maintenance` / `room_service` | Propiedad + departamento | Ver y avanzar solicitudes de su departamento; notificaciones de su ámbito. |
| `property_manager` | Propiedad | Configurar catálogos, habitaciones, personal y ver todo. |
| `org_admin` | Organización | Gestionar propiedades, plantillas de catálogo y membresías. |

En la Ficha 01 **ningún rol se aplica**: los usuarios demo son etiquetas visuales y las rutas son abiertas. La autorización real deberá vivir en RLS y en comprobaciones de servidor, nunca solo en la UI.

## Row Level Security (RLS)

Principios para la futura integración (Postgres/Supabase):

1. **RLS activado en todas las tablas expuestas** (`organizations`, `properties`, `memberships`, `rooms`, `departments`, `articles`, `catalogs`, `catalog_items`, `service_requests`, `service_request_items`, `notifications`, `notification_reads`). Sin política = denegado por defecto.
2. **Los claims salen de `auth.uid()` y `memberships`**, no de metadatos editables por el usuario (`user_metadata`). Funciones `security definer` estables con `search_path` fijado para evitar recursión en `memberships`.
3. **Aislamiento por propiedad**: las tablas operativas se filtran por pertenencia a la propiedad; las plantillas de organización se leen por pertenencia a la organización. Escrituras administrativas, por rol `org_admin` / `property_manager`.
4. **Insert de huésped restringido**: solo para la habitación/estadía activa y con `status = 'pending'`, prioridad y ítems validados; nunca permitir fijar `code`, `organization_id` ni `property_id` arbitrarios (idealmente vía RPC `security definer` que derive todo del contexto).
5. **Transiciones de estado**: validar en base de datos (trigger o RPC) que el salto es `pending → preparing → on_the_way → completed`, que el usuario pertenece al departamento (o recepción/manager si se aprueba) y `property_id`/`organization_id` no cambian. No confiar en la UI.
6. **Notificaciones**: el staff ve las de su propiedad cuya audiencia incluye su rol/departamento; los huéspedes no ven notificaciones internas. `notification_reads` solo permite insertar/leer filas propias (`user_id = auth.uid()`).
7. **Catálogos**: lectura de plantillas de la organización y de la propiedad propia; escritura solo `org_admin` (plantillas) / `property_manager` (ajustes de su propiedad).
8. **Funciones privilegiadas** (crear notificaciones, generar códigos, Web Push): en RPC/Edge Functions con `service_role` del lado servidor, nunca desde el navegador.

Esquema orientativo de helpers y políticas (ilustrativo, no ejecutado):

```sql
-- Helpers (security definer, search_path fijado, sin recursión)
create or replace function public.is_org_member(target_org uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from memberships m
    where m.user_id = auth.uid() and m.organization_id = target_org and m.is_active
  );
$$;

create or replace function public.has_property_role(target_property uuid, allowed_roles text[])
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from memberships m
    where m.user_id = auth.uid()
      and m.is_active
      and m.property_id = target_property
      and m.role = any(allowed_roles)
  );
$$;

create or replace function public.is_department_member(target_property uuid, target_department text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from memberships m
    where m.user_id = auth.uid()
      and m.is_active
      and m.property_id = target_property
      and m.role = target_department
      and m.department_key = target_department
  );
$$;

alter table service_requests enable row level security;

create policy "service_requests_select_scoped"
on service_requests for select to authenticated
using (
  has_property_role(property_id, array['org_admin','property_manager','reception'])
  or is_department_member(property_id, department_key)
  -- huésped: filas creadas por él (o por su room_id si la sesión es por habitación)
  or created_by = auth.uid()
);

create policy "service_requests_insert_guest"
on service_requests for insert to authenticated
with check (
  status = 'pending'
  and created_by = auth.uid()
  and is_org_member(organization_id)
  -- validación de propiedad/habitación/estadía vía RPC o policy adicional
);

create policy "service_requests_update_department"
on service_requests for update to authenticated
using (
  has_property_role(property_id, array['org_admin','property_manager'])
  or is_department_member(property_id, department_key)
)
with check (
  has_property_role(property_id, array['org_admin','property_manager'])
  or is_department_member(property_id, department_key)
  -- trigger BEFORE UPDATE valida la transición y campos inmutables
);

alter table notifications enable row level security;

create policy "notifications_select_audience"
on notifications for select to authenticated
using (
  has_property_role(property_id, array['org_admin','property_manager'])
  or ('reception' = any(audience)
      and has_property_role(property_id, array['reception']))
  or exists (
    select 1 from memberships m
    where m.user_id = auth.uid() and m.is_active
      and m.property_id = notifications.property_id
      and m.department_key = any(audience)
  )
);
```

Las políticas anteriores son un punto de partida: antes de production hay que probar cada una con usuarios reales de distintos tenants y propiedades (incluidos intentos de acceso cruzado), y complementar con triggers/RPC para invariantes que RLS no cubre por sí sola (transiciones, inmutabilidad de tenant, generación de códigos, notificaciones).

## Audiencia de notificaciones y Realtime

- Cada notificación lleva `audience`: `["reception", <departmentKey>]` para eventos de solicitud y todos los ámbitos de staff para avisos generales.
- En la UI, la campana de recepción consulta el ámbito `reception` y la del panel departamental el departamento activo. En Supabase, la consulta se filtra por audiencia + RLS.
- Realtime (futuro) puede suscribirse a `service_requests` y `notifications` filtrado por `property_id`, pero **RLS sigue aplicando** a cada evento; no se debe confiar en el filtro de Realtime como control de acceso.
- Las notificaciones push (Web Push) se añadirán como canal adicional desde una Edge Function; ver [NOTIFICATIONS.md](../notifications/NOTIFICATIONS.md).

## Pasos sugeridos de migración

1. Revisar y aprobar este modelo (tablas, roles, política de transiciones y alcance de avisos).
2. Crear migraciones SQL en Supabase (esquema + índices + triggers + RPC + políticas RLS) y seed de desarrollo.
3. Configurar Supabase Auth para staff (magic link/SSO) y decidir el mecanismo de sesión de huésped (enlace/QR por habitación, código corto de estadía o login ligero).
4. Implementar la fábrica `createSupabaseRepositories()` con los mismos contratos y sustituir la inyección en `AppProviders`.
5. Resolver idioma y tenant activos desde sesión/propiedad; retirar el marco DEMO.
6. Añadir pruebas de aislamiento (dos organizaciones, dos propiedades) y de RLS antes de abrir a usuarios reales.
7. Solo después: Web Push, Realtime y analítica.

## Preguntas abiertas

- ¿El huésped se identificará por enlace/QR por habitación, código corto de estadía o login ligero? Determina `created_by`, políticas de lectura y cómo se protege la creación de solicitudes.
- ¿Recepción puede avanzar estados o solo el departamento responsable? Determina las políticas de `UPDATE`.
- ¿Los avisos generales se gestionan por propiedad o por organización? Determina si `notifications.property_id` es obligatorio para avisos generales.
- ¿Se mantiene la transición lineal o se permiten saltos/retrocesos con rol supervisor?
- ¿Se necesita historial/auditoría de cambios de estado (`request_events`) desde el inicio o puede añadirse después?
