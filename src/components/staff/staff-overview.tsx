"use client";

import Link from "next/link";
import {
  ArrowRight,
  Building2,
  CheckCircle2,
  Eye,
  KeyRound,
  Layers3,
  ShieldCheck,
  UserRound,
} from "lucide-react";

import { DepartmentIcon } from "@/components/shared/department-icon";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { canManageDepartment } from "@/lib/authorization/capabilities";
import type { TranslationKey } from "@/lib/i18n/dictionaries";
import { useI18n } from "@/lib/i18n/provider";
import { toPresentationDepartmentKey } from "@/modules/catalogs/admin-logic";
import { useStaffShellContext } from "./staff-app-shell";

export function StaffOverview() {
  const { t } = useI18n();
  const { context } = useStaffShellContext();

  const propertyNameById = new Map(
    context.properties.map((property) => [property.id, property.name]),
  );
  const canManageAny = context.departments.some((department) =>
    canManageDepartment(context, department.id),
  );
  const initials = context.user.profile.displayName
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((part) => part[0]?.toUpperCase() ?? "")
    .join("");

  return (
    <div className="mx-auto w-full max-w-7xl px-4 py-8 sm:px-8 sm:py-10">
      <div className="flex flex-col gap-5 lg:flex-row lg:items-end lg:justify-between">
        <div className="max-w-2xl">
          <p className="text-[11px] font-semibold uppercase tracking-[0.18em] text-muted-foreground">
            {t("staff.overview.eyebrow")}
          </p>
          <h1 className="mt-2 font-display text-[34px] font-medium leading-tight tracking-[-0.025em] text-foreground sm:text-[40px]">
            {t("staff.overview.title")}
          </h1>
          <p className="mt-3 text-sm leading-relaxed text-muted-foreground sm:text-base">
            {t("staff.overview.subtitle")}
          </p>
        </div>
        <Button asChild size="lg" className="group shrink-0 self-start lg:self-auto">
          <Link href="/app/catalogs">
            {canManageAny
              ? t("staff.overview.manageCatalogs")
              : t("staff.overview.readOnlyCatalogs")}
            <ArrowRight
              aria-hidden="true"
              className="transition-transform duration-200 group-hover:translate-x-0.5"
            />
          </Link>
        </Button>
      </div>

      <div className="mt-8 grid gap-5 lg:grid-cols-[1.05fr_0.95fr]">
        <Card className="overflow-hidden">
          <CardHeader>
            <div className="flex items-center gap-2 text-primary">
              <UserRound className="size-4" aria-hidden="true" />
              <CardTitle className="text-xl">
                {t("staff.overview.profile")}
              </CardTitle>
            </div>
          </CardHeader>
          <CardContent className="mt-4 flex flex-col gap-5">
            <div className="flex items-center gap-4 rounded-3xl border border-border/70 bg-secondary/35 p-4">
              <span
                aria-hidden="true"
                className="flex size-14 shrink-0 items-center justify-center rounded-2xl bg-primary font-display text-xl font-medium text-primary-foreground shadow-soft"
              >
                {initials || "HR"}
              </span>
              <div className="min-w-0">
                <p className="truncate text-base font-semibold text-foreground">
                  {context.user.profile.displayName}
                </p>
                <p className="truncate text-sm text-muted-foreground">
                  {context.user.email}
                </p>
                <p className="mt-1 inline-flex items-center gap-1.5 text-xs font-semibold text-[var(--success)]">
                  <CheckCircle2 className="size-3.5" aria-hidden="true" />
                  {t("catalogAdmin.status.active")}
                </p>
              </div>
            </div>

            <div>
              <p className="flex items-center gap-2 text-xs font-semibold uppercase tracking-[0.12em] text-muted-foreground">
                <KeyRound className="size-3.5" aria-hidden="true" />
                {t("staff.overview.roles")}
              </p>
              <div className="mt-2.5 flex flex-wrap gap-2">
                {context.roles.length > 0 ? (
                  context.roles.map((role) => (
                    <Badge key={role.id} variant="accent" size="lg">
                      {t(`roles.${role.roleKey}` as TranslationKey)}
                    </Badge>
                  ))
                ) : (
                  <p className="text-sm text-muted-foreground">
                    {t("staff.overview.noRoles")}
                  </p>
                )}
              </div>
            </div>

            <p className="flex items-start gap-2 rounded-2xl bg-primary-soft/60 px-4 py-3 text-xs leading-relaxed text-primary">
              <ShieldCheck
                className="mt-0.5 size-4 shrink-0"
                aria-hidden="true"
              />
              {t("staff.overview.sessionNote")}
            </p>
          </CardContent>
        </Card>

        <div className="flex flex-col gap-5">
          <Card>
            <CardHeader>
              <div className="flex items-center gap-2 text-primary">
                <Building2 className="size-4" aria-hidden="true" />
                <CardTitle className="text-xl">
                  {t("staff.overview.properties")}
                </CardTitle>
              </div>
            </CardHeader>
            <CardContent className="mt-3">
              {context.properties.length > 0 ? (
                <ul className="flex flex-col gap-2">
                  {context.properties.map((property) => (
                    <li
                      key={property.id}
                      className="flex items-center justify-between gap-3 rounded-2xl border border-border/70 bg-card px-4 py-3"
                    >
                      <div className="min-w-0">
                        <p className="truncate text-sm font-semibold text-foreground">
                          {property.name}
                        </p>
                        {property.code ? (
                          <p className="text-xs text-muted-foreground">
                            {property.code}
                          </p>
                        ) : null}
                      </div>
                      <Badge variant="success" size="sm">
                        {t("catalogAdmin.status.active")}
                      </Badge>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="text-sm text-muted-foreground">
                  {t("staff.overview.noProperties")}
                </p>
              )}
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <div className="flex items-center gap-2 text-primary">
                <Layers3 className="size-4" aria-hidden="true" />
                <CardTitle className="text-xl">
                  {t("staff.overview.departments")}
                </CardTitle>
              </div>
              <CardDescription>
                {t("catalogAdmin.subtitle")}
              </CardDescription>
            </CardHeader>
            <CardContent className="mt-3">
              {context.departments.length > 0 ? (
                <ul className="flex flex-col gap-2">
                  {context.departments.map((department) => {
                    const canManage = canManageDepartment(
                      context,
                      department.id,
                    );
                    return (
                      <li
                        key={department.id}
                        className="flex items-center justify-between gap-3 rounded-2xl border border-border/70 bg-card px-3.5 py-3"
                      >
                        <div className="flex min-w-0 items-center gap-3">
                          <DepartmentIcon
                            departmentKey={toPresentationDepartmentKey(
                              department.departmentKey,
                            )}
                            className="size-9 rounded-xl"
                            iconClassName="size-4"
                          />
                          <div className="min-w-0">
                            <p className="truncate text-sm font-semibold text-foreground">
                              {department.displayName}
                            </p>
                            <p className="truncate text-xs text-muted-foreground">
                              {propertyNameById.get(department.propertyId) ?? ""}
                            </p>
                          </div>
                        </div>
                        <Badge
                          variant={canManage ? "success" : "outline"}
                          size="sm"
                          className="gap-1"
                        >
                          {canManage ? (
                            <CheckCircle2
                              className="size-3"
                              aria-hidden="true"
                            />
                          ) : (
                            <Eye className="size-3" aria-hidden="true" />
                          )}
                          {canManage
                            ? t("catalogAdmin.manageAllowed")
                            : t("catalogAdmin.readOnly")}
                        </Badge>
                      </li>
                    );
                  })}
                </ul>
              ) : (
                <p className="text-sm text-muted-foreground">
                  {t("staff.overview.noDepartments")}
                </p>
              )}
            </CardContent>
          </Card>
        </div>
      </div>
    </div>
  );
}
