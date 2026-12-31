import type { SupabaseClient } from "@supabase/supabase-js";
import { z } from "zod";

import { mapAuthError } from "./errors";
import type {
  AuthActionResult,
  SignOutScope,
  SignUpResult,
  StaffAuthState,
} from "./types";

const emailSchema = z
  .string()
  .trim()
  .toLowerCase()
  .email()
  .max(254);

const passwordSchema = z.string().min(8).max(72);

const signInSchema = z.object({
  email: emailSchema,
  password: z.string().min(1).max(72),
});

const signUpSchema = z.object({
  email: emailSchema,
  password: passwordSchema,
  emailRedirectTo: z.string().url().optional(),
});

/**
 * Estado de sesión de staff obtenido en servidor o cliente:
 * 1) `auth.getUser()` valida la identidad contra Supabase Auth (no confía en
 *    `getSession()` ni en cookies sin verificar).
 * 2) `is_active_user()` (SECURITY DEFINER) comprueba que el perfil exista y
 *    esté `active`. Un usuario `disabled` es expulsado de su sesión local.
 * 3) RLS sigue siendo la autoridad final de cada dato/operación.
 */
export async function getStaffAuthState(
  supabase: SupabaseClient,
): Promise<StaffAuthState> {
  let user;
  try {
    const { data, error } = await supabase.auth.getUser();
    if (error || !data.user) {
      return { status: "unauthenticated" };
    }
    user = data.user;
  } catch {
    return { status: "error", reason: "session_check_failed" };
  }

  try {
    const { data: active, error: activeError } = await supabase.rpc(
      "is_active_user",
    );
    if (activeError) {
      return { status: "error", reason: "session_check_failed" };
    }
    if (active !== true) {
      await supabase.auth.signOut({ scope: "local" }).catch(() => undefined);
      return { status: "disabled", userId: user.id };
    }
  } catch {
    return { status: "error", reason: "session_check_failed" };
  }

  return {
    status: "authenticated",
    user: {
      id: user.id,
      email: user.email ?? null,
      emailConfirmedAt: user.email_confirmed_at ?? null,
    },
  };
}

function validAuthResult(
  error: unknown,
  success: { ok: true } = { ok: true },
): AuthActionResult {
  if (error) {
    return { ok: false, code: mapAuthError(error) };
  }
  return success;
}

export async function signInStaff(
  supabase: SupabaseClient,
  input: { email: string; password: string },
): Promise<AuthActionResult> {
  const parsed = signInSchema.safeParse(input);
  if (!parsed.success) {
    return { ok: false, code: "invalid_input" };
  }

  try {
    const { data, error } = await supabase.auth.signInWithPassword(
      parsed.data,
    );
    if (error || !data.user) {
      return { ok: false, code: error ? mapAuthError(error) : "unknown" };
    }

    const { data: active, error: activeError } = await supabase.rpc(
      "is_active_user",
    );
    if (activeError) {
      await supabase.auth.signOut({ scope: "local" }).catch(() => undefined);
      return { ok: false, code: "unknown" };
    }
    if (active !== true) {
      await supabase.auth.signOut({ scope: "local" }).catch(() => undefined);
      return { ok: false, code: "disabled_account" };
    }

    return { ok: true };
  } catch {
    return { ok: false, code: "unknown" };
  }
}

/**
 * Alta de staff por email+contraseña con confirmación de email. No otorga
 * ningún acceso: sin membresía/asignación el usuario no ve datos por RLS.
 * En producción se recomienda deshabilitar el auto-registro y aprovisionar
 * cuentas desde un procedimiento administrativo.
 */
export async function signUpStaff(
  supabase: SupabaseClient,
  input: { email: string; password: string; emailRedirectTo?: string },
): Promise<SignUpResult> {
  const parsed = signUpSchema.safeParse(input);
  if (!parsed.success) {
    return { ok: false, code: "invalid_input" };
  }

  try {
    const { data, error } = await supabase.auth.signUp({
      email: parsed.data.email,
      password: parsed.data.password,
      options: parsed.data.emailRedirectTo
        ? { emailRedirectTo: parsed.data.emailRedirectTo }
        : undefined,
    });
    if (error) {
      return { ok: false, code: mapAuthError(error) };
    }

    // Con confirmación de email activa no hay sesión hasta confirmar.
    if (data.session) {
      await supabase.auth.signOut({ scope: "local" }).catch(() => undefined);
      return { ok: true, status: "session_created" };
    }
    return { ok: true, status: "confirmation_required" };
  } catch {
    return { ok: false, code: "unknown" };
  }
}

export async function resendStaffConfirmation(
  supabase: SupabaseClient,
  input: { email: string; emailRedirectTo?: string },
): Promise<AuthActionResult> {
  const parsed = z.object({ email: emailSchema }).safeParse(input);
  if (!parsed.success) {
    return { ok: false, code: "invalid_input" };
  }

  try {
    const { error } = await supabase.auth.resend({
      type: "signup",
      email: parsed.data.email,
      options: input.emailRedirectTo
        ? { emailRedirectTo: input.emailRedirectTo }
        : undefined,
    });
    return validAuthResult(error);
  } catch {
    return { ok: false, code: "unknown" };
  }
}

export async function requestStaffPasswordReset(
  supabase: SupabaseClient,
  input: { email: string; redirectTo: string },
): Promise<AuthActionResult> {
  const parsed = z
    .object({ email: emailSchema, redirectTo: z.string().url() })
    .safeParse(input);
  if (!parsed.success) {
    return { ok: false, code: "invalid_input" };
  }

  try {
    const { error } = await supabase.auth.resetPasswordForEmail(
      parsed.data.email,
      { redirectTo: parsed.data.redirectTo },
    );
    // No revelar si el email existe: solo fallos operativos/rate limit.
    if (error) {
      const mapped = mapAuthError(error);
      if (mapped === "rate_limited") {
        return { ok: false, code: mapped };
      }
    }
    return { ok: true };
  } catch {
    return { ok: false, code: "unknown" };
  }
}

export async function updateStaffPassword(
  supabase: SupabaseClient,
  input: { password: string },
): Promise<AuthActionResult> {
  const parsed = z.object({ password: passwordSchema }).safeParse(input);
  if (!parsed.success) {
    return { ok: false, code: "invalid_input" };
  }

  try {
    const { error } = await supabase.auth.updateUser({
      password: parsed.data.password,
    });
    return validAuthResult(error);
  } catch {
    return { ok: false, code: "unknown" };
  }
}

export async function signOutStaff(
  supabase: SupabaseClient,
  scope: SignOutScope = "local",
): Promise<AuthActionResult> {
  try {
    const { error } = await supabase.auth.signOut({ scope });
    return validAuthResult(error);
  } catch {
    return { ok: false, code: "unknown" };
  }
}

/**
 * Fuerza la validación/refresco de la sesión actual. El cliente de navegador
 * ya refresca automáticamente; en servidor el proxy valida en cada petición.
 */
export async function refreshStaffSession(
  supabase: SupabaseClient,
): Promise<AuthActionResult> {
  try {
    const { data, error } = await supabase.auth.refreshSession();
    if (error || !data.session) {
      return {
        ok: false,
        code: error ? mapAuthError(error) : "session_not_found",
      };
    }
    return { ok: true };
  } catch {
    return { ok: false, code: "unknown" };
  }
}
