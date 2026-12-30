"use client";

import { useState } from "react";
import { MotionConfig } from "framer-motion";

import { LanguageProvider } from "@/lib/i18n/provider";
import { RepositoriesProvider } from "@/lib/repositories/provider";
import { createDemoRepositories } from "@/mocks/create-demo-repositories";

/**
 * Proveedores globales de la aplicación.
 *
 * Hoy inyecta los repositorios mock; para conectar Supabase en una ficha
 * futura bastará con reemplazar `createDemoRepositories()` por la fábrica
 * de repositorios reales, sin tocar las pantallas.
 */
export function AppProviders({ children }: { children: React.ReactNode }) {
  const [repositories] = useState(() => createDemoRepositories());

  return (
    <LanguageProvider>
      <RepositoriesProvider repositories={repositories}>
        <MotionConfig reducedMotion="user">{children}</MotionConfig>
      </RepositoriesProvider>
    </LanguageProvider>
  );
}
