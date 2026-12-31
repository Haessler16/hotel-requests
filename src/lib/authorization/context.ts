import type { SupabaseClient } from "@supabase/supabase-js";

import { getStaffAuthState } from "@/lib/auth/session";
import {
  fetchAccessibleOrganizations,
  fetchAccessibleProperties,
  fetchActiveOrganizationMemberships,
  fetchActivePropertyMemberships,
  fetchActiveRoleAssignments,
  fetchAuthorizedDepartments,
  fetchCurrentProfile,
} from "@/lib/data/security-queries";
import type { AuthorizationState } from "./types";

/**
 * Carga el contexto de autorización combinando Supabase Auth y consultas
 * filtradas por RLS. El perfil `disabled` y los errores se resuelven en modo
 * fail-closed (nunca se asume acceso).
 */
export async function loadAuthorizationContext(
  supabase: SupabaseClient | null,
): Promise<AuthorizationState> {
  if (!supabase) {
    return { status: "unconfigured" };
  }

  const authState = await getStaffAuthState(supabase);
  if (authState.status === "unauthenticated") {
    return { status: "unauthenticated" };
  }
  if (authState.status === "disabled") {
    return { status: "disabled", userId: authState.userId };
  }
  if (authState.status === "error") {
    return { status: "error", reason: "session_check_failed" };
  }

  try {
    const userId = authState.user.id;
    const [
      profile,
      roles,
      organizationMemberships,
      propertyMemberships,
      organizations,
      properties,
      departments,
    ] = await Promise.all([
      fetchCurrentProfile(supabase, userId),
      fetchActiveRoleAssignments(supabase, userId),
      fetchActiveOrganizationMemberships(supabase, userId),
      fetchActivePropertyMemberships(supabase, userId),
      fetchAccessibleOrganizations(supabase),
      fetchAccessibleProperties(supabase),
      fetchAuthorizedDepartments(supabase),
    ]);

    if (!profile || profile.status !== "active") {
      return { status: "error", reason: "context_load_failed" };
    }

    return {
      status: "authenticated",
      context: {
        user: {
          ...authState.user,
          profile,
        },
        roles,
        organizationMemberships,
        propertyMemberships,
        organizations,
        properties,
        departments,
      },
    };
  } catch {
    return { status: "error", reason: "context_load_failed" };
  }
}
