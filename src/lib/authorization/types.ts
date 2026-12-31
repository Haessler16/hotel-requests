import type { StaffIdentity } from "@/lib/auth/types";
import type {
  AccessibleOrganization,
  AccessibleProperty,
  ActiveRoleAssignment,
  AuthorizedDepartment,
  OrganizationMembership,
  PropertyMembership,
} from "@/lib/data/types";

/**
 * Contexto de autorización del usuario actual, cargado bajo RLS. Sirve para
 * tipar UI y navegación; NO sustituye a RLS ni a las RPCs de PostgreSQL.
 */
export interface AuthorizationContext {
  user: StaffIdentity;
  roles: ActiveRoleAssignment[];
  organizationMemberships: OrganizationMembership[];
  propertyMemberships: PropertyMembership[];
  organizations: AccessibleOrganization[];
  properties: AccessibleProperty[];
  departments: AuthorizedDepartment[];
}

export type AuthorizationState =
  | { status: "unconfigured" }
  | { status: "unauthenticated" }
  | { status: "disabled"; userId: string }
  | {
      status: "error";
      reason: "session_check_failed" | "context_load_failed";
    }
  | { status: "authenticated"; context: AuthorizationContext };

/** Estado completo que consume la UI: sesión + contexto autorizado. */
export type StaffSessionView =
  | { status: "loading" }
  | { status: "unconfigured" }
  | { status: "unauthenticated" }
  | { status: "disabled"; userId: string }
  | {
      status: "error";
      reason: "session_check_failed" | "context_load_failed";
    }
  | { status: "authenticated"; context: AuthorizationContext };
