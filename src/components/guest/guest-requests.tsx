"use client";

import { Inbox } from "lucide-react";

import { DepartmentIcon } from "@/components/shared/department-icon";
import { StatusBadge } from "@/components/shared/status-badge";
import { RelativeTime } from "@/components/shared/time-text";
import { localize } from "@/lib/i18n/localize";
import { useI18n } from "@/lib/i18n/provider";
import { formatList } from "@/lib/i18n/format";
import { cn } from "@/lib/utils/cn";
import { DEPARTMENT_PRESENTATION } from "@/config/departments";
import { useHotel } from "@/modules/hotel/hooks";
import { REQUEST_STATUS_FLOW } from "@/modules/service-requests/status";
import type { ServiceRequest } from "@/modules/service-requests/types";

interface GuestRequestsProps {
  requests: readonly ServiceRequest[];
  highlightId?: string | null;
  className?: string;
}

/** Lista de solicitudes de la habitación demo con su avance por etapas. */
export function GuestRequests({
  requests,
  highlightId,
  className,
}: GuestRequestsProps) {
  const { t, locale } = useI18n();
  const hotel = useHotel();

  return (
    <section aria-labelledby="guest-requests-title" className={className}>
      <div className="px-1">
        <h2
          id="guest-requests-title"
          className="font-display text-2xl font-medium tracking-[-0.015em] text-foreground"
        >
          {t("guest.myRequests")}
        </h2>
        <p className="mt-1 text-xs leading-relaxed text-muted-foreground">
          {t("guest.myRequestsSubtitle")}
        </p>
      </div>

      {requests.length === 0 ? (
        <div className="mt-4 flex flex-col items-center gap-2 rounded-[26px] border border-dashed border-border bg-card/50 px-6 py-9 text-center">
          <span className="flex size-11 items-center justify-center rounded-full bg-secondary text-muted-foreground">
            <Inbox className="size-5" aria-hidden="true" />
          </span>
          <p className="mt-1 font-display text-lg font-medium text-foreground">
            {t("guest.noRequests")}
          </p>
          <p className="max-w-xs text-sm leading-relaxed text-muted-foreground">
            {t("guest.noRequestsHint")}
          </p>
        </div>
      ) : (
        <ul className="mt-4 flex flex-col gap-3">
          {requests.map((request) => {
            const department = hotel.departments.find(
              (item) => item.key === request.departmentKey,
            );
            const departmentName = department
              ? localize(department.name, locale)
              : request.departmentKey;
            const itemsSummary = formatList(
              request.items.map(
                (item) =>
                  `${t("guest.unitQuantity", { quantity: item.quantity })} ${localize(item.name, locale)}`,
              ),
              locale,
            );
            const currentStep = REQUEST_STATUS_FLOW.indexOf(request.status);
            const barClass =
              DEPARTMENT_PRESENTATION[request.departmentKey].barClass;

            return (
              <li
                key={request.id}
                data-request-code={request.code}
                className={cn(
                  "rounded-[26px] border bg-card p-4 shadow-soft transition-shadow sm:p-5",
                  highlightId === request.id
                    ? "border-primary shadow-card ring-2 ring-primary/15"
                    : "border-border/80",
                )}
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-[11px] font-semibold uppercase tracking-[0.12em] text-muted-foreground">
                    {request.code}
                  </span>
                  <StatusBadge
                    status={request.status}
                    departmentKey={request.departmentKey}
                    size="sm"
                  />
                </div>

                <div className="mt-3 flex items-start gap-3">
                  <DepartmentIcon
                    departmentKey={request.departmentKey}
                    className="size-9 rounded-xl"
                    iconClassName="size-4"
                  />
                  <div className="min-w-0 flex-1">
                    <div className="flex items-baseline justify-between gap-2">
                      <p className="text-sm font-semibold text-foreground">
                        {departmentName}
                      </p>
                      <RelativeTime
                        iso={request.createdAt}
                        className="shrink-0 text-[11px] text-muted-foreground"
                      />
                    </div>
                    <p className="mt-1 text-xs leading-relaxed text-muted-foreground">
                      {itemsSummary}
                    </p>
                  </div>
                </div>

                {request.note ? (
                  <p className="mt-3 rounded-xl bg-background/70 px-3 py-2 text-xs italic leading-relaxed text-muted-foreground">
                    “{request.note}”
                  </p>
                ) : null}

                <div
                  role="img"
                  aria-label={t("guest.progressLabel", { code: request.code })}
                  className="mt-4 flex items-center gap-1.5"
                >
                  {REQUEST_STATUS_FLOW.map((stage, index) => (
                    <span
                      key={stage}
                      aria-hidden="true"
                      className={cn(
                        "h-1.5 flex-1 rounded-full transition-colors duration-300",
                        index <= currentStep ? barClass : "bg-secondary",
                      )}
                    />
                  ))}
                </div>
              </li>
            );
          })}
        </ul>
      )}
    </section>
  );
}
