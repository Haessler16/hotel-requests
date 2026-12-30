"use client";

import { useMemo, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  BellRing,
  CheckCheck,
  Info,
  Megaphone,
  RefreshCw,
  type LucideIcon,
} from "lucide-react";

import { DateTimeText } from "@/components/shared/time-text";
import {
  Sheet,
  SheetContent,
  SheetDescription,
  SheetHeader,
  SheetTitle,
} from "@/components/ui/sheet";
import { localize } from "@/lib/i18n/localize";
import { useI18n } from "@/lib/i18n/provider";
import { useRepositories } from "@/lib/repositories/provider";
import { cn } from "@/lib/utils/cn";
import { useNotifications } from "@/modules/notifications/hooks";
import { buildNotificationCopy } from "@/modules/notifications/presentation";
import type {
  AppNotification,
  NotificationScope,
  NotificationType,
} from "@/modules/notifications/types";
import { useHotel } from "@/modules/hotel/hooks";

type NotificationFilter = "all" | "unread";

const TYPE_PRESENTATION: Record<
  NotificationType,
  { icon: LucideIcon; tileClass: string }
> = {
  new_request: {
    icon: BellRing,
    tileClass: "bg-[var(--status-pending-soft)] text-[var(--status-pending)]",
  },
  status_change: {
    icon: RefreshCw,
    tileClass: "bg-[var(--status-preparing-soft)] text-[var(--status-preparing)]",
  },
  general: {
    icon: Megaphone,
    tileClass: "bg-accent text-accent-foreground",
  },
};

interface NotificationCenterProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  scope: NotificationScope;
}

export function NotificationCenter({
  open,
  onOpenChange,
  scope,
}: NotificationCenterProps) {
  const { t, locale } = useI18n();
  const hotel = useHotel();
  const { notifications: repository } = useRepositories();
  const notifications = useNotifications(scope);
  const [filter, setFilter] = useState<NotificationFilter>("all");

  const unread = useMemo(
    () => notifications.filter((item) => item.readAt === null),
    [notifications],
  );
  const visible = filter === "unread" ? unread : notifications;

  const subtitle =
    scope.kind === "department"
      ? t("notifications.subtitleDepartment", {
          department: localize(
            hotel.departments.find((item) => item.key === scope.departmentKey)
              ?.name ?? { "pt-BR": scope.departmentKey, es: scope.departmentKey, en: scope.departmentKey },
            locale,
          ),
        })
      : t("notifications.subtitle");

  const unreadSummary =
    unread.length === 0
      ? t("notifications.unreadNone")
      : t(
          unread.length === 1
            ? "notifications.unread_one"
            : "notifications.unread_other",
          { count: unread.length },
        );

  const handleMarkAsRead = (notificationId: string) => {
    void repository.markAsRead(notificationId).catch(() => {
      // La UI se mantiene sincronizada por el snapshot; un fallo aquí no
      // debe romper la demostración.
    });
  };

  const handleMarkAllAsRead = () => {
    if (unread.length === 0) return;
    void repository.markManyAsRead(unread.map((item) => item.id)).catch(() => {});
  };

  return (
    <Sheet open={open} onOpenChange={onOpenChange}>
      <SheetContent closeLabel={t("notifications.closeLabel")}>
        <SheetHeader className="pb-3 pr-14">
          <div className="mb-1 flex items-center gap-2.5">
            <span className="flex size-10 items-center justify-center rounded-2xl bg-primary-soft text-primary">
              <BellRing className="size-5" aria-hidden="true" />
            </span>
            <span className="rounded-full bg-secondary px-2.5 py-1 text-[11px] font-semibold text-secondary-foreground">
              {unreadSummary}
            </span>
          </div>
          <SheetTitle>{t("notifications.title")}</SheetTitle>
          <SheetDescription>{subtitle}</SheetDescription>
        </SheetHeader>

        <div className="flex flex-wrap items-center justify-between gap-2 border-y border-border/70 bg-background/50 px-5 py-3 sm:px-7">
          <div
            role="group"
            aria-label={t("notifications.filterLabel")}
            className="inline-flex items-center gap-1 rounded-full border border-border/80 bg-card/80 p-1"
          >
            {(["all", "unread"] as const).map((option) => {
              const active = filter === option;
              return (
                <button
                  key={option}
                  type="button"
                  aria-pressed={active}
                  onClick={() => setFilter(option)}
                  className={cn(
                    "inline-flex h-8 items-center gap-1.5 rounded-full px-3 text-xs font-semibold outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring/35",
                    active
                      ? "bg-primary text-primary-foreground"
                      : "text-muted-foreground hover:text-foreground",
                  )}
                >
                  {t(
                    option === "all"
                      ? "notifications.filter.all"
                      : "notifications.filter.unread",
                  )}
                  {option === "unread" && unread.length > 0 ? (
                    <span
                      className={cn(
                        "rounded-full px-1.5 text-[10px] leading-4",
                        active
                          ? "bg-white/20 text-primary-foreground"
                          : "bg-secondary text-secondary-foreground",
                      )}
                    >
                      {unread.length}
                    </span>
                  ) : null}
                </button>
              );
            })}
          </div>

          <button
            type="button"
            onClick={handleMarkAllAsRead}
            disabled={unread.length === 0}
            className="inline-flex items-center gap-1.5 rounded-full px-1.5 py-1 text-xs font-semibold text-primary outline-none transition-opacity hover:underline focus-visible:ring-2 focus-visible:ring-ring/35 disabled:cursor-default disabled:text-muted-foreground disabled:no-underline disabled:opacity-60"
          >
            <CheckCheck className="size-3.5" aria-hidden="true" />
            {t("notifications.markAllRead")}
          </button>
        </div>

        <div className="scrollbar-subtle flex-1 overflow-y-auto px-5 py-4 sm:px-7">
          {visible.length === 0 ? (
            <div className="flex h-full min-h-56 flex-col items-center justify-center gap-2 rounded-3xl border border-dashed border-border bg-background/40 px-6 py-10 text-center">
              <span className="flex size-11 items-center justify-center rounded-full bg-secondary text-muted-foreground">
                <BellRing className="size-5" aria-hidden="true" />
              </span>
              <p className="mt-1 font-display text-lg font-medium text-foreground">
                {t(
                  filter === "unread"
                    ? "notifications.emptyUnreadTitle"
                    : "notifications.emptyTitle",
                )}
              </p>
              <p className="max-w-xs text-sm leading-relaxed text-muted-foreground">
                {t(
                  filter === "unread"
                    ? "notifications.emptyUnreadBody"
                    : "notifications.emptyBody",
                )}
              </p>
            </div>
          ) : (
            <ul className="flex flex-col gap-2.5">
              <AnimatePresence initial={false}>
                {visible.map((notification) => (
                  <motion.li
                    key={notification.id}
                    layout
                    initial={{ opacity: 0, y: 6 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, x: 14 }}
                    transition={{ duration: 0.18, ease: "easeOut" }}
                  >
                    <NotificationRow
                      notification={notification}
                      onMarkAsRead={handleMarkAsRead}
                    />
                  </motion.li>
                ))}
              </AnimatePresence>
            </ul>
          )}
        </div>

        <div className="flex items-start gap-2 border-t border-border/70 bg-background/50 px-5 py-3.5 text-[11px] leading-relaxed text-muted-foreground sm:px-7">
          <Info className="mt-0.5 size-3.5 shrink-0" aria-hidden="true" />
          <p>{t("common.demoModeDescription")}</p>
        </div>
      </SheetContent>
    </Sheet>
  );
}

function NotificationRow({
  notification,
  onMarkAsRead,
}: {
  notification: AppNotification;
  onMarkAsRead: (notificationId: string) => void;
}) {
  const { t, locale } = useI18n();
  const hotel = useHotel();
  const copy = buildNotificationCopy(
    notification,
    hotel.departments,
    locale,
    t,
  );
  const presentation = TYPE_PRESENTATION[notification.type];
  const Icon = presentation.icon;
  const isUnread = notification.readAt === null;

  const body = (
    <>
      <div className="flex items-start gap-3">
        <span
          className={cn(
            "flex size-9 shrink-0 items-center justify-center rounded-xl",
            presentation.tileClass,
          )}
        >
          <Icon className="size-4" aria-hidden="true" />
        </span>

        <div className="min-w-0 flex-1">
          <div className="flex items-start justify-between gap-3">
            <p
              className={cn(
                "text-[10px] font-bold uppercase tracking-[0.14em]",
                isUnread ? "text-[#a86a24]" : "text-muted-foreground",
              )}
            >
              {copy.typeLabel}
            </p>
            <DateTimeText
              iso={notification.createdAt}
              className="shrink-0 text-[11px] text-muted-foreground"
            />
          </div>

          <p
            className={cn(
              "mt-1 text-sm leading-snug",
              isUnread
                ? "font-semibold text-foreground"
                : "font-medium text-foreground/85",
            )}
          >
            {copy.title}
          </p>
          <p className="mt-1 text-xs leading-relaxed text-muted-foreground">
            {copy.body}
          </p>
        </div>

        {isUnread ? (
          <span
            aria-hidden="true"
            className="mt-1.5 size-2 shrink-0 rounded-full bg-[var(--terracotta)] ring-4 ring-[#f4e2d7]"
          />
        ) : null}
      </div>
      {isUnread ? (
        <span className="sr-only">{t("notifications.unreadDot")}</span>
      ) : null}
    </>
  );

  if (!isUnread) {
    return (
      <div
        data-notification-id={notification.id}
        data-read="true"
        className="rounded-2xl border border-border/70 bg-card/55 p-3.5"
      >
        {body}
      </div>
    );
  }

  return (
    <button
      type="button"
      data-notification-id={notification.id}
      data-read="false"
      onClick={() => onMarkAsRead(notification.id)}
      aria-label={t("notifications.markReadAria", { title: copy.title })}
      className="w-full rounded-2xl border border-[#e7cfae] bg-[#fffaf2] p-3.5 text-left shadow-soft outline-none transition-all duration-200 hover:border-[#d9b98c] hover:bg-[#fff6e8] focus-visible:ring-2 focus-visible:ring-ring/35"
    >
      {body}
    </button>
  );
}
