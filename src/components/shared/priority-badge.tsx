"use client";

import { Flame } from "lucide-react";

import { Badge } from "@/components/ui/badge";
import { PRIORITY_PRESENTATION } from "@/config/status";
import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";
import { getPriorityLabelKey } from "@/modules/service-requests/presentation";
import type { RequestPriority } from "@/modules/service-requests/types";

interface PriorityBadgeProps {
  priority: RequestPriority;
  className?: string;
  iconOnly?: boolean;
}

export function PriorityBadge({
  priority,
  className,
  iconOnly = false,
}: PriorityBadgeProps) {
  const { t } = useI18n();
  const tone = PRIORITY_PRESENTATION[priority];
  const label = t(getPriorityLabelKey(priority));

  return (
    <Badge
      variant="outline"
      size="sm"
      data-priority={priority}
      title={label}
      aria-label={iconOnly ? label : undefined}
      className={cn(
        "border-transparent font-semibold",
        tone.softClass,
        tone.textClass,
        iconOnly && "px-1.5",
        className,
      )}
    >
      {priority === "urgent" ? (
        <Flame aria-hidden="true" className="size-3" />
      ) : (
        <span
          aria-hidden="true"
          className={cn("size-1.5 rounded-full", tone.dotClass)}
        />
      )}
      {iconOnly ? null : label}
    </Badge>
  );
}
