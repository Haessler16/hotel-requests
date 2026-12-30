import type { Locale } from "@/lib/i18n/config";

/**
 * Organización cliente del SaaS: una cadena hotelera o un hotel independiente.
 * Es la raíz del aislamiento multi-tenant.
 */
export interface Organization {
  id: string;
  name: string;
  slug: string;
  defaultLocale: Locale;
  settings: {
    /** Permite que cada propiedad ajuste los catálogos heredados. */
    allowPropertyCatalogOverrides: boolean;
  };
}
