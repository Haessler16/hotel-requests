import type { DepartmentKey } from "@/modules/departments/types";
import type { LocalizedText } from "@/types/common";

export const CATALOG_SOURCES = ["organization", "property"] as const;

export type CatalogSource = (typeof CATALOG_SOURCES)[number];

/**
 * Catálogo de artículos/servicios de un departamento.
 * - `source: "organization"` y `propertyId: null` → plantilla heredable.
 * - `source: "property"` → personalización (o extensión) de una propiedad.
 */
export interface Catalog {
  id: string;
  organizationId: string;
  propertyId: string | null;
  departmentKey: DepartmentKey;
  source: CatalogSource;
  name: LocalizedText;
  articleIds: string[];
  isActive: boolean;
}

/**
 * Artículo de catálogo. `key` es estable dentro del departamento: una
 * propiedad puede sobrescribir un artículo heredado usando la misma clave.
 */
export interface Article {
  id: string;
  key: string;
  name: LocalizedText;
  description: LocalizedText;
  isActive: boolean;
  sortOrder: number;
}

export interface ResolvedCatalog {
  departmentKey: DepartmentKey;
  source: "organization" | "property" | "merged" | "none";
  articles: Article[];
}
