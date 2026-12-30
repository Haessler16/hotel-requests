import type { Department } from "@/modules/departments/types";

const ORGANIZATION_ID = "org-grupo-aurora";
const PROPERTY_ID = "prop-aurora-rio";

export const demoDepartments: Department[] = [
  {
    key: "housekeeping",
    organizationId: ORGANIZATION_ID,
    propertyId: PROPERTY_ID,
    name: {
      "pt-BR": "Governança",
      es: "Gobernanza",
      en: "Housekeeping",
    },
    description: {
      "pt-BR": "Toalhas, roupa de cama, amenities e o cuidado com o seu quarto.",
      es: "Toallas, ropa de cama, amenities y el cuidado de tu habitación.",
      en: "Towels, bed linen, amenities and care for your room.",
    },
    isActive: true,
    sortOrder: 1,
  },
  {
    key: "maintenance",
    organizationId: ORGANIZATION_ID,
    propertyId: PROPERTY_ID,
    name: {
      "pt-BR": "Manutenção",
      es: "Mantenimiento",
      en: "Maintenance",
    },
    description: {
      "pt-BR": "Ar-condicionado, iluminação, torneiras e tudo o que precisa de reparo.",
      es: "Aire acondicionado, iluminación, grifos y todo lo que necesita reparación.",
      en: "Air conditioning, lighting, faucets and anything that needs fixing.",
    },
    isActive: true,
    sortOrder: 2,
  },
  {
    key: "room_service",
    organizationId: ORGANIZATION_ID,
    propertyId: PROPERTY_ID,
    name: {
      "pt-BR": "Serviço de Quarto",
      es: "Servicio a la Habitación",
      en: "Room Service",
    },
    description: {
      "pt-BR": "Lanches, bebidas e pequenos prazeres servidos no seu quarto.",
      es: "Snacks, bebidas y pequeños placeres servidos en tu habitación.",
      en: "Snacks, drinks and small treats served in your room.",
    },
    isActive: true,
    sortOrder: 3,
  },
];
