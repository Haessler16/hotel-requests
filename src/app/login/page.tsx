import { Suspense } from "react";
import type { Metadata } from "next";

import { LoginForm } from "@/components/staff/login-form";

export const metadata: Metadata = {
  title: "Acesso da equipe",
  robots: { index: false, follow: false },
};

export default function LoginPage() {
  return (
    <Suspense
      fallback={<div className="min-h-dvh bg-aurora-wash" />}
    >
      <LoginForm />
    </Suspense>
  );
}
