import type { SupabaseClient } from "@supabase/supabase-js";
import { z } from "zod";

import {
  MEMBERSHIP_STATUSES,
  PROPERTY_STATUSES,
  ROLE_SCOPE_TYPES,
  SECURITY_ROLE_KEYS,
  USER_PROFILE_STATUSES,
  type AccessibleOrganization,
  type AccessibleProperty,
  type ActiveRoleAssignment,
  type AuthorizedDepartment,
  type OrganizationMembership,
  type PropertyMembership,
  type UserProfile,
} from "./types";

/**
 * Error de lectura de datos de seguridad. El mensaje es seguro para UI y no
 * incluye tokens, cookies ni detalles internos de PostgREST.
 */
export class SecurityDataError extends Error {
  readonly code = "security_data_error";

  constructor() {
    super("No fue posible cargar los datos de seguridad.");
    this.name = "SecurityDataError";
  }
}

const uuid = z.string().min(1);
const timestamp = z.string().min(1);

const userProfileRowSchema = z.object({
  id: uuid,
  display_name: z.string(),
  avatar_url: z.string().nullable(),
  locale: z.string(),
  status: z.enum(USER_PROFILE_STATUSES),
  created_at: timestamp,
  updated_at: timestamp,
});

const organizationMembershipRowSchema = z.object({
  id: uuid,
  organization_id: uuid,
  user_id: uuid,
  status: z.enum(MEMBERSHIP_STATUSES),
  created_at: timestamp,
  updated_at: timestamp,
});

const propertyMembershipRowSchema = z.object({
  id: uuid,
  organization_id: uuid,
  property_id: uuid,
  user_id: uuid,
  status: z.enum(MEMBERSHIP_STATUSES),
  created_at: timestamp,
  updated_at: timestamp,
});

const roleAssignmentRowSchema = z.object({
  id: uuid,
  role_key: z.enum(SECURITY_ROLE_KEYS),
  scope_type: z.enum(ROLE_SCOPE_TYPES),
  organization_id: uuid.nullable(),
  property_id: uuid.nullable(),
  property_department_id: uuid.nullable(),
  can_manage_operators: z.boolean(),
  can_change_priority: z.boolean(),
  granted_by: uuid.nullable(),
  created_at: timestamp,
});

const organizationRowSchema = z.object({
  id: uuid,
  name: z.string(),
  slug: z.string(),
  status: z.string(),
});

const propertyRowSchema = z.object({
  id: uuid,
  organization_id: uuid,
  name: z.string(),
  slug: z.string(),
  code: z.string().nullable(),
  status: z.enum(PROPERTY_STATUSES),
  timezone: z.string().nullable(),
  default_locale: z.string().nullable(),
  supported_locales: z.array(z.string()).nullable(),
});

const authorizedDepartmentRowSchema = z.object({
  id: uuid,
  organization_id: uuid,
  property_id: uuid,
  department_id: uuid,
  department_key: z.string(),
  display_name: z.string(),
  description: z.string().nullable(),
  is_enabled: z.boolean(),
  sort_order: z.number().int(),
});

function parseRows<TSchema extends z.ZodType>(
  schema: TSchema,
  rows: unknown,
): Array<z.infer<TSchema>> {
  const parsed = z.array(schema).safeParse(rows);
  if (!parsed.success) {
    throw new SecurityDataError();
  }
  return parsed.data;
}

function parseMaybeRow<TSchema extends z.ZodType>(
  schema: TSchema,
  row: unknown,
): z.infer<TSchema> | null {
  if (row === null || row === undefined) {
    return null;
  }
  const parsed = schema.safeParse(row);
  if (!parsed.success) {
    throw new SecurityDataError();
  }
  return parsed.data;
}

/**
 * Perfil del usuario autenticado. Un usuario `disabled` no ve su propio perfil
 * por RLS; la sesión debe comprobarse antes con `is_active_user()`.
 */
export async function fetchCurrentProfile(
  supabase: SupabaseClient,
  userId: string,
): Promise<UserProfile | null> {
  const { data, error } = await supabase
    .from("user_profiles")
    .select(
      "id, display_name, avatar_url, locale, status, created_at, updated_at",
    )
    .eq("id", userId)
    .maybeSingle();

  if (error) {
    throw new SecurityDataError();
  }

  const row = parseMaybeRow(userProfileRowSchema, data);
  if (!row) {
    return null;
  }

  return {
    id: row.id,
    displayName: row.display_name,
    avatarUrl: row.avatar_url,
    locale: row.locale,
    status: row.status,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

export async function fetchActiveOrganizationMemberships(
  supabase: SupabaseClient,
  userId: string,
): Promise<OrganizationMembership[]> {
  const { data, error } = await supabase
    .from("organization_memberships")
    .select(
      "id, organization_id, user_id, status, created_at, updated_at",
    )
    .eq("user_id", userId)
    .eq("status", "active")
    .order("created_at", { ascending: true });

  if (error) {
    throw new SecurityDataError();
  }

  return parseRows(organizationMembershipRowSchema, data).map((row) => ({
    id: row.id,
    organizationId: row.organization_id,
    userId: row.user_id,
    status: row.status,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  }));
}

export async function fetchActivePropertyMemberships(
  supabase: SupabaseClient,
  userId: string,
): Promise<PropertyMembership[]> {
  const { data, error } = await supabase
    .from("property_memberships")
    .select(
      "id, organization_id, property_id, user_id, status, created_at, updated_at",
    )
    .eq("user_id", userId)
    .eq("status", "active")
    .order("created_at", { ascending: true });

  if (error) {
    throw new SecurityDataError();
  }

  return parseRows(propertyMembershipRowSchema, data).map((row) => ({
    id: row.id,
    organizationId: row.organization_id,
    propertyId: row.property_id,
    userId: row.user_id,
    status: row.status,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  }));
}

/**
 * Asignaciones de rol activas (no revocadas) del usuario actual. La RLS de
 * `role_assignments` permite al usuario ver las propias y a los managers ver
 * las de su ámbito.
 */
export async function fetchActiveRoleAssignments(
  supabase: SupabaseClient,
  userId: string,
): Promise<ActiveRoleAssignment[]> {
  const { data, error } = await supabase
    .from("role_assignments")
    .select(
      "id, role_key, scope_type, organization_id, property_id, property_department_id, can_manage_operators, can_change_priority, granted_by, created_at",
    )
    .eq("user_id", userId)
    .is("revoked_at", null)
    .order("created_at", { ascending: true });

  if (error) {
    throw new SecurityDataError();
  }

  return parseRows(roleAssignmentRowSchema, data).map((row) => ({
    id: row.id,
    roleKey: row.role_key,
    scopeType: row.scope_type,
    organizationId: row.organization_id,
    propertyId: row.property_id,
    propertyDepartmentId: row.property_department_id,
    canManageOperators: row.can_manage_operators,
    canChangePriority: row.can_change_priority,
    grantedBy: row.granted_by,
    createdAt: row.created_at,
  }));
}

export async function fetchAccessibleOrganizations(
  supabase: SupabaseClient,
): Promise<AccessibleOrganization[]> {
  const { data, error } = await supabase
    .from("organizations")
    .select("id, name, slug, status")
    .order("name", { ascending: true });

  if (error) {
    throw new SecurityDataError();
  }

  return parseRows(organizationRowSchema, data).map((row) => ({
    id: row.id,
    name: row.name,
    slug: row.slug,
    status: row.status,
  }));
}

export async function fetchAccessibleProperties(
  supabase: SupabaseClient,
): Promise<AccessibleProperty[]> {
  const { data, error } = await supabase
    .from("properties")
    .select(
      "id, organization_id, name, slug, code, status, timezone, default_locale, supported_locales",
    )
    .order("name", { ascending: true });

  if (error) {
    throw new SecurityDataError();
  }

  return parseRows(propertyRowSchema, data).map((row) => ({
    id: row.id,
    organizationId: row.organization_id,
    name: row.name,
    slug: row.slug,
    code: row.code,
    status: row.status,
    timezone: row.timezone,
    defaultLocale: row.default_locale,
    supportedLocales: row.supported_locales,
  }));
}

/**
 * Departamentos autorizados visibles por RLS. Para `platform_owner`,
 * `organization_admin`, `operations_admin` y `reception` abarca todo el
 * ámbito permitido; para `department_admin`/`operator`, solo los asignados.
 */
export async function fetchAuthorizedDepartments(
  supabase: SupabaseClient,
  propertyId?: string,
): Promise<AuthorizedDepartment[]> {
  let query = supabase
    .from("property_departments_effective")
    .select(
      "id, organization_id, property_id, department_id, department_key, display_name, description, is_enabled, sort_order",
    )
    .order("property_id", { ascending: true })
    .order("sort_order", { ascending: true })
    .order("display_name", { ascending: true });

  if (propertyId) {
    query = query.eq("property_id", propertyId);
  }

  const { data, error } = await query;
  if (error) {
    throw new SecurityDataError();
  }

  return parseRows(authorizedDepartmentRowSchema, data).map((row) => ({
    id: row.id,
    organizationId: row.organization_id,
    propertyId: row.property_id,
    departmentId: row.department_id,
    departmentKey: row.department_key,
    displayName: row.display_name,
    description: row.description,
    isEnabled: row.is_enabled,
    sortOrder: row.sort_order,
  }));
}
