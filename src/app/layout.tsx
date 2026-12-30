import { Suspense } from "react";
import type { Metadata, Viewport } from "next";
import { Fraunces, Manrope } from "next/font/google";

import { AppProviders } from "@/components/shared/app-providers";
import { siteConfig } from "@/config/site";
import { dictionaries } from "@/lib/i18n/dictionaries";

import "./globals.css";

const manrope = Manrope({
  subsets: ["latin"],
  variable: "--font-manrope",
  display: "swap",
});

const fraunces = Fraunces({
  subsets: ["latin"],
  variable: "--font-fraunces",
  display: "swap",
});

const defaultDictionary = dictionaries["pt-BR"];

export const metadata: Metadata = {
  title: {
    default: defaultDictionary["meta.title"],
    template: "%s · Hotel Requests",
  },
  description: defaultDictionary["meta.description"],
  applicationName: siteConfig.name,
  manifest: "/manifest.webmanifest",
  appleWebApp: {
    capable: true,
    title: siteConfig.name,
    statusBarStyle: "default",
  },
  icons: {
    icon: [
      { url: "/icons/icon-192.png", sizes: "192x192", type: "image/png" },
      { url: "/icons/icon-512.png", sizes: "512x512", type: "image/png" },
    ],
    apple: [
      { url: "/icons/apple-touch-icon.png", sizes: "180x180", type: "image/png" },
    ],
  },
  formatDetection: {
    telephone: false,
  },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  maximumScale: 5,
  themeColor: siteConfig.themeColor,
  colorScheme: "light",
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html
      lang="pt-BR"
      data-scroll-behavior="smooth"
      className={`${manrope.variable} ${fraunces.variable}`}
    >
      <body className="min-h-dvh bg-background font-sans text-foreground antialiased">
        {/*
          El prototipo usa la hora del navegador para sembrar los datos mock y
          los tiempos relativos. Con Cache Components, el contenido que lee la
          hora actual se renderiza dentro de un límite Suspense para que el
          HTML base se prerenderice y el estado de la demo se resuelva en cada
          petición, sin congelar fechas en el build.
        */}
        <Suspense fallback={<div className="min-h-dvh bg-aurora-wash" />}>
          <AppProviders>{children}</AppProviders>
        </Suspense>
      </body>
    </html>
  );
}
