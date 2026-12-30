import type { DepartmentKey } from "@/modules/departments/types";
import type { LocalizedText } from "@/types/common";

/**
 * Configuración específica de una propiedad (hotel). Hereda valores de la
 * organización y puede sobrescribirlos.
 */
export interface PropertySettings {
  locale: string;
  timezone: string;
  currency: string;
  enabledDepartments: DepartmentKey[];
  /** Catálogos: si es true, se fusionan los de la organización con los propios. */
  inheritCatalogsFromOrganization: boolean;
}

export interface Property {
  id: string;
  organizationId: string;
  name: string;
  slug: string;
  city: string;
  country: string;
  description: LocalizedText;
  settings: PropertySettings;
}
