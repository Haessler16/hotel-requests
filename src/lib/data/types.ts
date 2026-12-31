/**
 * Tipos de dominio de seguridad (Ficha 03) compartidos por la capa de datos,
 * autenticación, autorización y navegación.
 *
 * IMPORTANTE: estos tipos reflejan las tablas/RLS de PostgreSQL, pero NO son
 * la autoridad de seguridad. La autoridad real vive en PostgreSQL (RLS,
 * funciones de autorización y RPCs auditadas). Estas utilidades solo tipan la
 * sesión, la UI y la navegación.
 */

export const SECURITY_ROLE_KEYS = [
  "platform_owner",
  "organization_admin",
  "operations_admin",
  "reception",
  "department_admin",
  "operator",
] as const;

export type SecurityRoleKey = (typeof SECURITY_ROLE_KEYS)[number];

export const ROLE_SCOPE_TYPES = [
  "platform",
  "organization",
  "property",
  "department",
] as const;

export type RoleScopeType = (typeof ROLE_SCOPE_TYPES)[number];

export const MEMBERSHIP_STATUSES = ["active", "revoked"] as const;
export type MembershipStatus = (typeof MEMBERSHIP_STATUSES)[number];

export const USER_PROFILE_STATUSES = ["active", "disabled"] as const;
export type UserProfileStatus = (typeof USER_PROFILE_STATUSES)[number];

export const PROPERTY_STATUSES = ["active", "suspended"] as const;
export type PropertyStatus = (typeof PROPERTY_STATUSES)[number];

export interface UserProfile {
  id: string;
  displayName: string;
  avatarUrl: string | null;
  locale: string;
  status: UserProfileStatus;
  createdAt: string;
  updatedAt: string;
}

export interface OrganizationMembership {
  id: string;
  organizationId: string;
  userId: string;
  status: MembershipStatus;
  createdAt: string;
  updatedAt: string;
}

export interface PropertyMembership {
  id: string;
  organizationId: string;
  propertyId: string;
  userId: string;
  status: MembershipStatus;
  createdAt: string;
  updatedAt: string;
}

export interface ActiveRoleAssignment {
  id: string;
  roleKey: SecurityRoleKey;
  scopeType: RoleScopeType;
  organizationId: string | null;
  propertyId: string | null;
  propertyDepartmentId: string | null;
  canManageOperators: boolean;
  canChangePriority: boolean;
  grantedBy: string | null;
  createdAt: string;
}

export interface AccessibleOrganization {
  id: string;
  name: string;
  slug: string;
  status: string;
}

export interface AccessibleProperty {
  id: string;
  organizationId: string;
  name: string;
  slug: string;
  code: string | null;
  status: PropertyStatus;
  timezone: string | null;
  defaultLocale: string | null;
  supportedLocales: string[] | null;
}

/**
 * Departamento autorizado (fila de `property_departments` según la RLS del
 * usuario). Incluye la clave estable (`governance`, `maintenance`, ...).
 */
export interface AuthorizedDepartment {
  id: string;
  organizationId: string;
  propertyId: string;
  departmentId: string;
  departmentKey: string;
  displayName: string;
  description: string | null;
  isEnabled: boolean;
  sortOrder: number;
}

export function isSecurityRoleKey(value: unknown): value is SecurityRoleKey {
  return (
    typeof value === "string" &&
    (SECURITY_ROLE_KEYS as readonly string[]).includes(value)
  );
}
