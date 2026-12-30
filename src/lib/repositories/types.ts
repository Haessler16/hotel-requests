import type { DemoControlRepository, HotelRepository } from "@/modules/hotel/types";
import type { NotificationRepository } from "@/modules/notifications/repository";
import type { ServiceRequestRepository } from "@/modules/service-requests/repository";

/**
 * Conjunto de repositorios que consumen las pantallas. La demo inyecta la
 * implementación mock; una ficha futura podrá inyectar la de Supabase sin
 * tocar los componentes.
 */
export interface Repositories {
  hotel: HotelRepository;
  requests: ServiceRequestRepository;
  notifications: NotificationRepository;
  demo: DemoControlRepository;
}
