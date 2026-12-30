import type { Locale } from "@/lib/i18n/config";

/** Texto de dominio disponible en todos los idiomas soportados por el prototipo. */
export type LocalizedText = Record<Locale, string>;

export type WithChildren = {
  children: React.ReactNode;
};
