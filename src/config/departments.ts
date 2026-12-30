import { ConciergeBell, Sparkles, Wrench, type LucideIcon } from "lucide-react";

import type { DepartmentKey } from "@/modules/departments/types";

export interface DepartmentPresentation {
  icon: LucideIcon;
  /** Fondo suave + tinta del departamento. */
  tileClass: string;
  textClass: string;
  softClass: string;
  barClass: string;
  dotClass: string;
  /** Borde con tinte del departamento para tarjetas seleccionadas. */
  selectedCardClass: string;
}

export const DEPARTMENT_PRESENTATION: Record<
  DepartmentKey,
  DepartmentPresentation
> = {
  housekeeping: {
    icon: Sparkles,
    tileClass:
      "bg-[var(--dept-housekeeping-soft)] text-[var(--dept-housekeeping-ink)]",
    textClass: "text-[var(--dept-housekeeping-ink)]",
    softClass: "bg-[var(--dept-housekeeping-soft)]",
    barClass: "bg-[var(--dept-housekeeping)]",
    dotClass: "bg-[var(--dept-housekeeping)]",
    selectedCardClass:
      "border-[var(--dept-housekeeping)] bg-[var(--dept-housekeeping-soft)]",
  },
  maintenance: {
    icon: Wrench,
    tileClass:
      "bg-[var(--dept-maintenance-soft)] text-[var(--dept-maintenance-ink)]",
    textClass: "text-[var(--dept-maintenance-ink)]",
    softClass: "bg-[var(--dept-maintenance-soft)]",
    barClass: "bg-[var(--dept-maintenance)]",
    dotClass: "bg-[var(--dept-maintenance)]",
    selectedCardClass:
      "border-[var(--dept-maintenance)] bg-[var(--dept-maintenance-soft)]",
  },
  room_service: {
    icon: ConciergeBell,
    tileClass:
      "bg-[var(--dept-room-service-soft)] text-[var(--dept-room-service-ink)]",
    textClass: "text-[var(--dept-room-service-ink)]",
    softClass: "bg-[var(--dept-room-service-soft)]",
    barClass: "bg-[var(--dept-room-service)]",
    dotClass: "bg-[var(--dept-room-service)]",
    selectedCardClass:
      "border-[var(--dept-room-service)] bg-[var(--dept-room-service-soft)]",
  },
};
