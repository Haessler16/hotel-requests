"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import {
  BookOpen,
  LayoutDashboard,
  LoaderCircle,
  LogOut,
  ShieldAlert,
} from "lucide-react";

import { BrandMark } from "@/components/shared/brand-mark";
import { LanguageSelector } from "@/components/shared/language-selector";
import { Button } from "@/components/ui/button";
import { useStaffSession } from "@/lib/auth/use-staff-session";
import { LOGIN_PATH } from "@/lib/auth/route-policy";
import type { AuthorizationContext } from "@/lib/authorization/types";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";

interface StaffShellContextValue {
  context: AuthorizationContext;
  refresh: () => Promise<unknown>;
}

const StaffShellContext = createContext<StaffShellContextValue | null>(null);

/** Contexto de sesión autenticada para las pantallas del panel `/app`. */
export function useStaffShellContext(): StaffShellContextValue {
  const value = useContext(StaffShellContext);
  if (!value) {
    throw new Error("useStaffShellContext debe usarse dentro de StaffAppShell");
  }
  return value;
}

function loginRedirectPath(errorCode: string, pathname: string): string {
  const params = new URLSearchParams();
  params.set("error", errorCode);
  if (pathname.startsWith("/app")) {
    params.set("next", pathname);
  }
  return `${LOGIN_PATH}?${params.toString()}`;
}

function FullScreenState({
  children,
}: {
  children: ReactNode;
}) {
  return (
    <div className="flex min-h-dvh items-center justify-center bg-aurora-wash px-4 py-10">
      <div className="w-full max-w-md rounded-[32px] border border-border/80 bg-card/95 p-7 text-center shadow-card">
        {children}
      </div>
    </div>
  );
}

export function StaffAppShell({ children }: { children: ReactNode }) {
  const { t } = useI18n();
  const router = useRouter();
  const pathname = usePathname();
  const { session, refresh, signOut } = useStaffSession();
  const [signingOut, setSigningOut] = useState(false);

  useEffect(() => {
    if (session.status === "unauthenticated") {
      router.replace(loginRedirectPath("auth_required", pathname));
    } else if (session.status === "disabled") {
      router.replace(loginRedirectPath("account_disabled", pathname));
    } else if (session.status === "error") {
      router.replace(loginRedirectPath("auth_unavailable", pathname));
    } else if (session.status === "unconfigured") {
      router.replace(loginRedirectPath("auth_not_configured", pathname));
    }
  }, [session.status, router, pathname]);

  const handleSignOut = useCallback(async () => {
    if (signingOut) return;
    setSigningOut(true);
    try {
      await signOut("local");
      router.replace(LOGIN_PATH);
      router.refresh();
    } finally {
      setSigningOut(false);
    }
  }, [router, signOut, signingOut]);

  if (session.status === "loading") {
    return (
      <FullScreenState>
        <LoaderCircle
          className="mx-auto size-6 animate-spin text-primary"
          aria-hidden="true"
        />
        <p className="mt-3 text-sm font-semibold text-foreground">
          {t("staff.loading")}
        </p>
      </FullScreenState>
    );
  }

  if (session.status === "unconfigured") {
    return (
      <FullScreenState>
        <ShieldAlert
          className="mx-auto size-7 text-muted-foreground"
          aria-hidden="true"
        />
        <h1 className="mt-3 font-display text-2xl font-medium text-foreground">
          {t("staff.unconfiguredTitle")}
        </h1>
        <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
          {t("staff.unconfiguredBody")}
        </p>
        <Button asChild variant="outline" size="sm" className="mt-5">
          <Link href="/">{t("login.back")}</Link>
        </Button>
      </FullScreenState>
    );
  }

  if (session.status !== "authenticated") {
    return (
      <FullScreenState>
        <LoaderCircle
          className="mx-auto size-6 animate-spin text-primary"
          aria-hidden="true"
        />
        <p className="mt-3 text-sm font-semibold text-foreground">
          {t("staff.redirecting")}
        </p>
      </FullScreenState>
    );
  }

  const { context } = session;
  const primaryRole = context.roles[0]?.roleKey;
  const roleLabel = primaryRole
    ? t(`roles.${primaryRole}` as TranslationKey)
    : null;
  const navItems: ReadonlyArray<{
    href: string;
    labelKey: TranslationKey;
    icon: typeof LayoutDashboard;
    active: boolean;
    exact?: boolean;
  }> = [
    {
      href: "/app",
      labelKey: "staff.shell.overview",
      icon: LayoutDashboard,
      active: pathname === "/app",
      exact: true,
    },
    {
      href: "/app/catalogs",
      labelKey: "staff.shell.catalogs",
      icon: BookOpen,
      active: pathname.startsWith("/app/catalogs"),
    },
  ];

  return (
    <StaffShellContext.Provider value={{ context, refresh }}>
      <div className="relative flex min-h-dvh flex-col bg-aurora-wash">
        <header className="sticky top-0 z-40 border-b border-border/60 bg-background/85 backdrop-blur-xl">
          <div className="mx-auto flex h-16 w-full max-w-7xl items-center justify-between gap-3 px-4 sm:px-8">
            <div className="flex min-w-0 items-center gap-5">
              <Link
                href="/app"
                className="group flex shrink-0 items-center gap-2.5 rounded-full outline-none focus-visible:ring-2 focus-visible:ring-ring/35"
              >
                <BrandMark />
                <span className="flex flex-col leading-tight">
                  <span className="font-display text-[20px] font-medium tracking-[-0.01em] text-foreground">
                    {t("brand.name")}
                  </span>
                  <span className="hidden text-[10px] font-semibold uppercase tracking-[0.16em] text-muted-foreground sm:inline">
                    {t("login.eyebrow")}
                  </span>
                </span>
              </Link>

              <nav
                aria-label={t("staff.shell.nav")}
                className="hidden items-center gap-1 sm:flex"
              >
                {navItems.map((item) => {
                  const Icon = item.icon;
                  return (
                    <Link
                      key={item.href}
                      href={item.href}
                      aria-current={item.active ? "page" : undefined}
                      className={cn(
                        "inline-flex h-9 items-center gap-2 rounded-full px-3.5 text-sm font-semibold outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring/35",
                        item.active
                          ? "bg-primary text-primary-foreground shadow-[0_10px_20px_-12px_rgba(31,77,63,0.7)]"
                          : "text-foreground/75 hover:bg-secondary/70 hover:text-foreground",
                      )}
                    >
                      <Icon className="size-4" aria-hidden="true" />
                      {t(item.labelKey)}
                    </Link>
                  );
                })}
              </nav>
            </div>

            <div className="flex shrink-0 items-center gap-2">
              <LanguageSelector />
              <div className="hidden min-w-0 flex-col items-end leading-tight lg:flex">
                <span className="max-w-[180px] truncate text-[13px] font-semibold text-foreground">
                  {context.user.profile.displayName}
                </span>
                <span className="max-w-[180px] truncate text-[11px] text-muted-foreground">
                  {roleLabel ?? context.user.email ?? ""}
                </span>
              </div>
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={handleSignOut}
                disabled={signingOut}
              >
                <LogOut aria-hidden="true" />
                <span className="hidden sm:inline">
                  {signingOut
                    ? t("staff.shell.signingOut")
                    : t("staff.shell.signOut")}
                </span>
              </Button>
            </div>
          </div>

          <nav
            aria-label={t("staff.shell.nav")}
            className="flex items-center gap-1 overflow-x-auto border-t border-border/50 px-4 py-2 no-scrollbar sm:hidden"
          >
            {navItems.map((item) => {
              const Icon = item.icon;
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  aria-current={item.active ? "page" : undefined}
                  className={cn(
                    "inline-flex h-8 shrink-0 items-center gap-1.5 rounded-full px-3 text-xs font-semibold outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring/35",
                    item.active
                      ? "bg-primary text-primary-foreground"
                      : "text-foreground/75 hover:bg-secondary/70",
                  )}
                >
                  <Icon className="size-3.5" aria-hidden="true" />
                  {t(item.labelKey)}
                </Link>
              );
            })}
          </nav>
        </header>

        <main className="flex-1">{children}</main>
      </div>
    </StaffShellContext.Provider>
  );
}
