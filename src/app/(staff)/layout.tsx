import { DemoShell } from "@/components/demo/demo-shell";

export default function StaffLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <DemoShell>{children}</DemoShell>;
}
