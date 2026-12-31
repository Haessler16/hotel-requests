import {
  canAccessDepartment,
  canAccessAllPropertyDepartments,
  canManageAnyStaffAccess,
  canManageDepartment,
  canManageOrganization,
  canManagePropertyEmployees,
  canViewAnyAuditLog,
  hasRole,
} from "@/lib/authorization/capabilities";
import type { AuthorizationContext } from "@/lib/authorization/types";

/**
 * Contrato tipado de navegación del futuro panel de staff (`/app/*`).
 * Estas rutas todavía no existen: la Ficha 03 entrega la lógica de permisos y
 * el proxy que protege el prefijo. La navegación es solo una ayuda de UX; la
 * autorización efectiva se aplica en RLS/RPC aunque alguien navegue a mano.
 */
export type StaffNavigationKey =
  | "overview"
  | "reception"
  | "operations"
  | "departments"
  | "properties"
  | "organization"
  | "staff"
  | "roles"
  | "audit"
  | "profile";

export interface StaffNavigationItem {
  key: StaffNavigationKey;
  href: string;
  labelKey: `staff.nav.${StaffNavigationKey}`;
}

const NAVIGATION_CATALOG: readonly StaffNavigationItem[] = [
  { key: "overview", href: "/app", labelKey: "staff.nav.overview" },
  {
    key: "reception",
    href: "/app/reception",
    labelKey: "staff.nav.reception",
  },
  {
    key: "operations",
    href: "/app/operations",
    labelKey: "staff.nav.operations",
  },
  {
    key: "departments",
    href: "/app/departments",
    labelKey: "staff.nav.departments",
  },
  {
    key: "properties",
    href: "/app/properties",
    labelKey: "staff.nav.properties",
  },
  {
    key: "organization",
    href: "/app/organization",
    labelKey: "staff.nav.organization",
  },
  { key: "staff", href: "/app/staff", labelKey: "staff.nav.staff" },
  { key: "roles", href: "/app/roles", labelKey: "staff.nav.roles" },
  { key: "audit", href: "/app/audit", labelKey: "staff.nav.audit" },
  { key: "profile", href: "/app/profile", labelKey: "staff.nav.profile" },
];

function canSeeNavigationItem(
  context: AuthorizationContext,
  key: StaffNavigationKey,
): boolean {
  switch (key) {
    case "overview":
    case "profile":
      return context.user.profile.status === "active";
    case "reception":
      return (
        hasRole(context, "platform_owner") ||
        hasRole(context, "organization_admin") ||
        hasRole(context, "operations_admin") ||
        hasRole(context, "reception") ||
        context.properties.some((property) =>
          canAccessAllPropertyDepartments(context, property.id),
        )
      );
    case "operations":
    case "departments":
      return context.departments.some((department) =>
        key === "operations"
          ? canManageDepartment(context, department.id) ||
            canAccessDepartment(context, department.id)
          : canAccessDepartment(context, department.id),
      );
    case "properties":
    case "organization":
      return context.organizations.some((organization) =>
        canManageOrganization(context, organization.id),
      );
    case "staff":
      return (
        canManageAnyStaffAccess(context) ||
        context.properties.some((property) =>
          canManagePropertyEmployees(context, property.id),
        )
      );
    case "roles":
      return canManageAnyStaffAccess(context);
    case "audit":
      return canViewAnyAuditLog(context);
  }
}

export function buildStaffNavigation(
  context: AuthorizationContext,
): StaffNavigationItem[] {
  return NAVIGATION_CATALOG.filter((item) =>
    canSeeNavigationItem(context, item.key),
  );
}

export function getAllowedStaffNavigationKeys(
  context: AuthorizationContext,
): StaffNavigationKey[] {
  return buildStaffNavigation(context).map((item) => item.key);
}
