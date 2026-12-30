"use client";

import { ChevronDown, Globe } from "lucide-react";

import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuLabel,
  DropdownMenuRadioGroup,
  DropdownMenuRadioItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  isLocale,
  LOCALE_LABELS,
  LOCALE_SHORT_LABELS,
  LOCALES,
} from "@/lib/i18n/config";
import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";

export function LanguageSelector({ className }: { className?: string }) {
  const { locale, setLocale, t } = useI18n();

  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <button
          type="button"
          aria-label={`${t("common.language")}: ${LOCALE_LABELS[locale]}`}
          className={cn(
            "inline-flex h-9 items-center gap-1.5 rounded-full border border-border/80 bg-card/75 px-2.5 text-xs font-semibold text-foreground/80 outline-none backdrop-blur transition-colors hover:border-[#d2c8b7] hover:bg-card focus-visible:ring-2 focus-visible:ring-ring/35 data-[state=open]:bg-card",
            className,
          )}
        >
          <Globe className="size-3.5 text-muted-foreground" aria-hidden="true" />
          <span>{LOCALE_SHORT_LABELS[locale]}</span>
          <ChevronDown
            className="size-3 text-muted-foreground"
            aria-hidden="true"
          />
        </button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-48">
        <DropdownMenuLabel>{t("common.language")}</DropdownMenuLabel>
        <DropdownMenuRadioGroup
          value={locale}
          onValueChange={(value) => {
            if (isLocale(value)) setLocale(value);
          }}
        >
          {LOCALES.map((option) => (
            <DropdownMenuRadioItem key={option} value={option}>
              {LOCALE_LABELS[option]}
            </DropdownMenuRadioItem>
          ))}
        </DropdownMenuRadioGroup>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
