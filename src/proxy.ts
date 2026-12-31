import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

import { getSupabasePublicConfig } from "@/lib/auth/config";
import {
  buildLoginRedirectUrl,
  isStaffRoute,
} from "@/lib/auth/route-policy";
import { getStaffAuthState } from "@/lib/auth/session";
import type { StaffRouteErrorCode } from "@/lib/auth/types";

function redirectToLogin(
  request: NextRequest,
  errorCode: StaffRouteErrorCode,
  responseToCopy?: NextResponse,
): NextResponse {
  const url = buildLoginRedirectUrl(
    request.nextUrl.origin,
    errorCode,
    `${request.nextUrl.pathname}${request.nextUrl.search}`,
  );
  const redirect = NextResponse.redirect(url);
  redirect.headers.set("Cache-Control", "private, no-store");

  // Conserva cookies de sesión refrescados/eliminados por `@supabase/ssr`.
  if (responseToCopy) {
    responseToCopy.cookies
      .getAll()
      .forEach((cookie) => redirect.cookies.set(cookie));
  }
  return redirect;
}

/**
 * Protección de rutas privadas `/app/*` (Ficha 03).
 *
 * - Solo valida autenticación y que el perfil esté activo. NO decide permisos
 *   de negocio: RLS, funciones de autorización y RPCs siguen siendo la
 *   autoridad. Una ruta accesible aquí puede devolver 403/0 filas si el rol no
 *   alcanza.
 * - El matcher excluye `/`, `/demo/*` y assets: la demo nunca invoca Supabase.
 * - Fail-closed: sin configuración, sin sesión, usuario deshabilitado o error
 *   de comprobación redirigen a `/login` con un código seguro.
 */
export async function proxy(request: NextRequest): Promise<NextResponse> {
  const pathname = request.nextUrl.pathname;
  if (!isStaffRoute(pathname)) {
    return NextResponse.next();
  }

  const config = getSupabasePublicConfig();
  if (!config) {
    return redirectToLogin(request, "auth_not_configured");
  }

  let response = NextResponse.next({ request });

  try {
    const supabase = createServerClient(config.url, config.anonKey, {
      cookieOptions: {
        path: "/",
        sameSite: "lax",
        secure: config.url.startsWith("https://"),
      },
      cookies: {
        getAll() {
          return request.cookies.getAll();
        },
        setAll(cookiesToSet, headers) {
          cookiesToSet.forEach(({ name, value }) => {
            request.cookies.set(name, value);
          });
          response = NextResponse.next({ request });
          cookiesToSet.forEach(({ name, value, options }) => {
            response.cookies.set(name, value, options);
          });
          Object.entries(headers).forEach(([key, value]) => {
            response.headers.set(key, value);
          });
        },
      },
    });

    const authState = await getStaffAuthState(supabase);

    if (authState.status === "unauthenticated") {
      return redirectToLogin(request, "auth_required", response);
    }
    if (authState.status === "disabled") {
      return redirectToLogin(request, "account_disabled", response);
    }
    if (authState.status === "error") {
      return redirectToLogin(request, "auth_unavailable", response);
    }

    response.headers.set("Cache-Control", "private, no-store");
    return response;
  } catch {
    return redirectToLogin(request, "auth_unavailable");
  }
}

export const config = {
  matcher: ["/app", "/app/:path*"],
};
