import type {
  AdminArticleOptions,
  AdminCatalogArticle,
  AdminProperty,
  ArticleFormValues,
  CategoryFormValues,
  OptionDraft,
  OptionGroupDraft,
  OptionGroupPayload,
  SupportedLocale,
  TranslationMap,
} from "./admin-types";

/**
 * Lógica pura y comprobable de administración de catálogos (Ficha 05).
 * No usa `@/` ni APIs de navegador para poder ejecutarse con `node --test`.
 */

export const KEY_PATTERN = /^[a-z][a-z0-9_]{1,59}$/;
export const MONEY_PATTERN = /^\d{1,7}(\.\d{1,2})?$/;
export const SIGNED_MONEY_PATTERN = /^-?\d{1,7}(\.\d{1,2})?$/;
export const MAX_MONEY = 9999999.99;

export type ValidationErrorCode =
  | "required"
  | "invalid_key"
  | "invalid_number"
  | "invalid_money"
  | "invalid_range"
  | "invalid_selection_limits"
  | "required_needs_min"
  | "optional_needs_zero"
  | "active_needs_option"
  | "max_exceeds_options"
  | "duplicate_key";

export function isBlank(value: string | null | undefined): boolean {
  return value === null || value === undefined || value.trim().length === 0;
}

export function emptyToNull(value: string | null | undefined): string | null {
  if (value === null || value === undefined) return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
}

/** Convierte un `numeric` de PostgREST (string o number) a cadena decimal. */
export function normalizeDecimal(value: unknown): string | null {
  if (value === null || value === undefined) return null;
  if (typeof value === "number") {
    if (!Number.isFinite(value)) return null;
    return value.toFixed(2);
  }
  if (typeof value === "string") {
    const trimmed = value.trim();
    return trimmed.length > 0 ? trimmed : null;
  }
  return null;
}

export function normalizeTranslations(value: unknown): TranslationMap {
  if (typeof value !== "object" || value === null) return {};
  const source = value as Record<string, unknown>;
  const result: TranslationMap = {};
  for (const locale of ["pt-BR", "es", "en"] as const) {
    const entry = source[locale];
    if (typeof entry === "string" && entry.trim().length > 0) {
      result[locale] = entry.trim();
    }
  }
  return result;
}

export function normalizeNumber(value: unknown, fallback = 0): number {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string") {
    const parsed = Number(value);
    if (Number.isFinite(parsed)) return parsed;
  }
  return fallback;
}

export function normalizeBoolean(value: unknown, fallback = false): boolean {
  return typeof value === "boolean" ? value : fallback;
}

export function normalizeNullableString(value: unknown): string | null {
  return typeof value === "string" && value.length > 0 ? value : null;
}

/**
 * Genera una clave estable ASCII a partir de un texto (nombres con acentos,
 * espacios o símbolos). Cumple `KEY_PATTERN` o devuelve `item`.
 */
export function slugifyKey(input: string): string {
  const normalized = input
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase();
  const cleaned = normalized
    .replace(/[^a-z0-9]+/g, "_")
    .replace(/^_+|_+$/g, "");
  if (cleaned.length === 0) return "item";
  let value = /^[a-z]/.test(cleaned) ? cleaned : `item_${cleaned}`;
  if (value.length === 1) value = `${value}_item`;
  value = value.slice(0, 60).replace(/_+$/g, "");
  return KEY_PATTERN.test(value) ? value : "item";
}

export function isValidKey(value: string): boolean {
  return KEY_PATTERN.test(value.trim());
}

export function moneyValidationError(
  value: string,
  options: { allowEmpty: boolean; allowNegative?: boolean },
): ValidationErrorCode | null {
  const trimmed = value.trim();
  if (trimmed.length === 0) {
    return options.allowEmpty ? null : "required";
  }
  const pattern = options.allowNegative
    ? SIGNED_MONEY_PATTERN
    : MONEY_PATTERN;
  if (!pattern.test(trimmed)) return "invalid_money";
  const numeric = Number(trimmed);
  if (!Number.isFinite(numeric)) return "invalid_money";
  const limit = options.allowNegative ? MAX_MONEY : MAX_MONEY;
  if (numeric > limit || numeric < (options.allowNegative ? -MAX_MONEY : 0)) {
    return "invalid_money";
  }
  return null;
}

export function integerValidationError(
  value: string,
  min: number,
  max: number,
): ValidationErrorCode | null {
  const trimmed = value.trim();
  if (!/^-?\d+$/.test(trimmed)) return "invalid_number";
  const parsed = Number(trimmed);
  if (!Number.isInteger(parsed) || parsed < min || parsed > max) {
    return "invalid_range";
  }
  return null;
}

export function validateSelectionLimits(input: {
  isRequired: boolean;
  minSelections: number;
  maxSelections: number;
  optionCount: number;
  isActive: boolean;
}): ValidationErrorCode | null {
  const { isRequired, minSelections, maxSelections, optionCount, isActive } =
    input;
  if (
    !Number.isInteger(minSelections) ||
    !Number.isInteger(maxSelections) ||
    minSelections < 0 ||
    maxSelections < 1 ||
    minSelections > maxSelections
  ) {
    return "invalid_selection_limits";
  }
  if (isRequired && minSelections < 1) return "required_needs_min";
  if (!isRequired && minSelections !== 0) return "optional_needs_zero";
  if (isActive && optionCount === 0) return "active_needs_option";
  if (optionCount > 0 && maxSelections > optionCount) {
    return "max_exceeds_options";
  }
  return null;
}

export function buildTranslationMap(
  base: string,
  es?: string,
  en?: string,
  ptBrKey: SupportedLocale = "pt-BR",
): TranslationMap {
  const result: TranslationMap = {};
  const baseValue = emptyToNull(base);
  const esValue = emptyToNull(es);
  const enValue = emptyToNull(en);
  if (baseValue) result[ptBrKey] = baseValue;
  if (esValue) result.es = esValue;
  if (enValue) result.en = enValue;
  return result;
}

export function resolveLocalized(
  base: string | null | undefined,
  translations: TranslationMap | null | undefined,
  locale: SupportedLocale,
): string {
  const translated = translations?.[locale];
  if (typeof translated === "string" && translated.trim().length > 0) {
    return translated;
  }
  const pt = translations?.["pt-BR"];
  if (typeof pt === "string" && pt.trim().length > 0) return pt;
  return base ?? "";
}

export function formatMoney(
  amount: string | null | undefined,
  currency: string,
  locale: SupportedLocale,
): string {
  const decimal = normalizeDecimal(amount);
  if (decimal === null) return "—";
  const numeric = Number(decimal);
  if (!Number.isFinite(numeric)) return `${currency} ${decimal}`;
  try {
    return new Intl.NumberFormat(locale, {
      style: "currency",
      currency,
      minimumFractionDigits: 2,
      maximumFractionDigits: 2,
    }).format(numeric);
  } catch {
    return `${currency} ${decimal}`;
  }
}

export function formatPriceAdjustment(
  amount: string | null | undefined,
  currency: string,
  locale: SupportedLocale,
): string | null {
  const decimal = normalizeDecimal(amount);
  if (decimal === null) return null;
  const numeric = Number(decimal);
  if (!Number.isFinite(numeric) || numeric === 0) return null;
  const formatted = formatMoney(Math.abs(numeric).toFixed(2), currency, locale);
  return numeric > 0 ? `+${formatted}` : `-${formatted}`;
}

export interface Reorderable {
  id: string;
  sortOrder: number;
}

export interface SortOrderUpdate {
  id: string;
  sortOrder: number;
}

/**
 * Calcula los cambios de orden para mover un elemento una posición arriba o
 * abajo. Mantiene el orden estable y evita valores negativos cuando hay
 * empates.
 */
export function planReorder<T extends Reorderable>(
  items: readonly T[],
  itemId: string,
  direction: "up" | "down",
): SortOrderUpdate[] {
  const sorted = [...items].sort(
    (a, b) => a.sortOrder - b.sortOrder || a.id.localeCompare(b.id),
  );
  const index = sorted.findIndex((item) => item.id === itemId);
  if (index < 0) return [];
  const targetIndex = direction === "up" ? index - 1 : index + 1;
  if (targetIndex < 0 || targetIndex >= sorted.length) return [];

  const current = sorted[index];
  const neighbor = sorted[targetIndex];
  if (!current || !neighbor) return [];

  let currentNext: number;
  let neighborNext: number;
  if (direction === "up") {
    // El elemento actual pasa delante del vecino anterior.
    if (neighbor.sortOrder < current.sortOrder) {
      currentNext = neighbor.sortOrder;
      neighborNext = current.sortOrder;
    } else {
      currentNext = neighbor.sortOrder;
      neighborNext = neighbor.sortOrder + 1;
    }
  } else if (neighbor.sortOrder > current.sortOrder) {
    currentNext = neighbor.sortOrder;
    neighborNext = current.sortOrder;
  } else {
    currentNext = current.sortOrder + 1;
    neighborNext = current.sortOrder;
  }

  const updates: SortOrderUpdate[] = [];
  if (currentNext !== current.sortOrder) {
    updates.push({ id: current.id, sortOrder: currentNext });
  }
  if (neighborNext !== neighbor.sortOrder) {
    updates.push({ id: neighbor.id, sortOrder: neighborNext });
  }
  return updates;
}

export function validateCategoryForm(
  values: CategoryFormValues,
  options: { isNew: boolean },
): ValidationErrorCode | null {
  if (options.isNew && !isValidKey(values.key)) return "invalid_key";
  if (isBlank(values.internalName)) return "required";
  if (isBlank(values.name)) return "required";
  if (values.internalName.trim().length > 160) return "invalid_range";
  if (values.name.trim().length > 160) return "invalid_range";
  if (values.description.trim().length > 500) return "invalid_range";
  const orderError = integerValidationError(values.sortOrder, 0, 10000);
  if (orderError) return orderError;
  return null;
}

export function validateArticleForm(
  values: ArticleFormValues,
  options: { isNew: boolean },
): ValidationErrorCode | null {
  if (options.isNew && !isValidKey(values.key)) return "invalid_key";
  if (isBlank(values.name)) return "required";
  if (values.name.trim().length > 160) return "invalid_range";
  if (values.guestName.trim().length > 160) return "invalid_range";
  if (values.description.trim().length > 500) return "invalid_range";
  if (values.staffDescription.trim().length > 500) return "invalid_range";
  if (values.guestInfo.trim().length > 500) return "invalid_range";
  if (values.imageUrl.trim().length > 500) return "invalid_range";
  if (/^data:/i.test(values.imageUrl.trim())) return "invalid_money";
  const minError = integerValidationError(values.minQuantity, 1, 999);
  if (minError) return minError;
  const maxError = integerValidationError(values.maxQuantity, 1, 999);
  if (maxError) return maxError;
  if (Number(values.maxQuantity) < Number(values.minQuantity)) {
    return "invalid_range";
  }
  if (values.prepMinutes.trim().length > 0) {
    const prepError = integerValidationError(values.prepMinutes, 0, 1440);
    if (prepError) return prepError;
  }
  const orderError = integerValidationError(values.sortOrder, 0, 10000);
  if (orderError) return orderError;
  const priceError = moneyValidationError(values.priceAmount, {
    allowEmpty: true,
  });
  if (priceError) return priceError;
  return null;
}

export function articleValuesFromAdmin(
  article: AdminCatalogArticle,
): ArticleFormValues {
  return {
    key: article.articleKey,
    name: article.articleName,
    guestName: article.guestName,
    nameTranslationsEs: article.nameTranslations.es ?? "",
    nameTranslationsEn: article.nameTranslations.en ?? "",
    guestNameTranslationsEs: article.guestNameTranslations.es ?? "",
    guestNameTranslationsEn: article.guestNameTranslations.en ?? "",
    description: article.description ?? "",
    descriptionTranslationsEs: article.descriptionTranslations.es ?? "",
    descriptionTranslationsEn: article.descriptionTranslations.en ?? "",
    staffDescription: article.staffDescription ?? "",
    imageUrl: article.imageUrl ?? "",
    itemType: article.itemType,
    unit: article.unit,
    minQuantity: String(article.minQuantity),
    maxQuantity: String(article.maxQuantity),
    priceAmount: article.priceAmount ?? "",
    categoryId: article.categoryId ?? "",
    prepMinutes:
      article.prepMinutes === null ? "" : String(article.prepMinutes),
    guestInfo: article.guestInfo ?? "",
    sortOrder: String(article.sortOrder),
  };
}

export function categoryValuesFromAdmin(category: {
  internalName: string;
  name: string;
  nameTranslations: TranslationMap;
  description: string | null;
  descriptionTranslations: TranslationMap;
  imageUrl: string | null;
  sortOrder: number;
  key: string;
}): CategoryFormValues {
  return {
    key: category.key,
    internalName: category.internalName,
    name: category.name,
    nameTranslationsEs: category.nameTranslations.es ?? "",
    nameTranslationsEn: category.nameTranslations.en ?? "",
    description: category.description ?? "",
    descriptionTranslationsEs: category.descriptionTranslations.es ?? "",
    descriptionTranslationsEn: category.descriptionTranslations.en ?? "",
    imageUrl: category.imageUrl ?? "",
    sortOrder: String(category.sortOrder),
  };
}

export function optionDraftFromGroups(
  groups: AdminArticleOptions["variantGroups"] | AdminArticleOptions["addonGroups"],
  kind: "variant" | "addon",
): OptionGroupDraft[] {
  return groups.map((group) => ({
    key: group.key,
    name: group.name,
    nameTranslationsEs: group.nameTranslations.es ?? "",
    nameTranslationsEn: group.nameTranslations.en ?? "",
    description: group.description ?? "",
    isRequired: group.isRequired,
    minSelections: String(group.minSelections),
    maxSelections: String(group.maxSelections),
    sortOrder: String(group.sortOrder),
    isActive: group.isActive,
    isNew: false,
    origin: group.origin,
    options: group.options.map((option) => ({
      key: option.key,
      name: option.name,
      nameTranslationsEs: option.nameTranslations.es ?? "",
      nameTranslationsEn: option.nameTranslations.en ?? "",
      description: option.description ?? "",
      price:
        kind === "variant"
          ? ((option as { priceAdjustment?: string | null }).priceAdjustment ??
            "")
          : ((option as { priceAmount?: string | null }).priceAmount ?? ""),
      isAvailable: option.isAvailable,
      sortOrder: String(option.sortOrder),
      isActive: option.isActive,
      isNew: false,
    })),
  }));
}

export function newOptionDraft(overrides: Partial<OptionDraft> = {}): OptionDraft {
  return {
    key: "",
    name: "",
    nameTranslationsEs: "",
    nameTranslationsEn: "",
    description: "",
    price: "",
    isAvailable: true,
    sortOrder: "0",
    isActive: true,
    isNew: true,
    ...overrides,
  };
}

export function newOptionGroupDraft(
  overrides: Partial<OptionGroupDraft> = {},
): OptionGroupDraft {
  return {
    key: "",
    name: "",
    nameTranslationsEs: "",
    nameTranslationsEn: "",
    description: "",
    isRequired: false,
    minSelections: "0",
    maxSelections: "1",
    sortOrder: "0",
    isActive: true,
    isNew: true,
    origin: "property",
    options: [],
    ...overrides,
  };
}

export function validateOptionGroupDraft(
  draft: OptionGroupDraft,
  kind: "variant" | "addon",
): ValidationErrorCode | null {
  if (!isValidKey(draft.key)) return "invalid_key";
  if (isBlank(draft.name)) return "required";
  const minError = integerValidationError(draft.minSelections, 0, 50);
  if (minError) return minError;
  const maxError = integerValidationError(draft.maxSelections, 1, 50);
  if (maxError) return maxError;
  const sortError = integerValidationError(draft.sortOrder, 0, 10000);
  if (sortError) return sortError;
  const seen = new Set<string>();
  for (const option of draft.options) {
    if (!isValidKey(option.key)) return "invalid_key";
    if (isBlank(option.name)) return "required";
    if (seen.has(option.key.trim())) return "duplicate_key";
    seen.add(option.key.trim());
    const priceError = moneyValidationError(option.price, {
      allowEmpty: true,
      allowNegative: kind === "variant",
    });
    if (priceError) return priceError;
    const optionSortError = integerValidationError(option.sortOrder, 0, 10000);
    if (optionSortError) return optionSortError;
  }
  return validateSelectionLimits({
    isRequired: draft.isRequired,
    minSelections: Number(draft.minSelections),
    maxSelections: Number(draft.maxSelections),
    optionCount: draft.options.length,
    isActive: draft.isActive,
  });
}

export function validateOptionGroupDrafts(
  drafts: readonly OptionGroupDraft[],
  kind: "variant" | "addon",
): ValidationErrorCode | null {
  const seenGroups = new Set<string>();
  for (const draft of drafts) {
    const key = draft.key.trim();
    if (seenGroups.has(key)) return "duplicate_key";
    seenGroups.add(key);
    const error = validateOptionGroupDraft(draft, kind);
    if (error) return error;
  }
  return null;
}

export function optionGroupsToPayload(
  drafts: OptionGroupDraft[],
  kind: "variant" | "addon",
): OptionGroupPayload[] {
  return drafts.map((group) => ({
    key: group.key.trim(),
    name: group.name.trim(),
    name_translations: buildTranslationMap(
      group.name,
      group.nameTranslationsEs,
      group.nameTranslationsEn,
    ),
    description: emptyToNull(group.description),
    is_required: group.isRequired,
    min_selections: Number(group.minSelections),
    max_selections: Number(group.maxSelections),
    sort_order: Number(group.sortOrder),
    is_active: group.isActive,
    options: group.options.map((option) => ({
      key: option.key.trim(),
      name: option.name.trim(),
      name_translations: buildTranslationMap(
        option.name,
        option.nameTranslationsEs,
        option.nameTranslationsEn,
      ),
      description: emptyToNull(option.description),
      ...(kind === "variant"
        ? { price_adjustment: emptyToNull(option.price) }
        : { price_amount: emptyToNull(option.price) }),
      is_available: option.isAvailable,
      sort_order: Number(option.sortOrder),
      is_active: option.isActive,
    })),
  }));
}

export const MAX_IMAGE_BYTES = 2 * 1024 * 1024;
export const ALLOWED_IMAGE_TYPES = [
  "image/jpeg",
  "image/png",
  "image/webp",
  "image/avif",
] as const;

export type ImageValidationError =
  | "image_required"
  | "image_type"
  | "image_size";

export function validateImageFile(file: {
  type: string;
  size: number;
}): ImageValidationError | null {
  if (
    !(ALLOWED_IMAGE_TYPES as readonly string[]).includes(file.type.toLowerCase())
  ) {
    return "image_type";
  }
  if (file.size <= 0) return "image_required";
  if (file.size > MAX_IMAGE_BYTES) return "image_size";
  return null;
}

export function imageExtensionForType(type: string): string {
  switch (type.toLowerCase()) {
    case "image/jpeg":
      return "jpg";
    case "image/png":
      return "png";
    case "image/webp":
      return "webp";
    case "image/avif":
      return "avif";
    default:
      return "bin";
  }
}

export function findPropertyById(
  properties: readonly AdminProperty[],
  propertyId: string | null,
): AdminProperty | null {
  if (!propertyId) return null;
  return properties.find((property) => property.id === propertyId) ?? null;
}

export function sortByOrder<T extends { sortOrder: number }>(
  items: readonly T[],
  tieBreaker?: (item: T) => string,
): T[] {
  return [...items].sort((a, b) => {
    const byOrder = a.sortOrder - b.sortOrder;
    if (byOrder !== 0) return byOrder;
    return (tieBreaker ? tieBreaker(a).localeCompare(tieBreaker(b)) : 0) || 0;
  });
}

export function availableCount(
  articles: readonly Pick<AdminCatalogArticle, "isActive" | "isAvailable">[],
): { active: number; unavailable: number; total: number } {
  const activeArticles = articles.filter((article) => article.isActive);
  return {
    active: activeArticles.length,
    unavailable: activeArticles.filter((article) => !article.isAvailable).length,
    total: articles.length,
  };
}

export function availabilityTimestampToLocalInput(
  iso: string | null,
): string {
  if (!iso) return "";
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return "";
  const pad = (value: number) => String(value).padStart(2, "0");
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(
    date.getDate(),
  )}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

export type PresentationDepartmentKey =
  | "housekeeping"
  | "maintenance"
  | "room_service";

/**
 * Traduce la clave de departamento de PostgreSQL (`governance`) a la clave de
 * presentación de la UI (`housekeeping`) para reutilizar `DepartmentIcon`.
 */
export function toPresentationDepartmentKey(
  key: string,
): PresentationDepartmentKey {
  if (key === "maintenance") return "maintenance";
  if (key === "room_service") return "room_service";
  return "housekeeping";
}

export function isRoomServiceDepartment(key: string): boolean {
  return key === "room_service";
}

export function localDateTimeToIso(value: string): string | null {
  const trimmed = value.trim();
  if (trimmed.length === 0) return null;
  const date = new Date(trimmed);
  if (Number.isNaN(date.getTime())) return null;
  return date.toISOString();
}

export function validateAvailabilityInput(input: {
  isAvailable: boolean;
  reason: string;
  unavailableUntilLocal: string;
  now?: number;
}): ValidationErrorCode | null {
  if (input.reason.trim().length > 200) return "invalid_range";
  if (input.isAvailable) return null;
  const trimmed = input.unavailableUntilLocal.trim();
  if (trimmed.length === 0) return null;
  const date = new Date(trimmed);
  if (Number.isNaN(date.getTime())) return "invalid_number";
  const now = input.now ?? Date.now();
  if (date.getTime() <= now) return "invalid_range";
  return null;
}

export function defaultCategoryValues(key = ""): CategoryFormValues {
  return {
    key,
    internalName: "",
    name: "",
    nameTranslationsEs: "",
    nameTranslationsEn: "",
    description: "",
    descriptionTranslationsEs: "",
    descriptionTranslationsEn: "",
    imageUrl: "",
    sortOrder: "0",
  };
}

export function defaultArticleValues(
  overrides: Partial<ArticleFormValues> = {},
): ArticleFormValues {
  return {
    key: "",
    name: "",
    guestName: "",
    nameTranslationsEs: "",
    nameTranslationsEn: "",
    guestNameTranslationsEs: "",
    guestNameTranslationsEn: "",
    description: "",
    descriptionTranslationsEs: "",
    descriptionTranslationsEn: "",
    staffDescription: "",
    imageUrl: "",
    itemType: "service",
    unit: "unit",
    minQuantity: "1",
    maxQuantity: "1",
    priceAmount: "",
    categoryId: "",
    prepMinutes: "",
    guestInfo: "",
    sortOrder: "0",
    ...overrides,
  };
}
