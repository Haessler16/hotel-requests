import type { DepartmentKey } from "@/modules/departments/types";

export const STAFF_ROLES = [
  "guest",
  "reception",
  "housekeeping",
  "maintenance",
  "room_service",
] as const;

export type StaffRole = (typeof STAFF_ROLES)[number];

/**
 * Usuario ficticio del prototipo. No representa autenticación real: solo da
 * contexto visual a los paneles.
 */
export interface DemoUser {
  id: string;
  name: string;
  role: StaffRole;
  propertyId: string;
  departmentKey: DepartmentKey | null;
  initials: string;
}
