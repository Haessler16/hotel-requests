import type { Article } from "@/modules/catalogs/types";

export const demoArticles: Article[] = [
  // ── Governança (organização) ────────────────────────────────────────────
  {
    id: "art-org-extra-towels",
    key: "extra_towels",
    name: {
      "pt-BR": "Toalhas extras",
      es: "Toallas extra",
      en: "Extra towels",
    },
    description: {
      "pt-BR": "Toalhas de banho extras, macias e quentinhas.",
      es: "Toallas de baño extra, suaves y calentitas.",
      en: "Extra bath towels, soft and warm.",
    },
    isActive: true,
    sortOrder: 1,
  },
  {
    id: "art-org-amenities-kit",
    key: "amenities_kit",
    name: {
      "pt-BR": "Kit de amenities",
      es: "Kit de amenities",
      en: "Amenities kit",
    },
    description: {
      "pt-BR": "Sabonete, shampoo e condicionador para a sua estadia.",
      es: "Jabón, champú y acondicionador para tu estancia.",
      en: "Soap, shampoo and conditioner for your stay.",
    },
    isActive: true,
    sortOrder: 2,
  },
  {
    id: "art-org-bed-linen",
    key: "bed_linen_change",
    name: {
      "pt-BR": "Troca de roupa de cama",
      es: "Cambio de ropa de cama",
      en: "Bed linen change",
    },
    description: {
      "pt-BR": "Roupas de cama limpas e levemente perfumadas.",
      es: "Ropa de cama limpia y ligeramente perfumada.",
      en: "Fresh, lightly scented bed linen.",
    },
    isActive: true,
    sortOrder: 3,
  },
  {
    id: "art-org-room-cleaning",
    key: "room_cleaning",
    name: {
      "pt-BR": "Limpeza do quarto",
      es: "Limpieza de la habitación",
      en: "Room cleaning",
    },
    description: {
      "pt-BR": "Arrumação completa do quarto no horário que preferir.",
      es: "Limpieza completa de la habitación cuando mejor te venga.",
      en: "Full room tidying at a time that suits you.",
    },
    isActive: true,
    sortOrder: 4,
  },
  {
    id: "art-org-extra-pillows",
    key: "extra_pillows",
    name: {
      "pt-BR": "Travesseiros extras",
      es: "Almohadas extra",
      en: "Extra pillows",
    },
    description: {
      "pt-BR": "Travesseiros macios ou firmes, como você preferir.",
      es: "Almohadas suaves o firmes, como prefieras.",
      en: "Soft or firm pillows, just as you like them.",
    },
    isActive: true,
    sortOrder: 5,
  },

  // ── Governança (personalização da propriedade) ──────────────────────────
  {
    id: "art-prop-amenities-kit",
    key: "amenities_kit",
    name: {
      "pt-BR": "Kit de amenities Aurora",
      es: "Kit de amenities Aurora",
      en: "Aurora amenities kit",
    },
    description: {
      "pt-BR": "Sabonete, shampoo, condicionador e hidratante da linha Aurora.",
      es: "Jabón, champú, acondicionador e hidratante de la línea Aurora.",
      en: "Soap, shampoo, conditioner and body lotion from the Aurora line.",
    },
    isActive: true,
    sortOrder: 2,
  },
  {
    id: "art-prop-bathrobe",
    key: "bathrobe",
    name: {
      "pt-BR": "Roupão de banho",
      es: "Albornoz",
      en: "Bathrobe",
    },
    description: {
      "pt-BR": "Roupão felpudo de algodão, entregue embrulhado.",
      es: "Albornoz de algodón, entregado envuelto.",
      en: "Plush cotton bathrobe, delivered wrapped.",
    },
    isActive: true,
    sortOrder: 6,
  },

  // ── Manutenção ──────────────────────────────────────────────────────────
  {
    id: "art-org-air-conditioning",
    key: "air_conditioning",
    name: {
      "pt-BR": "Ar-condicionado com problema",
      es: "Aire acondicionado con problema",
      en: "Air conditioning issue",
    },
    description: {
      "pt-BR": "O ar não gela, faz barulho ou não liga.",
      es: "No enfría, hace ruido o no enciende.",
      en: "Not cooling, noisy or not turning on.",
    },
    isActive: true,
    sortOrder: 1,
  },
  {
    id: "art-org-leaking-faucet",
    key: "leaking_faucet",
    name: {
      "pt-BR": "Torneira vazando",
      es: "Grifo goteando",
      en: "Leaking faucet",
    },
    description: {
      "pt-BR": "Vazamento no banheiro ou na pia.",
      es: "Fuga en el baño o en el lavabo.",
      en: "Leak in the bathroom or sink.",
    },
    isActive: true,
    sortOrder: 2,
  },
  {
    id: "art-org-light-bulb",
    key: "light_bulb",
    name: {
      "pt-BR": "Lâmpada queimada",
      es: "Bombilla fundida",
      en: "Burnt-out bulb",
    },
    description: {
      "pt-BR": "Troca de lâmpada no quarto ou no banheiro.",
      es: "Cambio de bombilla en la habitación o el baño.",
      en: "Bulb replacement in the room or bathroom.",
    },
    isActive: true,
    sortOrder: 3,
  },
  {
    id: "art-org-tv-signal",
    key: "tv_signal",
    name: {
      "pt-BR": "TV sem sinal",
      es: "TV sin señal",
      en: "TV with no signal",
    },
    description: {
      "pt-BR": "Canais fora do ar ou controle sem resposta.",
      es: "Canales sin señal o mando sin respuesta.",
      en: "Channels unavailable or remote not responding.",
    },
    isActive: true,
    sortOrder: 4,
  },
  {
    id: "art-org-door-lock",
    key: "door_lock",
    name: {
      "pt-BR": "Fechadura eletrônica com falha",
      es: "Cerradura electrónica con fallo",
      en: "Electronic lock issue",
    },
    description: {
      "pt-BR": "O cartão não destranca a porta ou a trava não responde.",
      es: "La tarjeta no abre la puerta o el pestillo no responde.",
      en: "Key card won't unlock the door or the latch won't respond.",
    },
    isActive: true,
    sortOrder: 5,
  },

  // ── Serviço de Quarto ───────────────────────────────────────────────────
  {
    id: "art-org-fruit-platter",
    key: "fruit_platter",
    name: {
      "pt-BR": "Tábua de frutas",
      es: "Tabla de frutas",
      en: "Fruit platter",
    },
    description: {
      "pt-BR": "Frutas frescas da estação, cortadas na hora.",
      es: "Frutas frescas de temporada, cortadas al momento.",
      en: "Fresh seasonal fruit, sliced to order.",
    },
    isActive: true,
    sortOrder: 1,
  },
  {
    id: "art-org-natural-sandwich",
    key: "natural_sandwich",
    name: {
      "pt-BR": "Sanduíche natural",
      es: "Sándwich natural",
      en: "Natural sandwich",
    },
    description: {
      "pt-BR": "Pão integral, frango desfiado e salada fresca.",
      es: "Pan integral, pollo desmenuzado y ensalada fresca.",
      en: "Wholegrain bread, shredded chicken and fresh salad.",
    },
    isActive: true,
    sortOrder: 2,
  },
  {
    id: "art-org-orange-juice",
    key: "orange_juice",
    name: {
      "pt-BR": "Suco de laranja",
      es: "Zumo de naranja",
      en: "Orange juice",
    },
    description: {
      "pt-BR": "Suco natural espremido na hora.",
      es: "Zumo natural recién exprimido.",
      en: "Freshly squeezed orange juice.",
    },
    isActive: true,
    sortOrder: 3,
  },
  {
    id: "art-org-tea-cookies",
    key: "tea_and_cookies",
    name: {
      "pt-BR": "Chá e biscoitos",
      es: "Té y galletas",
      en: "Tea and cookies",
    },
    description: {
      "pt-BR": "Chá à escolha com biscoitos de manteiga.",
      es: "Té a elegir con galletas de mantequilla.",
      en: "Your choice of tea with butter cookies.",
    },
    isActive: true,
    sortOrder: 4,
  },
  {
    id: "art-org-sparkling-water",
    key: "sparkling_water",
    name: {
      "pt-BR": "Água com gás",
      es: "Agua con gas",
      en: "Sparkling water",
    },
    description: {
      "pt-BR": "Garrafa de água com gás bem gelada.",
      es: "Botella de agua con gas bien fría.",
      en: "Chilled bottle of sparkling water.",
    },
    isActive: true,
    sortOrder: 5,
  },
];
