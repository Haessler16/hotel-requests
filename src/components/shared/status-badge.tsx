"use client";

import { Badge, type BadgeProps } from "@/components/ui/badge";
import { STATUS_PRESENTATION } from "@/config/status";
import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";
import type { DepartmentKey } from "@/modules/departments/types";
import { getStatusLabelKey } from "@/modules/service-requests/presentation";
import type { RequestStatus } from "@/modules/service-requests/types";

interface StatusBadgeProps {
  status: RequestStatus;
  departmentKey?: DepartmentKey;
  size?: BadgeProps["size"];
  className?: string;
}

export function StatusBadge({
  status,
  departmentKey,
  size = "default",
  className,
}: StatusBadgeProps) {
  const { t } = useI18n();
  const tone = STATUS_PRESENTATION[status];

  return (
    <Badge
      variant="outline"
      size={size}
      data-status={status}
      className={cn(
        "border-transparent font-semibold",
        tone.softClass,
        tone.textClass,
        className,
      )}
    >
      <span
        aria-hidden="true"
        className={cn("size-1.5 rounded-full", tone.dotClass)}
      />
      {t(getStatusLabelKey(status, departmentKey))}
    </Badge>
  );
}
