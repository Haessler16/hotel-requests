"use client";

import { useMemo, useSyncExternalStore } from "react";

import { useRepositories } from "@/lib/repositories/provider";
import { isNotificationInScope, type AppNotification, type NotificationScope } from "./types";

function sortByNewest(notifications: readonly AppNotification[]): AppNotification[] {
  return [...notifications].sort(
    (a, b) => new Date(b.createdAt).getTime() - new Date(a.createdAt).getTime(),
  );
}

/** Notificaciones visibles para el ámbito indicado (recepción o un departamento). */
export function useNotifications(scope: NotificationScope): AppNotification[] {
  const { notifications: repository } = useRepositories();
  const snapshot = useSyncExternalStore(
    repository.subscribe,
    repository.getSnapshot,
    repository.getServerSnapshot,
  );

  const scopeKind = scope.kind;
  const departmentKey = scope.kind === "department" ? scope.departmentKey : undefined;

  return useMemo(() => {
    const normalizedScope: NotificationScope =
      scopeKind === "reception"
        ? { kind: "reception" }
        : { kind: "department", departmentKey: departmentKey! };
    return sortByNewest(snapshot.filter((item) => isNotificationInScope(item, normalizedScope)));
  }, [snapshot, scopeKind, departmentKey]);
}
