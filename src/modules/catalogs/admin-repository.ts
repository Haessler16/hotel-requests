import type { SupabaseClient } from "@supabase/supabase-js";

import type { AuthorizedDepartment } from "@/lib/data/types";

import {
  buildTranslationMap,
  emptyToNull,
  imageExtensionForType,
  normalizeTranslations,
  normalizeBoolean,
  normalizeDecimal,
  normalizeNumber,
  normalizeNullableString,
  validateImageFile,
} from "./admin-logic";
import type {
  AdminAddonGroup,
  AdminAddonOption,
  AdminArticleOptions,
  AdminCatalogArticle,
  AdminCategory,
  AdminOrganizationArticle,
  AdminProperty,
  AdminVariantGroup,
  AdminVariantOption,
  ArticleFormValues,
  ArticleOrigin,
  ArticleUnit,
  CategoryFormValues,
  CategoryOrigin,
  ItemType,
  OptionGroupDraft,
  OptionGroupPayload,
  SupportedLocale,
  TranslationMap,
} from "./admin-types";

/**
 * Capa de datos del panel de administración de catálogos (Ficha 05).
 *
 * - Todas las lecturas usan resolvers SQL que ya aplican RLS y devuelven el
 *   catálogo efectivo con su origen (organización / propiedad).
 * - Las escrituras usan RLS directa solo para filas simples y RPCs atómicas
 *   para operaciones compuestas (customización heredada, disponibilidad,
 *   opciones). La UI nunca es la autoridad: PostgreSQL valida todo.
 * - Las imágenes se suben a Supabase Storage; nunca se envían Base64 a la BD.
 */

export type CatalogAdminErrorCode =
  | "not_configured"
  | "forbidden"
  | "duplicate_key"
  | "invalid"
  | "not_found"
  | "upload_failed"
  | "unknown";

export class CatalogAdminError extends Error {
  readonly code: CatalogAdminErrorCode;

  constructor(code: CatalogAdminErrorCode, message?: string) {
    super(message ?? code);
    this.name = "CatalogAdminError";
    this.code = code;
  }
}

interface SupabaseErrorLike {
  code?: string | null;
  message?: string | null;
  details?: string | null;
  hint?: string | null;
}

function translateError(error: unknown): CatalogAdminError {
  if (error instanceof CatalogAdminError) return error;
  const source = (error ?? {}) as SupabaseErrorLike;
  const code = typeof source.code === "string" ? source.code : "";
  const message = `${source.message ?? ""} ${source.details ?? ""}`.toLowerCase();

  if (
    code === "42501" ||
    message.includes("row-level security") ||
    message.includes("not authorized") ||
    message.includes("active authenticated user is required") ||
    message.includes("actor is not authorized")
  ) {
    return new CatalogAdminError("forbidden");
  }
  if (
    code === "23505" ||
    message.includes("duplicate key") ||
    message.includes("cross_scope_key_unique") ||
    message.includes("duplicate")
  ) {
    return new CatalogAdminError("duplicate_key");
  }
  if (
    code === "22023" ||
    code === "23514" ||
    code === "23502" ||
    code === "23503" ||
    message.includes("must be") ||
    message.includes("invalid") ||
    message.includes("requires") ||
    message.includes("cannot")
  ) {
    return new CatalogAdminError("invalid");
  }
  if (code === "PGRST116" || message.includes("no rows")) {
    return new CatalogAdminError("not_found");
  }
  return new CatalogAdminError("unknown");
}

function asRecord(value: unknown): Record<string, unknown> {
  return typeof value === "object" && value !== null
    ? (value as Record<string, unknown>)
    : {};
}

function asArray(value: unknown): unknown[] {
  return Array.isArray(value) ? value : [];
}

function str(value: unknown, fallback = ""): string {
  return typeof value === "string" ? value : fallback;
}

function bool(value: unknown, fallback = false): boolean {
  return normalizeBoolean(value, fallback);
}

function num(value: unknown, fallback = 0): number {
  return normalizeNumber(value, fallback);
}

function parseTranslationMap(value: unknown): TranslationMap {
  return normalizeTranslations(value);
}

function parseJsonObject(value: unknown): Record<string, unknown> {
  if (typeof value === "object" && value !== null && !Array.isArray(value)) {
    return value as Record<string, unknown>;
  }
  if (typeof value === "string") {
    try {
      const parsed: unknown = JSON.parse(value);
      if (typeof parsed === "object" && parsed !== null && !Array.isArray(parsed)) {
        return parsed as Record<string, unknown>;
      }
    } catch {
      return { mode: "always" };
    }
  }
  return { mode: "always" };
}

function parseArticleOrigin(value: unknown): ArticleOrigin {
  switch (value) {
    case "property_customized":
    case "property":
    case "property_disabled":
      return value;
    default:
      return "organization";
  }
}

function parseCategoryOrigin(value: unknown): CategoryOrigin {
  switch (value) {
    case "property_customized":
    case "property":
      return value;
    default:
      return "organization";
  }
}

function parseItemType(value: unknown): ItemType {
  return value === "maintenance" ? "maintenance" : "service";
}

function parseUnit(value: unknown): ArticleUnit {
  switch (value) {
    case "serving":
    case "bottle":
    case "person":
    case "kit":
      return value;
    default:
      return "unit";
  }
}

function parseVariants(raw: unknown): AdminVariantGroup[] {
  return asArray(raw).map((entry) => {
    const group = asRecord(entry);
    const options: AdminVariantOption[] = asArray(group.options).map(
      (optionEntry) => {
        const option = asRecord(optionEntry);
        return {
          id: normalizeNullableString(option.id),
          key: str(option.key),
          name: str(option.name),
          nameTranslations: parseTranslationMap(option.name_translations),
          description: normalizeNullableString(option.description),
          priceAdjustment: normalizeDecimal(option.price_adjustment),
          isAvailable: bool(option.is_available, true),
          sortOrder: num(option.sort_order),
          isActive: bool(option.is_active, true),
        };
      },
    );
    return {
      id: normalizeNullableString(group.id),
      key: str(group.key),
      name: str(group.name),
      nameTranslations: parseTranslationMap(group.name_translations),
      description: normalizeNullableString(group.description),
      isRequired: bool(group.is_required),
      minSelections: num(group.min_selections),
      maxSelections: num(group.max_selections, 1),
      sortOrder: num(group.sort_order),
      isActive: bool(group.is_active, true),
      origin: group.origin === "property" ? "property" : "organization",
      options,
    };
  });
}

function parseAddons(raw: unknown): AdminAddonGroup[] {
  return asArray(raw).map((entry) => {
    const group = asRecord(entry);
    const options: AdminAddonOption[] = asArray(group.options).map(
      (optionEntry) => {
        const option = asRecord(optionEntry);
        return {
          id: normalizeNullableString(option.id),
          key: str(option.key),
          name: str(option.name),
          nameTranslations: parseTranslationMap(option.name_translations),
          description: normalizeNullableString(option.description),
          priceAmount: normalizeDecimal(option.price_amount),
          isAvailable: bool(option.is_available, true),
          sortOrder: num(option.sort_order),
          isActive: bool(option.is_active, true),
        };
      },
    );
    return {
      id: normalizeNullableString(group.id),
      key: str(group.key),
      name: str(group.name),
      nameTranslations: parseTranslationMap(group.name_translations),
      description: normalizeNullableString(group.description),
      isRequired: bool(group.is_required),
      minSelections: num(group.min_selections),
      maxSelections: num(group.max_selections, 1),
      sortOrder: num(group.sort_order),
      isActive: bool(group.is_active, true),
      origin: group.origin === "property" ? "property" : "organization",
      options,
    };
  });
}

function parseOptions(raw: unknown): AdminArticleOptions {
  const source = asRecord(raw);
  if (Object.keys(source).length === 0 && typeof raw === "string") {
    try {
      return parseOptions(JSON.parse(raw));
    } catch {
      return { variantGroups: [], addonGroups: [] };
    }
  }
  return {
    variantGroups: parseVariants(source.variant_groups),
    addonGroups: parseAddons(source.addon_groups),
  };
}

function mapCatalogArticleRow(row: unknown): AdminCatalogArticle {
  const source = asRecord(row);
  return {
    departmentKey: str(source.department_key),
    catalogId: str(source.catalog_id),
    propertyCatalogId: normalizeNullableString(source.property_catalog_id),
    organizationCatalogId: normalizeNullableString(source.organization_catalog_id),
    articleId: str(source.article_id),
    articleKey: str(source.article_key),
    articleName: str(source.article_name),
    guestName: str(source.guest_name),
    nameTranslations: parseTranslationMap(source.name_translations),
    guestNameTranslations: parseTranslationMap(source.guest_name_translations),
    description: normalizeNullableString(source.description),
    descriptionTranslations: parseTranslationMap(source.description_translations),
    staffDescription: normalizeNullableString(source.staff_description),
    imageUrl: normalizeNullableString(source.image_url),
    categoryId: normalizeNullableString(source.category_id),
    categoryKey: normalizeNullableString(source.category_key),
    categoryName: normalizeNullableString(source.category_name),
    categoryNameTranslations: parseTranslationMap(source.category_name_translations),
    itemType: parseItemType(source.item_type),
    unit: parseUnit(source.unit),
    minQuantity: num(source.min_quantity, 1),
    maxQuantity: num(source.max_quantity, 1),
    priceAmount: normalizeDecimal(source.price_amount),
    currency: str(source.currency, "BRL"),
    availability: parseJsonObject(source.availability),
    isActive: bool(source.is_active, true),
    isAvailable: bool(source.is_available, true),
    unavailableReason: normalizeNullableString(source.unavailable_reason),
    unavailableUntil: normalizeNullableString(source.unavailable_until),
    sortOrder: num(source.sort_order),
    origin: parseArticleOrigin(source.origin),
    isCustomized: bool(source.is_customized),
    isPropertyOwned: bool(source.is_property_owned),
    prepMinutes:
      source.prep_minutes === null || source.prep_minutes === undefined
        ? null
        : num(source.prep_minutes),
    guestInfo: normalizeNullableString(source.guest_info),
    options: parseOptions(source.options),
  };
}

function mapOrganizationArticleRow(row: unknown): AdminOrganizationArticle {
  const source = asRecord(row);
  const base = mapCatalogArticleRow({
    ...source,
    property_catalog_id: null,
    organization_catalog_id: source.catalog_id,
    currency: "BRL",
    origin: "organization",
    is_customized: false,
    is_property_owned: false,
  });
  return {
    departmentKey: base.departmentKey,
    catalogId: base.catalogId,
    articleId: base.articleId,
    articleKey: base.articleKey,
    articleName: base.articleName,
    guestName: base.guestName,
    nameTranslations: base.nameTranslations,
    guestNameTranslations: base.guestNameTranslations,
    description: base.description,
    descriptionTranslations: base.descriptionTranslations,
    staffDescription: base.staffDescription,
    imageUrl: base.imageUrl,
    categoryId: base.categoryId,
    categoryKey: base.categoryKey,
    categoryName: base.categoryName,
    categoryNameTranslations: base.categoryNameTranslations,
    itemType: base.itemType,
    unit: base.unit,
    minQuantity: base.minQuantity,
    maxQuantity: base.maxQuantity,
    priceAmount: base.priceAmount,
    availability: base.availability,
    isActive: base.isActive,
    isAvailable: base.isAvailable,
    unavailableReason: base.unavailableReason,
    unavailableUntil: base.unavailableUntil,
    sortOrder: base.sortOrder,
    prepMinutes: base.prepMinutes,
    guestInfo: base.guestInfo,
    options: base.options,
    catalogIsActive: bool(source.catalog_is_active, true),
  };
}

function mapCategoryRow(row: unknown): AdminCategory {
  const source = asRecord(row);
  return {
    departmentKey: str(source.department_key),
    categoryId: str(source.category_id),
    organizationCategoryId: normalizeNullableString(source.organization_category_id),
    propertyCategoryId: normalizeNullableString(source.property_category_id),
    key: str(source.key),
    internalName: str(source.internal_name),
    name: str(source.name),
    nameTranslations: parseTranslationMap(source.name_translations),
    description: normalizeNullableString(source.description),
    descriptionTranslations: parseTranslationMap(source.description_translations),
    imageUrl: normalizeNullableString(source.image_url),
    sortOrder: num(source.sort_order),
    isActive: bool(source.is_active, true),
    origin: parseCategoryOrigin(source.origin),
  };
}

function mapOrganizationCategoryRow(row: unknown): AdminCategory {
  const source = asRecord(row);
  const categoryId = str(source.category_id);
  return {
    departmentKey: str(source.department_key),
    categoryId,
    organizationCategoryId: categoryId,
    propertyCategoryId: null,
    key: str(source.key),
    internalName: str(source.internal_name),
    name: str(source.name),
    nameTranslations: parseTranslationMap(source.name_translations),
    description: normalizeNullableString(source.description),
    descriptionTranslations: parseTranslationMap(source.description_translations),
    imageUrl: normalizeNullableString(source.image_url),
    sortOrder: num(source.sort_order),
    isActive: bool(source.is_active, true),
    origin: "organization",
  };
}

function ensureClient(supabase: SupabaseClient | null): SupabaseClient {
  if (!supabase) throw new CatalogAdminError("not_configured");
  return supabase;
}

// ---------------------------------------------------------------------------
// Lecturas
// ---------------------------------------------------------------------------

export async function fetchAdminProperties(
  supabase: SupabaseClient | null,
): Promise<AdminProperty[]> {
  const client = ensureClient(supabase);
  const { data, error } = await client
    .from("properties")
    .select("id, organization_id, name, slug, code, status, currency")
    .order("name", { ascending: true });
  if (error) throw translateError(error);
  return asArray(data).map((entry) => {
    const row = asRecord(entry);
    return {
      id: str(row.id),
      organizationId: str(row.organization_id),
      name: str(row.name),
      slug: str(row.slug),
      code: normalizeNullableString(row.code),
      status: str(row.status, "active"),
      currency: str(row.currency, "BRL"),
    };
  });
}

export async function fetchPropertyCatalogAdmin(
  supabase: SupabaseClient | null,
  propertyId: string,
  departmentKey?: string | null,
): Promise<AdminCatalogArticle[]> {
  const client = ensureClient(supabase);
  const { data, error } = await client.rpc("resolve_property_catalog_admin", {
    p_property_id: propertyId,
    p_department_key: departmentKey ?? null,
  });
  if (error) throw translateError(error);
  return asArray(data).map(mapCatalogArticleRow);
}

export async function fetchOrganizationCatalogAdmin(
  supabase: SupabaseClient | null,
  organizationId: string,
  departmentKey?: string | null,
): Promise<AdminOrganizationArticle[]> {
  const client = ensureClient(supabase);
  const { data, error } = await client.rpc("resolve_organization_catalog_admin", {
    p_organization_id: organizationId,
    p_department_key: departmentKey ?? null,
  });
  if (error) throw translateError(error);
  return asArray(data).map(mapOrganizationArticleRow);
}

export async function fetchPropertyCategoriesAdmin(
  supabase: SupabaseClient | null,
  propertyId: string,
  departmentKey?: string | null,
): Promise<AdminCategory[]> {
  const client = ensureClient(supabase);
  const { data, error } = await client.rpc("resolve_property_categories_admin", {
    p_property_id: propertyId,
    p_department_key: departmentKey ?? null,
  });
  if (error) throw translateError(error);
  return asArray(data).map(mapCategoryRow);
}

export async function fetchOrganizationCategoriesAdmin(
  supabase: SupabaseClient | null,
  organizationId: string,
  departmentKey?: string | null,
): Promise<AdminCategory[]> {
  const client = ensureClient(supabase);
  const { data, error } = await client.rpc(
    "resolve_organization_categories_admin",
    {
      p_organization_id: organizationId,
      p_department_key: departmentKey ?? null,
    },
  );
  if (error) throw translateError(error);
  return asArray(data).map(mapOrganizationCategoryRow);
}

// ---------------------------------------------------------------------------
// Catálogo local de la propiedad
// ---------------------------------------------------------------------------

export async function ensurePropertyCatalog(
  supabase: SupabaseClient | null,
  property: Pick<AdminProperty, "id" | "organizationId" | "name">,
  department: Pick<
    AuthorizedDepartment,
    "departmentId" | "departmentKey" | "displayName"
  >,
): Promise<string> {
  const client = ensureClient(supabase);
  const scope = () =>
    client
      .from("catalogs")
      .select("id")
      .eq("organization_id", property.organizationId)
      .eq("property_id", property.id)
      .eq("department_id", department.departmentId);

  const existing = await scope().maybeSingle();
  if (existing.error) throw translateError(existing.error);
  if (existing.data) return str(asRecord(existing.data).id);

  const guestName = department.displayName.trim().slice(0, 160);
  const name = `${department.displayName} · ${property.name}`.trim().slice(0, 160);
  const inserted = await client
    .from("catalogs")
    .insert({
      organization_id: property.organizationId,
      property_id: property.id,
      department_id: department.departmentId,
      name,
      guest_name: guestName,
      is_active: true,
      settings: { roomServiceMenu: department.departmentKey === "room_service" },
    })
    .select("id")
    .single();

  if (inserted.error) {
    // Carrera con otra pestaña/operador: si ya existe, se reutiliza.
    if ((inserted.error as SupabaseErrorLike).code === "23505") {
      const retry = await scope().maybeSingle();
      if (!retry.error && retry.data) return str(asRecord(retry.data).id);
    }
    throw translateError(inserted.error);
  }
  return str(asRecord(inserted.data).id);
}

// ---------------------------------------------------------------------------
// Artículos: creación/edición en ámbito de propiedad
// ---------------------------------------------------------------------------

export interface SavePropertyArticleInput {
  property: AdminProperty;
  department: AuthorizedDepartment;
  existing: AdminCatalogArticle | null;
  values: ArticleFormValues;
}

interface ArticleOverrideSnapshot {
  isActiveOverride: boolean | null;
  isAvailableOverride: boolean | null;
  unavailableReasonOverride: string | null;
  unavailableUntilOverride: string | null;
  availabilityOverride: Record<string, unknown> | null;
}

async function fetchOverrideSnapshot(
  client: SupabaseClient,
  catalogId: string,
  articleId: string,
): Promise<ArticleOverrideSnapshot | null> {
  const { data, error } = await client
    .from("catalog_articles")
    .select(
      "is_active_override, is_available_override, unavailable_reason_override, unavailable_until_override, availability_override",
    )
    .eq("catalog_id", catalogId)
    .eq("article_id", articleId)
    .maybeSingle();
  if (error) throw translateError(error);
  if (!data) return null;
  const row = asRecord(data);
  return {
    isActiveOverride:
      typeof row.is_active_override === "boolean"
        ? row.is_active_override
        : null,
    isAvailableOverride:
      typeof row.is_available_override === "boolean"
        ? row.is_available_override
        : null,
    unavailableReasonOverride: normalizeNullableString(
      row.unavailable_reason_override,
    ),
    unavailableUntilOverride: normalizeNullableString(
      row.unavailable_until_override,
    ),
    availabilityOverride:
      row.availability_override &&
      typeof row.availability_override === "object" &&
      !Array.isArray(row.availability_override)
        ? (row.availability_override as Record<string, unknown>)
        : null,
  };
}

function translationsOrNull(
  base: string,
  es: string,
  en: string,
): TranslationMap | null {
  const map = buildTranslationMap(base, es, en);
  return Object.keys(map).length > 0 ? map : null;
}

function parsePrepMinutes(value: string): number | null {
  const trimmed = value.trim();
  if (trimmed.length === 0) return null;
  return Number(trimmed);
}

export async function savePropertyArticle(
  supabase: SupabaseClient | null,
  input: SavePropertyArticleInput,
): Promise<void> {
  const client = ensureClient(supabase);
  const { property, department, existing, values } = input;
  const catalogId = await ensurePropertyCatalog(client, property, department);

  const name = values.name.trim();
  const guestName = values.guestName.trim();

  // Artículo heredado de la organización: se personaliza en el catálogo local.
  if (existing && !existing.isPropertyOwned) {
    const snapshot = await fetchOverrideSnapshot(
      client,
      catalogId,
      existing.articleId,
    );

    const { error } = await client.rpc("save_catalog_article_customization", {
      p_catalog_id: catalogId,
      p_article_id: existing.articleId,
      p_name_override: name,
      p_guest_name_override: emptyToNull(guestName),
      p_description_override: values.description.trim(),
      p_staff_description_override: values.staffDescription.trim(),
      p_image_url_override: values.imageUrl.trim(),
      p_sort_order_override: Number(values.sortOrder),
      p_is_active_override: snapshot?.isActiveOverride ?? null,
      p_is_available_override: snapshot?.isAvailableOverride ?? null,
      p_unavailable_reason_override: snapshot?.unavailableReasonOverride ?? null,
      p_unavailable_until_override: snapshot?.unavailableUntilOverride ?? null,
      p_availability_override: snapshot?.availabilityOverride ?? null,
      p_min_quantity_override: Number(values.minQuantity),
      p_max_quantity_override: Number(values.maxQuantity),
      p_unit_override: values.unit,
      p_price_override_amount: emptyToNull(values.priceAmount),
      p_category_id_override: emptyToNull(values.categoryId),
      p_prep_minutes_override: parsePrepMinutes(values.prepMinutes),
      p_guest_info_override: values.guestInfo.trim(),
      p_name_translations_override: translationsOrNull(
        name,
        values.nameTranslationsEs,
        values.nameTranslationsEn,
      ),
      p_guest_name_translations_override: guestName
        ? translationsOrNull(
            guestName,
            values.guestNameTranslationsEs,
            values.guestNameTranslationsEn,
          )
        : null,
      p_description_translations_override: translationsOrNull(
        values.description.trim(),
        values.descriptionTranslationsEs,
        values.descriptionTranslationsEn,
      ),
    });
    if (error) throw translateError(error);
    return;
  }

  const articlePayload = {
    name,
    guest_name: emptyToNull(guestName),
    name_translations: buildTranslationMap(
      name,
      values.nameTranslationsEs,
      values.nameTranslationsEn,
    ),
    guest_name_translations: guestName
      ? buildTranslationMap(
          guestName,
          values.guestNameTranslationsEs,
          values.guestNameTranslationsEn,
        )
      : {},
    description: emptyToNull(values.description),
    description_translations: buildTranslationMap(
      values.description,
      values.descriptionTranslationsEs,
      values.descriptionTranslationsEn,
    ),
    staff_description: emptyToNull(values.staffDescription),
    image_url: emptyToNull(values.imageUrl),
    item_type: values.itemType,
    unit: values.unit,
    min_quantity: Number(values.minQuantity),
    max_quantity: Number(values.maxQuantity),
    price_amount: emptyToNull(values.priceAmount),
    category_id: emptyToNull(values.categoryId),
    prep_minutes: parsePrepMinutes(values.prepMinutes),
    guest_info: emptyToNull(values.guestInfo),
    sort_order: Number(values.sortOrder),
  };

  if (existing) {
    // Artículo propio de la propiedad: edición directa bajo RLS.
    const { data, error } = await client
      .from("articles")
      .update(articlePayload)
      .eq("id", existing.articleId)
      .eq("organization_id", property.organizationId)
      .eq("property_id", property.id)
      .select("id");
    if (error) throw translateError(error);
    if (!asArray(data).length) throw new CatalogAdminError("forbidden");
    return;
  }

  // Artículo nuevo: propio de la propiedad y luego membresía en su catálogo.
  const inserted = await client
    .from("articles")
    .insert({
      ...articlePayload,
      organization_id: property.organizationId,
      property_id: property.id,
      department_id: department.departmentId,
      key: values.key.trim(),
      is_active: true,
      is_available: true,
      availability: { mode: "always" },
    })
    .select("id")
    .single();
  if (inserted.error) throw translateError(inserted.error);
  const articleId = str(asRecord(inserted.data).id);

  const membership = await client.from("catalog_articles").insert({
    catalog_id: catalogId,
    article_id: articleId,
  });
  if (membership.error) {
    // Compensación: no dejar artículos huérfanos si falla la membresía.
    await client
      .from("articles")
      .delete()
      .eq("id", articleId)
      .eq("property_id", property.id);
    throw translateError(membership.error);
  }
}

// ---------------------------------------------------------------------------
// Estado activo, orden y disponibilidad
// ---------------------------------------------------------------------------

export async function setArticleActive(
  supabase: SupabaseClient | null,
  input: {
    property: AdminProperty;
    department: AuthorizedDepartment;
    articleId: string;
    isActive: boolean;
  },
): Promise<void> {
  const client = ensureClient(supabase);
  // Siempre se opera sobre el catálogo LOCAL de la propiedad para no tocar la
  // plantilla de organización cuando el artículo es heredado.
  const catalogId = await ensurePropertyCatalog(
    client,
    input.property,
    input.department,
  );
  const { error } = await client.rpc("set_catalog_article_active", {
    p_catalog_id: catalogId,
    p_article_id: input.articleId,
    p_is_active: input.isActive,
  });
  if (error) throw translateError(error);
}

export async function setArticleSortOrder(
  supabase: SupabaseClient | null,
  input: {
    property: AdminProperty;
    department: AuthorizedDepartment;
    articleId: string;
    sortOrder: number;
  },
): Promise<void> {
  const client = ensureClient(supabase);
  const catalogId = await ensurePropertyCatalog(
    client,
    input.property,
    input.department,
  );
  const { error } = await client.rpc("set_catalog_article_sort_order", {
    p_catalog_id: catalogId,
    p_article_id: input.articleId,
    p_sort_order: input.sortOrder,
  });
  if (error) throw translateError(error);
}

export async function setArticleAvailability(
  supabase: SupabaseClient | null,
  input: {
    property: AdminProperty;
    department: AuthorizedDepartment;
    articleId: string;
    isAvailable: boolean;
    reason?: string | null;
    unavailableUntil?: string | null;
  },
): Promise<void> {
  const client = ensureClient(supabase);
  const catalogId = await ensurePropertyCatalog(
    client,
    input.property,
    input.department,
  );
  const { error } = await client.rpc("set_catalog_article_availability", {
    p_catalog_id: catalogId,
    p_article_id: input.articleId,
    p_is_available: input.isAvailable,
    p_reason: emptyToNull(input.reason ?? ""),
    p_unavailable_until: input.isAvailable
      ? null
      : emptyToNull(input.unavailableUntil ?? ""),
  });
  if (error) throw translateError(error);
}

// ---------------------------------------------------------------------------
// Variantes y addons
// ---------------------------------------------------------------------------

export async function saveArticleOptions(
  supabase: SupabaseClient | null,
  input: {
    articleId: string;
    propertyId: string;
    variantDrafts: OptionGroupDraft[];
    addonDrafts: OptionGroupDraft[];
  },
): Promise<void> {
  const client = ensureClient(supabase);
  const { error } = await client.rpc("save_article_option_groups", {
    p_article_id: input.articleId,
    p_property_id: input.propertyId,
    p_variant_groups: optionsPayload(input.variantDrafts, "variant"),
    p_addon_groups: optionsPayload(input.addonDrafts, "addon"),
  });
  if (error) throw translateError(error);
}

function optionsPayload(
  drafts: OptionGroupDraft[],
  kind: "variant" | "addon",
): OptionGroupPayload[] {
  // Importación diferida evita un ciclo conceptual con la lógica pura: aquí
  // solo se transforma el borrador ya validado por la UI.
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

// ---------------------------------------------------------------------------
// Categorías (override local por key; nunca modifica la plantilla de org)
// ---------------------------------------------------------------------------

export interface WritePropertyCategoryInput {
  property: AdminProperty;
  department: AuthorizedDepartment;
  existing: AdminCategory | null;
  values: CategoryFormValues;
  /** Si se omite, conserva isActive de la categoría existente o true. */
  isActive?: boolean;
}

export async function writePropertyCategory(
  supabase: SupabaseClient | null,
  input: WritePropertyCategoryInput,
): Promise<void> {
  const client = ensureClient(supabase);
  const { property, department, existing, values } = input;
  const isActive = input.isActive ?? existing?.isActive ?? true;

  const payload = {
    internal_name: values.internalName.trim(),
    name: values.name.trim(),
    name_translations: buildTranslationMap(
      values.name,
      values.nameTranslationsEs,
      values.nameTranslationsEn,
    ),
    description: emptyToNull(values.description),
    description_translations: buildTranslationMap(
      values.description,
      values.descriptionTranslationsEs,
      values.descriptionTranslationsEn,
    ),
    image_url: emptyToNull(values.imageUrl),
    sort_order: Number(values.sortOrder),
    is_active: isActive,
  };

  if (existing?.propertyCategoryId) {
    const { data, error } = await client
      .from("catalog_categories")
      .update(payload)
      .eq("id", existing.propertyCategoryId)
      .eq("organization_id", property.organizationId)
      .eq("property_id", property.id)
      .select("id");
    if (error) throw translateError(error);
    if (!asArray(data).length) throw new CatalogAdminError("forbidden");
    return;
  }

  // Nueva categoría local o override de una categoría de organización: se
  // inserta una fila de propiedad con la misma key; la plantilla no cambia.
  const { error } = await client.from("catalog_categories").insert({
    ...payload,
    organization_id: property.organizationId,
    property_id: property.id,
    department_id: department.departmentId,
    key: existing?.key ?? values.key.trim(),
  });
  if (error) throw translateError(error);
}

export async function setCategoryActive(
  supabase: SupabaseClient | null,
  input: {
    property: AdminProperty;
    department: AuthorizedDepartment;
    category: AdminCategory;
    isActive: boolean;
  },
): Promise<void> {
  const { property, department, category, isActive } = input;
  await writePropertyCategory(supabase, {
    property,
    department,
    existing: category,
    values: {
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
    },
    isActive,
  });
}

// ---------------------------------------------------------------------------
// Imágenes: Supabase Storage (bucket público de lectura `catalog-images`)
// ---------------------------------------------------------------------------

export async function uploadCatalogImage(
  supabase: SupabaseClient | null,
  input: {
    organizationId: string;
    propertyId: string;
    departmentKey: string;
    file: File;
  },
): Promise<string> {
  const client = ensureClient(supabase);
  const imageError = validateImageFile(input.file);
  if (imageError) {
    throw new CatalogAdminError("invalid");
  }

  const extension = imageExtensionForType(input.file.type);
  const randomId =
    typeof crypto !== "undefined" && typeof crypto.randomUUID === "function"
      ? crypto.randomUUID()
      : `${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
  const path = `org/${input.organizationId}/property/${input.propertyId}/department/${input.departmentKey}/${randomId}.${extension}`;

  const { error } = await client.storage
    .from("catalog-images")
    .upload(path, input.file, {
      contentType: input.file.type,
      cacheControl: "31536000",
      upsert: false,
    });
  if (error) {
    const mapped = translateError(error);
    throw mapped.code === "forbidden"
      ? mapped
      : new CatalogAdminError("upload_failed");
  }

  const { data } = client.storage.from("catalog-images").getPublicUrl(path);
  if (!data?.publicUrl) throw new CatalogAdminError("upload_failed");
  return data.publicUrl;
}

/** Normaliza mapas de traducción recibidos de formularios antes de persistir. */
export function normalizeFormTranslationMap(
  base: string,
  es: string,
  en: string,
  locale: SupportedLocale = "pt-BR",
): TranslationMap {
  return buildTranslationMap(base, es, en, locale);
}
