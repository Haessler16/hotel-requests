import type { DepartmentKey } from "@/modules/departments/types";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import type { RequestPriority, RequestStatus } from "./types";

/**
 * Claves de traducción asociadas a estados y prioridades. Mantener aquí la
 * correspondencia evita repetir condicionales en las pantallas.
 */
export function getStatusLabelKey(
  status: RequestStatus,
  departmentKey?: DepartmentKey,
): TranslationKey {
  switch (status) {
    case "pending":
      return "status.pending";
    case "preparing":
      return "status.preparing";
    case "on_the_way":
      return "status.on_the_way";
    case "completed":
      if (!departmentKey) return "status.completed";
      switch (departmentKey) {
        case "housekeeping":
          return "status.completed.housekeeping";
        case "maintenance":
          return "status.completed.maintenance";
        case "room_service":
          return "status.completed.room_service";
      }
  }
}

export function getColumnLabelKey(status: RequestStatus): TranslationKey {
  switch (status) {
    case "pending":
      return "status.column.pending";
    case "preparing":
      return "status.column.preparing";
    case "on_the_way":
      return "status.column.on_the_way";
    case "completed":
      return "status.column.completed";
  }
}

export function getColumnHintKey(status: RequestStatus): TranslationKey {
  switch (status) {
    case "pending":
      return "status.columnHint.pending";
    case "preparing":
      return "status.columnHint.preparing";
    case "on_the_way":
      return "status.columnHint.on_the_way";
    case "completed":
      return "status.columnHint.completed";
  }
}

export function getNextActionLabelKey(
  status: RequestStatus,
  departmentKey: DepartmentKey,
): TranslationKey | null {
  switch (status) {
    case "pending":
      return "status.next.pending";
    case "preparing":
      return "status.next.preparing";
    case "on_the_way":
      switch (departmentKey) {
        case "housekeeping":
          return "status.next.on_the_way.housekeeping";
        case "maintenance":
          return "status.next.on_the_way.maintenance";
        case "room_service":
          return "status.next.on_the_way.room_service";
      }
    case "completed":
      return null;
  }
}

export function getPriorityLabelKey(priority: RequestPriority): TranslationKey {
  switch (priority) {
    case "low":
      return "priority.low";
    case "normal":
      return "priority.normal";
    case "high":
      return "priority.high";
    case "urgent":
      return "priority.urgent";
  }
}

export function getGuestProgressLabelKey(status: RequestStatus): TranslationKey {
  switch (status) {
    case "pending":
      return "guest.progress.pending";
    case "preparing":
      return "guest.progress.preparing";
    case "on_the_way":
      return "guest.progress.on_the_way";
    case "completed":
      return "guest.progress.completed";
  }
}

/** Etiqueta de rol del usuario de demostración, tipada contra el diccionario. */
export function getRoleLabelKey(role: string): TranslationKey {
  const key = `role.${role}`;
  return key as TranslationKey;
}
