import type { LocalizedText } from "@/types/common";

/**
 * Claves estables de departamento. Nunca se traducen ni se renombran: los
 * nombres visibles viven en `name` y pueden personalizarse por propiedad.
 */
export const DEPARTMENT_KEYS = [
  "housekeeping",
  "maintenance",
  "room_service",
] as const;

export type DepartmentKey = (typeof DEPARTMENT_KEYS)[number];

export interface Department {
  key: DepartmentKey;
  organizationId: string;
  propertyId: string;
  name: LocalizedText;
  description: LocalizedText;
  isActive: boolean;
  sortOrder: number;
}

export function isDepartmentKey(value: unknown): value is DepartmentKey {
  return (
    typeof value === "string" &&
    (DEPARTMENT_KEYS as readonly string[]).includes(value)
  );
}
