import type { Repositories } from "@/lib/repositories/types";
import type { HotelSnapshot } from "@/modules/hotel/types";
import { DemoStore } from "./demo-store";
import { demoHotel } from "./hotel";

/**
 * Implementación mock de todos los repositorios.
 *
 * - Los datos de referencia vienen de `demoHotel` (estáticos).
 * - Las solicitudes y notificaciones viven en `DemoStore`, que persiste en
 *   localStorage bajo `hotel-requests:demo:v1` solo como comodidad de demo.
 */
export function createDemoRepositories(
  hotel: HotelSnapshot = demoHotel,
  now: number = Date.now(),
): Repositories {
  const store = new DemoStore(hotel, now);

  return {
    hotel: {
      subscribe: () => () => {},
      getSnapshot: () => hotel,
    },
    requests: {
      subscribe: store.subscribe,
      getSnapshot: store.getRequests,
      getServerSnapshot: store.getServerRequests,
      create: (input) => store.create(input),
      updateStatus: (requestId, nextStatus) =>
        store.updateStatus(requestId, nextStatus),
    },
    notifications: {
      subscribe: store.subscribe,
      getSnapshot: store.getNotifications,
      getServerSnapshot: store.getServerNotifications,
      markAsRead: (notificationId) => store.markAsRead(notificationId),
      markManyAsRead: (notificationIds) => store.markManyAsRead(notificationIds),
    },
    demo: {
      reset: () => store.reset(),
    },
  };
}
