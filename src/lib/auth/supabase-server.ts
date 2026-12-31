import "server-only";

import { cookies } from "next/headers";
import { createServerClient } from "@supabase/ssr";
import type { SupabaseClient } from "@supabase/supabase-js";

import { getSupabasePublicConfig } from "./config";

/**
 * Crea un cliente nuevo por petición (nunca se reutiliza entre usuarios).
 * La sesión vive en cookies; `getUser()` valida el JWT contra Auth y puede
 * refrescar tokens escribiendo las cookies actualizadas.
 *
 * En Server Components las cookies son de solo lectura: el refresco de tokens
 * lo realiza el proxy antes de renderizar, por eso `setAll` tolera el error.
 */
export async function createSupabaseServerClient(): Promise<SupabaseClient | null> {
  const config = getSupabasePublicConfig();
  if (!config) {
    return null;
  }

  const cookieStore = await cookies();

  return createServerClient(config.url, config.anonKey, {
    cookieOptions: {
      path: "/",
      sameSite: "lax",
      secure: config.url.startsWith("https://"),
    },
    cookies: {
      getAll() {
        return cookieStore.getAll();
      },
      setAll(cookiesToSet) {
        try {
          cookiesToSet.forEach(({ name, value, options }) => {
            cookieStore.set(name, value, options);
          });
        } catch {
          // Server Component: el proxy ya mantiene la sesión actualizada.
        }
      },
    },
  });
}
