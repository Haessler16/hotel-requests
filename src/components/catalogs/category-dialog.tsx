"use client";

import { useState, type FormEvent } from "react";
import { AlertCircle, Info, Save } from "lucide-react";

import type { AuthorizedDepartment } from "@/lib/data/types";
import { getSupabaseBrowserClient } from "@/lib/auth/supabase-browser";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { useI18n } from "@/lib/i18n/provider";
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
import { Textarea } from "@/components/ui/textarea";
import {
  catalogErrorKey,
  validationErrorKey,
} from "@/modules/catalogs/admin-error-messages";
import {
  categoryValuesFromAdmin,
  defaultCategoryValues,
  slugifyKey,
  validateCategoryForm,
} from "@/modules/catalogs/admin-logic";
import {
  writePropertyCategory,
} from "@/modules/catalogs/admin-repository";
import type {
  AdminCategory,
  AdminProperty,
  CategoryFormValues,
} from "@/modules/catalogs/admin-types";
import { FormField } from "./form-field";
import { ImageField } from "./image-field";

interface CategoryDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  property: AdminProperty;
  department: AuthorizedDepartment;
  category: AdminCategory | null;
  initialSortOrder: number;
  onSaved: () => void | Promise<void>;
}

export function CategoryDialog({
  open,
  onOpenChange,
  property,
  department,
  category,
  initialSortOrder,
  onSaved,
}: CategoryDialogProps) {
  const { t } = useI18n();
  const isNew = category === null;

  const [values, setValues] = useState<CategoryFormValues>(() =>
    category
      ? categoryValuesFromAdmin(category)
      : { ...defaultCategoryValues(), sortOrder: String(initialSortOrder) },
  );
  const [errorKey, setErrorKey] = useState<TranslationKey | null>(null);
  const [saving, setSaving] = useState(false);

  const update = <K extends keyof CategoryFormValues>(
    field: K,
    value: CategoryFormValues[K],
  ) => {
    setValues((current) => ({ ...current, [field]: value }));
  };

  const handleSubmit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (saving) return;

    const validation = validateCategoryForm(values, { isNew });
    if (validation) {
      setErrorKey(validationErrorKey(validation));
      return;
    }

    setSaving(true);
    setErrorKey(null);
    try {
      await writePropertyCategory(getSupabaseBrowserClient(), {
        property,
        department,
        existing: category,
        values,
      });
      await onSaved();
      onOpenChange(false);
    } catch (error) {
      setErrorKey(catalogErrorKey(error));
    } finally {
      setSaving(false);
    }
  };

  const showInheritedHint = category?.origin === "organization";

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent
        closeLabel={t("common.close")}
        className="max-h-[90dvh] max-w-2xl overflow-y-auto scrollbar-subtle"
      >
        <DialogHeader>
          <p className="text-[11px] font-semibold uppercase tracking-[0.16em] text-muted-foreground">
            {t("catalogAdmin.categoriesTitle")}
          </p>
          <DialogTitle>
            {t(
              isNew
                ? "catalogAdmin.categoryDialog.newTitle"
                : "catalogAdmin.categoryDialog.editTitle",
            )}
          </DialogTitle>
          <DialogDescription>
            {t("catalogAdmin.categoryDialog.subtitle")}
          </DialogDescription>
        </DialogHeader>

        <form onSubmit={handleSubmit} className="mt-5 flex flex-col gap-4">
          {showInheritedHint ? (
            <p className="flex items-start gap-2 rounded-2xl bg-primary-soft/60 px-4 py-3 text-xs leading-relaxed text-primary">
              <Info className="mt-0.5 size-4 shrink-0" aria-hidden="true" />
              {t("catalogAdmin.categoryEditInheritedHint")}
            </p>
          ) : null}

          {errorKey ? (
            <div
              role="alert"
              className="flex items-start gap-2 rounded-2xl border border-destructive/25 bg-[var(--priority-urgent-soft)] px-4 py-3 text-sm text-[var(--priority-urgent)]"
            >
              <AlertCircle className="mt-0.5 size-4 shrink-0" aria-hidden="true" />
              <span>{t(errorKey)}</span>
            </div>
          ) : null}

          <div className="grid gap-4 sm:grid-cols-2">
            <FormField
              label={t("catalogAdmin.dialog.key")}
              htmlFor="category-key"
              hint={isNew ? t("catalogAdmin.dialog.keyHint") : undefined}
            >
              <Input
                id="category-key"
                value={values.key}
                disabled={!isNew || saving}
                maxLength={60}
                className="font-mono"
                onChange={(event) => update("key", event.target.value)}
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.sortOrder")}
              htmlFor="category-sort-order"
            >
              <Input
                id="category-sort-order"
                type="number"
                min={0}
                max={10000}
                value={values.sortOrder}
                disabled={saving}
                onChange={(event) => update("sortOrder", event.target.value)}
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.internalName")}
              htmlFor="category-internal-name"
            >
              <Input
                id="category-internal-name"
                value={values.internalName}
                disabled={saving}
                maxLength={160}
                onChange={(event) => update("internalName", event.target.value)}
                onBlur={() => {
                  if (isNew && !values.key.trim() && values.internalName.trim()) {
                    update("key", slugifyKey(values.internalName));
                  }
                }}
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.guestName")}
              htmlFor="category-name"
            >
              <Input
                id="category-name"
                value={values.name}
                disabled={saving}
                maxLength={160}
                onChange={(event) => update("name", event.target.value)}
              />
            </FormField>
            <FormField
              label={`${t("catalogAdmin.dialog.nameTranslations")} · ${t(
                "catalogAdmin.dialog.localeEs",
              )}`}
              htmlFor="category-name-es"
            >
              <Input
                id="category-name-es"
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
              htmlFor="category-name-en"
            >
              <Input
                id="category-name-en"
                value={values.nameTranslationsEn}
                disabled={saving}
                maxLength={160}
                onChange={(event) =>
                  update("nameTranslationsEn", event.target.value)
                }
              />
            </FormField>
            <FormField
              label={t("catalogAdmin.dialog.description")}
              htmlFor="category-description"
              className="sm:col-span-2"
            >
              <Textarea
                id="category-description"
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
              htmlFor="category-description-es"
            >
              <Textarea
                id="category-description-es"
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
              htmlFor="category-description-en"
            >
              <Textarea
                id="category-description-en"
                value={values.descriptionTranslationsEn}
                disabled={saving}
                maxLength={500}
                className="min-h-16"
                onChange={(event) =>
                  update("descriptionTranslationsEn", event.target.value)
                }
              />
            </FormField>
            <div className="sm:col-span-2">
              <ImageField
                id="category-image"
                value={values.imageUrl}
                onChange={(url) => update("imageUrl", url)}
                organizationId={property.organizationId}
                propertyId={property.id}
                departmentKey={department.departmentKey}
                disabled={saving}
              />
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
