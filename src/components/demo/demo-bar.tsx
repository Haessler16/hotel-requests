"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  BedDouble,
  Bell,
  ConciergeBell,
  LayoutGrid,
  RotateCcw,
} from "lucide-react";

import { BrandMark } from "@/components/shared/brand-mark";
import { DemoPill } from "@/components/shared/demo-pill";
import { LanguageSelector } from "@/components/shared/language-selector";
import { useI18n } from "@/lib/i18n/provider";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { cn } from "@/lib/utils/cn";

const NAV_ITEMS: ReadonlyArray<{
  href: string;
  labelKey: TranslationKey;
  icon: typeof BedDouble;
}> = [
  { href: "/demo/guest", labelKey: "nav.guest", icon: BedDouble },
  { href: "/demo/department", labelKey: "nav.department", icon: LayoutGrid },
  { href: "/demo/reception", labelKey: "nav.reception", icon: ConciergeBell },
];

interface DemoBarProps {
  showNotifications: boolean;
  unreadCount: number;
  onOpenNotifications: () => void;
  onRequestReset: () => void;
}

export function DemoBar({
  showNotifications,
  unreadCount,
  onOpenNotifications,
  onRequestReset,
}: DemoBarProps) {
  const pathname = usePathname();
  const { t } = useI18n();

  const bellLabel = t("nav.openNotifications");
  const unreadLabel =
    unreadCount > 0
      ? t(
          unreadCount === 1
            ? "nav.unreadNotifications_one"
            : "nav.unreadNotifications_other",
          { count: unreadCount },
        )
      : null;

  return (
    <header className="sticky top-0 z-40 border-b border-border/60 bg-background/85 backdrop-blur-xl">
      <div className="mx-auto flex w-full max-w-7xl flex-wrap items-center gap-x-3 gap-y-2 px-4 py-2.5 sm:px-8 lg:flex-nowrap lg:gap-4">
        <Link
          href="/"
          aria-label={`${t("brand.product")} · ${t("nav.home")}`}
          className="flex shrink-0 items-center gap-2.5 rounded-full outline-none focus-visible:ring-2 focus-visible:ring-ring/35"
        >
          <BrandMark className="size-8 rounded-[11px]" />
          <span className="hidden font-display text-[20px] font-medium leading-none tracking-[-0.01em] text-foreground sm:inline">
            {t("brand.name")}
          </span>
        </Link>

        <DemoPill className="shrink-0" />

        <nav
          aria-label={t("nav.label")}
          className="order-last w-full lg:order-none lg:mx-auto lg:w-auto"
        >
          <div className="flex w-full items-center gap-1 rounded-full border border-border/80 bg-card/70 p-1 shadow-soft backdrop-blur lg:inline-flex lg:w-auto">
            {NAV_ITEMS.map((item) => {
              const Icon = item.icon;
              const isActive =
                pathname === item.href || pathname.startsWith(`${item.href}/`);
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  aria-current={isActive ? "page" : undefined}
                  className={cn(
                    "inline-flex h-9 flex-1 items-center justify-center gap-1 rounded-full px-2 text-xs font-semibold outline-none transition-all duration-200 focus-visible:ring-2 focus-visible:ring-ring/35 sm:gap-1.5 sm:px-2.5 sm:text-[13px] lg:flex-none lg:px-4",
                    isActive
                      ? "bg-primary text-primary-foreground shadow-[0_8px_18px_-10px_rgba(31,77,63,0.85)]"
                      : "text-muted-foreground hover:bg-secondary/70 hover:text-foreground",
                  )}
                >
                  <Icon className="size-4 shrink-0" aria-hidden="true" />
                  <span>{t(item.labelKey)}</span>
                </Link>
              );
            })}
          </div>
        </nav>

        <div className="ml-auto flex shrink-0 items-center gap-1.5 sm:gap-2 lg:ml-0">
          <LanguageSelector />

          {showNotifications ? (
            <button
              type="button"
              onClick={onOpenNotifications}
              aria-label={
                unreadLabel ? `${bellLabel} · ${unreadLabel}` : bellLabel
              }
              className="relative inline-flex size-9 items-center justify-center rounded-full border border-border/80 bg-card/75 text-foreground/80 outline-none backdrop-blur transition-colors hover:border-[#d2c8b7] hover:bg-card hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/35"
            >
              <Bell className="size-4" aria-hidden="true" />
              {unreadCount > 0 ? (
                <span
                  aria-hidden="true"
                  data-testid="notifications-badge"
                  className="absolute -right-1 -top-1 flex h-5 min-w-5 items-center justify-center rounded-full bg-[var(--terracotta)] px-1 text-[10px] font-bold leading-none text-white ring-2 ring-background"
                >
                  {unreadCount > 9 ? "9+" : unreadCount}
                </span>
              ) : null}
            </button>
          ) : null}

          <button
            type="button"
            onClick={onRequestReset}
            aria-label={t("common.resetDemo")}
            title={t("common.resetDemo")}
            className="inline-flex size-9 items-center justify-center rounded-full border border-border/80 bg-card/75 text-foreground/80 outline-none backdrop-blur transition-colors hover:border-[#d2c8b7] hover:bg-card hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/35"
          >
            <RotateCcw className="size-4" aria-hidden="true" />
          </button>
        </div>
      </div>
    </header>
  );
}
