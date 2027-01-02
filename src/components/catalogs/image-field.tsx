"use client";

import { useRef, useState, type ChangeEvent } from "react";
import { ImageIcon, LoaderCircle, Trash2, Upload } from "lucide-react";

import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { getSupabaseBrowserClient } from "@/lib/auth/supabase-browser";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { useI18n } from "@/lib/i18n/provider";
import {
  catalogErrorKey,
  validationErrorKey,
} from "@/modules/catalogs/admin-error-messages";
import {
  validateImageFile,
} from "@/modules/catalogs/admin-logic";
import {
  CatalogAdminError,
  uploadCatalogImage,
} from "@/modules/catalogs/admin-repository";

interface ImageFieldProps {
  id: string;
  value: string;
  onChange: (value: string) => void;
  organizationId: string;
  propertyId: string;
  departmentKey: string;
  disabled?: boolean;
}

export function cssBackgroundImage(url: string): string {
  const safe = url.replace(/["\\\r\n]/g, "");
  return `url("${safe}")`;
}

/**
 * Campo de imagen opcional: URL pública o subida a Supabase Storage.
 * Nunca convierte el archivo a Base64 ni lo envía a PostgreSQL.
 */
export function ImageField({
  id,
  value,
  onChange,
  organizationId,
  propertyId,
  departmentKey,
  disabled = false,
}: ImageFieldProps) {
  const { t } = useI18n();
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const [uploading, setUploading] = useState(false);
  const [errorKey, setErrorKey] = useState<TranslationKey | null>(null);

  const handleFileChange = async (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    event.target.value = "";
    if (!file) return;

    setErrorKey(null);
    const validation = validateImageFile({ type: file.type, size: file.size });
    if (validation) {
      setErrorKey(validationErrorKey(validation));
      return;
    }

    const supabase = getSupabaseBrowserClient();
    if (!supabase) {
      setErrorKey(catalogErrorKey(new CatalogAdminError("not_configured")));
      return;
    }

    setUploading(true);
    try {
      const url = await uploadCatalogImage(supabase, {
        organizationId,
        propertyId,
        departmentKey,
        file,
      });
      onChange(url);
    } catch (error) {
      setErrorKey(catalogErrorKey(error));
    } finally {
      setUploading(false);
    }
  };

  return (
    <div className="flex flex-col gap-2">
      <Label htmlFor={`${id}-url`} className="text-xs">
        {t("catalogAdmin.dialog.image")}
      </Label>

      <div className="flex flex-wrap items-start gap-3 rounded-2xl border border-border/80 bg-secondary/25 p-3">
        {value ? (
          <span
            role="img"
            aria-label={t("catalogAdmin.dialog.imagePreview")}
            className="size-20 shrink-0 rounded-2xl border border-border/70 bg-secondary bg-cover bg-center shadow-soft"
            style={{ backgroundImage: cssBackgroundImage(value) }}
          />
        ) : (
          <span
            aria-hidden="true"
            className="flex size-20 shrink-0 items-center justify-center rounded-2xl border border-dashed border-border bg-card text-muted-foreground"
          >
            <ImageIcon className="size-6" />
          </span>
        )}

        <div className="flex min-w-[180px] flex-1 flex-col gap-2">
          <Input
            id={`${id}-url`}
            type="url"
            inputMode="url"
            maxLength={500}
            placeholder={t("catalogAdmin.dialog.imageUrlPlaceholder")}
            value={value}
            disabled={disabled || uploading}
            onChange={(event) => {
              setErrorKey(null);
              onChange(event.target.value);
            }}
            aria-label={t("catalogAdmin.dialog.imageUrl")}
            className="rounded-full bg-card"
          />
          <div className="flex flex-wrap items-center gap-2">
            <input
              ref={fileInputRef}
              type="file"
              accept="image/jpeg,image/png,image/webp,image/avif"
              className="sr-only"
              tabIndex={-1}
              onChange={(event) => void handleFileChange(event)}
            />
            <Button
              type="button"
              variant="outline"
              size="sm"
              disabled={disabled || uploading}
              onClick={() => fileInputRef.current?.click()}
            >
              {uploading ? (
                <LoaderCircle
                  className="animate-spin"
                  aria-hidden="true"
                />
              ) : (
                <Upload aria-hidden="true" />
              )}
              {uploading
                ? t("catalogAdmin.dialog.imageUploading")
                : t("catalogAdmin.dialog.imageUpload")}
            </Button>
            {value ? (
              <Button
                type="button"
                variant="ghost"
                size="sm"
                disabled={disabled || uploading}
                onClick={() => onChange("")}
              >
                <Trash2 aria-hidden="true" />
                {t("catalogAdmin.dialog.imageRemove")}
              </Button>
            ) : null}
          </div>
        </div>
      </div>

      {errorKey ? (
        <p role="alert" className="text-xs font-medium text-destructive">
          {t(errorKey)}
        </p>
      ) : (
        <p className="text-[11px] leading-relaxed text-muted-foreground">
          {t("catalogAdmin.dialog.imageHint")}
        </p>
      )}
    </div>
  );
}
