/**
 * Tipos de administración de catálogos (Ficha 05).
 *
 * Reflejan las respuestas de los resolvers/RPCs de administración definidos en
 * `supabase/migrations/20261231100100_*` y `20261231100200_*`. La autoridad de
 * seguridad y validación sigue siendo PostgreSQL; estos tipos solo tipan la UI
 * y la capa de datos del navegador.
 */

export type SupportedLocale = "pt-BR" | "es" | "en";

export type TranslationMap = Partial<Record<SupportedLocale, string>>;

export type CategoryOrigin =
  | "organization"
  | "property_customized"
  | "property";

export type ArticleOrigin =
  | "organization"
  | "property_customized"
  | "property"
  | "property_disabled";

export type ItemType = "service" | "maintenance";

export type ArticleUnit = "unit" | "serving" | "bottle" | "person" | "kit";

export const ARTICLE_UNITS: readonly ArticleUnit[] = [
  "unit",
  "serving",
  "bottle",
  "person",
  "kit",
];

export const ITEM_TYPES: readonly ItemType[] = ["service", "maintenance"];

export interface AdminCategory {
  departmentKey: string;
  categoryId: string;
  organizationCategoryId: string | null;
  propertyCategoryId: string | null;
  key: string;
  internalName: string;
  name: string;
  nameTranslations: TranslationMap;
  description: string | null;
  descriptionTranslations: TranslationMap;
  imageUrl: string | null;
  sortOrder: number;
  isActive: boolean;
  origin: CategoryOrigin;
}

export interface AdminVariantOption {
  id: string | null;
  key: string;
  name: string;
  nameTranslations: TranslationMap;
  description: string | null;
  priceAdjustment: string | null;
  isAvailable: boolean;
  sortOrder: number;
  isActive: boolean;
}

export interface AdminAddonOption {
  id: string | null;
  key: string;
  name: string;
  nameTranslations: TranslationMap;
  description: string | null;
  priceAmount: string | null;
  isAvailable: boolean;
  sortOrder: number;
  isActive: boolean;
}

export interface AdminVariantGroup {
  id: string | null;
  key: string;
  name: string;
  nameTranslations: TranslationMap;
  description: string | null;
  isRequired: boolean;
  minSelections: number;
  maxSelections: number;
  sortOrder: number;
  isActive: boolean;
  origin: "organization" | "property";
  options: AdminVariantOption[];
}

export interface AdminAddonGroup {
  id: string | null;
  key: string;
  name: string;
  nameTranslations: TranslationMap;
  description: string | null;
  isRequired: boolean;
  minSelections: number;
  maxSelections: number;
  sortOrder: number;
  isActive: boolean;
  origin: "organization" | "property";
  options: AdminAddonOption[];
}

export interface AdminArticleOptions {
  variantGroups: AdminVariantGroup[];
  addonGroups: AdminAddonGroup[];
}

export interface AdminCatalogArticle {
  departmentKey: string;
  catalogId: string;
  propertyCatalogId: string | null;
  organizationCatalogId: string | null;
  articleId: string;
  articleKey: string;
  articleName: string;
  guestName: string;
  nameTranslations: TranslationMap;
  guestNameTranslations: TranslationMap;
  description: string | null;
  descriptionTranslations: TranslationMap;
  staffDescription: string | null;
  imageUrl: string | null;
  categoryId: string | null;
  categoryKey: string | null;
  categoryName: string | null;
  categoryNameTranslations: TranslationMap;
  itemType: ItemType;
  unit: ArticleUnit;
  minQuantity: number;
  maxQuantity: number;
  priceAmount: string | null;
  currency: string;
  availability: Record<string, unknown>;
  isActive: boolean;
  isAvailable: boolean;
  unavailableReason: string | null;
  unavailableUntil: string | null;
  sortOrder: number;
  origin: ArticleOrigin;
  isCustomized: boolean;
  isPropertyOwned: boolean;
  prepMinutes: number | null;
  guestInfo: string | null;
  options: AdminArticleOptions;
}

export interface AdminOrganizationArticle
  extends Omit<
    AdminCatalogArticle,
    | "propertyCatalogId"
    | "organizationCatalogId"
    | "currency"
    | "origin"
    | "isCustomized"
    | "isPropertyOwned"
  > {
  catalogIsActive: boolean;
}

export interface ArticleOverrideSnapshot {
  isActiveOverride: boolean | null;
  isAvailableOverride: boolean | null;
  unavailableReasonOverride: string | null;
  unavailableUntilOverride: string | null;
  availabilityOverride: Record<string, unknown> | null;
}

/** Datos editables de un artículo (propiedad o plantilla). */
export interface ArticleFormValues {
  key: string;
  name: string;
  guestName: string;
  nameTranslationsEs: string;
  nameTranslationsEn: string;
  guestNameTranslationsEs: string;
  guestNameTranslationsEn: string;
  description: string;
  descriptionTranslationsEs: string;
  descriptionTranslationsEn: string;
  staffDescription: string;
  imageUrl: string;
  itemType: ItemType;
  unit: ArticleUnit;
  minQuantity: string;
  maxQuantity: string;
  priceAmount: string;
  categoryId: string;
  prepMinutes: string;
  guestInfo: string;
  sortOrder: string;
}

export interface CategoryFormValues {
  key: string;
  internalName: string;
  name: string;
  nameTranslationsEs: string;
  nameTranslationsEn: string;
  description: string;
  descriptionTranslationsEs: string;
  descriptionTranslationsEn: string;
  imageUrl: string;
  sortOrder: string;
}

export interface OptionGroupPayload {
  key: string;
  name: string;
  name_translations: TranslationMap;
  description: string | null;
  is_required: boolean;
  min_selections: number;
  max_selections: number;
  sort_order: number;
  is_active: boolean;
  options: Array<{
    key: string;
    name: string;
    name_translations: TranslationMap;
    description: string | null;
    price_adjustment?: string | null;
    price_amount?: string | null;
    is_available: boolean;
    sort_order: number;
    is_active: boolean;
  }>;
}

export interface OptionGroupDraft {
  key: string;
  name: string;
  nameTranslationsEs: string;
  nameTranslationsEn: string;
  description: string;
  isRequired: boolean;
  minSelections: string;
  maxSelections: string;
  sortOrder: string;
  isActive: boolean;
  isNew: boolean;
  origin: "organization" | "property";
  options: OptionDraft[];
}

export interface OptionDraft {
  key: string;
  name: string;
  nameTranslationsEs: string;
  nameTranslationsEn: string;
  description: string;
  price: string;
  isAvailable: boolean;
  sortOrder: string;
  isActive: boolean;
  isNew: boolean;
}

export interface AdminProperty {
  id: string;
  organizationId: string;
  name: string;
  slug: string;
  code: string | null;
  status: string;
  currency: string;
}
