"use client";

import { useState, type FormEvent } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { AlertCircle, ArrowLeft, LogIn } from "lucide-react";

import { BrandMark } from "@/components/shared/brand-mark";
import { LanguageSelector } from "@/components/shared/language-selector";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { getSupabaseBrowserClient } from "@/lib/auth/supabase-browser";
import { signInStaff } from "@/lib/auth/session";
import { sanitizeStaffNextPath } from "@/lib/auth/route-policy";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { useI18n } from "@/lib/i18n/provider";

const KNOWN_LOGIN_ERRORS = new Set<string>([
  "auth_required",
  "account_disabled",
  "auth_not_configured",
  "auth_unavailable",
  "invalid_input",
  "invalid_credentials",
  "disabled_account",
  "rate_limited",
  "email_not_confirmed",
  "unknown",
]);

function loginErrorKey(code: string | null): TranslationKey | null {
  if (!code || !KNOWN_LOGIN_ERRORS.has(code)) return null;
  return `login.error.${code}` as TranslationKey;
}

interface DemoAccount {
  email: string;
  roleKey: TranslationKey;
}

const DEMO_ACCOUNTS: readonly DemoAccount[] = [
  { email: "gestor@hotel-requests.local", roleKey: "roles.organization_admin" },
  { email: "operacoes@hotel-requests.local", roleKey: "roles.operations_admin" },
  { email: "governanca@hotel-requests.local", roleKey: "roles.department_admin" },
  { email: "manutencao@hotel-requests.local", roleKey: "roles.department_admin" },
  { email: "roomservice@hotel-requests.local", roleKey: "roles.department_admin" },
  { email: "operador@hotel-requests.local", roleKey: "roles.operator" },
];

const DEMO_PASSWORD = "HotelRequests#2026";

export function LoginForm() {
  const { t } = useI18n();
  const router = useRouter();
  const searchParams = useSearchParams();

  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [localError, setLocalError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const routeError = loginErrorKey(searchParams.get("error"));
  const localErrorKey = loginErrorKey(localError);
  const errorKey = localErrorKey ?? routeError;

  const handleSubmit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (submitting) return;

    setLocalError(null);
    const supabase = getSupabaseBrowserClient();
    if (!supabase) {
      setLocalError("auth_not_configured");
      return;
    }

    setSubmitting(true);
    try {
      const result = await signInStaff(supabase, { email, password });
      if (!result.ok) {
        setLocalError(result.code);
        return;
      }
      const nextPath = sanitizeStaffNextPath(searchParams.get("next"));
      router.replace(nextPath);
      router.refresh();
    } catch {
      setLocalError("auth_unavailable");
    } finally {
      setSubmitting(false);
    }
  };

  const showDemoAccounts = process.env.NODE_ENV === "development";

  return (
    <div className="relative flex min-h-dvh flex-col bg-aurora-wash">
      <header className="mx-auto flex h-16 w-full max-w-6xl items-center justify-between gap-3 px-4 sm:px-8">
        <Link
          href="/"
          className="group flex items-center gap-2.5 rounded-full outline-none focus-visible:ring-2 focus-visible:ring-ring/35"
        >
          <BrandMark />
          <span className="flex items-baseline gap-2">
            <span className="font-display text-[22px] font-medium leading-none tracking-[-0.01em] text-foreground">
              {t("brand.name")}
            </span>
            <span className="hidden text-[11px] font-semibold uppercase tracking-[0.18em] text-muted-foreground sm:inline">
              {t("brand.product")}
            </span>
          </span>
        </Link>
        <LanguageSelector />
      </header>

      <main className="flex flex-1 items-center justify-center px-4 py-8 sm:px-8 sm:py-12">
        <div className="w-full max-w-md">
          <div className="rounded-[32px] border border-border/80 bg-card/95 p-6 shadow-float backdrop-blur sm:p-8">
            <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-muted-foreground">
              {t("login.eyebrow")}
            </p>
            <h1 className="mt-2 font-display text-[34px] font-medium leading-tight tracking-[-0.02em] text-foreground">
              {t("login.title")}
            </h1>
            <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
              {t("login.subtitle")}
            </p>

            {errorKey ? (
              <div
                role="alert"
                className="mt-5 flex items-start gap-2.5 rounded-2xl border border-destructive/25 bg-[var(--priority-urgent-soft)] px-4 py-3 text-sm leading-relaxed text-[var(--priority-urgent)]"
              >
                <AlertCircle
                  className="mt-0.5 size-4 shrink-0"
                  aria-hidden="true"
                />
                <span>{t(errorKey)}</span>
              </div>
            ) : null}

            <form onSubmit={handleSubmit} className="mt-6 flex flex-col gap-4">
              <div className="flex flex-col gap-1.5">
                <Label htmlFor="login-email">{t("login.email")}</Label>
                <Input
                  id="login-email"
                  name="email"
                  type="email"
                  autoComplete="username"
                  inputMode="email"
                  required
                  maxLength={254}
                  placeholder={t("login.emailPlaceholder")}
                  value={email}
                  onChange={(event) => setEmail(event.target.value)}
                  className="h-11 rounded-full px-4"
                />
              </div>
              <div className="flex flex-col gap-1.5">
                <Label htmlFor="login-password">{t("login.password")}</Label>
                <Input
                  id="login-password"
                  name="password"
                  type="password"
                  autoComplete="current-password"
                  required
                  maxLength={72}
                  placeholder={t("login.passwordPlaceholder")}
                  value={password}
                  onChange={(event) => setPassword(event.target.value)}
                  className="h-11 rounded-full px-4"
                />
              </div>
              <Button
                type="submit"
                size="lg"
                className="mt-1 w-full"
                disabled={submitting}
              >
                <LogIn aria-hidden="true" />
                {submitting ? t("login.submitting") : t("login.submit")}
              </Button>
            </form>

            <Link
              href="/"
              className="mt-5 inline-flex items-center gap-1.5 text-sm font-semibold text-muted-foreground outline-none transition-colors hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/35 rounded-full px-1 py-0.5"
            >
              <ArrowLeft className="size-4" aria-hidden="true" />
              {t("login.back")}
            </Link>
          </div>

          {showDemoAccounts ? (
            <section
              aria-label={t("login.demoTitle")}
              className="mt-5 rounded-3xl border border-border/70 bg-card/70 px-5 py-4 text-xs backdrop-blur"
            >
              <p className="font-semibold text-foreground">
                {t("login.demoTitle")}
              </p>
              <p className="mt-1 text-muted-foreground">
                {t("login.demoHint", { password: DEMO_PASSWORD })}
              </p>
              <ul className="mt-3 grid gap-1.5">
                {DEMO_ACCOUNTS.map((account) => (
                  <li key={account.email}>
                    <button
                      type="button"
                      onClick={() => setEmail(account.email)}
                      className="flex w-full items-center justify-between gap-3 rounded-xl px-2 py-1.5 text-left outline-none transition-colors hover:bg-secondary/70 focus-visible:ring-2 focus-visible:ring-ring/35"
                    >
                      <span className="truncate font-mono text-[11px] text-foreground/90">
                        {account.email}
                      </span>
                      <span className="shrink-0 text-[10px] font-semibold uppercase tracking-[0.08em] text-muted-foreground">
                        {t(account.roleKey)}
                      </span>
                    </button>
                  </li>
                ))}
              </ul>
            </section>
          ) : null}
        </div>
      </main>
    </div>
  );
}
