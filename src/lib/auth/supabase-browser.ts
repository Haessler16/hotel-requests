import { createBrowserClient } from "@supabase/ssr";
import type { SupabaseClient } from "@supabase/supabase-js";

import { getSupabasePublicConfig } from "./config";

let browserClient: SupabaseClient | null = null;

function isHttpsUrl(url: string): boolean {
  return url.startsWith("https://");
}

/**
 * Cliente de navegador con sesión en cookies y refresco automático. Se crea de
 * forma perezosa: la demo y el build funcionan sin variables de Supabase.
 * Devuelve `null` si el entorno no está configurado o si se invoca en servidor.
 */
export function getSupabaseBrowserClient(): SupabaseClient | null {
  if (typeof window === "undefined") {
    return null;
  }

  const config = getSupabasePublicConfig();
  if (!config) {
    return null;
  }

  if (browserClient) {
    return browserClient;
  }

  browserClient = createBrowserClient(config.url, config.anonKey, {
    cookieOptions: {
      path: "/",
      sameSite: "lax",
      secure: isHttpsUrl(config.url),
    },
  });

  return browserClient;
}
