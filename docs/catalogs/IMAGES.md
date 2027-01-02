# Imágenes de catálogo — Ficha 05

Las imágenes de artículos y categorías son **opcionales**. Se pueden indicar por URL externa (`image_url`, ≤500 caracteres, sin `data:`) o subir a **Supabase Storage** local, bucket público `catalog-images`. **Nunca** se guardan imágenes binarias ni Base64 en PostgreSQL (`image_url` tiene CHECK que rechaza `data:` y límite de longitud; el bucket limita tamaño y MIME).

> Ver [CATALOGS.md](CATALOGS.md) para el flujo del panel y [RLS_POLICIES.md](../security/RLS_POLICIES.md) para las políticas de `storage.objects`.

## 1. Bucket y políticas

Definidos en la migración `20261231100100_catalog_rpcs_rls_and_grants.sql`:

| Propiedad | Valor |
| --- | --- |
| Bucket | `catalog-images` |
| Acceso de lectura | Público (`public = true`; política `catalog_images_select_public` `SELECT` para `public` con `bucket_id = 'catalog-images'`) |
| Tamaño máximo | `2 MiB` (`2097152` bytes) |
| MIME permitidos | `image/jpeg`, `image/png`, `image/webp`, `image/avif` |
| INSERT/UPDATE/DELETE | Solo `authenticated` y solo si `bucket_id = 'catalog-images'` **y** `public.can_manage_catalog_image_path(name)` es verdadero |

Políticas (4 en `storage.objects`): `catalog_images_select_public`, `catalog_images_insert_authorized`, `catalog_images_update_authorized`, `catalog_images_delete_authorized` (las tres de escritura usan `USING`/`WITH CHECK` con `can_manage_catalog_image_path(name)`).

## 2. Convención de rutas

```text
org/{organization_uuid}/property/{property_uuid|shared}/department/{department_key}/{uuid}.{ext}
```

- `ext` según MIME: `jpg`, `png`, `webp`, `avif`.
- `property/{property_uuid}` para imágenes de una propiedad; `property/shared` para recursos de plantilla de la organización.
- `can_manage_catalog_image_path(text)` parsea la ruta (debe empezar por `org/`, tener exactamente los segmentos esperados y UUID válidos), localiza departamento por `key` y exige:
  - usuario activo (`is_active_user()`);
  - para `property/{uuid}`: `can_manage_catalog(org, property, department)` — administradores de ese departamento/propiedad u organización;
  - para `property/shared`: `can_manage_catalog(org, NULL, department)` — solo administradores de la organización (owner/organization admin/operations admin con alcance de org).
- Cualquier otra ruta (otra org, otro departamento, traversal `..`, formato inválido, `property/shared` por un admin de propiedad) es rechazada por RLS.

## 3. Flujo de subida en el panel

Componente `src/components/catalogs/image-field.tsx` + repositorio (`uploadCatalogImage` en `src/modules/catalogs/admin-repository.ts`):

1. El usuario elige un archivo; el cliente valida con `validateImageFile` (`admin-logic.ts`): tipo en `ALLOWED_IMAGE_TYPES` y tamaño `> 0` y `<= 2 MiB` (`MAX_IMAGE_BYTES`). Errores → `catalogAdmin.validation.image_type` / `image_size` / `image_required`.
2. Se genera la ruta `org/{organizationId}/property/{propertyId}/department/{departmentKey}/{uuid}.{ext}` (UUID del cliente, `crypto.randomUUID()`, extensión por MIME).
3. `supabase.storage.from("catalog-images").upload(path, file, { upsert: false, cacheControl: "31536000", contentType: file.type })`.
4. Si la subida falla (RLS, tamaño, MIME), se lanza `CatalogAdminError("upload_failed")`; la UI muestra `catalogAdmin.error.upload_failed`.
5. Si tiene éxito, se obtiene la URL pública con `getPublicUrl(path)` y se guarda en el campo `image_url` del formulario; al guardar el artículo/categoría esa URL queda en `articles.image_url` / `catalog_categories.image_url` (o en el override local `image_url_override`).
6. El campo también acepta pegar una URL externa `https://…`; se rechaza `data:` y URLs de más de 500 caracteres.

## 4. Validaciones en base de datos

- `articles.image_url` y `catalog_categories.image_url` (y `catalog_articles.image_url_override`): `length <= 500`, no vacío tras `btrim`, y `NOT ILIKE 'data:%'` (CHECK).
- No se almacena el binario; la base solo guarda la URL pública de Storage o una URL externa.
- La lectura pública del bucket es intencional para que las imágenes de catálogo se muestren a huéspedes; la escritura está protegida por RLS de Storage. En un entorno productivo futuro convendría revisar CDN/caché y políticas de retención.

## 5. Pruebas

- pgTAP `09_catalog_system.sql`: existencia del bucket, límite de 2 MiB, MIME permitidos, 4 políticas de Storage, rechazo de `data:` en `image_url`, y permisos de `can_manage_catalog_image_path` (ruta válida de propiedad, ruta `shared`, ruta de otra org/departamento).
- E2E `f05-permissions.mjs`: intento de subida no autorizado rechazado y subida válida con limpieza posterior del objeto; `f05-content.mjs` cubre el diálogo de imagen.
- La limpieza de objetos de prueba se hace con la clave de servicio solo en el harness temporal de QA, nunca desde la app.
