import type { Metadata } from "next";

import { ReceptionDashboard } from "@/components/reception/reception-dashboard";

export const metadata: Metadata = {
  title: "Recepción · Demo",
};

export default function ReceptionDemoPage() {
  return <ReceptionDashboard />;
}
