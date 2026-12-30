import { DEPARTMENT_PRESENTATION } from "@/config/departments";
import { cn } from "@/lib/utils/cn";
import type { DepartmentKey } from "@/modules/departments/types";

interface DepartmentIconProps {
  departmentKey: DepartmentKey;
  className?: string;
  iconClassName?: string;
}

/** Icono del departamento dentro de una ficha de color suave. */
export function DepartmentIcon({
  departmentKey,
  className,
  iconClassName,
}: DepartmentIconProps) {
  const presentation = DEPARTMENT_PRESENTATION[departmentKey];
  const Icon = presentation.icon;

  return (
    <span
      aria-hidden="true"
      className={cn(
        "inline-flex size-10 shrink-0 items-center justify-center rounded-2xl",
        presentation.tileClass,
        className,
      )}
    >
      <Icon className={cn("size-5", iconClassName)} />
    </span>
  );
}

/** Solo el glifo, sin fondo, para contextos compactos. */
export function DepartmentGlyph({
  departmentKey,
  className,
}: {
  departmentKey: DepartmentKey;
  className?: string;
}) {
  const Icon = DEPARTMENT_PRESENTATION[departmentKey].icon;
  return <Icon aria-hidden="true" className={cn("size-4", className)} />;
}
