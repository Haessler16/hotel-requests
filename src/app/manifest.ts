import type { MetadataRoute } from "next";

import { siteConfig } from "@/config/site";
import { dictionaries } from "@/lib/i18n/dictionaries";

/**
 * Manifest PWA básico (instalable). No registra service worker ni Web Push:
 * eso queda documentado como trabajo futuro en docs/notifications.
 */
export default function manifest(): MetadataRoute.Manifest {
  return {
    name: `${siteConfig.name} · ${siteConfig.brand}`,
    short_name: siteConfig.name,
    description: dictionaries["pt-BR"]["meta.description"],
    lang: "pt-BR",
    dir: "ltr",
    start_url: siteConfig.startUrl,
    scope: "/",
    display: "standalone",
    orientation: "portrait-primary",
    background_color: siteConfig.backgroundColor,
    theme_color: siteConfig.themeColor,
    categories: ["travel", "business", "productivity"],
    icons: [
      {
        src: "/icons/icon-192.png",
        sizes: "192x192",
        type: "image/png",
        purpose: "any",
      },
      {
        src: "/icons/icon-512.png",
        sizes: "512x512",
        type: "image/png",
        purpose: "any",
      },
      {
        src: "/icons/maskable-512.png",
        sizes: "512x512",
        type: "image/png",
        purpose: "maskable",
      },
    ],
  };
}
