-- ============================================================================
-- Hotel Requests · Ficha 02
-- 007 · RLS preliminar y privilegios
--
-- Estado de esta ficha (deliberadamente restrictivo):
--   - RLS habilitado en las 12 tablas de public.
--   - CERO políticas: toda lectura/escritura con anon/authenticated queda
--     denegada por defecto (SELECT devuelve 0 filas; INSERT/UPDATE/DELETE
--     fallan o no afectan filas). La Ficha 03 añadirá membresías y políticas
--     basadas en el usuario autenticado.
--   - Sin privilegios de tabla/esquema/función para anon, authenticated ni
--     PUBLIC sobre objetos de negocio. Se concederán explícitamente junto con
--     las políticas en la Ficha 03.
--   - service_role (solo servidor, nunca en cliente) conserva acceso para
--     tareas administrativas y pruebas; en Supabase tiene BYPASSRLS.
--   - Las funciones de negocio de public son SECURITY INVOKER y las vistas
--     usan security_invoker = true: la RLS de quien consulta siempre aplica.
--   - Las funciones de trigger viven en el esquema app (no expuesto por la
--     API) y necesitan EXECUTE para el rol que ejecuta la escritura.
-- ============================================================================

alter table public.organizations enable row level security;
alter table public.properties enable row level security;
alter table public.setting_definitions enable row level security;
alter table public.organization_settings enable row level security;
alter table public.property_settings enable row level security;
alter table public.departments enable row level security;
alter table public.property_departments enable row level security;
alter table public.floors enable row level security;
alter table public.rooms enable row level security;
alter table public.catalogs enable row level security;
alter table public.articles enable row level security;
alter table public.catalog_articles enable row level security;

comment on table public.organizations is
  'Tenant raíz del SaaS: cadena hotelera u hotel independiente. RLS habilitado sin políticas (Ficha 03).';

-- ---------------------------------------------------------------------------
-- Revocación de privilegios por defecto en public
-- ---------------------------------------------------------------------------

revoke all on all tables in schema public from public, anon, authenticated;
revoke all on all sequences in schema public from public, anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;
revoke create on schema public from public, anon, authenticated;

-- Supabase concede por defecto privilegios a anon/authenticated sobre objetos
-- nuevos creados por `postgres` en public. Se revocan esos defaults para que
-- las próximas migraciones deban conceder privilegios explícitamente (junto
-- con sus políticas RLS) en lugar de heredar exposición accidental.
-- service_role conserva sus privilegios por defecto (solo servidor).
alter default privileges in schema public
  revoke all on tables from anon, authenticated;
alter default privileges in schema public
  revoke all on sequences from anon, authenticated;
alter default privileges in schema public
  revoke all on functions from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- service_role: acceso administrativo de servidor
-- ---------------------------------------------------------------------------

grant usage on schema public to service_role;
grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;
grant execute on all functions in schema public to service_role;

-- ---------------------------------------------------------------------------
-- Esquema interno app (triggers/validaciones): no expuesto en la API
-- ---------------------------------------------------------------------------

revoke all on schema app from public, anon, authenticated;
revoke all on all functions in schema app from public, anon, authenticated;

-- authenticated necesita poder ejecutar las funciones de trigger cuando en
-- la Ficha 03 se le conceda INSERT/UPDATE sobre las tablas; anon nunca.
grant usage on schema app to authenticated, service_role;
grant execute on all functions in schema app to authenticated, service_role;

alter default privileges in schema app
  revoke execute on functions from public;
alter default privileges in schema app
  grant execute on functions to authenticated, service_role;
