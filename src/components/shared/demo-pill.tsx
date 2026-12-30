"use client";

import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";

/** Indicación discreta y permanente de que se está en modo DEMO. */
export function DemoPill({ className }: { className?: string }) {
  const { t } = useI18n();

  return (
    <span
      title={t("common.demoModeDescription")}
      className={cn(
        "inline-flex h-6 items-center gap-1.5 rounded-full border border-[#e7cfae] bg-[#fbf1e2] px-2.5 text-[10px] font-bold uppercase tracking-[0.16em] text-[#8a5a1f]",
        className,
      )}
    >
      <span className="relative flex size-1.5" aria-hidden="true">
        <span className="absolute inline-flex size-full rounded-full bg-[#c98a2b] opacity-60 motion-safe:animate-ping" />
        <span className="relative inline-flex size-1.5 rounded-full bg-[#b1762c]" />
      </span>
      {t("common.demoBadge")}
    </span>
  );
}
