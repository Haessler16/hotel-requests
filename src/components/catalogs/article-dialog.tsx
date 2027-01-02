"use client";

import { useState, type FormEvent } from "react";
import {
  AlertCircle,
  ChevronDown,
  Info,
  Save,
  SlidersHorizontal,
} from "lucide-react";

import type { AuthorizedDepartment } from "@/lib/data/types";
import { getSupabaseBrowserClient } from "@/lib/auth/supabase-browser";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";
import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import {
  catalogErrorKey,
  validationErrorKey,
} from "@/modules/catalogs/admin-error-messages";
import {
  ARTICLE_UNITS,
  ITEM_TYPES,
  type ArticleFormValues,
  type ArticleUnit,
  type ItemType,
  type OptionGroupDraft,
} from "@/modules/catalogs/admin-types";
import {
  articleValuesFromAdmin,
  defaultArticleValues,
  optionDraftFromGroups,
  resolveLocalized,
  slugifyKey,
  validateArticleForm,
  validateOptionGroupDrafts,
} from "@/modules/catalogs/admin-logic";
import {
  saveArticleOptions,
  savePropertyArticle,
} from "@/modules/catalogs/admin-repository";
import type {
  AdminCatalogArticle,
  AdminCategory,
  AdminProperty,
} from "@/modules/catalogs/admin-types";
import { FormField } from "./form-field";
import { ImageField } from "./image-field";
import { OptionGroupsEditor } from "./option-groups-editor";

interface ArticleDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  property: AdminProperty;
  department: AuthorizedDepartment;
  article: AdminCatalogArticle | null;
  categories: AdminCategory[];
  initialSortOrder: number;
  initialCategoryId?: string;
  onSaved: () => void | Promise<void>;
}

export function ArticleDialog({
  open,
  onOpenChange,
  property,
  department,
  article,
  categories,
  initialSortOrder,
  initialCategoryId = "",
  onSaved,
}: ArticleDialogProps) {
  const { t, locale } = useI18n();
  const isNew = article === null;

  const [values, setValues] = useState<ArticleFormValues>(() =>
    article
      ? articleValuesFromAdmin(article)
      : defaultArticleValues({
          sortOrder: String(initialSortOrder),
          categoryId: initialCategoryId,
        }),
  );
  const [variantGroups, setVariantGroups] = useState<OptionGroupDraft[]>(() =>
    article
      ? optionDraftFromGroups(article.options.variantGroups, "variant")
      : [],
  );
  const [addonGroups, setAddonGroups] = useState<OptionGroupDraft[]>(() =>
    article
      ? optionDraftFromGroups(article.options.addonGroups, "addon")
      : [],
  );
  const [optionsDirty, setOptionsDirty] = useState(false);
  const [showOptions, setShowOptions] = useState(false);
  const [errorKey, setErrorKey] = useState<TranslationKey | null>(null);
  const [saving, setSaving] = useState(false);

  const departmentCategories = categories.filter(
    (category) => category.departmentKey === department.departmentKey,
  );

  const update = <K extends keyof ArticleFormValues>(
    field: K,
    value: ArticleFormValues[K],
  ) => {
    setValues((current) => ({ ...current, [field]: value }));
  };

  const handleSubmit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (saving) return;

    const validation = validateArticleForm(values, { isNew });
    if (validation) {
      setErrorKey(validationErrorKey(validation));
      return;
    }

    if (article && optionsDirty) {
      const optionError =
        validateOptionGroupDrafts(variantGroups, "variant") ??
        validateOptionGroupDrafts(addonGroups, "addon");
      if (optionError) {
        setErrorKey(validationErrorKey(optionError));
        setShowOptions(true);
        return;
      }
    }

    setSaving(true);
    setErrorKey(null);
    try {
      const supabase = getSupabaseBrowserClient();
      await savePropertyArticle(supabase, {
        property,
        department,
        existing: article,
        values,
      });
      if (article && optionsDirty) {
        await saveArticleOptions(supabase, {
          articleId: article.articleId,
          propertyId: property.id,
          variantDrafts: variantGroups,
          addonDrafts: addonGroups,
        });
      }
      await onSaved();
      onOpenChange(false);
    } catch (error) {
      setErrorKey(catalogErrorKey(error));
    } finally {
      setSaving(false);
    }
  };

  const showInheritedHint = article !== null && !article.isPropertyOwned;

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent
        closeLabel={t("common.close")}
        className="max-h-[90dvh] max-w-3xl overflow-y-auto scrollbar-subtle"
      >
        <DialogHeader>
          <p className="text-[11px] font-semibold uppercase tracking-[0.16em] text-muted-foreground">
            {department.displayName}
          </p>
          <DialogTitle>
            {t(
              isNew
                ? "catalogAdmin.articleDialog.newTitle"
                : "catalogAdmin.articleDialog.editTitle",
            )}
          </DialogTitle>
          <DialogDescription>
            {t("catalogAdmin.articleDialog.subtitle")}
          </DialogDescription>
        </DialogHeader>

        <form onSubmit={handleSubmit} className="mt-5 flex flex-col gap-4">
          {showInheritedHint ? (
            <p className="flex items-start gap-2 rounded-2xl bg-primary-soft/60 px-4 py-3 text-xs leading-relaxed text-primary">
              <Info className="mt-0.5 size-4 shrink-0" aria-hidden="true" />
              {t("catalogAdmin.articleInheritedHint")}
            </p>
          ) : null}

          {errorKey ? (
            <div
              role="alert"
              className="flex items-start gap-2 rounded-2xl border border-destructive/25 bg-[var(--priority-urgent-soft)] px-4 py-3 text-sm text-[var(--priority-urgent)]"
            >
              <AlertCircle
                className="mt-0.5 size-4 shrink-0"
                aria-hidden="true"
              />
              <span>{t(errorKey)}</span>
            </div>
          ) : null}

          <div className="grid gap-4 sm:grid-cols-2">
            <FormField
              label={t("catalogAdmin.dialog.key")}
              htmlFor="article-key"
              hint={isNew ? t("catalogAdmin.dialog.keyHint") : undefined}
            >
              <Input
                id="article-key"
                value={values.key}
                disabled={!isNew || saving}
                maxLength={60}
                className="font-mono"
                onChange={(event) => update("key", event.target.value)}
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.sortOrder")}
              htmlFor="article-sort-order"
            >
              <Input
                id="article-sort-order"
                type="number"
                min={0}
                max={10000}
                value={values.sortOrder}
                disabled={saving}
                onChange={(event) => update("sortOrder", event.target.value)}
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.name")}
              htmlFor="article-name"
            >
              <Input
                id="article-name"
                value={values.name}
                disabled={saving}
                maxLength={160}
                onChange={(event) => update("name", event.target.value)}
                onBlur={() => {
                  if (isNew && !values.key.trim() && values.name.trim()) {
                    update("key", slugifyKey(values.name));
                  }
                }}
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.guestName")}
              htmlFor="article-guest-name"
              hint={t("catalogAdmin.dialog.guestNameHint")}
            >
              <Input
                id="article-guest-name"
                value={values.guestName}
                disabled={saving}
                maxLength={160}
                onChange={(event) => update("guestName", event.target.value)}
              />
            </FormField>
            <FormField
              label={`${t("catalogAdmin.dialog.nameTranslations")} · ${t(
                "catalogAdmin.dialog.localeEs",
              )}`}
              htmlFor="article-name-es"
            >
              <Input
                id="article-name-es"
                value={values.nameTranslationsEs}
                disabled={saving}
                maxLength={160}
                onChange={(event) =>
                  update("nameTranslationsEs", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={`${t("catalogAdmin.dialog.nameTranslations")} · ${t(
                "catalogAdmin.dialog.localeEn",
              )}`}
              htmlFor="article-name-en"
            >
              <Input
                id="article-name-en"
                value={values.nameTranslationsEn}
                disabled={saving}
                maxLength={160}
                onChange={(event) =>
                  update("nameTranslationsEn", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={`${t("catalogAdmin.dialog.guestName")} · ${t(
                "catalogAdmin.dialog.localeEs",
              )}`}
              htmlFor="article-guest-name-es"
            >
              <Input
                id="article-guest-name-es"
                value={values.guestNameTranslationsEs}
                disabled={saving}
                maxLength={160}
                onChange={(event) =>
                  update("guestNameTranslationsEs", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={`${t("catalogAdmin.dialog.guestName")} · ${t(
                "catalogAdmin.dialog.localeEn",
              )}`}
              htmlFor="article-guest-name-en"
            >
              <Input
                id="article-guest-name-en"
                value={values.guestNameTranslationsEn}
                disabled={saving}
                maxLength={160}
                onChange={(event) =>
                  update("guestNameTranslationsEn", event.target.value)
                }
              />
            </FormField>

            <FormField
              label={t("catalogAdmin.dialog.description")}
              htmlFor="article-description"
              className="sm:col-span-2"
            >
              <Textarea
                id="article-description"
                value={values.description}
                disabled={saving}
                maxLength={500}
                className="min-h-20"
                onChange={(event) => update("description", event.target.value)}
              />
            </FormField>
            <FormField
              label={`${t("catalogAdmin.dialog.descriptionTranslations")} · ${t(
                "catalogAdmin.dialog.localeEs",
              )}`}
              htmlFor="article-description-es"
            >
              <Textarea
                id="article-description-es"
                value={values.descriptionTranslationsEs}
                disabled={saving}
                maxLength={500}
                className="min-h-16"
                onChange={(event) =>
                  update("descriptionTranslationsEs", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={`${t("catalogAdmin.dialog.descriptionTranslations")} · ${t(
                "catalogAdmin.dialog.localeEn",
              )}`}
              htmlFor="article-description-en"
            >
              <Textarea
                id="article-description-en"
                value={values.descriptionTranslationsEn}
                disabled={saving}
                maxLength={500}
                className="min-h-16"
                onChange={(event) =>
                  update("descriptionTranslationsEn", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.staffDescription")}
              htmlFor="article-staff-description"
              className="sm:col-span-2"
            >
              <Textarea
                id="article-staff-description"
                value={values.staffDescription}
                disabled={saving}
                maxLength={500}
                className="min-h-16"
                onChange={(event) =>
                  update("staffDescription", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.guestInfo")}
              htmlFor="article-guest-info"
              className="sm:col-span-2"
            >
              <Textarea
                id="article-guest-info"
                value={values.guestInfo}
                disabled={saving}
                maxLength={500}
                className="min-h-16"
                onChange={(event) => update("guestInfo", event.target.value)}
              />
            </FormField>

            <FormField
              label={t("catalogAdmin.dialog.itemType")}
              htmlFor="article-item-type"
            >
              <Select
                value={values.itemType}
                disabled={saving || (!isNew && !article?.isPropertyOwned)}
                onValueChange={(value) => {
                  if ((ITEM_TYPES as readonly string[]).includes(value)) {
                    update("itemType", value as ItemType);
                  }
                }}
              >
                <SelectTrigger id="article-item-type" className="h-10">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {ITEM_TYPES.map((type) => (
                    <SelectItem key={type} value={type}>
                      {t(`catalogAdmin.type.${type}` as TranslationKey)}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.unit")}
              htmlFor="article-unit"
            >
              <Select
                value={values.unit}
                disabled={saving}
                onValueChange={(value) => {
                  if ((ARTICLE_UNITS as readonly string[]).includes(value)) {
                    update("unit", value as ArticleUnit);
                  }
                }}
              >
                <SelectTrigger id="article-unit" className="h-10">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {ARTICLE_UNITS.map((unit) => (
                    <SelectItem key={unit} value={unit}>
                      {t(`catalogAdmin.unit.${unit}` as TranslationKey)}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </FormField>

            <FormField
              label={t("catalogAdmin.dialog.minQuantity")}
              htmlFor="article-min-quantity"
            >
              <Input
                id="article-min-quantity"
                type="number"
                min={1}
                max={999}
                value={values.minQuantity}
                disabled={saving}
                onChange={(event) =>
                  update("minQuantity", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.maxQuantity")}
              htmlFor="article-max-quantity"
            >
              <Input
                id="article-max-quantity"
                type="number"
                min={1}
                max={999}
                value={values.maxQuantity}
                disabled={saving}
                onChange={(event) =>
                  update("maxQuantity", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.price", {
                currency: property.currency,
              })}
              htmlFor="article-price"
            >
              <Input
                id="article-price"
                inputMode="decimal"
                placeholder={t("catalogAdmin.dialog.pricePlaceholder")}
                value={values.priceAmount}
                disabled={saving}
                onChange={(event) =>
                  update("priceAmount", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.prepMinutes")}
              htmlFor="article-prep-minutes"
            >
              <Input
                id="article-prep-minutes"
                type="number"
                min={0}
                max={1440}
                value={values.prepMinutes}
                disabled={saving}
                onChange={(event) => update("prepMinutes", event.target.value)}
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.category")}
              htmlFor="article-category"
            >
              <Select
                value={values.categoryId || "__none__"}
                disabled={saving}
                onValueChange={(value) =>
                  update("categoryId", value === "__none__" ? "" : value)
                }
              >
                <SelectTrigger id="article-category" className="h-10">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="__none__">
                    {t("catalogAdmin.dialog.noCategoryOption")}
                  </SelectItem>
                  {departmentCategories.map((category) => (
                    <SelectItem
                      key={category.categoryId}
                      value={category.categoryId}
                    >
                      {resolveLocalized(
                        category.name,
                        category.nameTranslations,
                        locale,
                      )}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </FormField>
            <div className="sm:col-span-2">
              <ImageField
                id="article-image"
                value={values.imageUrl}
                onChange={(url) => update("imageUrl", url)}
                organizationId={property.organizationId}
                propertyId={property.id}
                departmentKey={department.departmentKey}
                disabled={saving}
              />
            </div>

            <div className="rounded-2xl border border-border/80 bg-secondary/20 sm:col-span-2">
              <button
                type="button"
                aria-expanded={showOptions}
                onClick={() => setShowOptions((current) => !current)}
                className="flex w-full items-center justify-between gap-3 rounded-2xl px-4 py-3.5 text-left outline-none focus-visible:ring-2 focus-visible:ring-ring/35"
              >
                <span className="flex min-w-0 items-center gap-2">
                  <SlidersHorizontal
                    className="size-4 shrink-0 text-primary"
                    aria-hidden="true"
                  />
                  <span className="min-w-0">
                    <span className="block text-sm font-semibold text-foreground">
                      {t("catalogAdmin.dialog.advanced")}
                    </span>
                    {!article ? (
                      <span className="block text-[11px] text-muted-foreground">
                        {t("catalogAdmin.dialog.optionsNewHint")}
                      </span>
                    ) : null}
                  </span>
                </span>
                <ChevronDown
                  aria-hidden="true"
                  className={cn(
                    "size-4 shrink-0 text-muted-foreground transition-transform",
                    showOptions && "rotate-180",
                  )}
                />
              </button>

              {showOptions ? (
                <div className="border-t border-border/70 px-4 py-4">
                  {!article ? (
                    <p className="rounded-xl border border-dashed border-border bg-card px-3.5 py-3 text-xs leading-relaxed text-muted-foreground">
                      {t("catalogAdmin.dialog.optionsNewHint")}
                    </p>
                  ) : (
                    <>
                      <p className="text-xs leading-relaxed text-muted-foreground">
                        {t("catalogAdmin.dialog.advancedHint")}
                      </p>
                      <div className="mt-4 flex flex-col gap-5">
                        <OptionGroupsEditor
                          kind="variant"
                          groups={variantGroups}
                          currency={property.currency}
                          disabled={saving}
                          onChange={(groups) => {
                            setVariantGroups(groups);
                            setOptionsDirty(true);
                          }}
                        />
                        <div className="border-t border-border/60 pt-4">
                          <OptionGroupsEditor
                            kind="addon"
                            groups={addonGroups}
                            currency={property.currency}
                            disabled={saving}
                            onChange={(groups) => {
                              setAddonGroups(groups);
                              setOptionsDirty(true);
                            }}
                          />
                        </div>
                      </div>
                    </>
                  )}
                </div>
              ) : null}
            </div>
          </div>

          <DialogFooter>
            <Button
              type="button"
              variant="outline"
              disabled={saving}
              onClick={() => onOpenChange(false)}
            >
              {t("common.cancel")}
            </Button>
            <Button type="submit" disabled={saving}>
              <Save aria-hidden="true" />
              {saving
                ? t("catalogAdmin.dialog.saving")
                : t("catalogAdmin.dialog.save")}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
