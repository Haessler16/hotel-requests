# Herencia de catálogos — Ficha 05

Reglas de convivencia entre la **plantilla de la organización** y la **personalización de cada propiedad**. El principio rector es que una propiedad **nunca modifica filas de la organización**: personaliza creando/actualizando filas locales o overrides, y puede desactivar localmente sin afectar al resto de propiedades. Los resolvers componen la vista efectiva en lectura.

> Ver también [CATALOGS.md](CATALOGS.md) para el modelo completo, [SCHEMA.md](../database/SCHEMA.md) para columnas/constraints y [RELATIONSHIPS.md](../database/RELATIONSHIPS.md) para integridad referencial.

## 1. Ámbitos y propietario de cada fila

| Tabla | Fila de organización | Fila de propiedad | Inmutabilidad |
| --- | --- | --- | --- |
| `catalogs` | `property_id IS NULL` (`scope = organization`); única por `(organization_id, department_id)` | `property_id IS NOT NULL` (`scope = property`); única por `(property_id, department_id)` | `scope` y `property_id` inmutables (trigger) |
| `catalog_categories` | `property_id IS NULL` | `property_id = property` | `scope`, `key`, `property_id` inmutables |
| `articles` | `property_id IS NULL` (compartido) | `property_id = property` (propio) | `scope`/`property_id` coherentes con el catálogo; trigger de reglas de categoría |
| `catalog_articles` | fila de plantilla del catálogo de org: **sin overrides** | fila local del catálogo de propiedad: solo artículo propio o compartido | trigger `trg_catalog_articles_enforce_rules` (`app.enforce_catalog_article_rules`) |
| `article_variant_groups` / `article_addon_groups` | `property_id IS NULL`; solo para artículos **compartidos** | `property_id = property`; para artículo propio o compartido | `scope`, `key`, `property_id`, `article_id` inmutables |
| `article_variants` / `article_addons` | pertenecen a un grupo (heredan el ámbito del grupo) | idem | `key` única por grupo |
| `catalog_availability_history` | `scope = organization` (`property_id IS NULL`) | `scope = property` (`property_id = property`) | append-only (sin UPDATE/DELETE; solo trigger `SECURITY DEFINER`) |

Reglas de integridad destacadas:

1. **Misma organización y departamento**: un artículo solo puede apuntar a una categoría de su misma organización y departamento, y no a una categoría de otra propiedad (`trg_articles_enforce_catalog_rules`).
2. **Un artículo compartido no puede pertenecer a un catálogo de propiedad ni al revés**: `catalog_articles` solo admite artículos compartidos (con overrides opcionales) en catálogos de org, y artículos compartidos o propios de esa propiedad en catálogos de propiedad; un artículo propio de la propiedad A no puede enlazarse en el catálogo de la propiedad B.
3. **Categorías de override**: `catalog_articles.category_id_override` debe ser una categoría visible para esa propiedad (de su org o local de la misma propiedad).
4. **Grupos de opciones**: un grupo de org (`property_id IS NULL`) solo puede colgar de un artículo compartido; un grupo local solo de un artículo propio o compartido de esa misma propiedad (triggers `trg_article_variant_groups_rules` / `trg_article_addon_groups_rules`).
5. **Claves estables**: `key` no se puede cambiar tras crear la fila (categorías, artículos, grupos y opciones); los triggers de inmutabilidad lo impiden también por SQL directo.
6. **Cantidades**: si se personaliza `min_quantity`/`max_quantity`, se debe sobrescribir el par completo y mantener `max >= min`; la RPC lo valida.

## 2. Resolución efectiva

### 2.1 Interruptor de herencia

`resolve_property_catalog_full` (y los resolvers de categorías/opciones) leen el setting efectivo `catalog.inherit_from_organization` de la propiedad (override en `property_settings` o valor por defecto en `setting_definitions`, por defecto `true`). Si es `false`, la propiedad solo ve sus artículos/categorías propios o locales; la plantilla de la org no se mezcla.

### 2.2 Artículos (`resolve_property_catalog_full`)

1. Se parte de los artículos compartidos de la organización en el departamento/catálogo de plantilla (`property_id IS NULL`), más los artículos propios de la propiedad.
2. Para cada artículo compartido se busca la fila local de la propiedad en `catalog_articles` (su catálogo local del departamento). Si existe:
   - cada campo se toma del override local **si no es NULL**; si es NULL, hereda del artículo de la org;
   - `is_available` efectivo = `disponibilidad base` (override local si existe; si no, `articles.is_available`) **y** (`unavailable_until` NULL o `<= now()`); el motivo/fecha salen del override local si existe o del artículo de la org;
   - `is_active` efectivo = `is_active_override` local si no es NULL; si no, `articles.is_active`;
   - las opciones se resuelven con `resolve_article_options(property, article)` (fusión por `key` con la fila local reemplazando a la de org).
3. Artículos locales (propios): se muestran con sus propios campos y opciones; la propiedad puede tener fila local en su catálogo.
4. Se excluyen (en el resolver efectivo) filas con `is_active = false`.
5. **Origen**:
   - Artículo propio de la propiedad → `property`.
   - Artículo compartido con fila local que tiene algún override no nulo → `property_customized`.
   - Artículo compartido con fila local sin overrides y fila de org existente → `organization` (la fila local solo registra disponibilidad/estado local, p. ej. creada al desactivar o cambiar disponibilidad; el resolver de admin la classify como `property_disabled` cuando `is_active_override = false`).
   - Fila local sin artículo de org con la misma clave → `property`.
   - Fila de plantilla sin personalización local → `organization`.
   - En administración (`resolve_property_catalog_admin`): `is_active_override = false` ⇒ `origin = property_disabled`.
6. `is_customized` indica si hay algún override local no nulo para un artículo compartido.

### 2.3 Categorías (`resolve_property_categories`)

- Se toman las categorías de organización del departamento y se sustituyen por la fila local de la propiedad que tenga la misma `key` (si existe). Las filas locales con `key` nueva se añaden.
- En el resolver efectivo se excluyen las categorías inactivas (`is_active = false`), tanto de org como locales. En el de admin se incluyen todas, con `origin = organization | property_customized | property`.
- La categoría de un artículo en el resolver efectivo es la categoría efectiva (`category_id_override` si existe, si no `category_id`), siempre que esté visible; el resolver devuelve `category_id`, `category_key`, `category_name`, `category_name_translations`, `category_image_url`.
- Editar una categoría heredada en el panel **no** modifica la de org: `writePropertyCategory` crea o actualiza la fila local (`existing.propertyCategoryId`) con la misma `key`. Desactivar una categoría heredada crea/actualiza la fila local con `is_active = false`.

### 2.4 Variantes y complementos (`resolve_article_options` / `resolve_article_options_admin`)

- Se fusionan los grupos de la org (`property_id IS NULL`) con los de la propiedad (`property_id = property`) **por `key`**: si la propiedad define un grupo con la misma clave, reemplaza al de org; si define claves nuevas, se añaden.
- Las opciones de cada grupo se listan ordenadas por `sort_order`, `name`, `key`. El resolver efectivo excluye grupos con `is_active = false` y opciones con `is_active = false` o `is_available = false`; el de administración los incluye para gestionarlos.
- `save_article_option_groups(article, property_id, …)` reemplaza de forma transaccional **todos** los grupos del ámbito indicado para ese artículo. Con `property_id NULL` solo se puede gestionar si el artículo es compartido y el usuario es administrador de la org; con `property_id` si el artículo es propio de esa propiedad o compartido y el usuario administra el catálogo de esa propiedad.
- Los ids enviados por el cliente en pedidos futuros se validan con `assert_article_selection_valid` contra los grupos/opciones efectivos (no se confía en precios ni disponibilidad del cliente).

### 2.5 Disponibilidad e histórico

- `catalog_availability_history` se escribe únicamente mediante triggers `SECURITY DEFINER`:
  - en `articles`, tras insertar o cambiar `is_available`, `unavailable_reason`, `unavailable_until` (con `property_id` del artículo si es propio; `scope = organization` si es compartido);
  - en `catalog_articles`, tras insertar o cambiar overrides de disponibilidad (`is_available_override`, `unavailable_reason_override`, `unavailable_until_override`); si los overrides son NULL se registra la disponibilidad efectiva del artículo.
- Cada cambio guarda `organization_id`, `property_id` (NULL o de la propiedad), `article_id`, `catalog_id` (si aplica), `scope`, `is_available`, `reason`, `unavailable_until`, `changed_by` (`auth.uid()`), `created_at`.
- La tabla es **append-only**: solo trigger `SECURITY DEFINER` tiene `EXECUTE`; los usuarios autenticados tienen únicamente política `SELECT` limitada a su ámbito (`can_access_availability_history`) y ningún privilegio de INSERT/UPDATE/DELETE. No hay política para `anon`.
- Reactivar un artículo limpia `unavailable_reason` y `unavailable_until`; programar una fecha pasada se rechaza. La UI muestra `Indisponível até {date}` mientras la fecha sea futura.

## 3. Aislamiento multi-tenant y permisos

- Todas las tablas nuevas tienen RLS habilitada y políticas para `authenticated` basadas en helpers `can_access_*` / `can_manage_*` (que a su vez parten de `auth.uid()`, membresías y asignaciones de rol). No hay políticas para `anon` ni `USING (true)`.
- **Quién puede qué** (resumen; detalle en [ROLES_AND_PERMISSIONS.md](../security/ROLES_AND_PERMISSIONS.md)):
  - `organization_admin` / `operations_admin` (y `platform_owner`) con `can_manage_catalog` en la org y departamento: gestionan la plantilla de la organización, categorías de org y opciones de org; también pueden personalizar propiedades de su alcance.
  - `department_admin` de un departamento/propiedad: gestiona catálogo, categorías, opciones, disponibilidad e imágenes de su departamento en su propiedad; no puede editar la plantilla de la org ni el catálogo de otra propiedad.
  - `operator`, `reception` (y roles de solo lectura): pueden ver catálogos de sus departamentos; no pueden mutar ni subir imágenes.
- La autoridad real es PostgreSQL (`RLS` + `GRANT` + RPCs `SECURITY DEFINER` + políticas de `storage.objects`); el panel solo oculta acciones como UX.

## 4. Contrato legado

`public.resolve_property_catalog(uuid, text)` mantiene su firma y semántica originales (no se editó en F05). Los nuevos resolvers son aditivos. Las migraciones de F02/F03 no se modificaron; todo el cambio F05 vive en `20261231100000`, `20261231100100` y `20261231100200`.

## 5. Pruebas

- `supabase/tests/database/09_catalog_system.sql`: herencia y overrides (categorías locales reemplazan a org, artículo propio no visible en otra propiedad, edición heredada no toca la org, desactivación local, `catalog.inherit_from_organization = false`, grupos org vs propiedad, histórico append-only y permisos).
- E2E `f05-content`/`f05-permissions`: edición heredada en el panel crea fila local preservando la plantilla, cambio de disponibilidad con motivo, badge de origen y permisos por rol.
