"use client";

import { useMemo, useSyncExternalStore } from "react";

import { useRepositories } from "@/lib/repositories/provider";
import { selectRequests } from "./status";
import type {
  RequestFilters,
  RequestStatus,
  ServiceRequest,
} from "./types";

/**
 * Lee las solicitudes del repositorio activo y las mantiene sincronizadas.
 * Las pantallas nunca importan los arrays mock directamente.
 */
export function useServiceRequests(filters?: RequestFilters): ServiceRequest[] {
  const { requests: repository } = useRepositories();
  const snapshot = useSyncExternalStore(
    repository.subscribe,
    repository.getSnapshot,
    repository.getServerSnapshot,
  );

  const departmentKey = filters?.departmentKey;
  const roomId = filters?.roomId;
  const status = filters?.status;

  return useMemo(
    () => selectRequests(snapshot, { departmentKey, roomId, status }),
    [snapshot, departmentKey, roomId, status],
  );
}

export function useRequestStatusMutation() {
  const { requests: repository } = useRepositories();

  return useMemo(
    () =>
      (requestId: string, nextStatus: RequestStatus) =>
        repository.updateStatus(requestId, nextStatus),
    [repository],
  );
}
