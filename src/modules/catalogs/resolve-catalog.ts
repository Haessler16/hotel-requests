import type { DepartmentKey } from "@/modules/departments/types";
import type { Article, Catalog, ResolvedCatalog } from "./types";

interface ResolveCatalogParams {
  catalogs: readonly Catalog[];
  articles: readonly Article[];
  organizationId: string;
  propertyId: string;
  departmentKey: DepartmentKey;
  inheritFromOrganization: boolean;
}

/**
 * Resuelve el catálogo efectivo de una propiedad para un departamento.
 *
 * 1. Toma el catálogo activo de la organización (si la herencia está activa).
 * 2. Fusiona los catálogos activos de la propiedad.
 * 3. Un artículo de la propiedad con la misma `key` reemplaza al heredado;
 *    si viene con `isActive: false`, lo oculta.
 * 4. Ordena por `sortOrder` y excluye artículos inactivos.
 *
 * En Supabase esta misma función se aplicará sobre las filas obtenidas por
 * consulta (o una vista SQL equivalente), sin cambiar a los consumidores.
 */
export function resolveEffectiveCatalog({
  catalogs,
  articles,
  organizationId,
  propertyId,
  departmentKey,
  inheritFromOrganization,
}: ResolveCatalogParams): ResolvedCatalog {
  const articlesById = new Map(articles.map((article) => [article.id, article]));

  const activeCatalogs = catalogs.filter(
    (catalog) =>
      catalog.isActive &&
      catalog.organizationId === organizationId &&
      catalog.departmentKey === departmentKey,
  );

  const organizationCatalogs = inheritFromOrganization
    ? activeCatalogs.filter(
        (catalog) => catalog.source === "organization" && catalog.propertyId === null,
      )
    : [];

  const propertyCatalogs = activeCatalogs.filter(
    (catalog) => catalog.source === "property" && catalog.propertyId === propertyId,
  );

  const merged = new Map<string, Article>();

  for (const catalog of [...organizationCatalogs, ...propertyCatalogs]) {
    for (const articleId of catalog.articleIds) {
      const article = articlesById.get(articleId);
      if (!article) continue;
      merged.set(article.key, article);
    }
  }

  const resolvedArticles = [...merged.values()]
    .filter((article) => article.isActive)
    .sort(
      (a, b) =>
        a.sortOrder - b.sortOrder || a.key.localeCompare(b.key),
    );

  let source: ResolvedCatalog["source"] = "none";
  if (organizationCatalogs.length > 0 && propertyCatalogs.length > 0) {
    source = "merged";
  } else if (organizationCatalogs.length > 0) {
    source = "organization";
  } else if (propertyCatalogs.length > 0) {
    source = "property";
  }

  return { departmentKey, source, articles: resolvedArticles };
}
