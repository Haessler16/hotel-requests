import type {
  RequestFilters,
  RequestPriority,
  RequestStatus,
  ServiceRequest,
} from "./types";

/** Flujo lineal de estados que el prototipo permite recorrer. */
export const REQUEST_STATUS_FLOW: readonly RequestStatus[] = [
  "pending",
  "preparing",
  "on_the_way",
  "completed",
] as const;

export function getNextStatus(status: RequestStatus): RequestStatus | null {
  const index = REQUEST_STATUS_FLOW.indexOf(status);
  if (index < 0 || index === REQUEST_STATUS_FLOW.length - 1) return null;
  return REQUEST_STATUS_FLOW[index + 1] ?? null;
}

const PRIORITY_WEIGHT: Record<RequestPriority, number> = {
  urgent: 0,
  high: 1,
  normal: 2,
  low: 3,
};

/**
 * Filtra y ordena solicitudes: primero las más recientes; a igual antigüedad,
 * las de mayor prioridad. No muta el array recibido.
 */
export function selectRequests(
  requests: readonly ServiceRequest[],
  filters: RequestFilters = {},
): ServiceRequest[] {
  return requests
    .filter((request) => {
      if (
        filters.departmentKey &&
        request.departmentKey !== filters.departmentKey
      ) {
        return false;
      }
      if (filters.roomId && request.roomId !== filters.roomId) return false;
      if (filters.status && request.status !== filters.status) return false;
      return true;
    })
    .sort((a, b) => {
      const byDate =
        new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime();
      if (byDate !== 0) return byDate;
      return PRIORITY_WEIGHT[a.priority] - PRIORITY_WEIGHT[b.priority];
    });
}
