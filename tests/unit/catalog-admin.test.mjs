import test from "node:test";
import assert from "node:assert/strict";

import {
  ALLOWED_IMAGE_TYPES,
  MAX_IMAGE_BYTES,
  articleValuesFromAdmin,
  availabilityTimestampToLocalInput,
  availableCount,
  buildTranslationMap,
  categoryValuesFromAdmin,
  defaultArticleValues,
  defaultCategoryValues,
  emptyToNull,
  findPropertyById,
  formatMoney,
  formatPriceAdjustment,
  imageExtensionForType,
  integerValidationError,
  isRoomServiceDepartment,
  isValidKey,
  localDateTimeToIso,
  moneyValidationError,
  newOptionDraft,
  newOptionGroupDraft,
  normalizeDecimal,
  normalizeTranslations,
  optionDraftFromGroups,
  optionGroupsToPayload,
  planReorder,
  resolveLocalized,
  slugifyKey,
  sortByOrder,
  toPresentationDepartmentKey,
  validateArticleForm,
  validateAvailabilityInput,
  validateCategoryForm,
  validateImageFile,
  validateOptionGroupDraft,
  validateOptionGroupDrafts,
  validateSelectionLimits,
} from "../../src/modules/catalogs/admin-logic.ts";

test("slugifyKey genera claves estables válidas", () => {
  assert.equal(slugifyKey("Toalhas extras"), "toalhas_extras");
  assert.equal(slugifyKey("Pão sem glúten"), "pao_sem_gluten");
  assert.equal(slugifyKey("  Café da manhã  "), "cafe_da_manha");
  assert.equal(slugifyKey("123"), "item_123");
  assert.equal(slugifyKey("a"), "a_item");
  assert.equal(slugifyKey("!!!"), "item");
  assert.ok(isValidKey(slugifyKey("Serviço de Quarto")));
  assert.equal(isValidKey("A"), false);
  assert.equal(isValidKey("com espaço"), false);
});

test("moneyValidationError acepta decimales positivos y rechaza formato inválido", () => {
  assert.equal(moneyValidationError("", { allowEmpty: true }), null);
  assert.equal(moneyValidationError("", { allowEmpty: false }), "required");
  assert.equal(moneyValidationError("12", { allowEmpty: false }), null);
  assert.equal(moneyValidationError("12.5", { allowEmpty: false }), null);
  assert.equal(moneyValidationError("12.50", { allowEmpty: false }), null);
  assert.equal(moneyValidationError("12.505", { allowEmpty: false }), "invalid_money");
  assert.equal(moneyValidationError("-1", { allowEmpty: false }), "invalid_money");
  assert.equal(moneyValidationError("-1", { allowEmpty: true, allowNegative: true }), null);
  assert.equal(moneyValidationError("abc", { allowEmpty: false }), "invalid_money");
  assert.equal(moneyValidationError("10000000", { allowEmpty: false }), "invalid_money");
});

test("integerValidationError valida rangos", () => {
  assert.equal(integerValidationError("1", 1, 10), null);
  assert.equal(integerValidationError("0", 1, 10), "invalid_range");
  assert.equal(integerValidationError("11", 1, 10), "invalid_range");
  assert.equal(integerValidationError("1.5", 1, 10), "invalid_number");
  assert.equal(integerValidationError("", 0, 10), "invalid_number");
});

test("validateSelectionLimits aplica obligatoriedad, mín/máx y opciones", () => {
  const base = {
    isRequired: false,
    minSelections: 0,
    maxSelections: 1,
    optionCount: 2,
    isActive: true,
  };
  assert.equal(validateSelectionLimits(base), null);
  assert.equal(
    validateSelectionLimits({ ...base, isRequired: true }),
    "required_needs_min",
  );
  assert.equal(
    validateSelectionLimits({ ...base, minSelections: 1 }),
    "optional_needs_zero",
  );
  assert.equal(
    validateSelectionLimits({ ...base, isRequired: true, minSelections: 1 }),
    null,
  );
  assert.equal(
    validateSelectionLimits({
      ...base,
      isRequired: true,
      minSelections: 2,
      maxSelections: 1,
    }),
    "invalid_selection_limits",
  );
  assert.equal(
    validateSelectionLimits({ ...base, isActive: true, optionCount: 0 }),
    "active_needs_option",
  );
  assert.equal(
    validateSelectionLimits({ ...base, maxSelections: 3, optionCount: 2 }),
    "max_exceeds_options",
  );
  assert.equal(
    validateSelectionLimits({ ...base, minSelections: 0, maxSelections: 0 }),
    "invalid_selection_limits",
  );
});

test("traducciones: build, normalize y resolveLocalized", () => {
  assert.deepEqual(buildTranslationMap("Água", "Agua", "Water"), {
    "pt-BR": "Água",
    es: "Agua",
    en: "Water",
  });
  assert.deepEqual(buildTranslationMap("Água", "", " "), { "pt-BR": "Água" });
  assert.deepEqual(normalizeTranslations({ "pt-BR": " A ", es: "", en: 5 }), {
    "pt-BR": "A",
  });
  assert.deepEqual(normalizeTranslations(null), {});
  assert.equal(resolveLocalized("Água", { es: "Agua" }, "es"), "Agua");
  assert.equal(resolveLocalized("Água", { es: "Agua" }, "en"), "Água");
  assert.equal(resolveLocalized("Água", { "pt-BR": "Água" }, "en"), "Água");
  assert.equal(resolveLocalized("Água", {}, "pt-BR"), "Água");
});

test("formatMoney y formatPriceAdjustment usan moneda decimal", () => {
  const brl = formatMoney("12.50", "BRL", "pt-BR");
  assert.match(brl, /12,50/);
  assert.match(brl, /R\$/);
  assert.equal(formatMoney(null, "BRL", "pt-BR"), "—");
  assert.equal(formatMoney("0", "BRL", "pt-BR").includes("0,00"), true);
  assert.equal(formatPriceAdjustment("0", "BRL", "pt-BR"), null);
  assert.equal(formatPriceAdjustment(null, "BRL", "pt-BR"), null);
  assert.match(formatPriceAdjustment("4.50", "BRL", "pt-BR"), /^\+.*4,50/);
  assert.match(formatPriceAdjustment("-2.00", "BRL", "pt-BR"), /^-.*2,00/);
});

test("normalización de decimales y textos", () => {
  assert.equal(normalizeDecimal("16.00"), "16.00");
  assert.equal(normalizeDecimal(16), "16.00");
  assert.equal(normalizeDecimal(""), null);
  assert.equal(normalizeDecimal(Number.NaN), null);
  assert.equal(emptyToNull("  x "), "x");
  assert.equal(emptyToNull("   "), null);
  assert.equal(emptyToNull(null), null);
});

test("validateCategoryForm valida clave nueva y campos", () => {
  const valid = {
    ...defaultCategoryValues("drinks"),
    internalName: "Bebidas",
    name: "Bebidas",
  };
  assert.equal(validateCategoryForm(valid, { isNew: true }), null);
  assert.equal(validateCategoryForm(valid, { isNew: false }), null);
  assert.equal(
    validateCategoryForm({ ...valid, key: "X" }, { isNew: true }),
    "invalid_key",
  );
  assert.equal(
    validateCategoryForm({ ...valid, key: "X" }, { isNew: false }),
    null,
  );
  assert.equal(
    validateCategoryForm({ ...valid, internalName: " " }, { isNew: true }),
    "required",
  );
  assert.equal(
    validateCategoryForm({ ...valid, name: "x".repeat(161) }, { isNew: true }),
    "invalid_range",
  );
  assert.equal(
    validateCategoryForm({ ...valid, sortOrder: "-1" }, { isNew: true }),
    "invalid_range",
  );
});

test("validateArticleForm valida cantidades, precio y data URI", () => {
  const valid = {
    ...defaultArticleValues({ key: "items", name: "Itens" }),
  };
  assert.equal(validateArticleForm(valid, { isNew: true }), null);
  assert.equal(
    validateArticleForm({ ...valid, key: "bad key" }, { isNew: true }),
    "invalid_key",
  );
  assert.equal(
    validateArticleForm({ ...valid, key: "bad key" }, { isNew: false }),
    null,
  );
  assert.equal(
    validateArticleForm({ ...valid, name: "" }, { isNew: true }),
    "required",
  );
  assert.equal(
    validateArticleForm({ ...valid, minQuantity: "3", maxQuantity: "2" }, { isNew: true }),
    "invalid_range",
  );
  assert.equal(
    validateArticleForm({ ...valid, priceAmount: "1.999" }, { isNew: true }),
    "invalid_money",
  );
  assert.equal(
    validateArticleForm({ ...valid, priceAmount: "10.00" }, { isNew: true }),
    null,
  );
  assert.equal(
    validateArticleForm({ ...valid, prepMinutes: "30" }, { isNew: true }),
    null,
  );
  assert.equal(
    validateArticleForm({ ...valid, prepMinutes: "2000" }, { isNew: true }),
    "invalid_range",
  );
  assert.equal(
    validateArticleForm(
      { ...valid, imageUrl: "data:image/png;base64,AAAA" },
      { isNew: true },
    ),
    "invalid_money",
  );
  assert.equal(
    validateArticleForm(
      { ...valid, imageUrl: "https://example.com/a.png" },
      { isNew: true },
    ),
    null,
  );
});

test("articleValuesFromAdmin y categoryValuesFromAdmin rellenan formularios", () => {
  const article = {
    departmentKey: "room_service",
    catalogId: "cat",
    propertyCatalogId: "pcat",
    organizationCatalogId: "ocat",
    articleId: "art",
    articleKey: "fruit_platter",
    articleName: "Fruit platter",
    guestName: "Tábua de frutas",
    nameTranslations: { "pt-BR": "Fruit platter", es: "Fuente de frutas" },
    guestNameTranslations: { es: "Tábua de frutas" },
    description: "Frutas frescas",
    descriptionTranslations: { es: "Frutas frescas", en: "Fresh fruit" },
    staffDescription: "Preparar na hora",
    imageUrl: null,
    categoryId: "cat-1",
    categoryKey: "mains",
    categoryName: "Principais",
    categoryNameTranslations: {},
    itemType: "service",
    unit: "serving",
    minQuantity: 1,
    maxQuantity: 4,
    priceAmount: "28.00",
    currency: "BRL",
    availability: { mode: "always" },
    isActive: true,
    isAvailable: true,
    unavailableReason: null,
    unavailableUntil: null,
    sortOrder: 2,
    origin: "organization",
    isCustomized: false,
    isPropertyOwned: false,
    prepMinutes: 15,
    guestInfo: null,
    options: { variantGroups: [], addonGroups: [] },
  };
  const values = articleValuesFromAdmin(article);
  assert.equal(values.key, "fruit_platter");
  assert.equal(values.guestName, "Tábua de frutas");
  assert.equal(values.nameTranslationsEs, "Fuente de frutas");
  assert.equal(values.descriptionTranslationsEn, "Fresh fruit");
  assert.equal(values.priceAmount, "28.00");
  assert.equal(values.prepMinutes, "15");
  assert.equal(values.unit, "serving");

  const category = categoryValuesFromAdmin({
    key: "drinks",
    internalName: "Bebidas",
    name: "Bebidas",
    nameTranslations: { es: "Bebidas", en: "Drinks" },
    description: "Frias",
    descriptionTranslations: { en: "Cold" },
    imageUrl: "https://example.com/x.png",
    sortOrder: 3,
  });
  assert.equal(category.key, "drinks");
  assert.equal(category.nameTranslationsEn, "Drinks");
  assert.equal(category.descriptionTranslationsEs, "");
  assert.equal(category.imageUrl, "https://example.com/x.png");
});

test("borradores de opciones: defaults, conversión y validación", () => {
  const option = newOptionDraft();
  assert.equal(option.isNew, true);
  assert.equal(option.isAvailable, true);
  assert.equal(option.isActive, true);

  const group = newOptionGroupDraft({
    key: "bread",
    name: "Pão",
    isRequired: true,
    minSelections: "1",
    maxSelections: "1",
    options: [newOptionDraft({ key: "white", name: "Branco" })],
  });
  assert.equal(validateOptionGroupDraft(group, "variant"), null);
  assert.equal(
    validateOptionGroupDraft({ ...group, key: "1bad" }, "variant"),
    "invalid_key",
  );
  assert.equal(
    validateOptionGroupDraft(
      { ...group, options: [newOptionDraft({ key: "white", name: "A" }), newOptionDraft({ key: "white", name: "B" })] },
      "variant",
    ),
    "duplicate_key",
  );
  assert.equal(
    validateOptionGroupDraft(
      { ...group, options: [newOptionDraft({ key: "white", name: "A", price: "-2.00" })] },
      "variant",
    ),
    null,
  );
  assert.equal(
    validateOptionGroupDraft(
      { ...group, options: [newOptionDraft({ key: "white", name: "A", price: "-2.00" })] },
      "addon",
    ),
    "invalid_money",
  );
  assert.equal(
    validateOptionGroupDrafts([group, { ...group, options: [newOptionDraft({ key: "rye", name: "Centeio" })] }], "variant"),
    "duplicate_key",
  );

  const payload = optionGroupsToPayload([group], "variant");
  assert.equal(payload[0].key, "bread");
  assert.equal(payload[0].min_selections, 1);
  assert.equal(payload[0].is_required, true);
  assert.deepEqual(payload[0].name_translations, { "pt-BR": "Pão" });
  assert.equal(payload[0].options[0].price_adjustment, null);
  assert.equal(payload[0].options[0].price_amount, undefined);

  const addonPayload = optionGroupsToPayload(
    [
      {
        ...group,
        key: "extras",
        isRequired: false,
        minSelections: "0",
        maxSelections: "2",
        options: [newOptionDraft({ key: "cheese", name: "Queijo", price: "4.00" })],
      },
    ],
    "addon",
  );
  assert.equal(addonPayload[0].options[0].price_amount, "4.00");
  assert.equal(addonPayload[0].options[0].price_adjustment, undefined);

  const drafts = optionDraftFromGroups(
    [
      {
        id: "g1",
        key: "bread",
        name: "Pão",
        nameTranslations: { es: "Pan", en: "Bread" },
        description: null,
        isRequired: true,
        minSelections: 1,
        maxSelections: 1,
        sortOrder: 1,
        isActive: true,
        origin: "organization",
        options: [
          {
            id: "o1",
            key: "white",
            name: "Branco",
            nameTranslations: {},
            description: null,
            priceAdjustment: "0.00",
            isAvailable: true,
            sortOrder: 1,
            isActive: true,
          },
        ],
      },
    ],
    "variant",
  );
  assert.equal(drafts[0].nameTranslationsEs, "Pan");
  assert.equal(drafts[0].origin, "organization");
  assert.equal(drafts[0].isNew, false);
  assert.equal(drafts[0].options[0].price, "0.00");
  assert.equal(drafts[0].options[0].isNew, false);
});

test("planReorder mueve arriba/abajo e intercambia orden", () => {
  const items = [
    { id: "a", sortOrder: 0 },
    { id: "b", sortOrder: 1 },
    { id: "c", sortOrder: 2 },
  ];
  assert.deepEqual(planReorder(items, "b", "up"), [
    { id: "b", sortOrder: 0 },
    { id: "a", sortOrder: 1 },
  ]);
  assert.deepEqual(planReorder(items, "b", "down"), [
    { id: "b", sortOrder: 2 },
    { id: "c", sortOrder: 1 },
  ]);
  assert.deepEqual(planReorder(items, "a", "up"), []);
  assert.deepEqual(planReorder(items, "c", "down"), []);
  assert.deepEqual(planReorder(items, "missing", "up"), []);

  const ties = [
    { id: "a", sortOrder: 1 },
    { id: "b", sortOrder: 1 },
    { id: "c", sortOrder: 1 },
  ];
  const updates = planReorder(ties, "b", "up");
  assert.ok(updates.length >= 1);
  assert.ok(updates.every((entry) => entry.sortOrder >= 0));
  const down = planReorder(ties, "b", "down");
  assert.ok(down.length >= 1);
  assert.ok(down.every((entry) => entry.sortOrder >= 0));
});

test("validación de imágenes y extensiones", () => {
  assert.deepEqual([...ALLOWED_IMAGE_TYPES], [
    "image/jpeg",
    "image/png",
    "image/webp",
    "image/avif",
  ]);
  assert.equal(validateImageFile({ type: "image/png", size: 1024 }), null);
  assert.equal(validateImageFile({ type: "image/gif", size: 1024 }), "image_type");
  assert.equal(validateImageFile({ type: "image/png", size: 0 }), "image_required");
  assert.equal(
    validateImageFile({ type: "image/png", size: MAX_IMAGE_BYTES + 1 }),
    "image_size",
  );
  assert.equal(imageExtensionForType("image/jpeg"), "jpg");
  assert.equal(imageExtensionForType("image/png"), "png");
  assert.equal(imageExtensionForType("image/webp"), "webp");
  assert.equal(imageExtensionForType("image/avif"), "avif");
  assert.equal(imageExtensionForType("image/gif"), "bin");
});

test("utilidades de propiedades, orden, contadores y departamentos", () => {
  const properties = [
    {
      id: "p1",
      organizationId: "o1",
      name: "Hotel A",
      slug: "a",
      code: "A",
      status: "active",
      currency: "BRL",
    },
    {
      id: "p2",
      organizationId: "o1",
      name: "Hotel B",
      slug: "b",
      code: null,
      status: "active",
      currency: "USD",
    },
  ];
  assert.equal(findPropertyById(properties, "p2")?.currency, "USD");
  assert.equal(findPropertyById(properties, null), null);
  assert.equal(findPropertyById(properties, "missing"), null);

  assert.deepEqual(
    sortByOrder(
      [
        { id: "b", sortOrder: 2, name: "B" },
        { id: "a", sortOrder: 1, name: "A" },
        { id: "c", sortOrder: 1, name: "C" },
      ],
      (item) => item.name,
    ).map((item) => item.id),
    ["a", "c", "b"],
  );

  assert.deepEqual(
    availableCount([
      { isActive: true, isAvailable: true },
      { isActive: true, isAvailable: false },
      { isActive: false, isAvailable: false },
    ]),
    { active: 2, unavailable: 1, total: 3 },
  );

  assert.equal(toPresentationDepartmentKey("governance"), "housekeeping");
  assert.equal(toPresentationDepartmentKey("maintenance"), "maintenance");
  assert.equal(toPresentationDepartmentKey("room_service"), "room_service");
  assert.equal(isRoomServiceDepartment("room_service"), true);
  assert.equal(isRoomServiceDepartment("governance"), false);
});

test("disponibilidad: conversión local e input validation", () => {
  const iso = localDateTimeToIso("2027-01-10T14:30");
  assert.ok(iso);
  assert.equal(new Date(iso).getTime() > 0, true);
  assert.equal(localDateTimeToIso(""), null);
  assert.equal(localDateTimeToIso("not-a-date"), null);

  const local = availabilityTimestampToLocalInput("2027-01-10T14:30:00.000Z");
  assert.match(local, /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/);
  assert.equal(availabilityTimestampToLocalInput(null), "");
  assert.equal(availabilityTimestampToLocalInput("invalid"), "");

  const now = Date.parse("2027-01-01T00:00:00.000Z");
  assert.equal(
    validateAvailabilityInput({
      isAvailable: false,
      reason: "Falta de estoque",
      unavailableUntilLocal: "2027-01-02T10:00",
      now,
    }),
    null,
  );
  assert.equal(
    validateAvailabilityInput({
      isAvailable: false,
      reason: "",
      unavailableUntilLocal: "2026-12-31T10:00",
      now,
    }),
    "invalid_range",
  );
  assert.equal(
    validateAvailabilityInput({
      isAvailable: false,
      reason: "",
      unavailableUntilLocal: "invalid",
      now,
    }),
    "invalid_number",
  );
  assert.equal(
    validateAvailabilityInput({
      isAvailable: true,
      reason: "x".repeat(201),
      unavailableUntilLocal: "",
      now,
    }),
    "invalid_range",
  );
});
