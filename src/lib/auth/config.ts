/**
 * Configuración pública de Supabase Auth (Ficha 03).
 *
 * - Se lee de forma perezosa (nunca en el import) para que las rutas `/demo/*`
 *   y el build funcionen sin variables de entorno ni conexión a Supabase.
 * - Solo acepta URL + anon/publishable key públicas. Si detecta una key con
 *   rol `service_role` en un JWT, la rechaza: `service_role` nunca debe llegar
 *   al navegador ni a variables NEXT_PUBLIC_*.
 */

export interface SupabasePublicConfig {
  url: string;
  anonKey: string;
}

export class SupabaseNotConfiguredError extends Error {
  readonly code = "auth_not_configured";

  constructor() {
    super("Supabase Auth no está configurado en este entorno.");
    this.name = "SupabaseNotConfiguredError";
  }
}

function extractJwtRole(token: string): string | null {
  const parts = token.split(".");
  if (parts.length !== 3) {
    return null;
  }
  const payloadPart = parts[1];
  if (!payloadPart) {
    return null;
  }
  try {
    const base64 = payloadPart.replace(/-/g, "+").replace(/_/g, "/");
    const padded = base64.padEnd(Math.ceil(base64.length / 4) * 4, "=");
    const decoded =
      typeof atob === "function"
        ? atob(padded)
        : Buffer.from(padded, "base64").toString("utf8");
    const payload: unknown = JSON.parse(decoded);
    if (
      typeof payload === "object" &&
      payload !== null &&
      "role" in payload &&
      typeof (payload as { role?: unknown }).role === "string"
    ) {
      return (payload as { role: string }).role;
    }
    return null;
  } catch {
    return null;
  }
}

export function isForbiddenSupabaseKey(key: string): boolean {
  const role = extractJwtRole(key);
  return role === "service_role";
}

export function getSupabasePublicConfig(): SupabasePublicConfig | null {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL?.trim();
  const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY?.trim();

  if (!url || !anonKey) {
    return null;
  }

  try {
    const parsed = new URL(url);
    if (parsed.protocol !== "https:" && parsed.protocol !== "http:") {
      return null;
    }
  } catch {
    return null;
  }

  if (isForbiddenSupabaseKey(anonKey)) {
    return null;
  }

  return { url, anonKey };
}

export function isSupabaseAuthConfigured(): boolean {
  return getSupabasePublicConfig() !== null;
}

export function requireSupabasePublicConfig(): SupabasePublicConfig {
  const config = getSupabasePublicConfig();
  if (!config) {
    throw new SupabaseNotConfiguredError();
  }
  return config;
}
