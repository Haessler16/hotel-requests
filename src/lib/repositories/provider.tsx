"use client";

import {
  createContext,
  useContext,
  type ReactNode,
} from "react";

import type { Repositories } from "./types";

const RepositoriesContext = createContext<Repositories | null>(null);

export function RepositoriesProvider({
  repositories,
  children,
}: {
  repositories: Repositories;
  children: ReactNode;
}) {
  return (
    <RepositoriesContext.Provider value={repositories}>
      {children}
    </RepositoriesContext.Provider>
  );
}

export function useRepositories(): Repositories {
  const context = useContext(RepositoriesContext);
  if (!context) {
    throw new Error("useRepositories debe usarse dentro de RepositoriesProvider");
  }
  return context;
}
