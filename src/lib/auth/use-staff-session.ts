"use client";

import { useCallback, useEffect, useRef, useState } from "react";

import { loadAuthorizationContext } from "@/lib/authorization/context";
import type { StaffSessionView } from "@/lib/authorization/types";

import { signOutStaff } from "./session";
import { getSupabaseBrowserClient } from "./supabase-browser";
import type { SignOutScope } from "./types";

export interface UseStaffSessionResult {
  session: StaffSessionView;
  refreshing: boolean;
  refresh: () => Promise<StaffSessionView>;
  signOut: (scope?: SignOutScope) => Promise<void>;
}

/**
 * Hook de conveniencia para componentes cliente del panel `/app`.
 * No se importa desde la demo ni desde providers globales: mantiene `/demo/*`
 * y `/` totalmente independientes de Supabase y de variables de entorno.
 */
export function useStaffSession(): UseStaffSessionResult {
  const [session, setSession] = useState<StaffSessionView>({
    status: "loading",
  });
  const [refreshing, setRefreshing] = useState(false);
  const mountedRef = useRef(true);

  useEffect(() => {
    mountedRef.current = true;

    const load = async () => {
      const supabase = getSupabaseBrowserClient();
      const next = await loadAuthorizationContext(supabase);
      if (mountedRef.current) {
        setSession(next);
      }
    };

    void load();

    return () => {
      mountedRef.current = false;
    };
  }, []);

  const refresh = useCallback(async (): Promise<StaffSessionView> => {
    setRefreshing(true);
    try {
      const supabase = getSupabaseBrowserClient();
      const next = await loadAuthorizationContext(supabase);
      if (mountedRef.current) {
        setSession(next);
      }
      return next;
    } finally {
      if (mountedRef.current) {
        setRefreshing(false);
      }
    }
  }, []);

  const signOut = useCallback(
    async (scope: SignOutScope = "local") => {
      const supabase = getSupabaseBrowserClient();
      if (supabase) {
        await signOutStaff(supabase, scope);
      }
      if (mountedRef.current) {
        setSession({ status: "unauthenticated" });
      }
    },
    [],
  );

  return { session, refreshing, refresh, signOut };
}
