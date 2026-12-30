import type { AppNotification } from "./types";

/** Contrato de acceso al centro de notificaciones (sin Web Push ni Realtime). */
export interface NotificationRepository {
  subscribe(listener: () => void): () => void;
  getSnapshot(): readonly AppNotification[];
  /** Snapshot usado por React durante la hidratación (debe ser estable). */
  getServerSnapshot(): readonly AppNotification[];
  markAsRead(notificationId: string): Promise<void>;
  markManyAsRead(notificationIds: string[]): Promise<void>;
}
