import type { RequestPriority, RequestStatus } from "@/modules/service-requests/types";

export interface TonePresentation {
  softClass: string;
  textClass: string;
  dotClass: string;
  barClass: string;
}

export const STATUS_PRESENTATION: Record<RequestStatus, TonePresentation> = {
  pending: {
    softClass: "bg-[var(--status-pending-soft)]",
    textClass: "text-[var(--status-pending)]",
    dotClass: "bg-[var(--status-pending)]",
    barClass: "bg-[var(--status-pending)]",
  },
  preparing: {
    softClass: "bg-[var(--status-preparing-soft)]",
    textClass: "text-[var(--status-preparing)]",
    dotClass: "bg-[var(--status-preparing)]",
    barClass: "bg-[var(--status-preparing)]",
  },
  on_the_way: {
    softClass: "bg-[var(--status-on-the-way-soft)]",
    textClass: "text-[var(--status-on-the-way)]",
    dotClass: "bg-[var(--status-on-the-way)]",
    barClass: "bg-[var(--status-on-the-way)]",
  },
  completed: {
    softClass: "bg-[var(--status-completed-soft)]",
    textClass: "text-[var(--status-completed)]",
    dotClass: "bg-[var(--status-completed)]",
    barClass: "bg-[var(--status-completed)]",
  },
};

export const PRIORITY_PRESENTATION: Record<RequestPriority, TonePresentation> = {
  low: {
    softClass: "bg-[var(--priority-low-soft)]",
    textClass: "text-[var(--priority-low)]",
    dotClass: "bg-[var(--priority-low)]",
    barClass: "bg-[var(--priority-low)]",
  },
  normal: {
    softClass: "bg-[var(--priority-normal-soft)]",
    textClass: "text-[var(--priority-normal)]",
    dotClass: "bg-[var(--priority-normal)]",
    barClass: "bg-[var(--priority-normal)]",
  },
  high: {
    softClass: "bg-[var(--priority-high-soft)]",
    textClass: "text-[var(--priority-high)]",
    dotClass: "bg-[var(--priority-high)]",
    barClass: "bg-[var(--priority-high)]",
  },
  urgent: {
    softClass: "bg-[var(--priority-urgent-soft)]",
    textClass: "text-[var(--priority-urgent)]",
    dotClass: "bg-[var(--priority-urgent)]",
    barClass: "bg-[var(--priority-urgent)]",
  },
};
