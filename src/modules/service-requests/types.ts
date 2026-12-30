import type { DepartmentKey } from "@/modules/departments/types";
import type { LocalizedText } from "@/types/common";

export const REQUEST_STATUSES = [
  "pending",
  "preparing",
  "on_the_way",
  "completed",
] as const;

export type RequestStatus = (typeof REQUEST_STATUSES)[number];

export const REQUEST_PRIORITIES = ["low", "normal", "high", "urgent"] as const;

export type RequestPriority = (typeof REQUEST_PRIORITIES)[number];

/** Línea de una solicitud. Guarda una instantánea del nombre del artículo. */
export interface RequestItem {
  id: string;
  articleId: string;
  articleKey: string;
  name: LocalizedText;
  quantity: number;
}

export interface ServiceRequest {
  id: string;
  code: string;
  organizationId: string;
  propertyId: string;
  roomId: string;
  roomNumber: string;
  departmentKey: DepartmentKey;
  status: RequestStatus;
  priority: RequestPriority;
  items: RequestItem[];
  note: string | null;
  createdBy: string;
  createdAt: string;
  updatedAt: string;
}

export interface CreateServiceRequestInput {
  roomId: string;
  departmentKey: DepartmentKey;
  priority: RequestPriority;
  items: Array<{ articleKey: string; quantity: number }>;
  note?: string;
  createdBy: string;
}

export interface RequestFilters {
  departmentKey?: DepartmentKey;
  roomId?: string;
  status?: RequestStatus;
}
