"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import {
  ArrowLeft,
  ArrowRight,
  Check,
  ChevronRight,
  DoorOpen,
  Flame,
  LoaderCircle,
  MapPin,
  Minus,
  Plus,
  Send,
} from "lucide-react";

import { GuestRequests } from "@/components/guest/guest-requests";
import { ArticleIcon } from "@/components/shared/article-icon";
import { BrandMark } from "@/components/shared/brand-mark";
import { DepartmentIcon } from "@/components/shared/department-icon";
import { Button } from "@/components/ui/button";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { useEffectiveCatalog } from "@/modules/catalogs/hooks";
import type { DepartmentKey } from "@/modules/departments/types";
import { useHotel } from "@/modules/hotel/hooks";
import { useServiceRequests } from "@/modules/service-requests/hooks";
import { localize } from "@/lib/i18n/localize";
import { useI18n } from "@/lib/i18n/provider";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { useRepositories } from "@/lib/repositories/provider";
import { cn } from "@/lib/utils/cn";
import {
  createServiceRequestSchema,
  ITEM_QUANTITY_MAX,
  NOTE_MAX_LENGTH,
} from "@/lib/validations/service-request";

const STEP_ORDER = ["department", "items", "review", "success"] as const;

type GuestStep = (typeof STEP_ORDER)[number];

const STEP_LABEL_KEYS: Record<GuestStep, TranslationKey> = {
  department: "guest.stepDepartment",
  items: "guest.stepItems",
  review: "guest.stepReview",
  success: "guest.stepSuccess",
};

export function GuestExperience() {
  const { t, locale } = useI18n();
  const hotel = useHotel();
  const { requests: requestsRepository } = useRepositories();

  const room =
    hotel.rooms.find((item) => item.id === hotel.demoRoomId) ?? hotel.rooms[0];
  const roomRequests = useServiceRequests({
    roomId: room?.id ?? "__missing-room__",
  });

  const [step, setStep] = useState<GuestStep>("department");
  const [selectedDepartmentKey, setSelectedDepartmentKey] =
    useState<DepartmentKey | null>(null);
  const [quantities, setQuantities] = useState<Record<string, number>>({});
  const [note, setNote] = useState("");
  const [urgent, setUrgent] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [submitError, setSubmitError] = useState<string | null>(null);
  const [lastCreatedId, setLastCreatedId] = useState<string | null>(null);

  const catalog = useEffectiveCatalog(selectedDepartmentKey ?? "housekeeping");
  const stepTopRef = useRef<HTMLDivElement>(null);
  const previousStepRef = useRef<GuestStep | null>(null);

  const selectedDepartment = selectedDepartmentKey
    ? hotel.departments.find((item) => item.key === selectedDepartmentKey)
    : undefined;

  const selectedLines = useMemo(() => {
    return Object.entries(quantities)
      .filter(([, quantity]) => quantity > 0)
      .map(([articleKey, quantity]) => {
        const article = catalog.articles.find((item) => item.key === articleKey);
        return article
          ? { articleKey, name: article.name, quantity }
          : null;
      })
      .filter((line): line is NonNullable<typeof line> => line !== null);
  }, [quantities, catalog.articles]);

  const totalItems = selectedLines.reduce(
    (total, line) => total + line.quantity,
    0,
  );

  // Al avanzar de paso, lleva el foco visual al inicio del bloque de pasos.
  // Solo reacciona a cambios reales de paso (no al montaje ni al doble
  // efecto de StrictMode en desarrollo).
  useEffect(() => {
    const previousStep = previousStepRef.current;
    previousStepRef.current = step;
    if (previousStep === null || previousStep === step) return;
    const node = stepTopRef.current;
    if (!node) return;
    const reduceMotion = window.matchMedia(
      "(prefers-reduced-motion: reduce)",
    ).matches;
    node.scrollIntoView({
      behavior: reduceMotion ? "auto" : "smooth",
      block: "start",
    });
  }, [step]);

  if (!room) return null;

  const stepIndex = STEP_ORDER.indexOf(step);

  const chooseDepartment = (departmentKey: DepartmentKey) => {
    setSelectedDepartmentKey(departmentKey);
    setQuantities({});
    setNote("");
    setUrgent(false);
    setSubmitError(null);
    setStep("items");
  };

  const backToDepartments = () => {
    setSelectedDepartmentKey(null);
    setQuantities({});
    setSubmitError(null);
    setStep("department");
  };

  const updateQuantity = (articleKey: string, delta: number) => {
    setQuantities((previous) => {
      const next = Math.min(
        ITEM_QUANTITY_MAX,
        Math.max(0, (previous[articleKey] ?? 0) + delta),
      );
      const updated = { ...previous };
      if (next === 0) {
        delete updated[articleKey];
      } else {
        updated[articleKey] = next;
      }
      return updated;
    });
  };

  const handleSubmit = async () => {
    if (!selectedDepartmentKey || submitting) return;

    if (selectedLines.length === 0) {
      setSubmitError(t("guest.requiredItemsError"));
      return;
    }

    const trimmedNote = note.trim();
    const parsed = createServiceRequestSchema.safeParse({
      roomId: room.id,
      departmentKey: selectedDepartmentKey,
      priority: urgent ? "urgent" : "normal",
      note: trimmedNote.length > 0 ? trimmedNote : undefined,
      createdBy: hotel.demoGuestId,
      items: selectedLines.map((line) => ({
        articleKey: line.articleKey,
        quantity: line.quantity,
      })),
    });

    if (!parsed.success) {
      setSubmitError(t("guest.createError"));
      return;
    }

    setSubmitting(true);
    setSubmitError(null);
    try {
      const created = await requestsRepository.create(parsed.data);
      setLastCreatedId(created.id);
      setQuantities({});
      setNote("");
      setUrgent(false);
      setStep("success");
    } catch {
      setSubmitError(t("guest.createError"));
    } finally {
      setSubmitting(false);
    }
  };

  const resetFlow = () => {
    setLastCreatedId(null);
    backToDepartments();
  };

  return (
    <div className="mx-auto w-full max-w-xl px-4 pb-20 pt-5 sm:max-w-2xl sm:px-6 sm:pt-8">
      {/* Identidad del hotel de demostración */}
      <header className="relative overflow-hidden rounded-[30px] bg-primary p-5 text-primary-foreground shadow-float sm:p-7">
        <div
          aria-hidden="true"
          className="absolute inset-0 bg-cover bg-center opacity-70"
          style={{ backgroundImage: "url('/images/aurora-arches.svg')" }}
        />
        <div
          aria-hidden="true"
          className="absolute inset-0 bg-gradient-to-br from-[#1f4d3f]/90 via-[#1f4d3f]/70 to-[#14362c]/95"
        />
        <div className="relative">
          <div className="flex items-center justify-between gap-3">
            <span className="inline-flex items-center gap-2 text-[11px] font-semibold uppercase tracking-[0.2em] text-primary-foreground/80">
              <BrandMark className="size-7 rounded-[10px] bg-white/10 ring-white/15" />
              {t("brand.name")}
            </span>
            <span className="inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/10 px-3 py-1 text-[11px] font-semibold backdrop-blur">
              <DoorOpen className="size-3.5" aria-hidden="true" />
              {t("common.roomNumber", { number: room.number })}
            </span>
          </div>

          <div className="mt-5">
            <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-primary-foreground/65">
              {t("guest.eyebrow")}
            </p>
            <h1 className="mt-1.5 font-display text-[30px] font-medium leading-[1.04] tracking-[-0.02em] sm:text-[36px]">
              {hotel.property.name}
            </h1>
            <p className="mt-2 flex items-center gap-1.5 text-xs text-primary-foreground/75">
              <MapPin className="size-3.5" aria-hidden="true" />
              {hotel.property.city}
            </p>
          </div>

          <div className="mt-5 flex items-center justify-between gap-3 rounded-2xl border border-white/15 bg-white/10 px-4 py-3 backdrop-blur">
            <div className="min-w-0">
              <p className="text-[10px] font-semibold uppercase tracking-[0.16em] text-primary-foreground/60">
                {t("guest.roomLabel")}
              </p>
              <p className="mt-0.5 truncate text-sm font-semibold">
                {localize(room.type, locale)}
              </p>
            </div>
            <span className="shrink-0 rounded-full bg-white/15 px-2.5 py-1 text-[10px] font-semibold uppercase tracking-[0.1em] text-primary-foreground/85">
              {t("guest.demoStayLabel")}
            </span>
          </div>
        </div>
      </header>
      <p className="mt-2.5 px-2 text-center text-[11px] leading-relaxed text-muted-foreground">
        {t("guest.demoHint")}
      </p>

      {/* Indicador de pasos */}
      <div ref={stepTopRef} className="scroll-mt-24 pt-6">
        <div className="flex items-end justify-between gap-3 px-1">
          <div>
            <p className="text-[11px] font-semibold uppercase tracking-[0.16em] text-muted-foreground">
              {t("guest.stepOf", { current: stepIndex + 1, total: STEP_ORDER.length })}
            </p>
            <p className="mt-0.5 font-display text-xl font-medium leading-tight text-foreground">
              {t(STEP_LABEL_KEYS[step])}
            </p>
          </div>
        </div>
        <div
          role="group"
          aria-label={t("guest.stepIndicatorLabel")}
          className="mt-3 flex items-center gap-1.5 px-1"
        >
          {STEP_ORDER.map((item, index) => (
            <span
              key={item}
              aria-hidden="true"
              className={cn(
                "h-1.5 flex-1 rounded-full transition-colors duration-300",
                index <= stepIndex ? "bg-primary" : "bg-secondary",
              )}
            />
          ))}
        </div>
      </div>

      <div className="mt-5">
        <AnimatePresence mode="wait" initial={false}>
          <motion.div
            key={step}
            data-step={step}
            initial={{ opacity: 0, y: 10 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={{ duration: 0.2, ease: "easeOut" }}
          >
            {step === "department" ? (
              <div>
                <h2 className="font-display text-[26px] font-medium leading-tight tracking-[-0.02em] text-foreground sm:text-[30px]">
                  {t("guest.welcome")}
                </h2>
                <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
                  {t("guest.subtitle")}
                </p>

                <div className="@container mt-5">
                  <ul className="grid auto-rows-fr grid-cols-1 gap-3 @min-[384px]:grid-cols-2">
                    {hotel.departments
                      .filter((department) => department.isActive)
                      .slice()
                      .sort((a, b) => a.sortOrder - b.sortOrder)
                      .map((department, index) => (
                        <li key={department.key} className="flex">
                          <motion.button
                            type="button"
                            data-department={department.key}
                            onClick={() => chooseDepartment(department.key)}
                            initial={{ opacity: 0, y: 6 }}
                            animate={{ opacity: 1, y: 0 }}
                            transition={{
                              duration: 0.2,
                              delay: Math.min(index * 0.04, 0.12),
                              ease: "easeOut",
                            }}
                            className="group relative flex h-full w-full items-center gap-3.5 rounded-[26px] border border-border/80 bg-card p-4 pr-14 text-left shadow-soft outline-none transition-[transform,border-color,box-shadow] duration-200 hover:-translate-y-0.5 hover:border-[#d2c8b7] hover:shadow-card focus-visible:ring-2 focus-visible:ring-ring/35 active:translate-y-0 active:scale-[0.99] @min-[384px]:flex-col @min-[384px]:items-start @min-[384px]:gap-3 @min-[384px]:pr-4"
                          >
                            <DepartmentIcon
                              departmentKey={department.key}
                              className="size-12 rounded-2xl"
                              iconClassName="size-[22px]"
                            />
                            <span className="min-w-0 flex-1 @min-[384px]:flex-none">
                              <span className="block text-balance break-words font-display text-xl font-medium leading-tight text-foreground @min-[384px]:text-[19px]">
                                {localize(department.name, locale)}
                              </span>
                              <span className="mt-1 block break-words text-xs leading-relaxed text-muted-foreground">
                                {localize(department.description, locale)}
                              </span>
                            </span>
                            <span className="absolute right-4 top-1/2 flex size-9 -translate-y-1/2 items-center justify-center rounded-full bg-secondary/70 text-foreground/70 transition-all duration-200 group-hover:bg-primary group-hover:text-primary-foreground @min-[384px]:top-6 @min-[384px]:size-8 @min-[384px]:translate-y-0">
                              <ChevronRight
                                className="size-4"
                                aria-hidden="true"
                              />
                            </span>
                          </motion.button>
                        </li>
                      ))}
                  </ul>
                </div>
              </div>
            ) : null}

            {step === "items" && selectedDepartment ? (
              <div>
                <button
                  type="button"
                  onClick={backToDepartments}
                  className="inline-flex items-center gap-1.5 rounded-full py-1 pr-3 text-xs font-semibold text-muted-foreground outline-none transition-colors hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/35"
                >
                  <ArrowLeft className="size-3.5" aria-hidden="true" />
                  {t("guest.changeDepartment")}
                </button>

                <div className="mt-3 flex items-start gap-3.5 rounded-[26px] border border-border/80 bg-card p-4 shadow-soft">
                  <DepartmentIcon
                    departmentKey={selectedDepartment.key}
                    className="size-12 rounded-2xl"
                    iconClassName="size-[22px]"
                  />
                  <div className="min-w-0 flex-1">
                    <p className="text-[10px] font-semibold uppercase tracking-[0.16em] text-muted-foreground">
                      {localize(selectedDepartment.name, locale)}
                    </p>
                    <h2 className="mt-0.5 break-words font-display text-[24px] font-medium leading-tight tracking-[-0.02em] text-foreground sm:text-[26px]">
                      {t("guest.selectItemsTitle")}
                    </h2>
                    <p className="mt-1.5 break-words text-xs leading-relaxed text-muted-foreground">
                      {localize(selectedDepartment.description, locale)}
                    </p>
                  </div>
                </div>
                <p className="mt-3 px-1 text-sm leading-relaxed text-muted-foreground">
                  {t("guest.selectItemsSubtitle")}
                </p>

                <div className="@container mt-4">
                  <ul className="grid auto-rows-fr grid-cols-1 gap-2.5 @min-[520px]:grid-cols-2">
                    {catalog.articles.map((article, index) => {
                      const quantity = quantities[article.key] ?? 0;
                      const articleName = localize(article.name, locale);
                      const isSelected = quantity > 0;

                      return (
                        <motion.li
                          key={article.key}
                          data-article={article.key}
                          data-quantity={quantity}
                          initial={{ opacity: 0, y: 6 }}
                          animate={{ opacity: 1, y: 0 }}
                          transition={{
                            duration: 0.18,
                            delay: Math.min(index * 0.025, 0.15),
                            ease: "easeOut",
                          }}
                          className={cn(
                            "flex h-full flex-col gap-3 rounded-[22px] border p-3.5 shadow-soft transition-[background-color,border-color,box-shadow] duration-200 sm:p-4",
                            isSelected
                              ? "border-primary bg-primary-soft shadow-card"
                              : "border-border/80 bg-card",
                          )}
                        >
                          <div className="flex items-start gap-3">
                            <ArticleIcon
                              articleKey={article.key}
                              className={cn(
                                "size-10 rounded-2xl",
                                isSelected
                                  ? "bg-primary text-primary-foreground"
                                  : "bg-secondary/80 text-foreground/70",
                              )}
                            />
                            <div className="min-w-0 flex-1">
                              <p className="break-words text-sm font-semibold leading-snug text-foreground">
                                {articleName}
                              </p>
                              <p
                                className={cn(
                                  "mt-1 break-words text-xs leading-relaxed",
                                  isSelected
                                    ? "text-foreground/75"
                                    : "text-muted-foreground",
                                )}
                              >
                                {localize(article.description, locale)}
                              </p>
                            </div>
                          </div>

                          <div className="mt-auto flex items-center justify-between gap-2">
                            {isSelected ? (
                              <>
                                <span className="inline-flex min-w-0 items-center gap-1.5 text-xs font-semibold text-primary">
                                  <Check
                                    className="size-3.5 shrink-0"
                                    aria-hidden="true"
                                  />
                                  <span className="truncate">
                                    {t("guest.selected")}
                                  </span>
                                </span>
                                <div className="flex shrink-0 items-center gap-0.5 rounded-full border border-border/80 bg-card p-0.5 shadow-soft">
                                  <button
                                    type="button"
                                    onClick={() =>
                                      updateQuantity(article.key, -1)
                                    }
                                    aria-label={t("guest.quantityDecrease", {
                                      item: articleName,
                                    })}
                                    className="flex size-11 items-center justify-center rounded-full text-foreground/75 outline-none transition-colors hover:bg-secondary hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/35"
                                  >
                                    <Minus
                                      className="size-4"
                                      aria-hidden="true"
                                    />
                                  </button>
                                  <motion.span
                                    key={quantity}
                                    initial={{ scale: 0.8, opacity: 0.4 }}
                                    animate={{ scale: 1, opacity: 1 }}
                                    transition={{
                                      duration: 0.15,
                                      ease: "easeOut",
                                    }}
                                    className="w-6 text-center text-sm font-bold tabular-nums text-foreground"
                                    aria-live="polite"
                                  >
                                    {quantity}
                                  </motion.span>
                                  <button
                                    type="button"
                                    onClick={() =>
                                      updateQuantity(article.key, 1)
                                    }
                                    disabled={quantity >= ITEM_QUANTITY_MAX}
                                    aria-label={t("guest.quantityIncrease", {
                                      item: articleName,
                                    })}
                                    className="flex size-11 items-center justify-center rounded-full text-foreground/75 outline-none transition-colors hover:bg-secondary hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/35 disabled:opacity-40"
                                  >
                                    <Plus
                                      className="size-4"
                                      aria-hidden="true"
                                    />
                                  </button>
                                </div>
                              </>
                            ) : (
                              <button
                                type="button"
                                onClick={() => updateQuantity(article.key, 1)}
                                aria-label={t("guest.quantityIncrease", {
                                  item: articleName,
                                })}
                                className="ml-auto inline-flex h-12 shrink-0 items-center gap-1.5 rounded-full border border-border bg-card px-4 text-xs font-semibold text-foreground outline-none transition-colors hover:border-primary hover:text-primary focus-visible:ring-2 focus-visible:ring-ring/35"
                              >
                                <Plus className="size-4" aria-hidden="true" />
                                {t("guest.add")}
                              </button>
                            )}
                          </div>
                        </motion.li>
                      );
                    })}
                  </ul>
                </div>

                <div className="sticky bottom-4 z-20 mt-5 flex items-center gap-3 rounded-[24px] border border-border/80 bg-card/95 p-3.5 pl-4 shadow-float backdrop-blur">
                  <div className="min-w-0 flex-1">
                    <p className="text-[10px] font-semibold uppercase tracking-[0.16em] text-muted-foreground">
                      {t("guest.selectionSummary")}
                    </p>
                    <p className="mt-0.5 truncate text-sm font-semibold text-foreground">
                      {totalItems === 0
                        ? t("guest.emptyItems")
                        : t(
                            totalItems === 1
                              ? "common.item_one"
                              : "common.item_other",
                            { count: totalItems },
                          )}
                    </p>
                  </div>
                  <Button
                    type="button"
                    size="lg"
                    data-testid="guest-continue"
                    disabled={totalItems === 0}
                    onClick={() => setStep("review")}
                    className="shrink-0"
                  >
                    {t("guest.continue")}
                    <ArrowRight aria-hidden="true" />
                  </Button>
                </div>
              </div>
            ) : null}

            {step === "review" && selectedDepartment ? (
              <div>
                <button
                  type="button"
                  onClick={() => setStep("items")}
                  className="inline-flex items-center gap-1.5 rounded-full py-1 pr-3 text-xs font-semibold text-muted-foreground outline-none transition-colors hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring/35"
                >
                  <ArrowLeft className="size-3.5" aria-hidden="true" />
                  {t("guest.adjustItems")}
                </button>

                <h2 className="mt-3 font-display text-[26px] font-medium leading-tight tracking-[-0.02em] text-foreground sm:text-[30px]">
                  {t("guest.reviewTitle")}
                </h2>
                <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
                  {t("guest.reviewSubtitle")}
                </p>

                <div className="mt-5 overflow-hidden rounded-[26px] border border-border/80 bg-card shadow-card">
                  <div className="flex items-center gap-3 border-b border-border/70 bg-background/40 p-4 sm:p-5">
                    <DepartmentIcon
                      departmentKey={selectedDepartment.key}
                      className="size-10 rounded-2xl"
                    />
                    <div className="min-w-0 flex-1">
                      <p className="text-[10px] font-semibold uppercase tracking-[0.16em] text-muted-foreground">
                        {t("guest.reviewDepartment")}
                      </p>
                      <p className="mt-0.5 truncate text-sm font-semibold text-foreground">
                        {localize(selectedDepartment.name, locale)}
                      </p>
                    </div>
                    <span className="inline-flex shrink-0 items-center gap-1.5 rounded-full border border-border bg-card px-2.5 py-1 text-[11px] font-semibold text-muted-foreground">
                      <DoorOpen className="size-3.5" aria-hidden="true" />
                      {t("common.roomNumber", { number: room.number })}
                    </span>
                  </div>

                  <ul className="divide-y divide-border/60 px-4 sm:px-5">
                    {selectedLines.map((line) => (
                      <li
                        key={line.articleKey}
                        className="flex items-center gap-3 py-3"
                      >
                        <ArticleIcon
                          articleKey={line.articleKey}
                          className="size-9 rounded-xl bg-secondary/80 text-foreground/70"
                          iconClassName="size-4"
                        />
                        <span className="min-w-0 flex-1 break-words text-sm font-medium text-foreground">
                          {localize(line.name, locale)}
                        </span>
                        <span className="inline-flex h-7 min-w-8 shrink-0 items-center justify-center rounded-full bg-primary-soft px-2 text-xs font-bold text-primary">
                          {t("guest.unitQuantity", {
                            quantity: line.quantity,
                          })}
                        </span>
                      </li>
                    ))}
                  </ul>

                  <div className="flex items-center justify-between border-t border-border/70 bg-background/40 px-4 py-3 text-xs text-muted-foreground sm:px-5">
                    <span>{t("guest.reviewItems")}</span>
                    <span className="font-semibold text-foreground">
                      {t(
                        totalItems === 1
                          ? "common.item_one"
                          : "common.item_other",
                        { count: totalItems },
                      )}
                    </span>
                  </div>
                </div>

                <div className="mt-4">
                  <div className="flex items-baseline justify-between gap-2">
                    <Label htmlFor="guest-note">{t("guest.noteLabel")}</Label>
                    <span className="text-[11px] tabular-nums text-muted-foreground">
                      {note.length}/{NOTE_MAX_LENGTH}
                    </span>
                  </div>
                  <Textarea
                    id="guest-note"
                    value={note}
                    onChange={(event) => setNote(event.target.value)}
                    maxLength={NOTE_MAX_LENGTH}
                    placeholder={t("guest.notePlaceholder")}
                    rows={3}
                    aria-describedby="guest-note-hint"
                    className="mt-2"
                  />
                  <p
                    id="guest-note-hint"
                    className="mt-1.5 text-[11px] text-muted-foreground"
                  >
                    {t("guest.noteMax", { count: NOTE_MAX_LENGTH })}
                  </p>
                </div>

                <button
                  type="button"
                  role="switch"
                  aria-checked={urgent}
                  onClick={() => setUrgent((value) => !value)}
                  className={cn(
                    "mt-4 flex w-full items-center gap-3 rounded-2xl border p-3.5 text-left outline-none transition-colors focus-visible:ring-2 focus-visible:ring-ring/35 sm:p-4",
                    urgent
                      ? "border-[var(--priority-urgent)] bg-[var(--priority-urgent-soft)]"
                      : "border-border/80 bg-card hover:border-[#d2c8b7]",
                  )}
                >
                  <span
                    className={cn(
                      "flex size-9 shrink-0 items-center justify-center rounded-xl transition-colors",
                      urgent
                        ? "bg-[var(--priority-urgent)] text-white"
                        : "bg-secondary text-muted-foreground",
                    )}
                  >
                    <Flame className="size-4" aria-hidden="true" />
                  </span>
                  <span className="min-w-0 flex-1">
                    <span className="block text-sm font-semibold text-foreground">
                      {t("guest.urgentLabel")}
                    </span>
                    <span className="mt-0.5 block text-xs text-muted-foreground">
                      {t("guest.urgentHint")}
                    </span>
                  </span>
                  <span
                    aria-hidden="true"
                    className={cn(
                      "relative h-6 w-11 shrink-0 rounded-full transition-colors",
                      urgent
                        ? "bg-[var(--priority-urgent)]"
                        : "bg-secondary",
                    )}
                  >
                    <span
                      className={cn(
                        "absolute top-0.5 size-5 rounded-full bg-card shadow-sm transition-all duration-200",
                        urgent ? "left-[22px]" : "left-0.5",
                      )}
                    />
                  </span>
                </button>

                {submitError ? (
                  <p
                    role="alert"
                    className="mt-3 rounded-2xl bg-[var(--priority-urgent-soft)] px-3.5 py-2.5 text-xs font-medium text-[var(--priority-urgent)]"
                  >
                    {submitError}
                  </p>
                ) : null}

                <Button
                  type="button"
                  size="lg"
                  data-testid="guest-submit"
                  onClick={() => void handleSubmit()}
                  disabled={submitting || totalItems === 0}
                  className="mt-5 w-full text-[15px]"
                >
                  {submitting ? (
                    <>
                      <LoaderCircle
                        className="animate-spin"
                        aria-hidden="true"
                      />
                      {t("guest.submitting")}
                    </>
                  ) : (
                    <>
                      {t("guest.submit")}
                      <Send aria-hidden="true" />
                    </>
                  )}
                </Button>
              </div>
            ) : null}

            {step === "success" ? (
              <div
                data-testid="guest-success"
                className="rounded-[30px] border border-border/80 bg-card p-6 text-center shadow-card sm:p-8"
              >
                <motion.div
                  initial={{ scale: 0.6, opacity: 0 }}
                  animate={{ scale: 1, opacity: 1 }}
                  transition={{
                    type: "spring",
                    stiffness: 260,
                    damping: 18,
                    delay: 0.05,
                  }}
                  className="mx-auto flex size-16 items-center justify-center rounded-full bg-primary-soft text-primary"
                >
                  <Check
                    className="size-8"
                    strokeWidth={2.2}
                    aria-hidden="true"
                  />
                </motion.div>

                <h2 className="mt-5 font-display text-[28px] font-medium leading-tight tracking-[-0.02em] text-foreground">
                  {t("guest.successTitle")}
                </h2>
                <p className="mx-auto mt-2.5 max-w-sm text-sm leading-relaxed text-muted-foreground">
                  {t("guest.successBody", {
                    department: selectedDepartment
                      ? localize(selectedDepartment.name, locale)
                      : "",
                  })}
                </p>

                {lastCreatedId ? (
                  <CreatedProtocol
                    requests={roomRequests}
                    requestId={lastCreatedId}
                  />
                ) : null}

                <div className="mt-6">
                  <Button
                    type="button"
                    size="lg"
                    onClick={resetFlow}
                    className="w-full sm:w-auto"
                  >
                    <Plus aria-hidden="true" />
                    {t("guest.newRequest")}
                  </Button>
                </div>
              </div>
            ) : null}
          </motion.div>
        </AnimatePresence>
      </div>

      {step === "department" || step === "success" ? (
        <GuestRequests
          requests={roomRequests}
          highlightId={step === "success" ? lastCreatedId : null}
          className="mt-8"
        />
      ) : null}
    </div>
  );
}

function CreatedProtocol({
  requests,
  requestId,
}: {
  requests: readonly { id: string; code: string }[];
  requestId: string;
}) {
  const { t } = useI18n();
  const created = requests.find((item) => item.id === requestId);
  if (!created) return null;

  return (
    <span className="mt-4 inline-flex items-center gap-2 rounded-full border border-border bg-background/70 px-3.5 py-1.5 text-xs font-semibold text-foreground">
      <span
        aria-hidden="true"
        className="size-1.5 rounded-full bg-[var(--status-pending)]"
      />
      {t("guest.successCode", { code: created.code })}
    </span>
  );
}
