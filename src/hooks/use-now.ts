"use client";

import { useEffect, useState } from "react";

/**
 * Reloj reactivo para tiempos relativos ("hace 6 min"). Se actualiza cada
 * minuto mientras el componente está montado.
 */
export function useNow(intervalMs: number = 60_000): number {
  const [now, setNow] = useState<number>(() => Date.now());

  useEffect(() => {
    const interval = window.setInterval(() => setNow(Date.now()), intervalMs);
    return () => window.clearInterval(interval);
  }, [intervalMs]);

  return now;
}
