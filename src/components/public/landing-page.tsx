"use client";

import Link from "next/link";
import { motion } from "framer-motion";
import {
  ArrowRight,
  ArrowUpRight,
  BedDouble,
  BellRing,
  Building2,
  Clock3,
  ConciergeBell,
  Languages,
  LayoutGrid,
  ShieldCheck,
  Smartphone,
  Sparkles,
  type LucideIcon,
} from "lucide-react";

import { Button } from "@/components/ui/button";
import { useI18n } from "@/lib/i18n/provider";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { cn } from "@/lib/utils/cn";

interface ExperienceCard {
  href: string;
  number: string;
  icon: LucideIcon;
  eyebrowKey: TranslationKey;
  titleKey: TranslationKey;
  descriptionKey: TranslationKey;
  tileClass: string;
  barClass: string;
}

const EXPERIENCE_CARDS: readonly ExperienceCard[] = [
  {
    href: "/demo/guest",
    number: "01",
    icon: BedDouble,
    eyebrowKey: "landing.card.guest.eyebrow",
    titleKey: "landing.card.guest.title",
    descriptionKey: "landing.card.guest.description",
    tileClass:
      "bg-[var(--dept-housekeeping-soft)] text-[var(--dept-housekeeping-ink)]",
    barClass: "bg-[var(--dept-housekeeping)]",
  },
  {
    href: "/demo/department",
    number: "02",
    icon: LayoutGrid,
    eyebrowKey: "landing.card.department.eyebrow",
    titleKey: "landing.card.department.title",
    descriptionKey: "landing.card.department.description",
    tileClass:
      "bg-[var(--dept-maintenance-soft)] text-[var(--dept-maintenance-ink)]",
    barClass: "bg-[var(--dept-maintenance)]",
  },
  {
    href: "/demo/reception",
    number: "03",
    icon: ConciergeBell,
    eyebrowKey: "landing.card.reception.eyebrow",
    titleKey: "landing.card.reception.title",
    descriptionKey: "landing.card.reception.description",
    tileClass:
      "bg-[var(--dept-room-service-soft)] text-[var(--dept-room-service-ink)]",
    barClass: "bg-[var(--dept-room-service)]",
  },
];

const PILLARS: ReadonlyArray<{
  icon: LucideIcon;
  titleKey: TranslationKey;
  bodyKey: TranslationKey;
}> = [
  {
    icon: Building2,
    titleKey: "landing.pillars.multiTenant.title",
    bodyKey: "landing.pillars.multiTenant.body",
  },
  {
    icon: Languages,
    titleKey: "landing.pillars.i18n.title",
    bodyKey: "landing.pillars.i18n.body",
  },
  {
    icon: Smartphone,
    titleKey: "landing.pillars.pwa.title",
    bodyKey: "landing.pillars.pwa.body",
  },
];

export function LandingPage() {
  const { t } = useI18n();

  return (
    <>
      {/* ── Hero ─────────────────────────────────────────────────────── */}
      <section className="relative overflow-hidden">
        <div className="mx-auto grid w-full max-w-7xl items-center gap-14 px-4 pb-16 pt-10 sm:px-8 sm:pt-14 lg:grid-cols-[1.02fr_0.98fr] lg:gap-10 lg:pb-24 lg:pt-20">
          <motion.div
            initial={{ opacity: 0, y: 14 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.5, ease: [0.22, 1, 0.36, 1] }}
            className="relative z-10"
          >
            <span className="inline-flex items-center gap-2 rounded-full border border-border/90 bg-card/70 px-3.5 py-1.5 text-[11px] font-semibold uppercase tracking-[0.16em] text-muted-foreground shadow-soft backdrop-blur">
              <span
                aria-hidden="true"
                className="size-1.5 rounded-full bg-[var(--terracotta)]"
              />
              {t("landing.eyebrow")}
            </span>

            <h1 className="mt-6 font-display text-[clamp(2.65rem,6vw,4.65rem)] font-medium leading-[0.98] tracking-[-0.035em] text-foreground">
              {t("landing.titleLine1")}
              <span className="mt-1 block italic text-primary">
                {t("landing.titleLine2")}
              </span>
            </h1>

            <p className="mt-6 max-w-xl text-base leading-relaxed text-muted-foreground sm:text-lg">
              {t("landing.subtitle")}
            </p>

            <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
              <Button asChild size="lg" className="group">
                <Link href="/demo/guest">
                  <BedDouble aria-hidden="true" />
                  {t("landing.ctaGuest")}
                  <ArrowRight
                    aria-hidden="true"
                    className="transition-transform duration-200 group-hover:translate-x-0.5"
                  />
                </Link>
              </Button>
              <Button asChild size="lg" variant="outline">
                <Link href="/demo/reception">
                  <LayoutGrid aria-hidden="true" />
                  {t("landing.ctaReception")}
                </Link>
              </Button>
            </div>

            <p className="mt-6 flex items-start gap-2 text-xs leading-relaxed text-muted-foreground">
              <ShieldCheck
                aria-hidden="true"
                className="mt-0.5 size-4 shrink-0 text-primary/70"
              />
              {t("landing.note")}
            </p>
          </motion.div>

          {/* Composición visual */}
          <motion.div
            initial={{ opacity: 0, y: 20, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            transition={{ duration: 0.6, delay: 0.08, ease: [0.22, 1, 0.36, 1] }}
            className="relative mx-auto w-full max-w-[430px] lg:mr-2"
          >
            <div
              role="img"
              aria-label={t("landing.heroVisualLabel")}
              className="relative aspect-[4/5] w-full overflow-hidden rounded-[36px] border border-white/10 shadow-float"
            >
              <div
                aria-hidden="true"
                className="absolute inset-0 bg-cover bg-center"
                style={{
                  backgroundImage: "url('/images/aurora-arches.svg')",
                }}
              />
              <div
                aria-hidden="true"
                className="absolute inset-0 bg-gradient-to-b from-[#0e2a22]/0 via-transparent to-[#0e2a22]/55"
              />

              <span className="absolute left-4 top-4 inline-flex items-center gap-1.5 rounded-full border border-white/15 bg-white/10 px-3 py-1.5 text-[10px] font-semibold uppercase tracking-[0.16em] text-[#f7f1e5] backdrop-blur-md">
                <span className="relative flex size-1.5" aria-hidden="true">
                  <span className="absolute inline-flex size-full rounded-full bg-[#e8b877] opacity-70 motion-safe:animate-ping" />
                  <span className="relative inline-flex size-1.5 rounded-full bg-[#f0c78d]" />
                </span>
                {t("landing.preview.badge")}
              </span>

              <div className="pointer-events-none absolute inset-x-0 top-[39%] flex flex-col items-center px-4 text-center text-[#f7f1e5]">
                <span className="font-display text-[64px] font-light italic leading-none tracking-[-0.02em] drop-shadow-[0_6px_20px_rgba(0,0,0,0.28)] sm:text-[76px]">
                  {t("brand.name")}
                </span>
                <span className="mt-3 text-[10px] font-semibold uppercase tracking-[0.28em] text-[#f7f1e5]/75">
                  {t("landing.visual.caption")}
                </span>
              </div>

              {/* Tarjeta: solicitud */}
              <motion.div
                animate={{ y: [0, -7, 0] }}
                transition={{
                  duration: 7,
                  repeat: Infinity,
                  ease: "easeInOut",
                }}
                className="absolute left-4 right-10 top-[16%] rounded-[22px] border border-white/60 bg-[#fffdf9]/95 p-4 shadow-float backdrop-blur sm:left-5 sm:right-14"
              >
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-center gap-2.5">
                    <span className="flex size-9 shrink-0 items-center justify-center rounded-xl bg-[var(--dept-housekeeping-soft)] text-[var(--dept-housekeeping-ink)]">
                      <Sparkles className="size-4" aria-hidden="true" />
                    </span>
                    <div className="min-w-0">
                      <p className="text-[10px] font-semibold uppercase tracking-[0.14em] text-muted-foreground">
                        {t("landing.preview.departmentLabel")}
                      </p>
                      <p className="truncate text-sm font-semibold text-foreground">
                        {t("landing.preview.requestTitle")}
                      </p>
                    </div>
                  </div>
                  <span className="shrink-0 rounded-full bg-[var(--status-on-the-way-soft)] px-2 py-0.5 text-[10px] font-semibold text-[var(--status-on-the-way)]">
                    {t("landing.preview.statusLabel")}
                  </span>
                </div>
                <p className="mt-3 text-xs leading-relaxed text-muted-foreground">
                  {t("landing.preview.requestItems")}
                </p>
                <div className="mt-3 flex items-center justify-between border-t border-border/70 pt-2.5 text-[11px] text-muted-foreground">
                  <span className="font-semibold text-foreground/80">
                    {t("landing.preview.room", { number: "304" })}
                  </span>
                  <span className="inline-flex items-center gap-1">
                    <Clock3 className="size-3" aria-hidden="true" />
                    {t("landing.preview.time")}
                  </span>
                </div>
              </motion.div>

              {/* Tarjeta: notificación */}
              <motion.div
                animate={{ y: [0, 6, 0] }}
                transition={{
                  duration: 8,
                  repeat: Infinity,
                  ease: "easeInOut",
                  delay: 0.5,
                }}
                className="absolute bottom-[7%] left-10 right-4 rounded-[22px] border border-white/60 bg-[#fffdf9]/95 p-4 shadow-float backdrop-blur sm:left-14 sm:right-5"
              >
                <div className="flex gap-3">
                  <span className="flex size-9 shrink-0 items-center justify-center rounded-xl bg-accent text-accent-foreground">
                    <BellRing className="size-4" aria-hidden="true" />
                  </span>
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center justify-between gap-2">
                      <p className="text-[10px] font-bold uppercase tracking-[0.16em] text-[#a86a24]">
                        {t("notifications.type.new_request")}
                      </p>
                      <span
                        aria-hidden="true"
                        className="size-1.5 rounded-full bg-[#c26a4a]"
                      />
                    </div>
                    <p className="mt-0.5 text-sm font-semibold text-foreground">
                      {t("landing.preview.notificationTitle")}
                    </p>
                    <p className="text-xs text-muted-foreground">
                      {t("landing.preview.notificationBody")}
                    </p>
                    <p className="mt-1 text-[10px] text-muted-foreground/80">
                      {t("landing.preview.time")}
                    </p>
                  </div>
                </div>
              </motion.div>
            </div>
          </motion.div>
        </div>
      </section>

      {/* ── Experiencias ─────────────────────────────────────────────── */}
      <section className="mx-auto w-full max-w-7xl px-4 pb-16 sm:px-8 sm:pb-20">
        <div className="mx-auto max-w-2xl text-center">
          <h2 className="font-display text-3xl font-medium tracking-[-0.02em] text-foreground sm:text-4xl">
            {t("landing.experiencesTitle")}
          </h2>
          <p className="mt-3 text-sm leading-relaxed text-muted-foreground sm:text-base">
            {t("landing.experiencesSubtitle")}
          </p>
        </div>

        <div className="mt-10 grid gap-5 md:grid-cols-3">
          {EXPERIENCE_CARDS.map((card) => {
            const Icon = card.icon;
            return (
              <Link
                key={card.href}
                href={card.href}
                className="group relative flex h-full flex-col overflow-hidden rounded-[28px] border border-border/80 bg-card p-6 shadow-soft outline-none transition-all duration-300 hover:-translate-y-1 hover:shadow-card focus-visible:ring-2 focus-visible:ring-ring/40 sm:p-7"
              >
                <div className="flex items-start justify-between">
                  <span
                    className={cn(
                      "flex size-12 items-center justify-center rounded-2xl",
                      card.tileClass,
                    )}
                  >
                    <Icon className="size-5" aria-hidden="true" />
                  </span>
                  <span
                    aria-hidden="true"
                    className="font-display text-5xl font-light leading-none text-foreground/10"
                  >
                    {card.number}
                  </span>
                </div>

                <p className="mt-6 text-[11px] font-semibold uppercase tracking-[0.18em] text-muted-foreground">
                  {t(card.eyebrowKey)}
                </p>
                <h3 className="mt-2 font-display text-[25px] font-medium leading-tight tracking-[-0.015em] text-foreground">
                  {t(card.titleKey)}
                </h3>
                <p className="mt-3 flex-1 text-sm leading-relaxed text-muted-foreground">
                  {t(card.descriptionKey)}
                </p>

                <span className="mt-6 inline-flex items-center gap-1.5 text-sm font-semibold text-primary">
                  {t("landing.card.cta")}
                  <ArrowUpRight
                    aria-hidden="true"
                    className="size-4 transition-transform duration-200 group-hover:-translate-y-0.5 group-hover:translate-x-0.5"
                  />
                </span>

                <span
                  aria-hidden="true"
                  className={cn(
                    "absolute inset-x-0 bottom-0 h-1 origin-left scale-x-0 transition-transform duration-300 group-hover:scale-x-100",
                    card.barClass,
                  )}
                />
              </Link>
            );
          })}
        </div>
      </section>

      {/* ── Pilares técnicos ─────────────────────────────────────────── */}
      <section className="mx-auto w-full max-w-7xl px-4 pb-20 sm:px-8 sm:pb-24">
        <div className="grid gap-6 rounded-[32px] border border-border/70 bg-card/60 p-6 shadow-soft backdrop-blur sm:p-8 md:grid-cols-3 md:gap-0 md:divide-x md:divide-border/70">
          {PILLARS.map((pillar) => {
            const Icon = pillar.icon;
            return (
              <div
                key={pillar.titleKey}
                className="flex flex-col gap-2 md:px-7 md:first:pl-0 md:last:pr-0"
              >
                <span className="flex size-9 items-center justify-center rounded-full bg-primary-soft text-primary">
                  <Icon className="size-4" aria-hidden="true" />
                </span>
                <h3 className="mt-1 text-sm font-semibold text-foreground">
                  {t(pillar.titleKey)}
                </h3>
                <p className="text-sm leading-relaxed text-muted-foreground">
                  {t(pillar.bodyKey)}
                </p>
              </div>
            );
          })}
        </div>
      </section>
    </>
  );
}
