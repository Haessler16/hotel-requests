"use client";

import { BrandMark } from "@/components/shared/brand-mark";
import { useI18n } from "@/lib/i18n/provider";

export function SiteFooter() {
  const { t } = useI18n();

  return (
    <footer className="border-t border-border/60">
      <div className="mx-auto flex w-full max-w-7xl flex-col gap-3 px-4 py-6 text-xs leading-relaxed text-muted-foreground sm:flex-row sm:items-center sm:justify-between sm:px-8">
        <p className="flex items-center gap-2.5">
          <BrandMark className="size-6 rounded-[9px]" />
          <span className="font-semibold text-foreground/80">
            {t("brand.product")} · {t("brand.name")}
          </span>
        </p>
        <p className="max-w-xl sm:text-right">{t("landing.footerNote")}</p>
      </div>
    </footer>
  );
}
