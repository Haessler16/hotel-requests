import type { Metadata } from "next";

import { StaffAppShell } from "@/components/staff/staff-app-shell";

export const metadata: Metadata = {
  title: "Painel da equipe",
  robots: { index: false, follow: false },
};

export default function StaffAppLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <StaffAppShell>{children}</StaffAppShell>;
}
