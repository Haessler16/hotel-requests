import { DEPARTMENT_KEYS } from "@/modules/departments/types";
import type { Property } from "@/modules/properties/types";

export const demoProperty: Property = {
  id: "prop-aurora-rio",
  organizationId: "org-grupo-aurora",
  name: "Aurora Boutique Hotel",
  slug: "aurora-boutique-hotel",
  city: "Rio de Janeiro",
  country: "BR",
  description: {
    "pt-BR":
      "Um refúgio boutique em Santa Teresa, com vista para a baía e cuidado próximo em cada detalhe da estadia.",
    es: "Un refugio boutique en Santa Teresa, con vista a la bahía y atención cercana en cada detalle de la estancia.",
    en: "A boutique retreat in Santa Teresa, overlooking the bay with attentive care in every detail of your stay.",
  },
  settings: {
    locale: "pt-BR",
    timezone: "America/Sao_Paulo",
    currency: "BRL",
    enabledDepartments: [...DEPARTMENT_KEYS],
    inheritCatalogsFromOrganization: true,
  },
};
