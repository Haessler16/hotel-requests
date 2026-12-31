import type {
  ActiveRoleAssignment,
  AuthorizedDepartment,
  SecurityRoleKey,
} from "@/lib/data/types";
import type { AuthorizationContext } from "./types";

/**
 * Helpers puros de capability para tipar UI y navegación.
 *
 * IMPORTANTE: ocultar o habilitar un botón con estas funciones NO es un
 * control de seguridad. La autoridad real son las políticas RLS, las funciones
 * de autorización y las RPCs de PostgreSQL. Estas funciones replican esas
 * reglas solo para evitar ofrecer acciones que el servidor rechazará.
 */

type RoleGrantRequest = {
  roleKey: Exclude<SecurityRoleKey, "platform_owner">;
  organizationId: string;
  propertyId?: string | null;
  propertyDepartmentId?: string | null;
  canManageOperators?: boolean;
  canChangePriority?: boolean;
  targetUserId?: string;
};

type AssignmentLike = {
  userId: string;
  roleKey: SecurityRoleKey;
  organizationId: string | null;
  propertyId: string | null;
  propertyDepartmentId: string | null;
};

function activeRoles(context: AuthorizationContext): ActiveRoleAssignment[] {
  return context.roles;
}

export function hasRole(
  context: AuthorizationContext,
  roleKey: SecurityRoleKey,
): boolean {
  return activeRoles(context).some((role) => role.roleKey === roleKey);
}

export function isPlatformOwner(context: AuthorizationContext): boolean {
  return activeRoles(context).some(
    (role) =>
      role.roleKey === "platform_owner" &&
      role.scopeType === "platform" &&
      role.organizationId === null &&
      role.propertyId === null &&
      role.propertyDepartmentId === null,
  );
}

export function hasOrganizationRole(
  context: AuthorizationContext,
  organizationId: string,
  roleKey: "organization_admin",
): boolean {
  return activeRoles(context).some(
    (role) =>
      role.roleKey === roleKey &&
      role.scopeType === "organization" &&
      role.organizationId === organizationId,
  );
}

export function isOrganizationAdmin(
  context: AuthorizationContext,
  organizationId: string,
): boolean {
  return hasOrganizationRole(context, organizationId, "organization_admin");
}

export function hasPropertyRole(
  context: AuthorizationContext,
  propertyId: string,
  roleKey: "operations_admin" | "reception",
): boolean {
  return activeRoles(context).some(
    (role) =>
      role.roleKey === roleKey &&
      role.scopeType === "property" &&
      role.propertyId === propertyId,
  );
}

export function hasDepartmentRole(
  context: AuthorizationContext,
  propertyDepartmentId: string,
  roleKey: "department_admin" | "operator",
): boolean {
  return activeRoles(context).some(
    (role) =>
      role.roleKey === roleKey &&
      role.scopeType === "department" &&
      role.propertyDepartmentId === propertyDepartmentId,
  );
}

function findProperty(context: AuthorizationContext, propertyId: string) {
  return context.properties.find((property) => property.id === propertyId) ?? null;
}

function findDepartment(
  context: AuthorizationContext,
  propertyDepartmentId: string,
): AuthorizedDepartment | null {
  return (
    context.departments.find(
      (department) => department.id === propertyDepartmentId,
    ) ?? null
  );
}

export function canManageOrganization(
  context: AuthorizationContext,
  organizationId: string,
): boolean {
  return (
    isPlatformOwner(context) ||
    isOrganizationAdmin(context, organizationId)
  );
}

export function canManageProperty(
  context: AuthorizationContext,
  propertyId: string,
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  const property = findProperty(context, propertyId);
  return property
    ? isOrganizationAdmin(context, property.organizationId)
    : false;
}

export function canManagePropertyOperations(
  context: AuthorizationContext,
  propertyId: string,
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  const property = findProperty(context, propertyId);
  if (!property) {
    return false;
  }
  return (
    isOrganizationAdmin(context, property.organizationId) ||
    hasPropertyRole(context, propertyId, "operations_admin")
  );
}

export function canManagePropertyEmployees(
  context: AuthorizationContext,
  propertyId: string,
): boolean {
  return canManagePropertyOperations(context, propertyId);
}

export function canViewProperty(
  context: AuthorizationContext,
  propertyId: string,
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  const property = findProperty(context, propertyId);
  if (!property) {
    return false;
  }
  return (
    isOrganizationAdmin(context, property.organizationId) ||
    context.propertyMemberships.some(
      (membership) => membership.propertyId === propertyId,
    )
  );
}

export function canAccessAllPropertyDepartments(
  context: AuthorizationContext,
  propertyId: string,
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  const property = findProperty(context, propertyId);
  if (!property) {
    return false;
  }
  return (
    isOrganizationAdmin(context, property.organizationId) ||
    hasPropertyRole(context, propertyId, "operations_admin") ||
    hasPropertyRole(context, propertyId, "reception")
  );
}

export function canAccessDepartment(
  context: AuthorizationContext,
  propertyDepartmentId: string,
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  const department = findDepartment(context, propertyDepartmentId);
  if (!department) {
    return false;
  }
  return (
    isOrganizationAdmin(context, department.organizationId) ||
    hasPropertyRole(context, department.propertyId, "operations_admin") ||
    hasPropertyRole(context, department.propertyId, "reception") ||
    hasDepartmentRole(context, department.id, "department_admin") ||
    hasDepartmentRole(context, department.id, "operator")
  );
}

export function canManageDepartment(
  context: AuthorizationContext,
  propertyDepartmentId: string,
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  const department = findDepartment(context, propertyDepartmentId);
  if (!department) {
    return false;
  }
  return (
    isOrganizationAdmin(context, department.organizationId) ||
    hasPropertyRole(context, department.propertyId, "operations_admin") ||
    hasDepartmentRole(context, department.id, "department_admin")
  );
}

export function canManageDepartmentOperators(
  context: AuthorizationContext,
  propertyDepartmentId: string,
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  const department = findDepartment(context, propertyDepartmentId);
  if (!department) {
    return false;
  }
  if (
    isOrganizationAdmin(context, department.organizationId) ||
    hasPropertyRole(context, department.propertyId, "operations_admin")
  ) {
    return true;
  }
  return activeRoles(context).some(
    (role) =>
      role.roleKey === "department_admin" &&
      role.scopeType === "department" &&
      role.propertyDepartmentId === department.id &&
      role.canManageOperators,
  );
}

export function canChangeDepartmentPriority(
  context: AuthorizationContext,
  propertyDepartmentId: string,
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  const department = findDepartment(context, propertyDepartmentId);
  if (!department) {
    return false;
  }
  if (
    isOrganizationAdmin(context, department.organizationId) ||
    hasPropertyRole(context, department.propertyId, "operations_admin") ||
    hasDepartmentRole(context, department.id, "department_admin")
  ) {
    return true;
  }
  return activeRoles(context).some(
    (role) =>
      role.roleKey === "operator" &&
      role.scopeType === "department" &&
      role.propertyDepartmentId === department.id &&
      role.canChangePriority,
  );
}

export function canViewAuditLog(
  context: AuthorizationContext,
  scope: {
    organizationId?: string | null;
    propertyId?: string | null;
    propertyDepartmentId?: string | null;
  },
): boolean {
  if (isPlatformOwner(context)) {
    return true;
  }
  if (
    scope.organizationId &&
    isOrganizationAdmin(context, scope.organizationId)
  ) {
    return true;
  }
  if (
    scope.propertyId &&
    hasPropertyRole(context, scope.propertyId, "operations_admin")
  ) {
    return true;
  }
  if (
    scope.propertyDepartmentId &&
    hasDepartmentRole(context, scope.propertyDepartmentId, "department_admin")
  ) {
    return true;
  }
  return false;
}

export function canManageAnyStaffAccess(
  context: AuthorizationContext,
): boolean {
  if (
    isPlatformOwner(context) ||
    hasRole(context, "organization_admin") ||
    hasRole(context, "operations_admin")
  ) {
    return true;
  }
  return activeRoles(context).some(
    (role) =>
      role.roleKey === "department_admin" &&
      role.scopeType === "department" &&
      role.canManageOperators,
  );
}

export function canViewAnyAuditLog(context: AuthorizationContext): boolean {
  return (
    isPlatformOwner(context) ||
    hasRole(context, "organization_admin") ||
    hasRole(context, "operations_admin") ||
    hasRole(context, "department_admin")
  );
}

/**
 * Réplica en UI de la autoridad de `public.assign_role`. El servidor sigue
 * validando membresías activas del objetivo, autoasignación y auditoría.
 */
export function canAssignRole(
  context: AuthorizationContext,
  request: RoleGrantRequest,
): boolean {
  if (request.targetUserId && request.targetUserId === context.user.id) {
    return false;
  }

  const manageOperators = request.canManageOperators === true;
  const changePriority = request.canChangePriority === true;

  if (request.roleKey === "organization_admin") {
    if (
      request.propertyId ||
      request.propertyDepartmentId ||
      manageOperators ||
      changePriority
    ) {
      return false;
    }
    return isPlatformOwner(context);
  }

  if (request.roleKey === "operations_admin" || request.roleKey === "reception") {
    if (
      !request.propertyId ||
      request.propertyDepartmentId ||
      manageOperators ||
      changePriority
    ) {
      return false;
    }
    const property = findProperty(context, request.propertyId);
    if (!property || property.organizationId !== request.organizationId) {
      return false;
    }
    if (request.roleKey === "operations_admin") {
      return (
        isPlatformOwner(context) ||
        isOrganizationAdmin(context, request.organizationId)
      );
    }
    return (
      isPlatformOwner(context) ||
      isOrganizationAdmin(context, request.organizationId) ||
      hasPropertyRole(context, request.propertyId, "operations_admin")
    );
  }

  if (!request.propertyId || !request.propertyDepartmentId) {
    return false;
  }
  const department = findDepartment(context, request.propertyDepartmentId);
  if (
    !department ||
    department.organizationId !== request.organizationId ||
    department.propertyId !== request.propertyId
  ) {
    return false;
  }

  if (request.roleKey === "department_admin") {
    if (changePriority) {
      return false;
    }
    return (
      isPlatformOwner(context) ||
      isOrganizationAdmin(context, request.organizationId) ||
      hasPropertyRole(context, request.propertyId, "operations_admin")
    );
  }

  // operator
  if (manageOperators) {
    return false;
  }
  return canManageDepartmentOperators(context, department.id);
}

export function canRevokeRole(
  context: AuthorizationContext,
  assignment: AssignmentLike,
): boolean {
  if (assignment.userId === context.user.id) {
    return false;
  }
  if (assignment.roleKey === "platform_owner") {
    // Solo el procedimiento privilegiado (service_role/postgres) puede revocarlo.
    return false;
  }
  if (assignment.roleKey === "organization_admin") {
    return isPlatformOwner(context);
  }
  if (assignment.roleKey === "operations_admin") {
    return (
      isPlatformOwner(context) ||
      (assignment.organizationId !== null &&
        isOrganizationAdmin(context, assignment.organizationId))
    );
  }
  if (
    assignment.roleKey === "reception" ||
    assignment.roleKey === "department_admin"
  ) {
    return (
      isPlatformOwner(context) ||
      (assignment.organizationId !== null &&
        isOrganizationAdmin(context, assignment.organizationId)) ||
      (assignment.propertyId !== null &&
        hasPropertyRole(context, assignment.propertyId, "operations_admin"))
    );
  }
  return (
    assignment.propertyDepartmentId !== null &&
    canManageDepartmentOperators(context, assignment.propertyDepartmentId)
  );
}
