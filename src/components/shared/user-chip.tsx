"use client";

import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";
import { getRoleLabelKey } from "@/modules/service-requests/presentation";
import type { DemoUser } from "@/modules/staff/types";

interface UserChipProps {
  user: DemoUser;
  caption: string;
  className?: string;
}

/** Ficha visual del usuario de demostración activo en un panel. */
export function UserChip({ user, caption, className }: UserChipProps) {
  const { t } = useI18n();

  return (
    <div
      className={cn(
        "inline-flex items-center gap-2.5 rounded-full border border-border/80 bg-card/80 py-1.5 pl-1.5 pr-4 shadow-soft backdrop-blur",
        className,
      )}
    >
      <span
        aria-hidden="true"
        className="flex size-8 shrink-0 items-center justify-center rounded-full bg-primary text-[11px] font-bold tracking-wide text-primary-foreground"
      >
        {user.initials}
      </span>
      <span className="flex min-w-0 flex-col leading-tight">
        <span className="truncate text-[13px] font-semibold text-foreground">
          {user.name}
        </span>
        <span className="truncate text-[11px] text-muted-foreground">
          {t(getRoleLabelKey(user.role))} · {caption}
        </span>
      </span>
    </div>
  );
}
