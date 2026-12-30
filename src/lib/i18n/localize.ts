import type { LocalizedText } from "@/types/common";
import type { Locale } from "./config";

/** Devuelve el texto en el idioma activo, con pt-BR como respaldo. */
export function localize(text: LocalizedText, locale: Locale): string {
  return text[locale] ?? text["pt-BR"];
}
