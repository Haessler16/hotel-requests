"use client";

import { useMemo, useState } from "react";
import {
  CheckCircle2,
  CircleAlert,
  ClipboardList,
  Hourglass,
  ListFilter,
  SearchX,
  X,
  type LucideIcon,
} from "lucide-react";

import { DepartmentIcon } from "@/components/shared/department-icon";
import { PriorityBadge } from "@/components/shared/priority-badge";
import { StatusBadge } from "@/components/shared/status-badge";
import { RelativeTime } from "@/components/shared/time-text";
import { UserChip } from "@/components/shared/user-chip";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { DEPARTMENT_PRESENTATION } from "@/config/departments";
import { STATUS_PRESENTATION } from "@/config/status";
import { formatList } from "@/lib/i18n/format";
import { localize } from "@/lib/i18n/localize";
import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";
import { isDepartmentKey, type DepartmentKey } from "@/modules/departments/types";
import { useHotel } from "@/modules/hotel/hooks";
import { useServiceRequests } from "@/modules/service-requests/hooks";
import { getStatusLabelKey } from "@/modules/service-requests/presentation";
import {
  REQUEST_STATUSES,
  type RequestStatus,
  type ServiceRequest,
} from "@/modules/service-requests/types";

const ALL = "all" as const;

type DepartmentFilter = DepartmentKey | typeof ALL;
type StatusFilter = RequestStatus | typeof ALL;

const isRequestStatus = (value: string): value is RequestStatus =>
  (REQUEST_STATUSES as readonly string[]).includes(value);

const STAT_ICONS: Record<"total" | "pending" | "urgent" | "completed", LucideIcon> = {
  total: ClipboardList,
  pending: Hourglass,
  urgent: CircleAlert,
  completed: CheckCircle2,
};

export function ReceptionDashboard() {
  const { t, locale } = useI18n();
  const hotel = useHotel();
  const requests = useServiceRequests();

  const [departmentFilter, setDepartmentFilter] =
    useState<DepartmentFilter>(ALL);
  const [roomFilter, setRoomFilter] = useState<string>(ALL);
  const [statusFilter, setStatusFilter] = useState<StatusFilter>(ALL);

  const receptionUser = hotel.users.find((user) => user.role === "reception");

  const stats = useMemo(() => {
    let pending = 0;
    let urgent = 0;
    let completed = 0;
    for (const request of requests) {
      if (request.status === "pending") pending += 1;
      if (request.status === "completed") completed += 1;
      if (request.priority === "urgent" && request.status !== "completed") {
        urgent += 1;
      }
    }
    return { total: requests.length, pending, urgent, completed };
  }, [requests]);

  const distribution = useMemo(() => {
    const orderedDepartments = [...hotel.departments].sort(
      (a, b) => a.sortOrder - b.sortOrder,
    );
    return orderedDepartments.map((department) => {
      const counts: Record<RequestStatus, number> = {
        pending: 0,
        preparing: 0,
        on_the_way: 0,
        completed: 0,
      };
      for (const request of requests) {
        if (request.departmentKey === department.key) {
          counts[request.status] += 1;
        }
      }
      const total = REQUEST_STATUSES.reduce(
        (sum, status) => sum + counts[status],
        0,
      );
      return { department, counts, total, completed: counts.completed };
    });
  }, [hotel.departments, requests]);

  const hasActiveFilters =
    departmentFilter !== ALL || roomFilter !== ALL || statusFilter !== ALL;

  const filteredRequests = useMemo(() => {
    return requests.filter((request) => {
      if (
        departmentFilter !== ALL &&
        request.departmentKey !== departmentFilter
      ) {
        return false;
      }
      if (roomFilter !== ALL && request.roomId !== roomFilter) return false;
      if (statusFilter !== ALL && request.status !== statusFilter) return false;
      return true;
    });
  }, [requests, departmentFilter, roomFilter, statusFilter]);

  const clearFilters = () => {
    setDepartmentFilter(ALL);
    setRoomFilter(ALL);
    setStatusFilter(ALL);
  };

  const statCards: ReadonlyArray<{
    key: "total" | "pending" | "urgent" | "completed";
    label: string;
    hint: string;
    value: number;
    tileClass: string;
  }> = [
    {
      key: "total",
      label: t("reception.stats.total"),
      hint: t("reception.stats.totalHint"),
      value: stats.total,
      tileClass: "bg-primary-soft text-primary",
    },
    {
      key: "pending",
      label: t("reception.stats.pending"),
      hint: t("reception.stats.pendingHint"),
      value: stats.pending,
      tileClass: "bg-[var(--status-pending-soft)] text-[var(--status-pending)]",
    },
    {
      key: "urgent",
      label: t("reception.stats.urgent"),
      hint: t("reception.stats.urgentHint"),
      value: stats.urgent,
      tileClass: "bg-[var(--priority-urgent-soft)] text-[var(--priority-urgent)]",
    },
    {
      key: "completed",
      label: t("reception.stats.completed"),
      hint: t("reception.stats.completedHint"),
      value: stats.completed,
      tileClass: "bg-[var(--status-completed-soft)] text-[var(--status-completed)]",
    },
  ];

  return (
    <div className="mx-auto w-full max-w-7xl px-4 pb-20 pt-6 sm:px-6 sm:pt-8 lg:px-8">
      {/* Encabezado */}
      <header className="flex flex-col gap-5 lg:flex-row lg:items-end lg:justify-between">
        <div className="max-w-2xl">
          <p className="inline-flex items-center gap-2 rounded-full bg-accent px-3 py-1 text-[11px] font-semibold uppercase tracking-[0.16em] text-accent-foreground">
            <span
              aria-hidden="true"
              className="size-1.5 rounded-full bg-[var(--terracotta)]"
            />
            {t("reception.eyebrow")}
          </p>
          <h1 className="mt-3 font-display text-[34px] font-medium leading-[1.04] tracking-[-0.02em] text-foreground sm:text-[42px]">
            {t("reception.title")}
          </h1>
          <p className="mt-2 max-w-xl text-sm leading-relaxed text-muted-foreground sm:text-[15px]">
            {t("reception.subtitle")}
          </p>
        </div>

        {receptionUser ? (
          <UserChip
            user={receptionUser}
            caption={t("reception.onDuty")}
            className="self-start lg:self-auto"
          />
        ) : null}
      </header>

      {/* Indicadores */}
      <dl
        aria-label={t("reception.statsLabel")}
        className="mt-6 grid grid-cols-2 gap-3 xl:grid-cols-4"
      >
        {statCards.map((card) => {
          const Icon = STAT_ICONS[card.key];
          return (
            <div
              key={card.key}
              data-testid={`stat-${card.key}`}
              className="flex flex-col rounded-[26px] border border-border/80 bg-card p-4 shadow-soft sm:p-5"
            >
              <div className="flex items-center justify-between gap-2">
                <dt className="text-[11px] font-semibold uppercase tracking-[0.12em] text-muted-foreground">
                  {card.label}
                </dt>
                <span
                  aria-hidden="true"
                  className={cn(
                    "flex size-8 shrink-0 items-center justify-center rounded-xl",
                    card.tileClass,
                  )}
                >
                  <Icon className="size-4" />
                </span>
              </div>
              <dd className="mt-2 flex flex-col">
                <span className="font-display text-[34px] font-medium leading-none tracking-[-0.02em] text-foreground tabular-nums">
                  {card.value}
                </span>
                <span className="mt-1.5 text-xs text-muted-foreground">
                  {card.hint}
                </span>
              </dd>
            </div>
          );
        })}
      </dl>

      {/* Distribución por departamento */}
      <section
        aria-labelledby="reception-by-department-title"
        className="mt-5 rounded-[30px] border border-border/80 bg-card p-5 shadow-card sm:p-6"
      >
        <div className="flex flex-col gap-3 lg:flex-row lg:items-start lg:justify-between">
          <div>
            <h2
              id="reception-by-department-title"
              className="font-display text-[22px] font-medium tracking-[-0.01em] text-foreground"
            >
              {t("reception.byDepartment.title")}
            </h2>
            <p className="mt-0.5 text-xs leading-relaxed text-muted-foreground sm:text-[13px]">
              {t("reception.byDepartment.subtitle")}
            </p>
          </div>

          <ul
            aria-label={t("reception.legendLabel")}
            className="flex flex-wrap items-center gap-x-4 gap-y-1.5"
          >
            {REQUEST_STATUSES.map((status) => (
              <li
                key={status}
                className="inline-flex items-center gap-1.5 text-[11px] font-medium text-muted-foreground"
              >
                <span
                  aria-hidden="true"
                  className={cn(
                    "size-2 rounded-full",
                    STATUS_PRESENTATION[status].dotClass,
                  )}
                />
                {t(getStatusLabelKey(status))}
              </li>
            ))}
          </ul>
        </div>

        <div className="mt-4 grid gap-3 md:grid-cols-3">
          {distribution.map(({ department, counts, total, completed }) => {
            const name = localize(department.name, locale);
            const presentation = DEPARTMENT_PRESENTATION[department.key];
            const active = total - completed;
            const activeLabel = t(
              active === 1
                ? "department.activeCount_one"
                : "department.activeCount_other",
              { count: active },
            );
            const completedLabel = t(
              completed === 1
                ? "department.completedCount_one"
                : "department.completedCount_other",
              { count: completed },
            );

            return (
              <div
                key={department.key}
                data-testid={`distribution-${department.key}`}
                className="rounded-[22px] border border-border/60 bg-background/50 p-4"
              >
                <div className="flex items-center gap-2.5">
                  <DepartmentIcon
                    departmentKey={department.key}
                    className="size-9 rounded-xl"
                    iconClassName="size-4"
                  />
                  <p className="min-w-0 flex-1 truncate text-sm font-semibold text-foreground">
                    {name}
                  </p>
                  <p
                    className={cn(
                      "font-display text-[24px] font-medium leading-none tabular-nums",
                      presentation.textClass,
                    )}
                  >
                    {total}
                  </p>
                </div>

                <div
                  role="img"
                  aria-label={t("reception.byDepartment.rowAria", {
                    department: name,
                    total,
                    completed,
                  })}
                  className="mt-3.5 flex h-2.5 w-full gap-[3px] overflow-hidden rounded-full bg-secondary/90"
                >
                  {total > 0
                    ? REQUEST_STATUSES.map((status) => {
                        const count = counts[status];
                        if (count === 0) return null;
                        return (
                          <span
                            key={status}
                            data-status={status}
                            className={cn(
                              "h-full rounded-full transition-[width] duration-500 ease-out",
                              STATUS_PRESENTATION[status].barClass,
                            )}
                            style={{ width: `${(count / total) * 100}%` }}
                          />
                        );
                      })
                    : null}
                </div>

                <div className="mt-2.5 flex items-center justify-between gap-2 text-[11px] text-muted-foreground">
                  <span className="tabular-nums">{activeLabel}</span>
                  <span className="tabular-nums">{completedLabel}</span>
                </div>
              </div>
            );
          })}
        </div>
      </section>

      {/* Lista general con filtros */}
      <section
        aria-labelledby="reception-list-title"
        className="mt-5 rounded-[30px] border border-border/80 bg-card p-5 shadow-card sm:p-6"
      >
        <div className="flex flex-col gap-1">
          <h2
            id="reception-list-title"
            className="font-display text-[22px] font-medium tracking-[-0.01em] text-foreground"
          >
            {t("reception.list.title")}
          </h2>
          <p className="text-xs leading-relaxed text-muted-foreground sm:text-[13px]">
            {t("reception.list.subtitle")}
          </p>
        </div>

        {/* Filtros */}
        <div
          role="group"
          aria-label={t("reception.filters.label")}
          className="mt-4 grid gap-3 sm:grid-cols-3"
        >
          <div className="flex flex-col gap-1.5">
            <Label
              htmlFor="reception-filter-department"
              className="pl-1 text-[11px] font-semibold uppercase tracking-[0.12em] text-muted-foreground"
            >
              {t("reception.filters.department")}
            </Label>
            <Select
              value={departmentFilter}
              onValueChange={(value) => {
                setDepartmentFilter(
                  value === ALL || isDepartmentKey(value) ? value : ALL,
                );
              }}
            >
              <SelectTrigger
                id="reception-filter-department"
                data-testid="filter-department"
              >
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value={ALL}>
                  {t("reception.filters.allDepartments")}
                </SelectItem>
                {hotel.departments.map((department) => (
                  <SelectItem key={department.key} value={department.key}>
                    {localize(department.name, locale)}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>

          <div className="flex flex-col gap-1.5">
            <Label
              htmlFor="reception-filter-room"
              className="pl-1 text-[11px] font-semibold uppercase tracking-[0.12em] text-muted-foreground"
            >
              {t("reception.filters.room")}
            </Label>
            <Select value={roomFilter} onValueChange={setRoomFilter}>
              <SelectTrigger
                id="reception-filter-room"
                data-testid="filter-room"
              >
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value={ALL}>
                  {t("reception.filters.allRooms")}
                </SelectItem>
                {hotel.rooms
                  .slice()
                  .sort((a, b) => a.number.localeCompare(b.number, "en", { numeric: true }))
                  .map((room) => (
                    <SelectItem key={room.id} value={room.id}>
                      {t("common.roomNumber", { number: room.number })}
                    </SelectItem>
                  ))}
              </SelectContent>
            </Select>
          </div>

          <div className="flex flex-col gap-1.5">
            <Label
              htmlFor="reception-filter-status"
              className="pl-1 text-[11px] font-semibold uppercase tracking-[0.12em] text-muted-foreground"
            >
              {t("reception.filters.status")}
            </Label>
            <Select
              value={statusFilter}
              onValueChange={(value) => {
                setStatusFilter(
                  value === ALL || isRequestStatus(value) ? value : ALL,
                );
              }}
            >
              <SelectTrigger
                id="reception-filter-status"
                data-testid="filter-status"
              >
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                <SelectItem value={ALL}>
                  {t("reception.filters.allStatuses")}
                </SelectItem>
                {REQUEST_STATUSES.map((status) => (
                  <SelectItem key={status} value={status}>
                    {t(getStatusLabelKey(status))}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>
        </div>

        <div className="mt-4 flex flex-wrap items-center justify-between gap-2">
          <p
            aria-live="polite"
            data-testid="reception-results-count"
            className="text-xs font-medium text-muted-foreground tabular-nums"
          >
            {t("reception.filters.results", {
              shown: filteredRequests.length,
              total: requests.length,
            })}
          </p>
          {hasActiveFilters ? (
            <Button
              type="button"
              variant="ghost"
              size="sm"
              data-testid="reception-clear-filters"
              onClick={clearFilters}
              className="h-8 gap-1.5 px-3 text-xs text-muted-foreground hover:text-foreground"
            >
              <X className="size-3.5" aria-hidden="true" />
              {t("reception.filters.clear")}
            </Button>
          ) : null}
        </div>

        {/* Tabla / lista */}
        {filteredRequests.length === 0 ? (
          <div className="mt-3 flex flex-col items-center gap-2 rounded-[24px] border border-dashed border-border bg-background/40 px-6 py-12 text-center">
            <span className="flex size-12 items-center justify-center rounded-full bg-secondary text-muted-foreground">
              <SearchX className="size-5" aria-hidden="true" />
            </span>
            <p className="mt-1 font-display text-xl font-medium text-foreground">
              {t("reception.emptyTitle")}
            </p>
            <p className="max-w-xs text-sm leading-relaxed text-muted-foreground">
              {t("reception.emptyBody")}
            </p>
            {hasActiveFilters ? (
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={clearFilters}
                className="mt-2"
              >
                <ListFilter className="size-3.5" aria-hidden="true" />
                {t("reception.filters.clear")}
              </Button>
            ) : null}
          </div>
        ) : (
          <div className="mt-3">
            <div
              aria-hidden="true"
              className="hidden gap-x-3 px-3 pb-2 text-[10px] font-semibold uppercase tracking-[0.14em] text-muted-foreground lg:grid lg:grid-cols-[48px_minmax(0,1fr)_164px_104px_132px_116px]"
            >
              <span />
              <span>{t("reception.table.request")}</span>
              <span>{t("reception.table.department")}</span>
              <span>{t("reception.table.priority")}</span>
              <span>{t("reception.table.status")}</span>
              <span>{t("reception.table.time")}</span>
            </div>

            <ul
              aria-label={t("reception.listLabel")}
              className="flex flex-col gap-2.5 lg:gap-0 lg:divide-y lg:divide-border/60 lg:border-t lg:border-border/60"
            >
              {filteredRequests.map((request) => (
                <ReceptionRequestRow
                  key={request.id}
                  request={request}
                />
              ))}
            </ul>
          </div>
        )}
      </section>
    </div>
  );
}

function ReceptionRequestRow({ request }: { request: ServiceRequest }) {
  const { t, locale } = useI18n();

  const hotel = useHotel();
  const department = request.departmentKey;
  const departmentRecord = hotel.departments.find(
    (item) => item.key === department,
  );
  const departmentName = departmentRecord
    ? localize(departmentRecord.name, locale)
    : t(`department.${department}.name`);
  const shownItems = request.items.slice(0, 2);
  const remainingQuantity = request.items
    .slice(2)
    .reduce((sum, item) => sum + item.quantity, 0);
  const itemsSummary = formatList(
    shownItems.map(
      (item) =>
        `${localize(item.name, locale)} (${t("guest.unitQuantity", { quantity: item.quantity })})`,
    ),
    locale,
  );
  const isUrgentActive =
    request.priority === "urgent" && request.status !== "completed";

  return (
    <li
      data-testid={`reception-row-${request.code}`}
      data-request-code={request.code}
      className={cn(
        "grid grid-cols-[48px_minmax(0,1fr)] items-start gap-x-3 gap-y-3 rounded-[22px] border border-border/70 p-3.5 lg:grid-cols-[48px_minmax(0,1fr)_164px_104px_132px_116px] lg:items-center lg:rounded-none lg:border-0 lg:px-3 lg:py-4",
        isUrgentActive ? "bg-[var(--priority-urgent-soft)]/35" : "bg-background/40 lg:bg-transparent",
      )}
    >
      <span
        role="img"
        aria-label={t("common.roomNumber", { number: request.roomNumber })}
        className="flex size-12 items-center justify-center rounded-2xl bg-secondary/85 font-display text-[17px] font-semibold leading-none text-foreground"
      >
        {request.roomNumber}
      </span>

      <div className="min-w-0">
        <div className="flex flex-wrap items-center gap-x-2 gap-y-0.5">
          <span className="text-[13px] font-semibold tracking-[0.03em] text-foreground">
            {request.code}
          </span>
          <span aria-hidden="true" className="text-muted-foreground/50">
            ·
          </span>
          <RelativeTime
            iso={request.createdAt}
            className="text-[11px] text-muted-foreground lg:hidden"
          />
        </div>
        <p className="mt-1 text-[13px] leading-snug text-foreground/80">
          {itemsSummary}
          {remainingQuantity > 0 ? (
            <span className="ml-1.5 inline-flex items-center rounded-full bg-secondary px-1.5 py-0.5 align-middle text-[10px] font-semibold text-foreground/70">
              {t(
                remainingQuantity === 1
                  ? "reception.moreItems_one"
                  : "reception.moreItems_other",
                { count: remainingQuantity },
              )}
            </span>
          ) : null}
        </p>
        {request.note ? (
          <p className="mt-1 line-clamp-1 text-xs italic leading-relaxed text-muted-foreground">
            “{request.note}”
          </p>
        ) : null}
      </div>

      <div className="col-start-2 flex flex-wrap items-center gap-1.5 lg:contents">
        <div className="flex min-w-0 items-center gap-2 lg:w-auto">
          <DepartmentIcon
            departmentKey={department}
            className="size-8 rounded-xl"
            iconClassName="size-3.5"
          />
          <span className="truncate text-[13px] font-medium text-foreground/85">
            {departmentName}
          </span>
        </div>

        <div className="flex items-center lg:w-auto">
          <PriorityBadge priority={request.priority} />
        </div>

        <div className="flex items-center lg:w-auto">
          <StatusBadge
            status={request.status}
            departmentKey={department}
            size="sm"
          />
        </div>
      </div>

      <div className="hidden lg:block">
        <RelativeTime
          iso={request.createdAt}
          className="text-xs text-muted-foreground"
        />
      </div>
    </li>
  );
}
