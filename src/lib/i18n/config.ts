export const LOCALES = ["pt-BR", "es", "en"] as const;

export type Locale = (typeof LOCALES)[number];

export const DEFAULT_LOCALE: Locale = "pt-BR";

export const LOCALE_STORAGE_KEY = "hotel-requests:locale";

export const LOCALE_LABELS: Record<Locale, string> = {
  "pt-BR": "Português",
  es: "Español",
  en: "English",
};

export const LOCALE_SHORT_LABELS: Record<Locale, string> = {
  "pt-BR": "PT",
  es: "ES",
  en: "EN",
};

export function isLocale(value: unknown): value is Locale {
  return typeof value === "string" && (LOCALES as readonly string[]).includes(value);
}
