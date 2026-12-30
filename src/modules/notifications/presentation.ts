import type { Department } from "@/modules/departments/types";
import { getStatusLabelKey } from "@/modules/service-requests/presentation";
import type { TranslateFn } from "@/lib/i18n/provider";
import { localize } from "@/lib/i18n/localize";
import type { Locale } from "@/lib/i18n/config";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import type { AppNotification, NotificationType } from "./types";

export interface NotificationCopy {
  typeLabel: string;
  title: string;
  body: string;
}

export function getNotificationTypeLabelKey(
  type: NotificationType,
): TranslationKey {
  switch (type) {
    case "new_request":
      return "notifications.type.new_request";
    case "status_change":
      return "notifications.type.status_change";
    case "general":
      return "notifications.type.general";
  }
}

function getDepartmentName(
  departments: readonly Department[],
  departmentKey: string,
  locale: Locale,
): string {
  const department = departments.find((item) => item.key === departmentKey);
  return department ? localize(department.name, locale) : departmentKey;
}

/**
 * Compone el texto visible de una notificación en el idioma activo a partir
 * de su carga semántica. No hay texto traducido almacenado en los datos.
 */
export function buildNotificationCopy(
  notification: AppNotification,
  departments: readonly Department[],
  locale: Locale,
  t: TranslateFn,
): NotificationCopy {
  const { payload } = notification;
  const typeLabel = t(getNotificationTypeLabelKey(notification.type));

  switch (payload.kind) {
    case "new_request": {
      const department = getDepartmentName(
        departments,
        payload.departmentKey,
        locale,
      );
      const itemsLabel = t(
        payload.itemCount === 1 ? "common.item_one" : "common.item_other",
        { count: payload.itemCount },
      );
      return {
        typeLabel,
        title: t("notifications.newRequest.title", {
          room: payload.roomNumber,
        }),
        body: t("notifications.newRequest.body", {
          department,
          items: itemsLabel,
        }),
      };
    }
    case "status_change": {
      const department = getDepartmentName(
        departments,
        payload.departmentKey,
        locale,
      );
      return {
        typeLabel,
        title: t("notifications.statusChange.title", {
          code: payload.requestCode,
        }),
        body: t("notifications.statusChange.body", {
          department,
          room: payload.roomNumber,
          status: t(getStatusLabelKey(payload.status, payload.departmentKey)),
        }),
      };
    }
    case "general": {
      const titleKey =
        `notifications.general.${payload.messageKey}.title` as TranslationKey;
      const bodyKey =
        `notifications.general.${payload.messageKey}.body` as TranslationKey;
      return {
        typeLabel,
        title: t(titleKey),
        body: t(bodyKey),
      };
    }
  }
}
