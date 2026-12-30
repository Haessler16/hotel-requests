import type { Metadata } from "next";

import { DepartmentBoard } from "@/components/department/department-board";

export const metadata: Metadata = {
  title: "Departamento · Demo",
};

export default function DepartmentDemoPage() {
  return <DepartmentBoard />;
}
