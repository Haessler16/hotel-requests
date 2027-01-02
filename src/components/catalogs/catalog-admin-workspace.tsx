"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  AlertCircle,
  ArrowDown,
  ArrowUp,
  CalendarClock,
  CheckCircle2,
  Clock3,
  Eye,
  FolderOpen,
  LoaderCircle,
  Pencil,
  Plus,
  Power,
  RefreshCw,
  SlidersHorizontal,
  Tag,
  UtensilsCrossed,
} from "lucide-react";

import { ArticleIcon } from "@/components/shared/article-icon";
import { DepartmentIcon } from "@/components/shared/department-icon";
import { Badge, type BadgeProps } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { DEPARTMENT_PRESENTATION } from "@/config/departments";
import { getSupabaseBrowserClient } from "@/lib/auth/supabase-browser";
import { canManageDepartment } from "@/lib/authorization/capabilities";
import type { AuthorizedDepartment } from "@/lib/data/types";
import type { Locale } from "@/lib/i18n/config";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { formatDateTime } from "@/lib/i18n/format";
import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";
import { catalogErrorKey } from "@/modules/catalogs/admin-error-messages";
import {
  availableCount,
  categoryValuesFromAdmin,
  findPropertyById,
  formatMoney,
  isRoomServiceDepartment,
  planReorder,
  resolveLocalized,
  sortByOrder,
  toPresentationDepartmentKey,
} from "@/modules/catalogs/admin-logic";
import {
  fetchAdminProperties,
  fetchPropertyCatalogAdmin,
  fetchPropertyCategoriesAdmin,
  setArticleActive,
  setArticleSortOrder,
  setCategoryActive,
  writePropertyCategory,
} from "@/modules/catalogs/admin-repository";
import type {
  AdminCatalogArticle,
  AdminCategory,
  AdminProperty,
  ArticleOrigin,
  ArticleUnit,
  CategoryOrigin,
} from "@/modules/catalogs/admin-types";
import { useStaffShellContext } from "@/components/staff/staff-app-shell";
import { ArticleDialog } from "./article-dialog";
import { AvailabilityDialog } from "./availability-dialog";
import { CategoryDialog } from "./category-dialog";
import { cssBackgroundImage } from "./image-field";

type CatalogBanner = {
  tone: "success" | "error";
  key: TranslationKey;
};

function originKey(origin: ArticleOrigin | CategoryOrigin): TranslationKey {
  return `catalogAdmin.origin.${origin}` as TranslationKey;
}

function originBadgeVariant(
  origin: ArticleOrigin | CategoryOrigin,
): BadgeProps["variant"] {
  switch (origin) {
    case "property":
      return "secondary";
    case "property_customized":
      return "accent";
    case "property_disabled":
      return "danger";
    default:
      return "outline";
  }
}

function unitKey(unit: ArticleUnit): TranslationKey {
  return `catalogAdmin.unit.${unit}` as TranslationKey;
}

function formatUnavailableUntil(iso: string, locale: Locale): string {
  try {
    return formatDateTime(iso, locale);
  } catch {
    return iso;
  }
}

async function fetchWorkspaceRows(propertyId: string) {
  const supabase = getSupabaseBrowserClient();
  return Promise.all([
    fetchPropertyCatalogAdmin(supabase, propertyId, null),
    fetchPropertyCategoriesAdmin(supabase, propertyId, null),
  ]);
}

export function CatalogAdminWorkspace() {
  const { t, locale } = useI18n();
  const { context } = useStaffShellContext();

  const [properties, setProperties] = useState<AdminProperty[]>([]);
  const [propertiesLoading, setPropertiesLoading] = useState(true);
  const [propertiesError, setPropertiesError] = useState<TranslationKey | null>(
    null,
  );
  const [selectedPropertyId, setSelectedPropertyId] = useState("");
  const [selectedDepartmentId, setSelectedDepartmentId] = useState("");

  const [articles, setArticles] = useState<AdminCatalogArticle[]>([]);
  const [categories, setCategories] = useState<AdminCategory[]>([]);
  const [catalogLoading, setCatalogLoading] = useState(false);
  const [refreshing, setRefreshing] = useState(false);
  const [catalogError, setCatalogError] = useState<TranslationKey | null>(null);

  const [categoryFilter, setCategoryFilter] = useState<string>("all");
  const [refreshNonce, setRefreshNonce] = useState(0);
  const [banner, setBanner] = useState<CatalogBanner | null>(null);
  const [pendingKey, setPendingKey] = useState<string | null>(null);
  const [articleDialog, setArticleDialog] = useState<{
    article: AdminCatalogArticle | null;
  } | null>(null);
  const [categoryDialog, setCategoryDialog] = useState<{
    category: AdminCategory | null;
  } | null>(null);
  const [availabilityArticle, setAvailabilityArticle] =
    useState<AdminCatalogArticle | null>(null);

  const requestSeq = useRef(0);

  const selectedProperty = useMemo(
    () => findPropertyById(properties, selectedPropertyId),
    [properties, selectedPropertyId],
  );

  const departments = useMemo(
    () =>
      context.departments
        .filter(
          (department) =>
            department.propertyId === selectedPropertyId &&
            department.isEnabled,
        )
        .sort(
          (a, b) =>
            a.sortOrder - b.sortOrder ||
            a.displayName.localeCompare(b.displayName),
        ),
    [context.departments, selectedPropertyId],
  );

  const selectedDepartment = useMemo(
    () =>
      departments.find((department) => department.id === selectedDepartmentId) ??
      departments[0] ??
      null,
    [departments, selectedDepartmentId],
  );

  useEffect(() => {
    let active = true;
    const load = async () => {
      try {
        const data = await fetchAdminProperties(getSupabaseBrowserClient());
        const allowedIds = new Set(
          context.properties.map((property) => property.id),
        );
        const filtered = data.filter((property) =>
          allowedIds.has(property.id),
        );
        if (!active) return;
        setProperties(filtered);
        setPropertiesError(null);
        setSelectedPropertyId((current) =>
          current && filtered.some((property) => property.id === current)
            ? current
            : (filtered[0]?.id ?? ""),
        );
        setCatalogLoading(true);
      } catch (error) {
        if (!active) return;
        setProperties([]);
        setPropertiesError(catalogErrorKey(error));
      } finally {
        if (active) setPropertiesLoading(false);
      }
    };
    void load();
    return () => {
      active = false;
    };
  }, [context.properties]);

  const reloadWorkspace = useCallback(async (propertyId: string) => {
    const seq = ++requestSeq.current;
    if (!propertyId) {
      setArticles([]);
      setCategories([]);
      setCatalogError(null);
      setCatalogLoading(false);
      setRefreshing(false);
      return;
    }
    try {
      const [articleRows, categoryRows] = await fetchWorkspaceRows(propertyId);
      if (seq !== requestSeq.current) return;
      setArticles(articleRows);
      setCategories(categoryRows);
      setCatalogError(null);
    } catch (error) {
      if (seq !== requestSeq.current) return;
      setCatalogError(catalogErrorKey(error));
    } finally {
      if (seq === requestSeq.current) {
        setCatalogLoading(false);
        setRefreshing(false);
      }
    }
  }, []);

  useEffect(() => {
    if (!selectedPropertyId) return;
    const seq = ++requestSeq.current;
    const load = async () => {
      try {
        const [articleRows, categoryRows] =
          await fetchWorkspaceRows(selectedPropertyId);
        if (seq !== requestSeq.current) return;
        setArticles(articleRows);
        setCategories(categoryRows);
        setCatalogError(null);
      } catch (error) {
        if (seq !== requestSeq.current) return;
        setCatalogError(catalogErrorKey(error));
      } finally {
        if (seq === requestSeq.current) {
          setCatalogLoading(false);
          setRefreshing(false);
        }
      }
    };
    void load();
  }, [selectedPropertyId, refreshNonce]);

  const deptArticles = useMemo(
    () =>
      selectedDepartment
        ? sortByOrder(
            articles.filter(
              (article) =>
                article.departmentKey === selectedDepartment.departmentKey,
            ),
            (article) => article.guestName || article.articleName,
          )
        : [],
    [articles, selectedDepartment],
  );

  const deptCategories = useMemo(
    () =>
      selectedDepartment
        ? sortByOrder(
            categories.filter(
              (category) =>
                category.departmentKey === selectedDepartment.departmentKey,
            ),
            (category) => category.key,
          )
        : [],
    [categories, selectedDepartment],
  );

  const countsByDepartmentKey = useMemo(() => {
    const grouped = new Map<string, AdminCatalogArticle[]>();
    for (const article of articles) {
      const list = grouped.get(article.departmentKey) ?? [];
      list.push(article);
      grouped.set(article.departmentKey, list);
    }
    const counts = new Map<
      string,
      { active: number; unavailable: number; total: number }
    >();
    for (const department of departments) {
      counts.set(
        department.departmentKey,
        availableCount(grouped.get(department.departmentKey) ?? []),
      );
    }
    return counts;
  }, [articles, departments]);

  const countByCategoryKey = useMemo(() => {
    const counts = new Map<string, number>();
    for (const article of deptArticles) {
      if (!article.categoryKey) continue;
      counts.set(
        article.categoryKey,
        (counts.get(article.categoryKey) ?? 0) + 1,
      );
    }
    return counts;
  }, [deptArticles]);

  const filteredArticles = useMemo(() => {
    if (categoryFilter === "all") return deptArticles;
    if (categoryFilter === "__none__") {
      return deptArticles.filter((article) => !article.categoryKey);
    }
    return deptArticles.filter(
      (article) => article.categoryKey === categoryFilter,
    );
  }, [categoryFilter, deptArticles]);

  const isRoomService = selectedDepartment
    ? isRoomServiceDepartment(selectedDepartment.departmentKey)
    : false;
  const editable = selectedDepartment
    ? canManageDepartment(context, selectedDepartment.id)
    : false;
  const busy = pendingKey !== null;

  const nextArticleSortOrder =
    deptArticles.reduce(
      (max, article) => Math.max(max, article.sortOrder),
      0,
    ) + 1;
  const nextCategorySortOrder =
    deptCategories.reduce(
      (max, category) => Math.max(max, category.sortOrder),
      0,
    ) + 1;
  const activeCategory =
    categoryFilter !== "all" && categoryFilter !== "__none__"
      ? (deptCategories.find((category) => category.key === categoryFilter) ??
        null)
      : null;
  const defaultArticleCategoryId = activeCategory?.categoryId ?? "";

  const execute = useCallback(
    async (
      key: string,
      action: () => Promise<void>,
      successKey: TranslationKey,
    ) => {
      if (pendingKey !== null) return;
      setPendingKey(key);
      setBanner(null);
      try {
        await action();
        await reloadWorkspace(selectedPropertyId);
        setBanner({ tone: "success", key: successKey });
      } catch (error) {
        setBanner({ tone: "error", key: catalogErrorKey(error) });
      } finally {
        setPendingKey(null);
      }
    },
    [reloadWorkspace, pendingKey, selectedPropertyId],
  );

  const handleArticleSaved = useCallback(async () => {
    await reloadWorkspace(selectedPropertyId);
    setBanner({ tone: "success", key: "catalogAdmin.articleSaved" });
  }, [reloadWorkspace, selectedPropertyId]);

  const handleCategorySaved = useCallback(async () => {
    await reloadWorkspace(selectedPropertyId);
    setBanner({ tone: "success", key: "catalogAdmin.categorySaved" });
  }, [reloadWorkspace, selectedPropertyId]);

  const handleAvailabilitySaved = useCallback(async () => {
    await reloadWorkspace(selectedPropertyId);
    setBanner({ tone: "success", key: "catalogAdmin.availabilitySaved" });
  }, [reloadWorkspace, selectedPropertyId]);

  const handleRefresh = () => {
    if (!selectedPropertyId) return;
    setBanner(null);
    setCatalogError(null);
    setRefreshing(true);
    setRefreshNonce((current) => current + 1);
  };

  const handleReloadProperties = () => {
    setPropertiesLoading(true);
    setPropertiesError(null);
    const load = async () => {
      try {
        const data = await fetchAdminProperties(getSupabaseBrowserClient());
        const allowedIds = new Set(
          context.properties.map((property) => property.id),
        );
        const filtered = data.filter((property) =>
          allowedIds.has(property.id),
        );
        setProperties(filtered);
        setPropertiesError(null);
        setSelectedPropertyId((current) =>
          current && filtered.some((property) => property.id === current)
            ? current
            : (filtered[0]?.id ?? ""),
        );
        setCatalogLoading(true);
      } catch (error) {
        setProperties([]);
        setPropertiesError(catalogErrorKey(error));
      } finally {
        setPropertiesLoading(false);
      }
    };
    void load();
  };

  const handlePropertyChange = (value: string) => {
    if (value === selectedPropertyId) return;
    setSelectedPropertyId(value);
    setSelectedDepartmentId("");
    setCategoryFilter("all");
    setBanner(null);
    setCatalogError(null);
    setCatalogLoading(true);
  };

  const handleToggleArticleActive = (article: AdminCatalogArticle) => {
    if (!selectedProperty || !selectedDepartment) return;
    void execute(
      `article-active-${article.articleId}`,
      async () => {
        await setArticleActive(getSupabaseBrowserClient(), {
          property: selectedProperty,
          department: selectedDepartment,
          articleId: article.articleId,
          isActive: !article.isActive,
        });
      },
      "catalogAdmin.toggleSuccess",
    );
  };

  const handleReorderArticle = (
    article: AdminCatalogArticle,
    direction: "up" | "down",
  ) => {
    if (!selectedProperty || !selectedDepartment) return;
    const updates = planReorder(
      deptArticles.map((item) => ({
        id: item.articleId,
        sortOrder: item.sortOrder,
      })),
      article.articleId,
      direction,
    );
    if (updates.length === 0) return;

    void execute(
      `article-order-${article.articleId}`,
      async () => {
        const supabase = getSupabaseBrowserClient();
        for (const update of updates) {
          await setArticleSortOrder(supabase, {
            property: selectedProperty,
            department: selectedDepartment,
            articleId: update.id,
            sortOrder: update.sortOrder,
          });
        }
      },
      "catalogAdmin.orderSuccess",
    );
  };

  const handleToggleCategoryActive = (category: AdminCategory) => {
    if (!selectedProperty || !selectedDepartment) return;
    void execute(
      `category-active-${category.key}`,
      async () => {
        await setCategoryActive(getSupabaseBrowserClient(), {
          property: selectedProperty,
          department: selectedDepartment,
          category,
          isActive: !category.isActive,
        });
      },
      "catalogAdmin.toggleSuccess",
    );
  };

  const handleReorderCategory = (
    category: AdminCategory,
    direction: "up" | "down",
  ) => {
    if (!selectedProperty || !selectedDepartment) return;
    const updates = planReorder(
      deptCategories.map((item) => ({
        id: item.key,
        sortOrder: item.sortOrder,
      })),
      category.key,
      direction,
    );
    if (updates.length === 0) return;

    void execute(
      `category-order-${category.key}`,
      async () => {
        const supabase = getSupabaseBrowserClient();
        for (const update of updates) {
          const target = deptCategories.find((item) => item.key === update.id);
          if (!target) continue;
          await writePropertyCategory(supabase, {
            property: selectedProperty,
            department: selectedDepartment,
            existing: target,
            isActive: target.isActive,
            values: {
              ...categoryValuesFromAdmin(target),
              sortOrder: String(update.sortOrder),
            },
          });
        }
      },
      "catalogAdmin.orderSuccess",
    );
  };

  const handleDepartmentSelect = (department: AuthorizedDepartment) => {
    setSelectedDepartmentId(department.id);
    setCategoryFilter("all");
    setBanner(null);
  };

  return (
    <div className="mx-auto w-full max-w-7xl px-4 py-8 sm:px-8 sm:py-10">
      <div className="max-w-3xl">
        <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-muted-foreground">
          {t("catalogAdmin.eyebrow")}
        </p>
        <h1 className="mt-2 font-display text-[34px] font-medium leading-tight tracking-[-0.025em] text-foreground sm:text-[40px]">
          {t("catalogAdmin.title")}
        </h1>
        <p className="mt-3 text-sm leading-relaxed text-muted-foreground sm:text-base">
          {t("catalogAdmin.subtitle")}
        </p>
      </div>

      <div className="mt-6 flex flex-col gap-4 rounded-3xl border border-border/80 bg-card/85 p-4 shadow-soft backdrop-blur sm:flex-row sm:items-end sm:justify-between sm:p-5">
        <div className="flex min-w-0 flex-col gap-1.5">
          <label
            htmlFor="catalog-property"
            className="text-xs font-semibold uppercase tracking-[0.1em] text-muted-foreground"
          >
            {t("catalogAdmin.propertyLabel")}
          </label>
          <div className="flex flex-wrap items-center gap-2.5">
            <Select
              value={selectedPropertyId || undefined}
              disabled={propertiesLoading || properties.length === 0 || busy}
              onValueChange={handlePropertyChange}
            >
              <SelectTrigger
                id="catalog-property"
                aria-label={t("catalogAdmin.propertyLabel")}
                className="h-11 w-full rounded-full bg-card sm:w-80"
              >
                <SelectValue
                  placeholder={t("catalogAdmin.propertyPlaceholder")}
                />
              </SelectTrigger>
              <SelectContent>
                {properties.map((property) => (
                  <SelectItem key={property.id} value={property.id}>
                    {property.name}
                    {property.code ? ` · ${property.code}` : ""}
                  </SelectItem>
                ))}
              </SelectContent>
            </Select>
            {selectedProperty ? (
              <Badge variant="outline" size="lg">
                {t("catalogAdmin.currencyNote", {
                  currency: selectedProperty.currency,
                })}
              </Badge>
            ) : null}
          </div>
        </div>

        <Button
          type="button"
          variant="outline"
          size="sm"
          onClick={handleRefresh}
          disabled={!selectedPropertyId || catalogLoading || refreshing || busy}
        >
          {refreshing ? (
            <LoaderCircle className="animate-spin" aria-hidden="true" />
          ) : (
            <RefreshCw aria-hidden="true" />
          )}
          {t("catalogAdmin.refresh")}
        </Button>
      </div>

      {banner ? (
        <div
          role={banner.tone === "error" ? "alert" : "status"}
          className={cn(
            "mt-4 flex items-start gap-2.5 rounded-2xl border px-4 py-3 text-sm leading-relaxed",
            banner.tone === "success"
              ? "border-[var(--success)]/25 bg-[var(--success-soft)] text-[var(--success)]"
              : "border-destructive/25 bg-[var(--priority-urgent-soft)] text-[var(--priority-urgent)]",
          )}
        >
          {banner.tone === "success" ? (
            <CheckCircle2
              className="mt-0.5 size-4 shrink-0"
              aria-hidden="true"
            />
          ) : (
            <AlertCircle
              className="mt-0.5 size-4 shrink-0"
              aria-hidden="true"
            />
          )}
          <span>{t(banner.key)}</span>
        </div>
      ) : null}

      {propertiesLoading ? (
        <div className="mt-6 flex items-center justify-center gap-2 rounded-3xl border border-border/80 bg-card/70 p-10 text-sm text-muted-foreground">
          <LoaderCircle
            className="size-4 animate-spin text-primary"
            aria-hidden="true"
          />
          {t("catalogAdmin.loading")}
        </div>
      ) : propertiesError ? (
        <div
          role="alert"
          className="mt-6 flex flex-col items-start gap-3 rounded-3xl border border-destructive/25 bg-[var(--priority-urgent-soft)] p-5 text-sm text-[var(--priority-urgent)] sm:flex-row sm:items-center sm:justify-between"
        >
          <span className="flex items-start gap-2">
            <AlertCircle
              className="mt-0.5 size-4 shrink-0"
              aria-hidden="true"
            />
            {t(propertiesError)}
          </span>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={handleReloadProperties}
          >
            <RefreshCw aria-hidden="true" />
            {t("catalogAdmin.refresh")}
          </Button>
        </div>
      ) : properties.length === 0 ? (
        <div className="mt-6 rounded-3xl border border-dashed border-border bg-card/70 p-8 text-center text-sm text-muted-foreground">
          {t("catalogAdmin.noProperties")}
        </div>
      ) : selectedProperty ? (
        <>
          <section
            className="mt-6"
            aria-label={t("catalogAdmin.departmentTabsLabel")}
          >
            <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
              <h2 className="text-xs font-semibold uppercase tracking-[0.12em] text-muted-foreground">
                {t("catalogAdmin.departmentTabsLabel")}
              </h2>
              {selectedDepartment ? (
                <Badge
                  variant={editable ? "success" : "outline"}
                  size="sm"
                  className="gap-1"
                >
                  {editable ? (
                    <CheckCircle2 className="size-3" aria-hidden="true" />
                  ) : (
                    <Eye className="size-3" aria-hidden="true" />
                  )}
                  {editable
                    ? t("catalogAdmin.manageAllowed")
                    : t("catalogAdmin.readOnly")}
                </Badge>
              ) : null}
            </div>

            {departments.length === 0 ? (
              <div className="rounded-3xl border border-dashed border-border bg-card/70 p-5 text-sm text-muted-foreground">
                {t("catalogAdmin.noDepartments")}
              </div>
            ) : (
              <div className="grid gap-3 sm:grid-cols-3">
                {departments.map((department) => {
                  const presentationKey = toPresentationDepartmentKey(
                    department.departmentKey,
                  );
                  const presentation = DEPARTMENT_PRESENTATION[presentationKey];
                  const isSelected = department.id === selectedDepartment?.id;
                  const counts = countsByDepartmentKey.get(
                    department.departmentKey,
                  ) ?? { active: 0, unavailable: 0, total: 0 };
                  const canManage = canManageDepartment(context, department.id);
                  return (
                    <button
                      key={department.id}
                      type="button"
                      aria-pressed={isSelected}
                      disabled={busy}
                      onClick={() => handleDepartmentSelect(department)}
                      className={cn(
                        "flex items-center gap-3 rounded-3xl border p-3.5 text-left shadow-soft outline-none transition-all focus-visible:ring-2 focus-visible:ring-ring/35 disabled:cursor-not-allowed disabled:opacity-70",
                        isSelected
                          ? presentation.selectedCardClass
                          : "border-border/80 bg-card/85 hover:border-border hover:bg-card",
                      )}
                    >
                      <DepartmentIcon
                        departmentKey={presentationKey}
                        className="size-11 rounded-2xl"
                      />
                      <span className="min-w-0 flex-1">
                        <span className="flex items-center justify-between gap-2">
                          <span className="truncate text-sm font-semibold text-foreground">
                            {department.displayName}
                          </span>
                          {!canManage ? (
                            <Eye
                              className="size-3.5 shrink-0 text-muted-foreground"
                              aria-hidden="true"
                            />
                          ) : null}
                        </span>
                        <span className="mt-1 flex flex-wrap items-center gap-x-2 gap-y-0.5 text-[11px] text-muted-foreground">
                          <span>
                            {t("catalogAdmin.countActive", {
                              count: counts.active,
                            })}
                          </span>
                          {counts.unavailable > 0 ? (
                            <span className="font-semibold text-[var(--status-pending)]">
                              {t("catalogAdmin.countUnavailable", {
                                count: counts.unavailable,
                              })}
                            </span>
                          ) : null}
                        </span>
                      </span>
                    </button>
                  );
                })}
              </div>
            )}
          </section>

          {selectedDepartment ? (
            <div className="mt-6 flex flex-col gap-5">
              {!editable ? (
                <p className="flex items-start gap-2 rounded-2xl border border-border/70 bg-card/80 px-4 py-3 text-xs leading-relaxed text-muted-foreground">
                  <Eye
                    className="mt-0.5 size-4 shrink-0"
                    aria-hidden="true"
                  />
                  {t("catalogAdmin.readOnlyHint")}
                </p>
              ) : null}

              {catalogError ? (
                <div
                  role="alert"
                  className="flex flex-col items-start gap-3 rounded-2xl border border-destructive/25 bg-[var(--priority-urgent-soft)] px-4 py-3 text-sm text-[var(--priority-urgent)] sm:flex-row sm:items-center sm:justify-between"
                >
                  <span className="flex items-start gap-2">
                    <AlertCircle
                      className="mt-0.5 size-4 shrink-0"
                      aria-hidden="true"
                    />
                    {t(catalogError)}
                  </span>
                  <Button
                    type="button"
                    variant="outline"
                    size="sm"
                    onClick={handleRefresh}
                  >
                    <RefreshCw aria-hidden="true" />
                    {t("catalogAdmin.refresh")}
                  </Button>
                </div>
              ) : null}

              {catalogLoading ? (
                <div className="flex items-center justify-center gap-2 rounded-3xl border border-border/80 bg-card/70 p-10 text-sm text-muted-foreground">
                  <LoaderCircle
                    className="size-4 animate-spin text-primary"
                    aria-hidden="true"
                  />
                  {t("catalogAdmin.loading")}
                </div>
              ) : (
                <>
                  {isRoomService ? (
                    <section className="rounded-3xl border border-border/80 bg-card/85 p-4 shadow-soft sm:p-5">
                      <div className="flex flex-wrap items-start justify-between gap-3">
                        <div className="max-w-2xl">
                          <h2 className="font-display text-xl font-medium text-foreground">
                            {t("catalogAdmin.categoriesTitle")}
                          </h2>
                          <p className="mt-1 text-sm leading-relaxed text-muted-foreground">
                            {t("catalogAdmin.categoriesSubtitle")}
                          </p>
                        </div>
                        {editable ? (
                          <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            disabled={busy || catalogLoading}
                            onClick={() => setCategoryDialog({ category: null })}
                          >
                            <Plus aria-hidden="true" />
                            {t("catalogAdmin.newCategory")}
                          </Button>
                        ) : null}
                      </div>

                      {deptCategories.length === 0 ? (
                        <div className="mt-4 rounded-2xl border border-dashed border-border bg-secondary/20 px-4 py-4 text-sm text-muted-foreground">
                          <p className="font-semibold text-foreground/80">
                            {t("catalogAdmin.emptyCategories")}
                          </p>
                          <p className="mt-0.5 text-xs">
                            {t("catalogAdmin.emptyCategoriesHint")}
                          </p>
                        </div>
                      ) : (
                        <div className="mt-4 grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
                          <button
                            type="button"
                            aria-pressed={categoryFilter === "all"}
                            onClick={() => setCategoryFilter("all")}
                            className={cn(
                              "flex items-start gap-2.5 rounded-2xl border p-3 text-left outline-none transition-all focus-visible:ring-2 focus-visible:ring-ring/35",
                              categoryFilter === "all"
                                ? "border-primary bg-primary-soft/50 shadow-soft"
                                : "border-border/80 bg-card hover:bg-secondary/40",
                            )}
                          >
                            <span className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-primary-soft text-primary">
                              <UtensilsCrossed
                                className="size-4"
                                aria-hidden="true"
                              />
                            </span>
                            <span className="min-w-0">
                              <span className="block truncate text-sm font-semibold text-foreground">
                                {t("catalogAdmin.allCategories")}
                              </span>
                              <span className="mt-1.5 block text-[11px] font-semibold text-muted-foreground">
                                {t("catalogAdmin.categoryCount", {
                                  count: deptArticles.length,
                                })}
                              </span>
                            </span>
                          </button>

                          {deptCategories.map((category, index) => {
                            const localizedName = resolveLocalized(
                              category.name,
                              category.nameTranslations,
                              locale,
                            );
                            const count =
                              countByCategoryKey.get(category.key) ?? 0;
                            const isSelected = categoryFilter === category.key;
                            return (
                              <div
                                key={category.categoryId}
                                className={cn(
                                  "flex flex-col rounded-2xl border p-3 transition-all",
                                  isSelected
                                    ? "border-primary bg-primary-soft/50 shadow-soft"
                                    : "border-border/80 bg-card",
                                )}
                              >
                                <button
                                  type="button"
                                  aria-pressed={isSelected}
                                  onClick={() =>
                                    setCategoryFilter(category.key)
                                  }
                                  className="flex flex-1 items-start gap-2.5 rounded-xl text-left outline-none focus-visible:ring-2 focus-visible:ring-ring/35"
                                >
                                  {category.imageUrl ? (
                                    <span
                                      role="img"
                                      aria-label={localizedName}
                                      className="size-10 shrink-0 rounded-xl border border-border/60 bg-secondary bg-cover bg-center"
                                      style={{
                                        backgroundImage: cssBackgroundImage(
                                          category.imageUrl,
                                        ),
                                      }}
                                    />
                                  ) : (
                                    <span
                                      aria-hidden="true"
                                      className="flex size-10 shrink-0 items-center justify-center rounded-xl bg-secondary/70 text-foreground/70"
                                    >
                                      <FolderOpen className="size-4" />
                                    </span>
                                  )}
                                  <span className="min-w-0 flex-1">
                                    <span className="block truncate text-sm font-semibold text-foreground">
                                      {localizedName}
                                    </span>
                                    {category.internalName.trim() &&
                                    category.internalName.trim() !==
                                      localizedName ? (
                                      <span className="block truncate text-[11px] text-muted-foreground">
                                        {category.internalName}
                                      </span>
                                    ) : null}
                                    <span className="mt-1.5 flex flex-wrap items-center gap-1.5">
                                      <Badge
                                        variant={
                                          category.isActive
                                            ? "success"
                                            : "muted"
                                        }
                                        size="sm"
                                      >
                                        {t(
                                          category.isActive
                                            ? "catalogAdmin.status.active"
                                            : "catalogAdmin.status.inactive",
                                        )}
                                      </Badge>
                                      <Badge
                                        variant={originBadgeVariant(
                                          category.origin,
                                        )}
                                        size="sm"
                                      >
                                        {t(originKey(category.origin))}
                                      </Badge>
                                    </span>
                                    <span className="mt-1.5 block text-[11px] font-semibold text-muted-foreground">
                                      {t("catalogAdmin.categoryCount", {
                                        count,
                                      })}
                                    </span>
                                  </span>
                                </button>

                                {editable ? (
                                  <div className="mt-2.5 flex items-center justify-end gap-0.5 border-t border-border/60 pt-2">
                                    <Button
                                      type="button"
                                      variant="ghost"
                                      size="icon-xs"
                                      aria-label={`${t("catalogAdmin.moveUp")}: ${localizedName}`}
                                      title={t("catalogAdmin.moveUp")}
                                      disabled={busy || index === 0}
                                      onClick={() =>
                                        handleReorderCategory(category, "up")
                                      }
                                    >
                                      <ArrowUp aria-hidden="true" />
                                    </Button>
                                    <Button
                                      type="button"
                                      variant="ghost"
                                      size="icon-xs"
                                      aria-label={`${t("catalogAdmin.moveDown")}: ${localizedName}`}
                                      title={t("catalogAdmin.moveDown")}
                                      disabled={
                                        busy ||
                                        index === deptCategories.length - 1
                                      }
                                      onClick={() =>
                                        handleReorderCategory(category, "down")
                                      }
                                    >
                                      <ArrowDown aria-hidden="true" />
                                    </Button>
                                    <Button
                                      type="button"
                                      variant="ghost"
                                      size="icon-xs"
                                      aria-label={`${t("catalogAdmin.edit")}: ${localizedName}`}
                                      title={t("catalogAdmin.edit")}
                                      disabled={busy}
                                      onClick={() =>
                                        setCategoryDialog({ category })
                                      }
                                    >
                                      <Pencil aria-hidden="true" />
                                    </Button>
                                    <Button
                                      type="button"
                                      variant="ghost"
                                      size="icon-xs"
                                      aria-label={`${t(
                                        category.isActive
                                          ? "catalogAdmin.deactivate"
                                          : "catalogAdmin.activate",
                                      )}: ${localizedName}`}
                                      title={t(
                                        category.isActive
                                          ? "catalogAdmin.deactivate"
                                          : "catalogAdmin.activate",
                                      )}
                                      disabled={busy}
                                      onClick={() =>
                                        handleToggleCategoryActive(category)
                                      }
                                    >
                                      <Power aria-hidden="true" />
                                    </Button>
                                  </div>
                                ) : null}
                              </div>
                            );
                          })}
                        </div>
                      )}
                    </section>
                  ) : null}

                  <section>
                    <div className="flex flex-wrap items-start justify-between gap-3">
                      <div className="max-w-2xl">
                        <h2 className="font-display text-2xl font-medium tracking-[-0.01em] text-foreground">
                          {t("catalogAdmin.itemsTitle")}
                        </h2>
                        <p className="mt-1 text-sm leading-relaxed text-muted-foreground">
                          {t("catalogAdmin.itemsSubtitle")}
                        </p>
                      </div>
                      {editable ? (
                        <Button
                          type="button"
                          size="sm"
                          disabled={busy || catalogLoading}
                          onClick={() => setArticleDialog({ article: null })}
                        >
                          <Plus aria-hidden="true" />
                          {t("catalogAdmin.newArticle")}
                        </Button>
                      ) : null}
                    </div>

                    {filteredArticles.length === 0 ? (
                      <div className="mt-4 flex flex-col items-center rounded-3xl border border-dashed border-border bg-card/70 px-6 py-10 text-center">
                        <span
                          aria-hidden="true"
                          className="flex size-12 items-center justify-center rounded-2xl bg-secondary/70 text-muted-foreground"
                        >
                          <FolderOpen className="size-5" />
                        </span>
                        <p className="mt-3 text-sm font-semibold text-foreground">
                          {t(
                            categoryFilter === "all"
                              ? "catalogAdmin.emptyTitle"
                              : "catalogAdmin.emptyCategoryTitle",
                          )}
                        </p>
                        <p className="mt-1 text-xs text-muted-foreground">
                          {t(
                            categoryFilter === "all"
                              ? "catalogAdmin.emptyBody"
                              : "catalogAdmin.emptyCategoryBody",
                          )}
                        </p>
                      </div>
                    ) : (
                      <ul className="mt-4 flex flex-col gap-3">
                        {filteredArticles.map((article, index) => {
                          const localizedName = resolveLocalized(
                            article.guestName || article.articleName,
                            article.guestNameTranslations,
                            locale,
                          );
                          const localizedDescription = article.description
                            ? resolveLocalized(
                                article.description,
                                article.descriptionTranslations,
                                locale,
                              )
                            : null;
                          const localizedCategoryName = article.categoryName
                            ? resolveLocalized(
                                article.categoryName,
                                article.categoryNameTranslations,
                                locale,
                              )
                            : null;
                          const variantCount =
                            article.options.variantGroups.length;
                          const addonCount = article.options.addonGroups.length;
                          const pending = busy;
                          const isFirst = index === 0;
                          const isLast =
                            index === filteredArticles.length - 1;
                          return (
                            <li
                              key={article.articleId}
                              className={cn(
                                "rounded-3xl border p-4 shadow-soft transition-colors sm:p-5",
                                article.isActive
                                  ? "border-border/80 bg-card"
                                  : "border-dashed border-border bg-card/65",
                              )}
                            >
                              <div className="flex flex-col gap-4 sm:flex-row">
                                {article.imageUrl ? (
                                  <span
                                    role="img"
                                    aria-label={localizedName}
                                    className="size-16 shrink-0 rounded-2xl border border-border/70 bg-secondary bg-cover bg-center shadow-soft sm:size-20"
                                    style={{
                                      backgroundImage: cssBackgroundImage(
                                        article.imageUrl,
                                      ),
                                    }}
                                  />
                                ) : (
                                  <ArticleIcon
                                    articleKey={article.articleKey}
                                    className="size-16 rounded-2xl sm:size-20"
                                    iconClassName="size-7"
                                  />
                                )}

                                <div className="min-w-0 flex-1">
                                  <div className="flex flex-wrap items-start justify-between gap-2">
                                    <div className="min-w-0">
                                      <div className="flex flex-wrap items-center gap-2">
                                        <h3 className="font-display text-xl font-medium leading-tight text-foreground">
                                          {localizedName}
                                        </h3>
                                        <Badge
                                          variant={
                                            article.isActive
                                              ? "success"
                                              : "muted"
                                          }
                                          size="sm"
                                        >
                                          {t(
                                            article.isActive
                                              ? "catalogAdmin.status.active"
                                              : "catalogAdmin.status.inactive",
                                          )}
                                        </Badge>
                                        {!article.isAvailable ? (
                                          <Badge variant="warning" size="sm">
                                            {t(
                                              "catalogAdmin.status.unavailable",
                                            )}
                                          </Badge>
                                        ) : null}
                                        {article.itemType === "maintenance" ? (
                                          <Badge variant="outline" size="sm">
                                            {t(
                                              "catalogAdmin.type.maintenance",
                                            )}
                                          </Badge>
                                        ) : null}
                                      </div>
                                      {localizedName !== article.articleName ? (
                                        <p className="mt-0.5 text-xs text-muted-foreground">
                                          {article.articleName}
                                        </p>
                                      ) : null}
                                    </div>
                                    <Badge
                                      variant={originBadgeVariant(
                                        article.origin,
                                      )}
                                      size="sm"
                                    >
                                      {t(originKey(article.origin))}
                                    </Badge>
                                  </div>

                                  {localizedDescription ? (
                                    <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
                                      {localizedDescription}
                                    </p>
                                  ) : null}
                                  {article.staffDescription ? (
                                    <p className="mt-1 text-xs italic leading-relaxed text-muted-foreground/85">
                                      {article.staffDescription}
                                    </p>
                                  ) : null}

                                  <div className="mt-3 flex flex-wrap items-center gap-x-4 gap-y-1.5 text-xs text-muted-foreground">
                                    <span
                                      className={cn(
                                        article.priceAmount !== null &&
                                          "font-semibold text-foreground/85",
                                      )}
                                    >
                                      {article.priceAmount !== null
                                        ? formatMoney(
                                            article.priceAmount,
                                            article.currency,
                                            locale,
                                          )
                                        : t("catalogAdmin.noPrice")}
                                    </span>
                                    <span>
                                      {t("catalogAdmin.qtyRange", {
                                        min: article.minQuantity,
                                        max: article.maxQuantity,
                                        unit: t(unitKey(article.unit)),
                                      })}
                                    </span>
                                    {localizedCategoryName ? (
                                      <span className="inline-flex items-center gap-1">
                                        <Tag
                                          className="size-3"
                                          aria-hidden="true"
                                        />
                                        {localizedCategoryName}
                                      </span>
                                    ) : null}
                                    {article.prepMinutes !== null ? (
                                      <span className="inline-flex items-center gap-1">
                                        <Clock3
                                          className="size-3"
                                          aria-hidden="true"
                                        />
                                        {t("catalogAdmin.prepTime", {
                                          minutes: article.prepMinutes,
                                        })}
                                      </span>
                                    ) : null}
                                    {variantCount + addonCount > 0 ? (
                                      <span className="inline-flex items-center gap-1">
                                        <SlidersHorizontal
                                          className="size-3"
                                          aria-hidden="true"
                                        />
                                        {t("catalogAdmin.optionsSummary", {
                                          variants: variantCount,
                                          addons: addonCount,
                                        })}
                                      </span>
                                    ) : null}
                                  </div>

                                  {!article.isAvailable &&
                                  (article.unavailableReason ||
                                    article.unavailableUntil) ? (
                                    <p className="mt-2 text-xs text-[var(--status-pending)]">
                                      {article.unavailableReason
                                        ? t("catalogAdmin.unavailableReason", {
                                            reason: article.unavailableReason,
                                          })
                                        : null}
                                      {article.unavailableReason &&
                                      article.unavailableUntil
                                        ? " · "
                                        : null}
                                      {article.unavailableUntil
                                        ? t(
                                            "catalogAdmin.status.unavailableUntil",
                                            {
                                              date: formatUnavailableUntil(
                                                article.unavailableUntil,
                                                locale,
                                              ),
                                            },
                                          )
                                        : null}
                                    </p>
                                  ) : null}

                                  {editable ? (
                                    <div className="mt-4 flex flex-wrap items-center gap-2 border-t border-border/60 pt-3.5">
                                      <Button
                                        type="button"
                                        variant="outline"
                                        size="sm"
                                        disabled={pending}
                                        onClick={() =>
                                          setArticleDialog({ article })
                                        }
                                      >
                                        <Pencil aria-hidden="true" />
                                        {t("catalogAdmin.edit")}
                                      </Button>
                                      <Button
                                        type="button"
                                        variant="outline"
                                        size="sm"
                                        disabled={pending}
                                        onClick={() =>
                                          setAvailabilityArticle(article)
                                        }
                                      >
                                        <CalendarClock aria-hidden="true" />
                                        {t("catalogAdmin.availability")}
                                      </Button>
                                      <Button
                                        type="button"
                                        variant="ghost"
                                        size="sm"
                                        disabled={pending}
                                        onClick={() =>
                                          handleToggleArticleActive(article)
                                        }
                                      >
                                        <Power aria-hidden="true" />
                                        {t(
                                          article.isActive
                                            ? "catalogAdmin.deactivate"
                                            : "catalogAdmin.activate",
                                        )}
                                      </Button>
                                      <span className="ml-auto flex items-center gap-1">
                                        <Button
                                          type="button"
                                          variant="ghost"
                                          size="icon-sm"
                                          aria-label={t(
                                            "catalogAdmin.moveUp",
                                          )}
                                          title={t("catalogAdmin.moveUp")}
                                          disabled={
                                            pending ||
                                            categoryFilter !== "all" ||
                                            isFirst
                                          }
                                          onClick={() =>
                                            handleReorderArticle(
                                              article,
                                              "up",
                                            )
                                          }
                                        >
                                          <ArrowUp aria-hidden="true" />
                                        </Button>
                                        <Button
                                          type="button"
                                          variant="ghost"
                                          size="icon-sm"
                                          aria-label={t(
                                            "catalogAdmin.moveDown",
                                          )}
                                          title={t("catalogAdmin.moveDown")}
                                          disabled={
                                            pending ||
                                            categoryFilter !== "all" ||
                                            isLast
                                          }
                                          onClick={() =>
                                            handleReorderArticle(
                                              article,
                                              "down",
                                            )
                                          }
                                        >
                                          <ArrowDown aria-hidden="true" />
                                        </Button>
                                      </span>
                                    </div>
                                  ) : null}
                                </div>
                              </div>
                            </li>
                          );
                        })}
                      </ul>
                    )}
                  </section>
                </>
              )}
            </div>
          ) : null}
        </>
      ) : null}

      {articleDialog && selectedProperty && selectedDepartment ? (
        <ArticleDialog
          key={articleDialog.article?.articleId ?? "new-article"}
          open
          onOpenChange={(open) => {
            if (!open) setArticleDialog(null);
          }}
          property={selectedProperty}
          department={selectedDepartment}
          article={articleDialog.article}
          categories={deptCategories}
          initialSortOrder={nextArticleSortOrder}
          initialCategoryId={defaultArticleCategoryId}
          onSaved={handleArticleSaved}
        />
      ) : null}

      {categoryDialog && selectedProperty && selectedDepartment ? (
        <CategoryDialog
          key={categoryDialog.category?.categoryId ?? "new-category"}
          open
          onOpenChange={(open) => {
            if (!open) setCategoryDialog(null);
          }}
          property={selectedProperty}
          department={selectedDepartment}
          category={categoryDialog.category}
          initialSortOrder={nextCategorySortOrder}
          onSaved={handleCategorySaved}
        />
      ) : null}

      {availabilityArticle && selectedProperty && selectedDepartment ? (
        <AvailabilityDialog
          key={availabilityArticle.articleId}
          open
          onOpenChange={(open) => {
            if (!open) setAvailabilityArticle(null);
          }}
          property={selectedProperty}
          department={selectedDepartment}
          article={availabilityArticle}
          onSaved={handleAvailabilitySaved}
        />
      ) : null}
    </div>
  );
}
