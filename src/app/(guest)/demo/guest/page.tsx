import type { Metadata } from "next";

import { GuestExperience } from "@/components/guest/guest-experience";

export const metadata: Metadata = {
  title: "Hóspede · Demo",
};

export default function GuestDemoPage() {
  return <GuestExperience />;
}
