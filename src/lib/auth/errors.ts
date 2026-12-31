import type { AuthErrorCode } from "./types";

/**
 * Traduce errores de Supabase Auth a códigos estables y seguros para la UI.
 * El mensaje original nunca se muestra ni se registra con datos de sesión.
 */
export function mapAuthError(error: unknown): AuthErrorCode {
  const code =
    typeof error === "object" &&
    error !== null &&
    "code" in error &&
    typeof (error as { code?: unknown }).code === "string"
      ? (error as { code: string }).code
      : "";
  const message =
    typeof error === "object" &&
    error !== null &&
    "message" in error &&
    typeof (error as { message?: unknown }).message === "string"
      ? (error as { message: string }).message.toLowerCase()
      : "";

  if (code === "invalid_credentials" || message.includes("invalid login credentials")) {
    return "invalid_credentials";
  }
  if (
    code === "email_not_confirmed" ||
    message.includes("email not confirmed")
  ) {
    return "email_not_confirmed";
  }
  if (
    code === "user_already_exists" ||
    code === "email_exists" ||
    message.includes("already registered")
  ) {
    return "email_taken";
  }
  if (code === "signup_disabled" || message.includes("signups not allowed")) {
    return "signup_disabled";
  }
  if (
    code === "weak_password" ||
    message.includes("password should be at least") ||
    message.includes("password is too weak")
  ) {
    return "weak_password";
  }
  if (
    code === "over_request_rate_limit" ||
    code === "over_email_send_rate_limit" ||
    message.includes("rate limit")
  ) {
    return "rate_limited";
  }
  if (code === "same_password" || message.includes("should be different")) {
    return "same_password";
  }
  if (
    code === "session_not_found" ||
    code === "refresh_token_not_found" ||
    code === "bad_jwt" ||
    message.includes("session")
  ) {
    return "session_not_found";
  }
  return "unknown";
}
