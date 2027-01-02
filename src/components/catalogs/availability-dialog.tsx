"use client";

import { useState, type FormEvent } from "react";
import { AlertCircle, CalendarClock, History } from "lucide-react";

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
  catalogErrorKey,
  validationErrorKey,
} from "@/modules/catalogs/admin-error-messages";
import {
  availabilityTimestampToLocalInput,
  localDateTimeToIso,
  resolveLocalized,
  validateAvailabilityInput,
} from "@/modules/catalogs/admin-logic";
import { setArticleAvailability } from "@/modules/catalogs/admin-repository";
import type {
  AdminCatalogArticle,
  AdminProperty,
} from "@/modules/catalogs/admin-types";
import { FormField } from "./form-field";

interface AvailabilityDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  property: AdminProperty;
  department: AuthorizedDepartment;
  article: AdminCatalogArticle;
  onSaved: () => void | Promise<void>;
}

export function AvailabilityDialog({
  open,
  onOpenChange,
  property,
  department,
  article,
  onSaved,
}: AvailabilityDialogProps) {
  const { t, locale } = useI18n();

  const [isAvailable, setIsAvailable] = useState(article.isAvailable);
  const [reason, setReason] = useState(
    article.isAvailable ? "" : (article.unavailableReason ?? ""),
  );
  const [unavailableUntilLocal, setUnavailableUntilLocal] = useState(
    article.isAvailable
      ? ""
      : availabilityTimestampToLocalInput(article.unavailableUntil),
  );
  const [errorKey, setErrorKey] = useState<TranslationKey | null>(null);
  const [saving, setSaving] = useState(false);

  const articleName = resolveLocalized(
    article.guestName || article.articleName,
    article.guestNameTranslations,
    locale,
  );

  const handleSubmit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (saving) return;

    const validation = validateAvailabilityInput({
      isAvailable,
      reason,
      unavailableUntilLocal,
    });
    if (validation) {
      setErrorKey(validationErrorKey(validation));
      return;
    }

    const unavailableUntil = isAvailable
      ? null
      : localDateTimeToIso(unavailableUntilLocal);

    setSaving(true);
    setErrorKey(null);
    try {
      await setArticleAvailability(getSupabaseBrowserClient(), {
        property,
        department,
        articleId: article.articleId,
        isAvailable,
        reason: isAvailable ? null : reason,
        unavailableUntil,
      });
      await onSaved();
      onOpenChange(false);
    } catch (error) {
      setErrorKey(catalogErrorKey(error));
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent
        closeLabel={t("common.close")}
        className="max-h-[90dvh] max-w-lg overflow-y-auto scrollbar-subtle"
      >
        <DialogHeader>
          <p className="flex items-center gap-1.5 text-[11px] font-semibold uppercase tracking-[0.16em] text-muted-foreground">
            <CalendarClock className="size-3.5" aria-hidden="true" />
            {articleName}
          </p>
          <DialogTitle>
            {t("catalogAdmin.availabilityDialog.title")}
          </DialogTitle>
          <DialogDescription>
            {t("catalogAdmin.availabilityDialog.subtitle")}
          </DialogDescription>
        </DialogHeader>

        <form onSubmit={handleSubmit} className="mt-5 flex flex-col gap-4">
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

          <label className="flex cursor-pointer items-center justify-between gap-4 rounded-2xl border border-border/80 bg-secondary/30 px-4 py-3.5">
            <span className="flex min-w-0 flex-col gap-0.5">
              <span className="text-sm font-semibold text-foreground">
                {t("catalogAdmin.availabilityDialog.toggleLabel")}
              </span>
              <span
                className={cn(
                  "text-xs font-semibold",
                  isAvailable
                    ? "text-[var(--success)]"
                    : "text-[var(--status-pending)]",
                )}
              >
                {t(
                  isAvailable
                    ? "catalogAdmin.availabilityDialog.available"
                    : "catalogAdmin.availabilityDialog.unavailable",
                )}
              </span>
            </span>
            <span className="relative inline-flex shrink-0 items-center">
              <input
                type="checkbox"
                className="peer sr-only"
                checked={isAvailable}
                disabled={saving}
                onChange={(event) => {
                  setIsAvailable(event.target.checked);
                  setErrorKey(null);
                }}
              />
              <span
                aria-hidden="true"
                className={cn(
                  "block h-6 w-11 rounded-full bg-border transition-colors after:absolute after:left-0.5 after:top-0.5 after:size-5 after:rounded-full after:bg-card after:shadow-soft after:transition-transform peer-checked:bg-primary peer-checked:after:translate-x-5 peer-focus-visible:ring-2 peer-focus-visible:ring-ring/40 peer-focus-visible:ring-offset-2",
                )}
              />
            </span>
          </label>

          {!isAvailable ? (
            <div className="grid gap-4">
              <FormField
                label={t("catalogAdmin.availabilityDialog.reason")}
                htmlFor="availability-reason"
              >
                <Input
                  id="availability-reason"
                  value={reason}
                  disabled={saving}
                  maxLength={200}
                  placeholder={t(
                    "catalogAdmin.availabilityDialog.reasonPlaceholder",
                  )}
                  onChange={(event) => setReason(event.target.value)}
                />
              </FormField>
              <FormField
                label={t("catalogAdmin.availabilityDialog.until")}
                htmlFor="availability-until"
                hint={t("catalogAdmin.availabilityDialog.untilHint")}
              >
                <Input
                  id="availability-until"
                  type="datetime-local"
                  value={unavailableUntilLocal}
                  disabled={saving}
                  onChange={(event) =>
                    setUnavailableUntilLocal(event.target.value)
                  }
                />
              </FormField>
            </div>
          ) : null}

          <p className="flex items-start gap-2 rounded-2xl bg-primary-soft/60 px-4 py-3 text-xs leading-relaxed text-primary">
            <History className="mt-0.5 size-4 shrink-0" aria-hidden="true" />
            {t("catalogAdmin.availabilityDialog.historyNote")}
          </p>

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
              <CalendarClock aria-hidden="true" />
              {saving
                ? t("catalogAdmin.dialog.saving")
                : t("catalogAdmin.availabilityDialog.save")}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}
