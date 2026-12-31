import type { UserProfile } from "@/lib/data/types";

/**
 * Identidad de staff autenticada. Procede de `auth.getUser()` (validado contra
 * Supabase Auth) y de `user_profiles` leído bajo RLS; nunca de metadatos
 * editables por el usuario.
 */
export interface StaffAuthUser {
  id: string;
  email: string | null;
  emailConfirmedAt: string | null;
}

export interface StaffIdentity extends StaffAuthUser {
  profile: UserProfile;
}

export type StaffAuthState =
  | { status: "authenticated"; user: StaffAuthUser }
  | { status: "unauthenticated" }
  | { status: "disabled"; userId: string }
  | { status: "error"; reason: "session_check_failed" };

export type StaffSessionStatus =
  | "loading"
  | "unconfigured"
  | "unauthenticated"
  | "disabled"
  | "error"
  | "authenticated";

/** Estados de sesión que la UI puede representar sin conocer detalles internos. */
export type StaffSessionState =
  | { status: "loading" }
  | { status: "unconfigured" }
  | { status: "unauthenticated" }
  | { status: "disabled"; userId: string }
  | { status: "error"; reason: "session_check_failed" }
  | { status: "authenticated"; user: StaffAuthUser };

export type AuthErrorCode =
  | "not_configured"
  | "invalid_input"
  | "invalid_credentials"
  | "email_not_confirmed"
  | "email_taken"
  | "signup_disabled"
  | "weak_password"
  | "rate_limited"
  | "disabled_account"
  | "same_password"
  | "session_not_found"
  | "unknown";

export type AuthActionResult =
  | { ok: true }
  | { ok: false; code: AuthErrorCode };

export type SignUpResult =
  | { ok: true; status: "confirmation_required" | "session_created" }
  | { ok: false; code: AuthErrorCode };

export type SignOutScope = "local" | "global";

export type StaffRouteErrorCode =
  | "auth_not_configured"
  | "auth_required"
  | "account_disabled"
  | "auth_unavailable";
