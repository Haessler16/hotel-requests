import type { DemoUser } from "@/modules/staff/types";

export const DEMO_GUEST_ID = "user-guest";

export const demoUsers: DemoUser[] = [
  {
    id: DEMO_GUEST_ID,
    name: "Alex Martins",
    role: "guest",
    propertyId: "prop-aurora-rio",
    departmentKey: null,
    initials: "AM",
  },
  {
    id: "user-reception",
    name: "Marina Alves",
    role: "reception",
    propertyId: "prop-aurora-rio",
    departmentKey: null,
    initials: "MA",
  },
  {
    id: "user-housekeeping",
    name: "Carla Souza",
    role: "housekeeping",
    propertyId: "prop-aurora-rio",
    departmentKey: "housekeeping",
    initials: "CS",
  },
  {
    id: "user-maintenance",
    name: "Tiago Lima",
    role: "maintenance",
    propertyId: "prop-aurora-rio",
    departmentKey: "maintenance",
    initials: "TL",
  },
  {
    id: "user-room-service",
    name: "Rafael Costa",
    role: "room_service",
    propertyId: "prop-aurora-rio",
    departmentKey: "room_service",
    initials: "RC",
  },
];
