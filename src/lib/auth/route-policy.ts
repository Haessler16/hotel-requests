import type { StaffRouteErrorCode } from "./types";

export const STAFF_ROUTE_PREFIX = "/app";
export const LOGIN_PATH = "/login";

/**
 * Prefijo reservado para el futuro panel de staff autenticado. Las rutas
 * `/demo/*` y públicas quedan fuera de esta política y no tocan Supabase.
 */
export function isStaffRoute(pathname: string): boolean {
  return (
    pathname === STAFF_ROUTE_PREFIX ||
    pathname.startsWith(`${STAFF_ROUTE_PREFIX}/`)
  );
}

export function isDemoRoute(pathname: string): boolean {
  return pathname === "/demo" || pathname.startsWith("/demo/");
}

/**
 * Solo se acepta como `next` una ruta interna del panel de staff, evitando
 * redirecciones abiertas hacia otros orígenes o rutas arbitrarias.
 */
export function sanitizeStaffNextPath(value: string | null | undefined): string {
  if (!value || value.length > 2048) {
    return STAFF_ROUTE_PREFIX;
  }
  if (
    !value.startsWith("/") ||
    value.startsWith("//") ||
    value.includes("\\") ||
    /[\u0000-\u001f]/.test(value)
  ) {
    return STAFF_ROUTE_PREFIX;
  }
  const pathname = value.split(/[?#]/, 1)[0] ?? "";
  return isStaffRoute(pathname) ? value : STAFF_ROUTE_PREFIX;
}

export function buildLoginRedirectUrl(
  origin: string,
  errorCode: StaffRouteErrorCode,
  nextPath?: string | null,
): URL {
  const url = new URL(LOGIN_PATH, origin);
  url.searchParams.set("error", errorCode);
  const safeNext = sanitizeStaffNextPath(nextPath);
  if (safeNext !== STAFF_ROUTE_PREFIX) {
    url.searchParams.set("next", safeNext);
  }
  return url;
}
