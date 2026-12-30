-- ============================================================================
-- Hotel Requests · Ficha 02
-- 001 · Esquema interno `app` y helpers de trigger
--
-- `app` no está expuesto en la API (PostgREST solo expone `public` y
-- `graphql_public`). Aquí viven funciones de trigger y validaciones internas.
-- ============================================================================

create schema if not exists app;

comment on schema app is
  'Esquema interno de apoyo (triggers y validaciones). No exponer en la API pública.';

-- Trigger genérico para mantener `updated_at` en las tablas que lo tienen.
create or replace function app.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

comment on function app.set_updated_at() is
  'Asigna now() a NEW.updated_at antes de cada UPDATE.';

-- Trigger reutilizable de inmutabilidad de columnas.
-- Se invoca con los nombres de columna como argumentos:
--   create trigger ... execute function app.enforce_immutable_columns('organization_id', 'property_id');
-- Compara NEW y OLD como JSONB para no necesitar una función por tabla.
create or replace function app.enforce_immutable_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_column text;
begin
  if tg_op <> 'UPDATE' then
    return new;
  end if;

  foreach v_column in array tg_argv loop
    if (pg_catalog.to_jsonb(new) -> v_column)
       is distinct from (pg_catalog.to_jsonb(old) -> v_column) then
      raise exception using
        errcode = '23514',
        message = pg_catalog.format(
          'column %I is immutable on table %I',
          v_column,
          tg_table_name
        ),
        constraint = pg_catalog.format('%s_immutable', v_column);
    end if;
  end loop;

  return new;
end;
$$;

comment on function app.enforce_immutable_columns() is
  'Rechaza cambios en las columnas indicadas como argumentos del trigger.';
