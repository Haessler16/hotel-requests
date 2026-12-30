import type { ServiceRequest } from "@/modules/service-requests/types";
import type { AppNotification, GeneralNotificationKey } from "./types";
import { ALL_STAFF_AUDIENCES } from "./types";

interface NewRequestNotificationParams {
  id: string;
  propertyId: string;
  request: Pick<
    ServiceRequest,
    "id" | "code" | "roomNumber" | "departmentKey" | "items"
  >;
  createdAt: string;
}

export function buildNewRequestNotification({
  id,
  propertyId,
  request,
  createdAt,
}: NewRequestNotificationParams): AppNotification {
  const itemCount = request.items.reduce(
    (total, item) => total + item.quantity,
    0,
  );

  return {
    id,
    propertyId,
    type: "new_request",
    audience: ["reception", request.departmentKey],
    payload: {
      kind: "new_request",
      requestCode: request.code,
      roomNumber: request.roomNumber,
      departmentKey: request.departmentKey,
      itemCount,
    },
    createdAt,
    readAt: null,
    requestId: request.id,
  };
}

interface StatusChangeNotificationParams {
  id: string;
  propertyId: string;
  request: Pick<
    ServiceRequest,
    "id" | "code" | "roomNumber" | "departmentKey" | "status"
  >;
  createdAt: string;
}

export function buildStatusChangeNotification({
  id,
  propertyId,
  request,
  createdAt,
}: StatusChangeNotificationParams): AppNotification {
  return {
    id,
    propertyId,
    type: "status_change",
    audience: ["reception", request.departmentKey],
    payload: {
      kind: "status_change",
      requestCode: request.code,
      roomNumber: request.roomNumber,
      departmentKey: request.departmentKey,
      status: request.status,
    },
    createdAt,
    readAt: null,
    requestId: request.id,
  };
}

interface GeneralNotificationParams {
  id: string;
  propertyId: string;
  messageKey: GeneralNotificationKey;
  createdAt: string;
  readAt?: string | null;
}

export function buildGeneralNotification({
  id,
  propertyId,
  messageKey,
  createdAt,
  readAt = null,
}: GeneralNotificationParams): AppNotification {
  return {
    id,
    propertyId,
    type: "general",
    audience: [...ALL_STAFF_AUDIENCES],
    payload: { kind: "general", messageKey },
    createdAt,
    readAt,
    requestId: null,
  };
}
