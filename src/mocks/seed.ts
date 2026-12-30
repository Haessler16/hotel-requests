import { resolveEffectiveCatalog } from "@/modules/catalogs/resolve-catalog";
import type { DepartmentKey } from "@/modules/departments/types";
import type { HotelSnapshot } from "@/modules/hotel/types";
import {
  buildGeneralNotification,
  buildNewRequestNotification,
  buildStatusChangeNotification,
} from "@/modules/notifications/factory";
import type { AppNotification } from "@/modules/notifications/types";
import type {
  RequestItem,
  RequestPriority,
  RequestStatus,
  ServiceRequest,
} from "@/modules/service-requests/types";

export interface SeedData {
  requests: ServiceRequest[];
  notifications: AppNotification[];
}

interface SeedRequestSpec {
  id: string;
  code: string;
  roomId: string;
  departmentKey: DepartmentKey;
  status: RequestStatus;
  priority: RequestPriority;
  items: Array<{ articleKey: string; quantity: number }>;
  minutesAgo: number;
  updatedMinutesAgo?: number;
  note?: string;
}

const MINUTE = 60_000;

const SEED_REQUESTS: readonly SeedRequestSpec[] = [
  {
    id: "req-seed-1041",
    code: "SR-1041",
    roomId: "room-304",
    departmentKey: "housekeeping",
    status: "completed",
    priority: "normal",
    items: [{ articleKey: "room_cleaning", quantity: 1 }],
    minutesAgo: 180,
    updatedMinutesAgo: 156,
  },
  {
    id: "req-seed-1042",
    code: "SR-1042",
    roomId: "room-108",
    departmentKey: "room_service",
    status: "completed",
    priority: "low",
    items: [{ articleKey: "tea_and_cookies", quantity: 1 }],
    minutesAgo: 125,
    updatedMinutesAgo: 107,
  },
  {
    id: "req-seed-1043",
    code: "SR-1043",
    roomId: "room-201",
    departmentKey: "maintenance",
    status: "completed",
    priority: "normal",
    items: [{ articleKey: "light_bulb", quantity: 1 }],
    minutesAgo: 85,
    updatedMinutesAgo: 70,
  },
  {
    id: "req-seed-1044",
    code: "SR-1044",
    roomId: "room-210",
    departmentKey: "housekeeping",
    status: "on_the_way",
    priority: "high",
    items: [
      { articleKey: "amenities_kit", quantity: 2 },
      { articleKey: "extra_pillows", quantity: 1 },
    ],
    minutesAgo: 52,
    updatedMinutesAgo: 32,
  },
  {
    id: "req-seed-1045",
    code: "SR-1045",
    roomId: "room-304",
    departmentKey: "room_service",
    status: "on_the_way",
    priority: "normal",
    items: [
      { articleKey: "fruit_platter", quantity: 1 },
      { articleKey: "sparkling_water", quantity: 2 },
    ],
    minutesAgo: 43,
    updatedMinutesAgo: 29,
    note: "Sem gelo, por favor.",
  },
  {
    id: "req-seed-1046",
    code: "SR-1046",
    roomId: "room-108",
    departmentKey: "maintenance",
    status: "preparing",
    priority: "normal",
    items: [{ articleKey: "leaking_faucet", quantity: 1 }],
    minutesAgo: 35,
    updatedMinutesAgo: 26,
  },
  {
    id: "req-seed-1047",
    code: "SR-1047",
    roomId: "room-305",
    departmentKey: "housekeeping",
    status: "preparing",
    priority: "high",
    items: [
      { articleKey: "bed_linen_change", quantity: 1 },
      { articleKey: "extra_towels", quantity: 1 },
    ],
    minutesAgo: 26,
    updatedMinutesAgo: 19,
  },
  {
    id: "req-seed-1048",
    code: "SR-1048",
    roomId: "room-210",
    departmentKey: "room_service",
    status: "preparing",
    priority: "high",
    items: [
      { articleKey: "natural_sandwich", quantity: 1 },
      { articleKey: "orange_juice", quantity: 1 },
    ],
    minutesAgo: 23,
    updatedMinutesAgo: 17,
    note: "Sem cebola, por favor.",
  },
  {
    id: "req-seed-1049",
    code: "SR-1049",
    roomId: "room-201",
    departmentKey: "room_service",
    status: "pending",
    priority: "normal",
    items: [
      { articleKey: "natural_sandwich", quantity: 1 },
      { articleKey: "orange_juice", quantity: 2 },
    ],
    minutesAgo: 18,
    updatedMinutesAgo: 18,
  },
  {
    id: "req-seed-1050",
    code: "SR-1050",
    roomId: "room-305",
    departmentKey: "maintenance",
    status: "on_the_way",
    priority: "urgent",
    items: [{ articleKey: "door_lock", quantity: 1 }],
    minutesAgo: 16,
    updatedMinutesAgo: 11,
    note: "A fechadura não reconhece o cartão.",
  },
  {
    id: "req-seed-1051",
    code: "SR-1051",
    roomId: "room-412",
    departmentKey: "maintenance",
    status: "pending",
    priority: "urgent",
    items: [{ articleKey: "air_conditioning", quantity: 1 }],
    minutesAgo: 12,
    updatedMinutesAgo: 12,
    note: "O quarto está muito quente e o ar não gela.",
  },
  {
    id: "req-seed-1052",
    code: "SR-1052",
    roomId: "room-304",
    departmentKey: "housekeeping",
    status: "pending",
    priority: "normal",
    items: [
      { articleKey: "extra_towels", quantity: 2 },
      { articleKey: "amenities_kit", quantity: 1 },
    ],
    minutesAgo: 6,
    updatedMinutesAgo: 6,
  },
];

function isoMinutesAgo(now: number, minutesAgo: number): string {
  return new Date(now - minutesAgo * MINUTE).toISOString();
}

function resolveSeedItems(
  hotel: HotelSnapshot,
  requestId: string,
  departmentKey: DepartmentKey,
  specs: SeedRequestSpec["items"],
): RequestItem[] {
  const catalog = resolveEffectiveCatalog({
    catalogs: hotel.catalogs,
    articles: hotel.articles,
    organizationId: hotel.organization.id,
    propertyId: hotel.property.id,
    departmentKey,
    inheritFromOrganization:
      hotel.property.settings.inheritCatalogsFromOrganization,
  });

  return specs.map((spec, index) => {
    const article = catalog.articles.find((item) => item.key === spec.articleKey);
    if (!article) {
      throw new Error(
        `Seed inválido: artículo "${spec.articleKey}" no existe en ${departmentKey}`,
      );
    }
    return {
      id: `${requestId}-item-${index + 1}`,
      articleId: article.id,
      articleKey: article.key,
      name: article.name,
      quantity: spec.quantity,
    };
  });
}

interface SeedNotificationSpec {
  id: string;
  requestId?: string;
  kind: "new_request" | "status_change" | "general";
  generalKey?: "pool_maintenance" | "breakfast_hours" | "demo_welcome";
  minutesAgo: number;
  readAfterMinutes?: number | null;
}

const SEED_NOTIFICATIONS: readonly SeedNotificationSpec[] = [
  { id: "notif-seed-01", requestId: "req-seed-1052", kind: "new_request", minutesAgo: 6, readAfterMinutes: null },
  { id: "notif-seed-02", requestId: "req-seed-1050", kind: "status_change", minutesAgo: 11, readAfterMinutes: null },
  { id: "notif-seed-03", requestId: "req-seed-1051", kind: "new_request", minutesAgo: 12, readAfterMinutes: null },
  { id: "notif-seed-04", requestId: "req-seed-1048", kind: "status_change", minutesAgo: 17, readAfterMinutes: null },
  { id: "notif-seed-05", requestId: "req-seed-1049", kind: "new_request", minutesAgo: 18, readAfterMinutes: 3 },
  { id: "notif-seed-06", requestId: "req-seed-1047", kind: "status_change", minutesAgo: 19, readAfterMinutes: 3 },
  { id: "notif-seed-07", requestId: "req-seed-1048", kind: "new_request", minutesAgo: 23, readAfterMinutes: 4 },
  { id: "notif-seed-08", requestId: "req-seed-1045", kind: "status_change", minutesAgo: 29, readAfterMinutes: 4 },
  { id: "notif-seed-09", requestId: "req-seed-1044", kind: "status_change", minutesAgo: 32, readAfterMinutes: 2 },
  {
    id: "notif-seed-10",
    kind: "general",
    generalKey: "demo_welcome",
    minutesAgo: 40,
    readAfterMinutes: 1,
  },
  {
    id: "notif-seed-11",
    kind: "general",
    generalKey: "breakfast_hours",
    minutesAgo: 120,
    readAfterMinutes: 10,
  },
  {
    id: "notif-seed-12",
    kind: "general",
    generalKey: "pool_maintenance",
    minutesAgo: 180,
    readAfterMinutes: 10,
  },
];

/**
 * Construye los datos iniciales de la demo relativos a `now` para que la
 * actividad reciente siempre se vea actual. Se regenera al restablecer.
 */
export function createSeedData(
  hotel: HotelSnapshot,
  now: number = Date.now(),
): SeedData {
  const roomsById = new Map(hotel.rooms.map((room) => [room.id, room]));

  const requests: ServiceRequest[] = SEED_REQUESTS.map((spec) => {
    const room = roomsById.get(spec.roomId);
    if (!room) {
      throw new Error(`Seed inválido: habitación "${spec.roomId}" no existe`);
    }
    const createdAt = isoMinutesAgo(now, spec.minutesAgo);
    const updatedAt = isoMinutesAgo(now, spec.updatedMinutesAgo ?? spec.minutesAgo);
    return {
      id: spec.id,
      code: spec.code,
      organizationId: hotel.organization.id,
      propertyId: hotel.property.id,
      roomId: room.id,
      roomNumber: room.number,
      departmentKey: spec.departmentKey,
      status: spec.status,
      priority: spec.priority,
      items: resolveSeedItems(hotel, spec.id, spec.departmentKey, spec.items),
      note: spec.note ?? null,
      createdBy: hotel.demoGuestId,
      createdAt,
      updatedAt,
    };
  });

  const requestsById = new Map(requests.map((request) => [request.id, request]));

  const notifications: AppNotification[] = SEED_NOTIFICATIONS.map((spec) => {
    const createdAt = isoMinutesAgo(now, spec.minutesAgo);
    const readAt =
      typeof spec.readAfterMinutes === "number"
        ? isoMinutesAgo(now, spec.minutesAgo - spec.readAfterMinutes)
        : null;

    if (spec.kind === "general" && spec.generalKey) {
      return buildGeneralNotification({
        id: spec.id,
        propertyId: hotel.property.id,
        messageKey: spec.generalKey,
        createdAt,
        readAt,
      });
    }

    const request = spec.requestId ? requestsById.get(spec.requestId) : undefined;
    if (!request) {
      throw new Error(`Seed inválido: solicitud "${spec.requestId}" no existe`);
    }

    const base =
      spec.kind === "new_request"
        ? buildNewRequestNotification({
            id: spec.id,
            propertyId: hotel.property.id,
            request,
            createdAt,
          })
        : buildStatusChangeNotification({
            id: spec.id,
            propertyId: hotel.property.id,
            request,
            createdAt,
          });

    return { ...base, readAt };
  });

  return { requests, notifications };
}
