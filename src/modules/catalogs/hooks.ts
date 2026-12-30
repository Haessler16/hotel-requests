"use client";

import { useMemo } from "react";

import { useHotel } from "@/modules/hotel/hooks";
import type { DepartmentKey } from "@/modules/departments/types";
import { resolveEffectiveCatalog } from "./resolve-catalog";
import type { ResolvedCatalog } from "./types";

/**
 * Catálogo efectivo de un departamento para la propiedad activa, aplicando
 * herencia y personalizaciones. El resultado es estable mientras no cambien
 * los datos de referencia.
 */
export function useEffectiveCatalog(departmentKey: DepartmentKey): ResolvedCatalog {
  const hotel = useHotel();
  const { organization, property, catalogs, articles } = hotel;

  return useMemo(
    () =>
      resolveEffectiveCatalog({
        catalogs,
        articles,
        organizationId: organization.id,
        propertyId: property.id,
        departmentKey,
        inheritFromOrganization:
          property.settings.inheritCatalogsFromOrganization,
      }),
    [organization.id, property.id, property.settings, catalogs, articles, departmentKey],
  );
}
