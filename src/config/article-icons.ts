import {
  AirVent,
  Apple,
  Bath,
  Bed,
  BedSingle,
  Coffee,
  CupSoda,
  Droplets,
  GlassWater,
  Lightbulb,
  LockKeyhole,
  Package,
  Sandwich,
  Shirt,
  Sparkles,
  SprayCan,
  Tv,
  type LucideIcon,
} from "lucide-react";

/**
 * Iconografía de artículos de catálogo.
 *
 * Se indexa por la `key` estable del artículo (no por su `id`, nombre ni texto
 * traducido), de modo que las personalizaciones de una propiedad que
 * sobrescriben un artículo heredado conservan su icono. Los artículos
 * personalizados sin entrada reciben `Package` como respaldo.
 *
 * Nota: `BottleWater` no está exportado en la versión instalada de
 * `lucide-react` (1.96.0); `sparkling_water` usa `CupSoda` como equivalente.
 */
export const ARTICLE_ICONS = {
  // Governança
  extra_towels: Bath,
  amenities_kit: Sparkles,
  bed_linen_change: Bed,
  room_cleaning: SprayCan,
  extra_pillows: BedSingle,
  bathrobe: Shirt,
  // Manutenção
  air_conditioning: AirVent,
  leaking_faucet: Droplets,
  light_bulb: Lightbulb,
  tv_signal: Tv,
  door_lock: LockKeyhole,
  // Serviço de Quarto
  fruit_platter: Apple,
  natural_sandwich: Sandwich,
  orange_juice: GlassWater,
  tea_and_cookies: Coffee,
  sparkling_water: CupSoda,
} as const satisfies Record<string, LucideIcon>;

export type KnownArticleIconKey = keyof typeof ARTICLE_ICONS;

export const FALLBACK_ARTICLE_ICON: LucideIcon = Package;

/** Devuelve el icono del artículo o el respaldo genérico si la clave es nueva. */
export function getArticleIcon(articleKey: string): LucideIcon {
  return Object.prototype.hasOwnProperty.call(ARTICLE_ICONS, articleKey)
    ? ARTICLE_ICONS[articleKey as KnownArticleIconKey]
    : FALLBACK_ARTICLE_ICON;
}
