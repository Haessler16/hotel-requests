import type { HotelSnapshot } from "@/modules/hotel/types";
import { demoArticles } from "./data/articles";
import { demoCatalogs } from "./data/catalogs";
import { demoDepartments } from "./data/departments";
import { demoOrganization } from "./data/organization";
import { demoProperty } from "./data/properties";
import { DEMO_ROOM_ID, demoRooms } from "./data/rooms";
import { DEMO_GUEST_ID, demoUsers } from "./data/users";

/** Datos de referencia estáticos de la propiedad de demostración. */
export const demoHotel: HotelSnapshot = {
  organization: demoOrganization,
  property: demoProperty,
  rooms: demoRooms,
  departments: demoDepartments,
  catalogs: demoCatalogs,
  articles: demoArticles,
  users: demoUsers,
  demoRoomId: DEMO_ROOM_ID,
  demoGuestId: DEMO_GUEST_ID,
};
