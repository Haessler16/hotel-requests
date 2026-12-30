"use client";

import {
  createContext,
  useContext,
  useMemo,
  useState,
  type ReactNode,
} from "react";

import type { DepartmentKey } from "@/modules/departments/types";

interface StaffDepartmentContextValue {
  activeDepartment: DepartmentKey;
  setActiveDepartment: (departmentKey: DepartmentKey) => void;
}

const StaffDepartmentContext = createContext<StaffDepartmentContextValue | null>(
  null,
);

/**
 * Departamento seleccionado en el panel departamental. Se comparte con la
 * barra de demo para que la campana de notificaciones muestre el ámbito
 * correcto. Es estado de UI del prototipo, no un control de permisos.
 */
export function StaffDepartmentProvider({ children }: { children: ReactNode }) {
  const [activeDepartment, setActiveDepartment] =
    useState<DepartmentKey>("housekeeping");

  const value = useMemo(
    () => ({ activeDepartment, setActiveDepartment }),
    [activeDepartment],
  );

  return (
    <StaffDepartmentContext.Provider value={value}>
      {children}
    </StaffDepartmentContext.Provider>
  );
}

export function useStaffDepartment(): StaffDepartmentContextValue {
  const context = useContext(StaffDepartmentContext);
  if (!context) {
    throw new Error(
      "useStaffDepartment debe usarse dentro de StaffDepartmentProvider",
    );
  }
  return context;
}
