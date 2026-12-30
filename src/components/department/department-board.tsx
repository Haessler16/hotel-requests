"use client";

import { useMemo, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  AlertCircle,
  ArrowRight,
  CheckCircle2,
  Inbox,
  Info,
  LoaderCircle,
  MessageSquareText,
} from "lucide-react";

import { useStaffDepartment } from "@/components/demo/staff-department-context";
import { DepartmentIcon } from "@/components/shared/department-icon";
import { PriorityBadge } from "@/components/shared/priority-badge";
import { StatusBadge } from "@/components/shared/status-badge";
import { RelativeTime } from "@/components/shared/time-text";
import { UserChip } from "@/components/shared/user-chip";
import { Button } from "@/components/ui/button";
import { DEPARTMENT_PRESENTATION } from "@/config/departments";
import { STATUS_PRESENTATION } from "@/config/status";
import { useI18n } from "@/lib/i18n/provider";
import { localize } from "@/lib/i18n/localize";
import { cn } from "@/lib/utils/cn";
import { useHotel } from "@/modules/hotel/hooks";
import {
  useRequestStatusMutation,
  useServiceRequests,
} from "@/modules/service-requests/hooks";
import {
  getColumnHintKey,
  getColumnLabelKey,
  getNextActionLabelKey,
} from "@/modules/service-requests/presentation";
import { getNextStatus } from "@/modules/service-requests/status";
import type {
  RequestPriority,
  RequestStatus,
  ServiceRequest,
} from "@/modules/service-requests/types";

const COLUMNS: readonly RequestStatus[] = [
  "pending",
  "preparing",
  "on_the_way",
  "completed",
] as const;

const PRIORITY_WEIGHT: Record<RequestPriority, number> = {
  urgent: 0,
  high: 1,
  normal: 2,
  low: 3,
};

/** En el tablero operativo lo urgente va primero; a igual prioridad, lo más reciente. */
function sortForBoard(requests: readonly ServiceRequest[]): ServiceRequest[] {
  return [...requests].sort((a, b) => {
    const byPriority = PRIORITY_WEIGHT[a.priority] - PRIORITY_WEIGHT[b.priority];
    if (byPriority !== 0) return byPriority;
    return new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime();
  });
}

export function DepartmentBoard() {
  const { t, locale } = useI18n();
  const hotel = useHotel();
  const { activeDepartment, setActiveDepartment } = useStaffDepartment();
  const requests = useServiceRequests();
  const updateStatus = useRequestStatusMutation();

  const [updatingIds, setUpdatingIds] = useState<ReadonlySet<string>>(
    () => new Set(),
  );
  const [errorId, setErrorId] = useState<string | null>(null);

  const department = hotel.departments.find(
    (item) => item.key === activeDepartment,
  );
  const departmentName = department
    ? localize(department.name, locale)
    : t(`department.${activeDepartment}.name`);
  const departmentDescription = department
    ? localize(department.description, locale)
    : "";
  const activeUser = hotel.users.find((user) => user.role === activeDepartment);
  const presentation = DEPARTMENT_PRESENTATION[activeDepartment];

  const departmentRequests = useMemo(
    () =>
      requests.filter((request) => request.departmentKey === activeDepartment),
    [requests, activeDepartment],
  );

  const byStatus = useMemo(() => {
    const grouped: Record<RequestStatus, ServiceRequest[]> = {
      pending: [],
      preparing: [],
      on_the_way: [],
      completed: [],
    };
    for (const request of departmentRequests) {
      grouped[request.status].push(request);
    }
    return {
      pending: sortForBoard(grouped.pending),
      preparing: sortForBoard(grouped.preparing),
      on_the_way: sortForBoard(grouped.on_the_way),
      completed: sortForBoard(grouped.completed),
    };
  }, [departmentRequests]);

  const countsByDepartment = useMemo(() => {
    const counts: Record<
      string,
      { active: number; completed: number; pending: number }
    > = {};
    for (const item of hotel.departments) {
      counts[item.key] = { active: 0, completed: 0, pending: 0 };
    }
    for (const request of requests) {
      const bucket = counts[request.departmentKey];
      if (!bucket) continue;
      if (request.status === "completed") {
        bucket.completed += 1;
      } else {
        bucket.active += 1;
      }
      if (request.status === "pending") bucket.pending += 1;
    }
    return counts;
  }, [requests, hotel.departments]);

  const activeCount = byStatus.pending.length + byStatus.preparing.length +
    byStatus.on_the_way.length;
  const completedCount = byStatus.completed.length;

  const handleAdvance = async (request: ServiceRequest) => {
    const nextStatus = getNextStatus(request.status);
    if (!nextStatus || updatingIds.has(request.id)) return;

    setErrorId(null);
    setUpdatingIds((previous) => new Set(previous).add(request.id));
    try {
      await updateStatus(request.id, nextStatus);
    } catch {
      setErrorId(request.id);
    } finally {
      setUpdatingIds((previous) => {
        const next = new Set(previous);
        next.delete(request.id);
        return next;
      });
    }
  };

  return (
    <div className="mx-auto w-full max-w-7xl px-4 pb-20 pt-6 sm:px-6 sm:pt-8 lg:px-8">
      {/* Encabezado */}
      <header className="flex flex-col gap-5 lg:flex-row lg:items-end lg:justify-between">
        <div className="max-w-2xl">
          <p
            className={cn(
              "inline-flex items-center gap-2 rounded-full px-3 py-1 text-[11px] font-semibold uppercase tracking-[0.16em]",
              presentation.softClass,
              presentation.textClass,
            )}
          >
            <span
              aria-hidden="true"
              className={cn("size-1.5 rounded-full", presentation.dotClass)}
            />
            {t("department.eyebrow")}
          </p>
          <h1 className="mt-3 font-display text-[34px] font-medium leading-[1.04] tracking-[-0.02em] text-foreground sm:text-[42px]">
            {departmentName}
          </h1>
          <p className="mt-2 max-w-xl text-sm leading-relaxed text-muted-foreground sm:text-[15px]">
            {departmentDescription}
          </p>
        </div>

        {activeUser ? (
          <UserChip
            user={activeUser}
            caption={t("department.onShift")}
            className="self-start lg:self-auto"
          />
        ) : null}
      </header>

      <p className="mt-4 flex items-start gap-2 rounded-2xl border border-border/70 bg-card/60 px-4 py-2.5 text-xs leading-relaxed text-muted-foreground">
        <Info className="mt-0.5 size-3.5 shrink-0" aria-hidden="true" />
        {t("department.demoRoleNote")}
      </p>

      {/* Selector de departamento */}
      <div
        role="group"
        aria-label={t("department.tabsLabel")}
        className="mt-6 grid gap-2.5 sm:grid-cols-3"
      >
        {hotel.departments.map((item) => {
          const isActive = item.key === activeDepartment;
          const itemPresentation = DEPARTMENT_PRESENTATION[item.key];
          const itemName = localize(item.name, locale);
          const counts = countsByDepartment[item.key] ?? {
            active: 0,
            completed: 0,
            pending: 0,
          };
          const activeLabel = t(
            counts.active === 1
              ? "department.activeCount_one"
              : "department.activeCount_other",
            { count: counts.active },
          );
          const completedLabel = t(
            counts.completed === 1
              ? "department.completedCount_one"
              : "department.completedCount_other",
            { count: counts.completed },
          );

          return (
            <button
              key={item.key}
              type="button"
              data-testid={`department-tab-${item.key}`}
              aria-pressed={isActive}
              aria-label={t("department.tabAria", {
                department: itemName,
                count: counts.pending,
              })}
              onClick={() => {
                setActiveDepartment(item.key);
                setErrorId(null);
              }}
              className={cn(
                "group flex items-center gap-3 rounded-[22px] border px-3.5 py-3 text-left outline-none transition-all duration-200 focus-visible:ring-2 focus-visible:ring-ring/35",
                isActive
                  ? cn(
                      "shadow-card",
                      itemPresentation.selectedCardClass,
                    )
                  : "border-border/80 bg-card/70 hover:-translate-y-0.5 hover:border-[#d2c8b7] hover:bg-card hover:shadow-soft",
              )}
            >
              <DepartmentIcon
                departmentKey={item.key}
                className="size-10 rounded-2xl"
              />
              <span className="min-w-0 flex-1">
                <span className="block truncate text-sm font-semibold text-foreground">
                  {itemName}
                </span>
                <span className="mt-0.5 block truncate text-[11px] text-muted-foreground">
                  {activeLabel} · {completedLabel}
                </span>
              </span>
              {counts.active > 0 ? (
                <span
                  className={cn(
                    "flex h-6 min-w-6 shrink-0 items-center justify-center rounded-full px-1.5 text-[11px] font-bold tabular-nums",
                    isActive
                      ? cn("bg-card/80", itemPresentation.textClass)
                      : "bg-secondary text-foreground/70",
                  )}
                >
                  {counts.active}
                </span>
              ) : null}
            </button>
          );
        })}
      </div>

      {/* Resumen del departamento activo */}
      <p className="sr-only" aria-live="polite">
        {departmentName} ·{" "}
        {t(
          activeCount === 1
            ? "department.activeCount_one"
            : "department.activeCount_other",
          { count: activeCount },
        )}
        {" · "}
        {t(
          completedCount === 1
            ? "department.completedCount_one"
            : "department.completedCount_other",
          { count: completedCount },
        )}
      </p>

      {/* Tablero */}
      <div
        role="group"
        aria-label={t("department.boardLabel", { department: departmentName })}
        className="mt-6 grid items-start gap-4 md:grid-cols-2 xl:grid-cols-4"
      >
        {COLUMNS.map((status) => {
          const columnRequests = byStatus[status];
          const tone = STATUS_PRESENTATION[status];
          const columnTitleId = `department-column-${activeDepartment}-${status}`;

          return (
            <section
              key={status}
              data-testid={`department-column-${status}`}
              aria-labelledby={columnTitleId}
              className="flex min-w-0 flex-col rounded-[28px] border border-border/70 bg-card/45 p-2.5"
            >
              <header className="px-2 pb-2 pt-1.5">
                <div className="flex items-center justify-between gap-2">
                  <h2
                    id={columnTitleId}
                    className="flex min-w-0 items-center gap-2 text-sm font-semibold text-foreground"
                  >
                    <span
                      aria-hidden="true"
                      className={cn("size-2 shrink-0 rounded-full", tone.dotClass)}
                    />
                    <span className="truncate">
                      {t(getColumnLabelKey(status))}
                    </span>
                  </h2>
                  <span
                    className={cn(
                      "inline-flex h-6 min-w-6 shrink-0 items-center justify-center rounded-full px-1.5 text-[11px] font-bold tabular-nums",
                      tone.softClass,
                      tone.textClass,
                    )}
                  >
                    {columnRequests.length}
                  </span>
                </div>
                <p className="mt-0.5 pl-4 text-[11px] text-muted-foreground">
                  {t(getColumnHintKey(status))}
                </p>
              </header>

              <div className="flex flex-col gap-2.5">
                <AnimatePresence initial={false} mode="popLayout">
                  {columnRequests.map((request) => (
                    <RequestCard
                      key={request.id}
                      request={request}
                      isUpdating={updatingIds.has(request.id)}
                      hasError={errorId === request.id}
                      onAdvance={() => void handleAdvance(request)}
                    />
                  ))}
                </AnimatePresence>

                {columnRequests.length === 0 ? (
                  <div className="flex flex-col items-center gap-1.5 rounded-[22px] border border-dashed border-border/80 px-3 py-7 text-center">
                    <span className="flex size-9 items-center justify-center rounded-full bg-secondary/80 text-muted-foreground">
                      {status === "completed" ? (
                        <CheckCircle2 className="size-4" aria-hidden="true" />
                      ) : (
                        <Inbox className="size-4" aria-hidden="true" />
                      )}
                    </span>
                    <p className="text-xs font-semibold text-foreground/80">
                      {t("department.emptyColumn")}
                    </p>
                    <p className="text-[11px] leading-relaxed text-muted-foreground">
                      {t("department.emptyColumnHint")}
                    </p>
                  </div>
                ) : null}
              </div>
            </section>
          );
        })}
      </div>
    </div>
  );
}

interface RequestCardProps {
  request: ServiceRequest;
  isUpdating: boolean;
  hasError: boolean;
  onAdvance: () => void;
}

function RequestCard({
  request,
  isUpdating,
  hasError,
  onAdvance,
}: RequestCardProps) {
  const { t, locale } = useI18n();
  const department = request.departmentKey;
  const nextStatus = getNextStatus(request.status);
  const nextActionKey = getNextActionLabelKey(request.status, department);
  const actionLabel = nextActionKey ? t(nextActionKey) : null;
  const isCompleted = request.status === "completed";
  const isUrgent = request.priority === "urgent";

  return (
    <motion.article
      layout
      initial={{ opacity: 0, y: 8, scale: 0.98 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      exit={{ opacity: 0, scale: 0.96 }}
      transition={{ duration: 0.22, ease: "easeOut" }}
      data-testid={`request-card-${request.code}`}
      data-request-code={request.code}
      className={cn(
        "relative rounded-[22px] border bg-card p-3.5 shadow-soft",
        isUrgent && !isCompleted
          ? "border-[var(--priority-urgent)]/35"
          : "border-border/80",
        isCompleted && "bg-card/70 shadow-none",
      )}
    >
      {isUrgent && !isCompleted ? (
        <span
          aria-hidden="true"
          className="absolute inset-y-4 left-0 w-[3px] rounded-r-full bg-[var(--priority-urgent)]"
        />
      ) : null}

      <div className="flex items-start justify-between gap-2">
        <div className="min-w-0">
          <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-muted-foreground">
            {t("common.room")}
          </p>
          <p className="font-display text-[26px] font-medium leading-none tracking-[-0.02em] text-foreground">
            {request.roomNumber}
          </p>
        </div>
        <div className="flex flex-col items-end gap-1.5">
          <span className="rounded-full bg-secondary/80 px-2.5 py-0.5 text-[11px] font-semibold tracking-[0.04em] text-foreground/70">
            {request.code}
          </span>
          <RelativeTime
            iso={request.updatedAt}
            className="text-[11px] text-muted-foreground"
          />
        </div>
      </div>

      <div className="mt-2.5 flex flex-wrap items-center gap-1.5">
        <StatusBadge
          status={request.status}
          departmentKey={department}
          size="sm"
        />
        {request.priority !== "normal" ? (
          <PriorityBadge priority={request.priority} />
        ) : null}
      </div>

      <ul
        aria-label={t("department.itemsLabel")}
        className="mt-3 flex flex-col gap-1 border-t border-border/60 pt-3"
      >
        {request.items.map((item) => (
          <li
            key={item.id}
            className="flex items-baseline justify-between gap-3 text-[13px] leading-snug"
          >
            <span className="min-w-0 text-foreground/85">
              {localize(item.name, locale)}
            </span>
            <span className="shrink-0 rounded-md bg-secondary px-1.5 py-0.5 text-[11px] font-bold tabular-nums text-foreground/75">
              ×{item.quantity}
            </span>
          </li>
        ))}
      </ul>

      {request.note ? (
        <div className="mt-3 rounded-xl bg-background/80 px-3 py-2">
          <p className="flex items-center gap-1.5 text-[10px] font-semibold uppercase tracking-[0.12em] text-muted-foreground">
            <MessageSquareText className="size-3" aria-hidden="true" />
            {t("department.noteLabel")}
          </p>
          <p className="mt-1 text-xs italic leading-relaxed text-foreground/80">
            “{request.note}”
          </p>
        </div>
      ) : null}

      {hasError ? (
        <p
          role="alert"
          className="mt-3 flex items-start gap-1.5 rounded-xl bg-[var(--priority-urgent-soft)] px-2.5 py-2 text-[11px] font-medium leading-relaxed text-[var(--priority-urgent)]"
        >
          <AlertCircle className="mt-0.5 size-3.5 shrink-0" aria-hidden="true" />
          {t("status.updateError")}
        </p>
      ) : null}

      {nextStatus && actionLabel ? (
        <Button
          type="button"
          size="sm"
          variant={isUrgent ? "default" : "secondary"}
          data-testid={`advance-${request.code}`}
          aria-label={t("department.advanceAria", {
            action: actionLabel,
            code: request.code,
            room: request.roomNumber,
          })}
          onClick={onAdvance}
          disabled={isUpdating}
          className={cn(
            "mt-3.5 w-full justify-between pl-4 pr-3",
            isUrgent &&
              "bg-[var(--priority-urgent)] hover:bg-[#9c3528]",
          )}
        >
          <span className="truncate">
            {isUpdating ? t("status.updating") : actionLabel}
          </span>
          {isUpdating ? (
            <LoaderCircle
              className="size-4 animate-spin"
              aria-hidden="true"
            />
          ) : (
            <ArrowRight className="size-4" aria-hidden="true" />
          )}
        </Button>
      ) : null}
    </motion.article>
  );
}
