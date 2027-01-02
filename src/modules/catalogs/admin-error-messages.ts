import type { TranslationKey } from "@/lib/i18n/dictionaries";

import { CatalogAdminError } from "./admin-repository";
import type {
  ImageValidationError,
  ValidationErrorCode,
} from "./admin-logic";

/** Convierte un error de la capa de datos en una clave de traducción segura. */
export function catalogErrorKey(error: unknown): TranslationKey {
  if (error instanceof CatalogAdminError) {
    const key = `catalogAdmin.error.${error.code}`;
    return key as TranslationKey;
  }
  return "catalogAdmin.error.unknown";
}

/** Convierte un código de validación de formulario en su mensaje localizado. */
export function validationErrorKey(
  code: ValidationErrorCode | ImageValidationError,
): TranslationKey {
  const key = `catalogAdmin.validation.${code}`;
  return key as TranslationKey;
}
