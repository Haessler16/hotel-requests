import type { DepartmentKey } from "@/modules/departments/types";
import type { RequestStatus } from "@/modules/service-requests/types";

export const NOTIFICATION_TYPES = [
  "new_request",
  "status_change",
  "general",
] as const;

export type NotificationType = (typeof NOTIFICATION_TYPES)[number];

export const GENERAL_NOTIFICATION_KEYS = [
  "pool_maintenance",
  "breakfast_hours",
  "demo_welcome",
] as const;

export type GeneralNotificationKey = (typeof GENERAL_NOTIFICATION_KEYS)[number];

/**
 * Destinatarios lógicos de una notificación. No representa permisos reales:
 * en producción la entrega se filtra por RLS/claims del usuario.
 */
export type NotificationAudience = "reception" | DepartmentKey;

export const ALL_STAFF_AUDIENCES: readonly NotificationAudience[] = [
  "reception",
  "housekeeping",
  "maintenance",
  "room_service",
] as const;

/**
 * Carga semántica de la notificación. El texto visible se compone en la UI a
 * partir de estas claves y del idioma activo (no se guarda texto traducido).
 */
export type NotificationPayload =
  | {
      kind: "new_request";
      requestCode: string;
      roomNumber: string;
      departmentKey: DepartmentKey;
      itemCount: number;
    }
  | {
      kind: "status_change";
      requestCode: string;
      roomNumber: string;
      departmentKey: DepartmentKey;
      status: RequestStatus;
    }
  | {
      kind: "general";
      messageKey: GeneralNotificationKey;
    };

export interface AppNotification {
  id: string;
  propertyId: string;
  type: NotificationType;
  audience: NotificationAudience[];
  payload: NotificationPayload;
  createdAt: string;
  readAt: string | null;
  requestId: string | null;
}

export type NotificationScope =
  | { kind: "reception" }
  | { kind: "department"; departmentKey: DepartmentKey };

export function isNotificationInScope(
  notification: AppNotification,
  scope: NotificationScope,
): boolean {
  const audienceKey: NotificationAudience =
    scope.kind === "reception" ? "reception" : scope.departmentKey;
  return notification.audience.includes(audienceKey);
}
