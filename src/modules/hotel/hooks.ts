"use client";

import { useSyncExternalStore } from "react";

import { useRepositories } from "@/lib/repositories/provider";
import type { HotelSnapshot } from "./types";

/** Acceso reactivo a los datos de referencia del hotel de demostración. */
export function useHotel(): HotelSnapshot {
  const { hotel } = useRepositories();
  return useSyncExternalStore(
    hotel.subscribe,
    hotel.getSnapshot,
    hotel.getSnapshot,
  );
}
