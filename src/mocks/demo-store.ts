import { RepositoryError } from "@/lib/repositories/errors";
import { createServiceRequestSchema } from "@/lib/validations/service-request";
import { resolveEffectiveCatalog } from "@/modules/catalogs/resolve-catalog";
import { isDepartmentKey } from "@/modules/departments/types";
import type { HotelSnapshot } from "@/modules/hotel/types";
import {
  buildNewRequestNotification,
  buildStatusChangeNotification,
} from "@/modules/notifications/factory";
import {
  NOTIFICATION_TYPES,
  type AppNotification,
} from "@/modules/notifications/types";
import { getNextStatus } from "@/modules/service-requests/status";
import {
  REQUEST_STATUSES,
  type CreateServiceRequestInput,
  type RequestStatus,
  type ServiceRequest,
} from "@/modules/service-requests/types";
import { createSeedData } from "./seed";

/**
 * Clave de localStorage donde vive la sesión de demostración.
 * Es almacenamiento local del navegador, NO persistencia real: se puede
 * borrar en cualquier momento y no sustituye a Supabase ni a RLS.
 */
export const DEMO_STORAGE_KEY = "hotel-requests:demo:v1";
const STORAGE_VERSION = 1;

export interface DemoStoreState {
  requests: ServiceRequest[];
  notifications: AppNotification[];
}

interface PersistedDemoState extends DemoStoreState {
  version: typeof STORAGE_VERSION;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null;
}

function isPersistedRequest(value: unknown): value is ServiceRequest {
  return (
    isRecord(value) &&
    typeof value.id === "string" &&
    typeof value.code === "string" &&
    typeof value.roomId === "string" &&
    typeof value.roomNumber === "string" &&
    isDepartmentKey(value.departmentKey) &&
    typeof value.status === "string" &&
    (REQUEST_STATUSES as readonly string[]).includes(value.status) &&
    typeof value.priority === "string" &&
    Array.isArray(value.items) &&
    typeof value.createdAt === "string" &&
    typeof value.updatedAt === "string"
  );
}

function isPersistedNotification(value: unknown): value is AppNotification {
  return (
    isRecord(value) &&
    typeof value.id === "string" &&
    typeof value.type === "string" &&
    (NOTIFICATION_TYPES as readonly string[]).includes(value.type) &&
    Array.isArray(value.audience) &&
    isRecord(value.payload) &&
    typeof value.createdAt === "string"
  );
}

function isPersistedState(value: unknown): value is PersistedDemoState {
  return (
    isRecord(value) &&
    value.version === STORAGE_VERSION &&
    Array.isArray(value.requests) &&
    value.requests.every(isPersistedRequest) &&
    Array.isArray(value.notifications) &&
    value.notifications.every(isPersistedNotification)
  );
}

function computeSequence(requests: readonly ServiceRequest[]): number {
  let highest = 0;
  for (const request of requests) {
    const match = /^SR-(\d+)$/.exec(request.code);
    if (!match) continue;
    const value = Number(match[1]);
    if (Number.isFinite(value) && value > highest) highest = value;
  }
  return highest;
}

function createId(): string {
  if (typeof crypto !== "undefined" && "randomUUID" in crypto) {
    return crypto.randomUUID();
  }
  return `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
}

/**
 * Store local de la demo. Contiene las reglas de negocio simuladas
 * (creación de solicitudes, transición de estados y notificaciones) y
 * persiste el estado en localStorage para que sobreviva a recargas.
 */
export class DemoStore {
  private readonly hotel: HotelSnapshot;
  private readonly serverSnapshot: DemoStoreState;
  private state: DemoStoreState;
  private sequence: number;
  private readonly listeners = new Set<() => void>();

  constructor(hotel: HotelSnapshot, now: number = Date.now()) {
    this.hotel = hotel;
    const seed = createSeedData(hotel, now);
    this.serverSnapshot = seed;
    const persisted = this.readPersisted();
    this.state = persisted ?? seed;
    this.sequence = computeSequence(this.state.requests);
  }

  readonly subscribe = (listener: () => void): (() => void) => {
    this.listeners.add(listener);
    return () => {
      this.listeners.delete(listener);
    };
  };

  readonly getRequests = (): readonly ServiceRequest[] => this.state.requests;

  readonly getNotifications = (): readonly AppNotification[] =>
    this.state.notifications;

  /** Snapshot estable del estado inicial, usado por React durante la hidratación. */
  readonly getServerRequests = (): readonly ServiceRequest[] =>
    this.serverSnapshot.requests;

  readonly getServerNotifications = (): readonly AppNotification[] =>
    this.serverSnapshot.notifications;

  async create(input: CreateServiceRequestInput): Promise<ServiceRequest> {
    const parsed = createServiceRequestSchema.safeParse(input);
    if (!parsed.success) {
      throw new RepositoryError("INVALID_INPUT", parsed.error.message);
    }
    const data = parsed.data;

    const room = this.hotel.rooms.find((item) => item.id === data.roomId);
    if (!room) throw new RepositoryError("ROOM_NOT_FOUND");

    const user = this.hotel.users.find((item) => item.id === data.createdBy);
    if (!user) throw new RepositoryError("USER_NOT_FOUND");

    const department = this.hotel.departments.find(
      (item) => item.key === data.departmentKey && item.isActive,
    );
    const departmentEnabled =
      this.hotel.property.settings.enabledDepartments.includes(
        data.departmentKey,
      );
    if (!department || !departmentEnabled) {
      throw new RepositoryError("DEPARTMENT_NOT_AVAILABLE");
    }

    const catalog = resolveEffectiveCatalog({
      catalogs: this.hotel.catalogs,
      articles: this.hotel.articles,
      organizationId: this.hotel.organization.id,
      propertyId: this.hotel.property.id,
      departmentKey: data.departmentKey,
      inheritFromOrganization:
        this.hotel.property.settings.inheritCatalogsFromOrganization,
    });

    // Agrupa líneas repetidas por artículo y valida cantidades.
    const quantityByArticle = new Map<string, number>();
    for (const line of data.items) {
      const article = catalog.articles.find(
        (item) => item.key === line.articleKey && item.isActive,
      );
      if (!article) throw new RepositoryError("ARTICLE_NOT_FOUND");
      const nextQuantity = (quantityByArticle.get(article.key) ?? 0) + line.quantity;
      if (nextQuantity > 20) throw new RepositoryError("INVALID_INPUT");
      quantityByArticle.set(article.key, nextQuantity);
    }

    const requestId = `req-${createId()}`;
    const now = new Date().toISOString();
    const nextSequence = this.sequence + 1;
    const code = `SR-${nextSequence}`;

    const items = [...quantityByArticle.entries()].map(
      ([articleKey, quantity], index) => {
        const article = catalog.articles.find((item) => item.key === articleKey);
        if (!article) throw new RepositoryError("ARTICLE_NOT_FOUND");
        return {
          id: `${requestId}-item-${index + 1}`,
          articleId: article.id,
          articleKey: article.key,
          name: article.name,
          quantity,
        };
      },
    );

    const note = data.note && data.note.length > 0 ? data.note : null;

    const request: ServiceRequest = {
      id: requestId,
      code,
      organizationId: this.hotel.organization.id,
      propertyId: this.hotel.property.id,
      roomId: room.id,
      roomNumber: room.number,
      departmentKey: data.departmentKey,
      status: "pending",
      priority: data.priority,
      items,
      note,
      createdBy: user.id,
      createdAt: now,
      updatedAt: now,
    };

    const notification = buildNewRequestNotification({
      id: `notif-${createId()}`,
      propertyId: this.hotel.property.id,
      request,
      createdAt: now,
    });

    this.sequence = nextSequence;
    this.commit({
      requests: [request, ...this.state.requests],
      notifications: [notification, ...this.state.notifications],
    });

    return request;
  }

  async updateStatus(
    requestId: string,
    nextStatus: RequestStatus,
  ): Promise<ServiceRequest> {
    const current = this.state.requests.find((item) => item.id === requestId);
    if (!current) throw new RepositoryError("REQUEST_NOT_FOUND");

    const expectedNext = getNextStatus(current.status);
    if (!expectedNext || expectedNext !== nextStatus) {
      throw new RepositoryError("INVALID_STATUS_TRANSITION");
    }

    const updated: ServiceRequest = {
      ...current,
      status: nextStatus,
      updatedAt: new Date().toISOString(),
    };

    const notification = buildStatusChangeNotification({
      id: `notif-${createId()}`,
      propertyId: this.hotel.property.id,
      request: updated,
      createdAt: updated.updatedAt,
    });

    this.commit({
      requests: this.state.requests.map((item) =>
        item.id === requestId ? updated : item,
      ),
      notifications: [notification, ...this.state.notifications],
    });

    return updated;
  }

  async markAsRead(notificationId: string): Promise<void> {
    const target = this.state.notifications.find(
      (item) => item.id === notificationId,
    );
    if (!target) throw new RepositoryError("NOTIFICATION_NOT_FOUND");
    if (target.readAt) return;

    const readAt = new Date().toISOString();
    this.commit({
      ...this.state,
      notifications: this.state.notifications.map((item) =>
        item.id === notificationId ? { ...item, readAt } : item,
      ),
    });
  }

  async markManyAsRead(notificationIds: readonly string[]): Promise<void> {
    const ids = new Set(notificationIds);
    if (ids.size === 0) return;
    const readAt = new Date().toISOString();
    let changed = false;

    const notifications = this.state.notifications.map((item) => {
      if (!ids.has(item.id) || item.readAt) return item;
      changed = true;
      return { ...item, readAt };
    });

    if (!changed) return;
    this.commit({ ...this.state, notifications });
  }

  async reset(): Promise<void> {
    const now = Date.now();
    const seed = createSeedData(this.hotel, now);
    this.state = seed;
    this.sequence = computeSequence(seed.requests);
    this.persist();
    this.emit();
  }

  private commit(nextState: DemoStoreState): void {
    this.state = nextState;
    this.persist();
    this.emit();
  }

  private emit(): void {
    for (const listener of this.listeners) listener();
  }

  private readPersisted(): DemoStoreState | null {
    if (typeof window === "undefined") return null;
    try {
      const raw = window.localStorage.getItem(DEMO_STORAGE_KEY);
      if (!raw) return null;
      const parsed: unknown = JSON.parse(raw);
      if (!isPersistedState(parsed)) return null;
      return { requests: parsed.requests, notifications: parsed.notifications };
    } catch {
      return null;
    }
  }

  private persist(): void {
    if (typeof window === "undefined") return;
    try {
      const payload: PersistedDemoState = {
        version: STORAGE_VERSION,
        requests: this.state.requests,
        notifications: this.state.notifications,
      };
      window.localStorage.setItem(DEMO_STORAGE_KEY, JSON.stringify(payload));
    } catch {
      // Almacenamiento lleno o bloqueado: la demo sigue funcionando en memoria.
    }
  }
}
