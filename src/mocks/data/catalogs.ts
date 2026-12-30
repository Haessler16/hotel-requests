import type { Catalog } from "@/modules/catalogs/types";

const ORGANIZATION_ID = "org-grupo-aurora";
const PROPERTY_ID = "prop-aurora-rio";

export const demoCatalogs: Catalog[] = [
  {
    id: "cat-org-housekeeping",
    organizationId: ORGANIZATION_ID,
    propertyId: null,
    departmentKey: "housekeeping",
    source: "organization",
    name: {
      "pt-BR": "Catálogo de Governança",
      es: "Catálogo de Gobernanza",
      en: "Housekeeping catalog",
    },
    articleIds: [
      "art-org-extra-towels",
      "art-org-amenities-kit",
      "art-org-bed-linen",
      "art-org-room-cleaning",
      "art-org-extra-pillows",
    ],
    isActive: true,
  },
  {
    id: "cat-org-maintenance",
    organizationId: ORGANIZATION_ID,
    propertyId: null,
    departmentKey: "maintenance",
    source: "organization",
    name: {
      "pt-BR": "Catálogo de Manutenção",
      es: "Catálogo de Mantenimiento",
      en: "Maintenance catalog",
    },
    articleIds: [
      "art-org-air-conditioning",
      "art-org-leaking-faucet",
      "art-org-light-bulb",
      "art-org-tv-signal",
      "art-org-door-lock",
    ],
    isActive: true,
  },
  {
    id: "cat-org-room-service",
    organizationId: ORGANIZATION_ID,
    propertyId: null,
    departmentKey: "room_service",
    source: "organization",
    name: {
      "pt-BR": "Catálogo de Serviço de Quarto",
      es: "Catálogo de Servicio a la Habitación",
      en: "Room Service catalog",
    },
    articleIds: [
      "art-org-fruit-platter",
      "art-org-natural-sandwich",
      "art-org-orange-juice",
      "art-org-tea-cookies",
      "art-org-sparkling-water",
    ],
    isActive: true,
  },
  {
    id: "cat-prop-housekeeping",
    organizationId: ORGANIZATION_ID,
    propertyId: PROPERTY_ID,
    departmentKey: "housekeeping",
    source: "property",
    name: {
      "pt-BR": "Extras Aurora",
      es: "Extras Aurora",
      en: "Aurora extras",
    },
    // Personalización de la propiedad: sobrescribe `amenities_kit` (misma key)
    // y suma `bathrobe` como artículo propio.
    articleIds: ["art-prop-amenities-kit", "art-prop-bathrobe"],
    isActive: true,
  },
];
