"use client";

import { useI18n } from "@/lib/i18n/provider";
import {
  formatDateTime,
  formatRelativeTime,
} from "@/lib/i18n/format";
import { useNow } from "@/hooks/use-now";
import { cn } from "@/lib/utils/cn";

interface TimeTextProps {
  iso: string;
  className?: string;
}

/** Fecha y hora absolutas localizadas (p. ej. "29 de dez., 21:42"). */
export function DateTimeText({ iso, className }: TimeTextProps) {
  const { locale } = useI18n();
  return (
    <time
      dateTime={iso}
      className={cn("tabular-nums", className)}
      suppressHydrationWarning
    >
      {formatDateTime(iso, locale)}
    </time>
  );
}

/** Tiempo relativo localizado (p. ej. "hace 6 min"); `title` muestra fecha y hora. */
export function RelativeTime({ iso, className }: TimeTextProps) {
  const { locale, t } = useI18n();
  const now = useNow();

  return (
    <time
      dateTime={iso}
      title={formatDateTime(iso, locale)}
      className={cn("tabular-nums", className)}
      suppressHydrationWarning
    >
      {formatRelativeTime(iso, locale, t("time.justNow"), now)}
    </time>
  );
}
