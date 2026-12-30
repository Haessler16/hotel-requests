"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { usePathname } from "next/navigation";
import { AnimatePresence, motion } from "framer-motion";
import { Check } from "lucide-react";

import { DemoBar } from "@/components/demo/demo-bar";
import { ResetDemoDialog } from "@/components/demo/reset-demo-dialog";
import { StaffDepartmentProvider, useStaffDepartment } from "@/components/demo/staff-department-context";
import { NotificationCenter } from "@/components/notifications/notification-center";
import { useI18n } from "@/lib/i18n/provider";
import { useRepositories } from "@/lib/repositories/provider";
import { useNotifications } from "@/modules/notifications/hooks";
import type { NotificationScope } from "@/modules/notifications/types";

const RECEPTION_SCOPE: NotificationScope = { kind: "reception" };

/**
 * Marco común de las experiencias de demostración: barra superior con
 * navegación, selector de idioma, centro de notificaciones, reset de datos
 * mock y aviso discreto de modo DEMO.
 */
export function DemoShell({ children }: { children: React.ReactNode }) {
  return (
    <StaffDepartmentProvider>
      <DemoChrome>{children}</DemoChrome>
    </StaffDepartmentProvider>
  );
}

function DemoChrome({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  const { t } = useI18n();
  const { demo } = useRepositories();
  const { activeDepartment } = useStaffDepartment();

  const isGuest = pathname.startsWith("/demo/guest");
  const isReception = pathname.startsWith("/demo/reception");

  const notificationScope = useMemo<NotificationScope>(
    () =>
      isReception
        ? RECEPTION_SCOPE
        : { kind: "department", departmentKey: activeDepartment },
    [isReception, activeDepartment],
  );

  // En la experiencia de huésped no se muestra la campana; este hook se
  // mantiene estable y solo se usa su conteo cuando corresponde.
  const scopedNotifications = useNotifications(notificationScope);
  const unreadCount = isGuest
    ? 0
    : scopedNotifications.filter((item) => item.readAt === null).length;

  const [notificationsOpen, setNotificationsOpen] = useState(false);
  const [resetOpen, setResetOpen] = useState(false);
  const [toastVisible, setToastVisible] = useState(false);
  const toastTimer = useRef<number | null>(null);

  useEffect(() => {
    return () => {
      if (toastTimer.current !== null) {
        window.clearTimeout(toastTimer.current);
      }
    };
  }, []);

  const showToast = useCallback(() => {
    setToastVisible(true);
    if (toastTimer.current !== null) {
      window.clearTimeout(toastTimer.current);
    }
    toastTimer.current = window.setTimeout(() => {
      setToastVisible(false);
      toastTimer.current = null;
    }, 2800);
  }, []);

  const handleConfirmReset = useCallback(() => {
    setResetOpen(false);
    void demo
      .reset()
      .then(() => showToast())
      .catch(() => {
        // En la demo local no debería fallar; si ocurre, no bloqueamos la UI.
      });
  }, [demo, showToast]);

  return (
    <div className="relative flex min-h-dvh flex-col bg-aurora-wash">
      <a
        href="#demo-main"
        className="sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:z-[80] focus:rounded-full focus:bg-primary focus:px-4 focus:py-2 focus:text-sm focus:font-semibold focus:text-primary-foreground"
      >
        {t("nav.skipToContent")}
      </a>

      <DemoBar
        showNotifications={!isGuest}
        unreadCount={unreadCount}
        onOpenNotifications={() => setNotificationsOpen(true)}
        onRequestReset={() => setResetOpen(true)}
      />

      <main id="demo-main" className="relative flex-1">
        {children}
      </main>

      <NotificationCenter
        open={notificationsOpen}
        onOpenChange={setNotificationsOpen}
        scope={notificationScope}
      />

      <ResetDemoDialog
        open={resetOpen}
        onOpenChange={setResetOpen}
        onConfirm={handleConfirmReset}
      />

      <div
        aria-live="polite"
        aria-atomic="true"
        className="pointer-events-none fixed inset-x-0 bottom-6 z-[70] flex justify-center px-4"
      >
        <AnimatePresence>
          {toastVisible ? (
            <motion.div
              role="status"
              initial={{ opacity: 0, y: 14, scale: 0.96 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: 8, scale: 0.97 }}
              transition={{ duration: 0.22, ease: "easeOut" }}
              className="pointer-events-auto inline-flex items-center gap-2 rounded-full bg-foreground px-4 py-2.5 text-sm font-medium text-background shadow-float"
            >
              <span className="flex size-5 items-center justify-center rounded-full bg-primary text-primary-foreground">
                <Check className="size-3" aria-hidden="true" />
              </span>
              {t("common.resetDone")}
            </motion.div>
          ) : null}
        </AnimatePresence>
      </div>
    </div>
  );
}
