import type { Locale } from "./config";

/** Reemplaza marcadores `{nombre}` en un mensaje del diccionario. */
export function formatMessage(
  template: string,
  params?: Record<string, string | number>,
): string {
  if (!params) return template;
  return template.replace(/\{(\w+)\}/g, (match, name: string) => {
    const value = params[name];
    return value === undefined ? match : String(value);
  });
}

export function formatDateTime(iso: string, locale: Locale): string {
  return new Intl.DateTimeFormat(locale, {
    day: "2-digit",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
  }).format(new Date(iso));
}

export function formatShortDate(iso: string, locale: Locale): string {
  return new Intl.DateTimeFormat(locale, {
    day: "2-digit",
    month: "short",
  }).format(new Date(iso));
}

/**
 * Tiempo relativo localizado con Intl.RelativeTimeFormat.
 * `justNowLabel` se usa para diferencias menores a 45 segundos.
 */
export function formatRelativeTime(
  iso: string,
  locale: Locale,
  justNowLabel: string,
  now: number = Date.now(),
): string {
  const diffMs = now - new Date(iso).getTime();
  const diffSeconds = Math.round(diffMs / 1000);

  if (diffSeconds < 45) return justNowLabel;

  const formatter = new Intl.RelativeTimeFormat(locale, { numeric: "auto" });
  const diffMinutes = Math.round(diffSeconds / 60);
  if (diffMinutes < 60) return formatter.format(-diffMinutes, "minute");

  const diffHours = Math.round(diffMinutes / 60);
  if (diffHours < 24) return formatter.format(-diffHours, "hour");

  return formatter.format(-Math.round(diffHours / 24), "day");
}

export function formatList(items: string[], locale: Locale): string {
  return new Intl.ListFormat(locale, {
    style: "long",
    type: "conjunction",
  }).format(items);
}
