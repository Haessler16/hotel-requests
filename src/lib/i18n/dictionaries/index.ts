import type { Locale } from "../config";
import { en } from "./en";
import { es } from "./es";
import { ptBR, type Dictionary } from "./pt-BR";

export type { Dictionary, TranslationKey } from "./pt-BR";

export const dictionaries: Record<Locale, Dictionary> = {
  "pt-BR": ptBR,
  es,
  en,
};

export function getDictionary(locale: Locale): Dictionary {
  return dictionaries[locale];
}
