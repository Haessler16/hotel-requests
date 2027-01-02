"use client";

import Link from "next/link";
import { ArrowRight } from "lucide-react";

import { BrandMark } from "@/components/shared/brand-mark";
import { LanguageSelector } from "@/components/shared/language-selector";
import { Button } from "@/components/ui/button";
import { useI18n } from "@/lib/i18n/provider";

export function SiteHeader() {
  const { t } = useI18n();

  return (
    <header className="sticky top-0 z-40 border-b border-border/60 bg-background/80 backdrop-blur-xl">
      <div className="mx-auto flex h-16 w-full max-w-7xl items-center justify-between gap-3 px-4 sm:px-8">
        <Link
          href="/"
          className="group flex items-center gap-2.5 rounded-full outline-none focus-visible:ring-2 focus-visible:ring-ring/35"
        >
          <BrandMark className="transition-transform duration-300 group-hover:-translate-y-0.5" />
          <span className="flex items-baseline gap-2">
            <span className="font-display text-[22px] font-medium leading-none tracking-[-0.01em] text-foreground">
              {t("brand.name")}
            </span>
            <span className="hidden text-[11px] font-semibold uppercase tracking-[0.18em] text-muted-foreground sm:inline">
              {t("brand.product")}
            </span>
          </span>
        </Link>

        <div className="flex items-center gap-1.5 sm:gap-2">
          <LanguageSelector />
          <Button asChild variant="ghost" size="sm">
            <Link href="/login">{t("landing.staffAccess")}</Link>
          </Button>
          <Button asChild size="sm" className="hidden sm:inline-flex">
            <Link href="/demo/guest">
              {t("landing.headerCta")}
              <ArrowRight aria-hidden="true" />
            </Link>
          </Button>
        </div>
      </div>
    </header>
  );
}
