import { DemoShell } from "@/components/demo/demo-shell";

export default function GuestLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return <DemoShell>{children}</DemoShell>;
}
