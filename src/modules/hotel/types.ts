import type { Article, Catalog } from "@/modules/catalogs/types";
import type { Department } from "@/modules/departments/types";
import type { Organization } from "@/modules/organizations/types";
import type { Property } from "@/modules/properties/types";
import type { Room } from "@/modules/rooms/types";
import type { DemoUser } from "@/modules/staff/types";

/**
 * Datos de referencia de la propiedad activa en la demostración.
 * En Supabase se resolverán a partir del tenant/propiedad del usuario;
 * en el prototipo son estáticos y deterministas.
 */
export interface HotelSnapshot {
  organization: Organization;
  property: Property;
  rooms: readonly Room[];
  departments: readonly Department[];
  catalogs: readonly Catalog[];
  articles: readonly Article[];
  users: readonly DemoUser[];
  demoRoomId: string;
  demoGuestId: string;
}

/** Repositorio de solo lectura para los datos de referencia del hotel. */
export interface HotelRepository {
  subscribe(listener: () => void): () => void;
  getSnapshot(): HotelSnapshot;
}

/** Control exclusivo de la demo (restablecer datos mock). */
export interface DemoControlRepository {
  reset(): Promise<void>;
}
