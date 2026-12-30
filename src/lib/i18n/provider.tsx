"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  useSyncExternalStore,
  type ReactNode,
} from "react";

import {
  DEFAULT_LOCALE,
  isLocale,
  LOCALE_STORAGE_KEY,
  type Locale,
} from "./config";
import { dictionaries, type TranslationKey } from "./dictionaries";
import { formatMessage } from "./format";

export type TranslateFn = (
  key: TranslationKey,
  params?: Record<string, string | number>,
) => string;

interface LanguageContextValue {
  locale: Locale;
  setLocale: (locale: Locale) => void;
  t: TranslateFn;
}

type Listener = () => void;

/**
 * Almacén externo del idioma activo. Se usa con `useSyncExternalStore` para
 * que las pantallas que Next.js conserva ocultas con `<Activity>` recuperen
 * el idioma vigente al volver a mostrarse (un contexto React normal puede
 * quedar desactualizado mientras la pantalla está oculta).
 */
interface LocaleStore {
  subscribe: (listener: Listener) => () => void;
  getSnapshot: () => Locale;
  getServerSnapshot: () => Locale;
  setLocale: (locale: Locale) => void;
}

function createLocaleStore(): LocaleStore {
  let current: Locale = DEFAULT_LOCALE;
  const listeners = new Set<Listener>();

  return {
    subscribe: (listener) => {
      listeners.add(listener);
      return () => {
        listeners.delete(listener);
      };
    },
    getSnapshot: () => current,
    // Durante SSR e hidratación siempre pt-BR (idioma por defecto).
    getServerSnapshot: () => DEFAULT_LOCALE,
    setLocale: (next) => {
      if (next === current) return;
      current = next;
      for (const listener of listeners) listener();
    },
  };
}

const LanguageStoreContext = createContext<LocaleStore | null>(null);

export function LanguageProvider({ children }: { children: ReactNode }) {
  const [store] = useState(createLocaleStore);

  // La preferencia guardada se aplica después de la hidratación para que el
  // HTML del servidor (pt-BR) coincida con el primer render del cliente.
  useEffect(() => {
    const stored = window.localStorage.getItem(LOCALE_STORAGE_KEY);
    if (isLocale(stored)) store.setLocale(stored);

    // Mantiene el idioma sincronizado entre pestañas del mismo navegador.
    const handleStorage = (event: StorageEvent) => {
      if (event.key !== LOCALE_STORAGE_KEY) return;
      if (isLocale(event.newValue)) {
        store.setLocale(event.newValue);
      } else if (event.newValue === null) {
        store.setLocale(DEFAULT_LOCALE);
      }
    };
    window.addEventListener("storage", handleStorage);
    return () => window.removeEventListener("storage", handleStorage);
  }, [store]);

  useEffect(() => {
    const syncDocumentLang = () => {
      document.documentElement.lang = store.getSnapshot();
    };
    syncDocumentLang();
    return store.subscribe(syncDocumentLang);
  }, [store]);

  return (
    <LanguageStoreContext.Provider value={store}>
      {children}
    </LanguageStoreContext.Provider>
  );
}

export function useI18n(): LanguageContextValue {
  const store = useContext(LanguageStoreContext);
  if (!store) {
    throw new Error("useI18n debe usarse dentro de LanguageProvider");
  }

  const locale = useSyncExternalStore(
    store.subscribe,
    store.getSnapshot,
    store.getServerSnapshot,
  );

  const setLocale = useCallback(
    (nextLocale: Locale) => {
      window.localStorage.setItem(LOCALE_STORAGE_KEY, nextLocale);
      store.setLocale(nextLocale);
    },
    [store],
  );

  const t = useCallback<TranslateFn>(
    (key, params) => formatMessage(dictionaries[locale][key], params),
    [locale],
  );

  return useMemo(
    () => ({ locale, setLocale, t }),
    [locale, setLocale, t],
  );
}
