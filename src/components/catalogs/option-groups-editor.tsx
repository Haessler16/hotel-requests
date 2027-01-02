"use client";

import type { ReactNode } from "react";
import { Building2, Plus, Trash2 } from "lucide-react";

import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { useI18n } from "@/lib/i18n/provider";
import { cn } from "@/lib/utils/cn";
import {
  newOptionDraft,
  newOptionGroupDraft,
  slugifyKey,
} from "@/modules/catalogs/admin-logic";
import type {
  OptionDraft,
  OptionGroupDraft,
} from "@/modules/catalogs/admin-types";

interface OptionGroupsEditorProps {
  kind: "variant" | "addon";
  groups: OptionGroupDraft[];
  onChange: (groups: OptionGroupDraft[]) => void;
  currency: string;
  disabled?: boolean;
}

function CompactField({
  label,
  children,
  className,
}: {
  label: string;
  children: ReactNode;
  className?: string;
}) {
  return (
    <label className={cn("flex min-w-0 flex-col gap-1", className)}>
      <span className="text-[11px] font-semibold uppercase tracking-[0.06em] text-muted-foreground">
        {label}
      </span>
      {children}
    </label>
  );
}

function CheckboxField({
  label,
  checked,
  onChange,
  disabled,
  accent = "primary",
}: {
  label: string;
  checked: boolean;
  onChange: (checked: boolean) => void;
  disabled?: boolean;
  accent?: "primary" | "danger";
}) {
  return (
    <label
      className={cn(
        "inline-flex h-9 cursor-pointer select-none items-center gap-2 rounded-xl border border-border/80 bg-card px-2.5 text-xs font-semibold text-foreground transition-colors has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-ring/30",
        checked && accent === "danger" && "border-destructive/30 bg-[var(--priority-urgent-soft)] text-[var(--priority-urgent)]",
        disabled && "cursor-not-allowed opacity-50",
      )}
    >
      <input
        type="checkbox"
        className="size-3.5 accent-[var(--primary)]"
        checked={checked}
        disabled={disabled}
        onChange={(event) => onChange(event.target.checked)}
      />
      {label}
    </label>
  );
}

export function OptionGroupsEditor({
  kind,
  groups,
  onChange,
  currency,
  disabled = false,
}: OptionGroupsEditorProps) {
  const { t } = useI18n();

  const addGroup = () => {
    onChange([
      ...groups,
      newOptionGroupDraft({
        sortOrder: String(groups.length),
        key: "",
        name: "",
      }),
    ]);
  };

  const updateGroup = (
    groupIndex: number,
    patch: Partial<OptionGroupDraft>,
  ) => {
    onChange(
      groups.map((group, index) =>
        index === groupIndex ? { ...group, ...patch } : group,
      ),
    );
  };

  const removeGroup = (groupIndex: number) => {
    onChange(groups.filter((_, index) => index !== groupIndex));
  };

  const addOption = (groupIndex: number) => {
    const group = groups[groupIndex];
    if (!group) return;
    updateGroup(groupIndex, {
      options: [
        ...group.options,
        newOptionDraft({ sortOrder: String(group.options.length) }),
      ],
    });
  };

  const updateOption = (
    groupIndex: number,
    optionIndex: number,
    patch: Partial<OptionDraft>,
  ) => {
    const group = groups[groupIndex];
    if (!group) return;
    updateGroup(groupIndex, {
      options: group.options.map((option, index) =>
        index === optionIndex ? { ...option, ...patch } : option,
      ),
    });
  };

  const removeOption = (groupIndex: number, optionIndex: number) => {
    const group = groups[groupIndex];
    if (!group) return;
    updateGroup(groupIndex, {
      options: group.options.filter((_, index) => index !== optionIndex),
    });
  };

  return (
    <div className="flex flex-col gap-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h3 className="text-sm font-semibold text-foreground">
          {t(
            kind === "variant"
              ? "catalogAdmin.dialog.variants"
              : "catalogAdmin.dialog.addons",
          )}
        </h3>
        <Button
          type="button"
          variant="outline"
          size="sm"
          disabled={disabled}
          onClick={addGroup}
        >
          <Plus aria-hidden="true" />
          {t(
            kind === "variant"
              ? "catalogAdmin.dialog.addVariantGroup"
              : "catalogAdmin.dialog.addAddonGroup",
          )}
        </Button>
      </div>

      {groups.length === 0 ? (
        <p className="rounded-2xl border border-dashed border-border/80 bg-card/60 px-4 py-3 text-xs text-muted-foreground">
          {t(
            kind === "variant"
              ? "catalogAdmin.dialog.noVariantGroups"
              : "catalogAdmin.dialog.noAddonGroups",
          )}
        </p>
      ) : null}

      <div className="flex flex-col gap-3">
        {groups.map((group, groupIndex) => {
          const isOrganizationGroup =
            group.origin === "organization" && !group.isNew;
          const groupTitle =
            group.name.trim() ||
            group.key.trim() ||
            `#${groupIndex + 1}`;
          return (
            <div
              key={`${group.key || "new"}-${groupIndex}`}
              className="rounded-2xl border border-border/80 bg-secondary/20 p-3.5"
            >
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex min-w-0 items-center gap-2">
                  <span
                    aria-hidden="true"
                    className="flex size-6 shrink-0 items-center justify-center rounded-full bg-primary-soft text-[11px] font-bold text-primary"
                  >
                    {groupIndex + 1}
                  </span>
                  <p className="truncate text-sm font-semibold text-foreground">
                    {groupTitle}
                  </p>
                </div>
                {!isOrganizationGroup ? (
                  <Button
                    type="button"
                    variant="ghost"
                    size="sm"
                    disabled={disabled}
                    className="text-destructive hover:bg-[var(--priority-urgent-soft)] hover:text-destructive"
                    onClick={() => removeGroup(groupIndex)}
                  >
                    <Trash2 aria-hidden="true" />
                    {t("catalogAdmin.dialog.removeGroup")}
                  </Button>
                ) : null}
              </div>

              {isOrganizationGroup ? (
                <p className="mt-2 flex items-start gap-1.5 rounded-xl bg-card px-3 py-2 text-[11px] leading-relaxed text-muted-foreground">
                  <Building2
                    className="mt-0.5 size-3.5 shrink-0 text-primary"
                    aria-hidden="true"
                  />
                  {t("catalogAdmin.dialog.groupOriginOrg")}
                </p>
              ) : null}

              <div className="mt-3 grid gap-2.5 sm:grid-cols-2">
                <CompactField label={t("catalogAdmin.dialog.groupName")}>
                  <Input
                    className="h-9 rounded-xl px-3 text-xs"
                    value={group.name}
                    disabled={disabled}
                    maxLength={160}
                    onChange={(event) =>
                      updateGroup(groupIndex, { name: event.target.value })
                    }
                    onBlur={() => {
                      if (group.isNew && !group.key.trim() && group.name.trim()) {
                        updateGroup(groupIndex, {
                          key: slugifyKey(group.name),
                        });
                      }
                    }}
                  />
                </CompactField>
                <CompactField label={t("catalogAdmin.dialog.groupKey")}>
                  <Input
                    className="h-9 rounded-xl px-3 font-mono text-xs"
                    value={group.key}
                    disabled={disabled || !group.isNew}
                    maxLength={60}
                    onChange={(event) =>
                      updateGroup(groupIndex, { key: event.target.value })
                    }
                  />
                </CompactField>
                <CompactField
                  label={`${t("catalogAdmin.dialog.nameTranslations")} · ${t(
                    "catalogAdmin.dialog.localeEs",
                  )}`}
                >
                  <Input
                    className="h-9 rounded-xl px-3 text-xs"
                    value={group.nameTranslationsEs}
                    disabled={disabled}
                    maxLength={160}
                    onChange={(event) =>
                      updateGroup(groupIndex, {
                        nameTranslationsEs: event.target.value,
                      })
                    }
                  />
                </CompactField>
                <CompactField
                  label={`${t("catalogAdmin.dialog.nameTranslations")} · ${t(
                    "catalogAdmin.dialog.localeEn",
                  )}`}
                >
                  <Input
                    className="h-9 rounded-xl px-3 text-xs"
                    value={group.nameTranslationsEn}
                    disabled={disabled}
                    maxLength={160}
                    onChange={(event) =>
                      updateGroup(groupIndex, {
                        nameTranslationsEn: event.target.value,
                      })
                    }
                  />
                </CompactField>
                <CompactField
                  label={t("catalogAdmin.dialog.groupDescription")}
                  className="sm:col-span-2"
                >
                  <Input
                    className="h-9 rounded-xl px-3 text-xs"
                    value={group.description}
                    disabled={disabled}
                    maxLength={500}
                    onChange={(event) =>
                      updateGroup(groupIndex, {
                        description: event.target.value,
                      })
                    }
                  />
                </CompactField>
              </div>

              <div className="mt-3 flex flex-wrap items-end gap-2">
                <CheckboxField
                  label={t("catalogAdmin.dialog.groupRequired")}
                  checked={group.isRequired}
                  disabled={disabled}
                  onChange={(checked) =>
                    updateGroup(groupIndex, {
                      isRequired: checked,
                      minSelections: checked
                        ? Number(group.minSelections) >= 1
                          ? group.minSelections
                          : "1"
                        : "0",
                    })
                  }
                />
                <CheckboxField
                  label={t("catalogAdmin.dialog.groupActive")}
                  checked={group.isActive}
                  disabled={disabled}
                  onChange={(checked) =>
                    updateGroup(groupIndex, { isActive: checked })
                  }
                />
                <CompactField
                  label={t("catalogAdmin.dialog.groupMin")}
                  className="w-20"
                >
                  <Input
                    type="number"
                    min={0}
                    max={50}
                    className="h-9 rounded-xl px-3 text-xs"
                    value={group.minSelections}
                    disabled={disabled}
                    onChange={(event) =>
                      updateGroup(groupIndex, {
                        minSelections: event.target.value,
                      })
                    }
                  />
                </CompactField>
                <CompactField
                  label={t("catalogAdmin.dialog.groupMax")}
                  className="w-20"
                >
                  <Input
                    type="number"
                    min={1}
                    max={50}
                    className="h-9 rounded-xl px-3 text-xs"
                    value={group.maxSelections}
                    disabled={disabled}
                    onChange={(event) =>
                      updateGroup(groupIndex, {
                        maxSelections: event.target.value,
                      })
                    }
                  />
                </CompactField>
                <CompactField
                  label={t("catalogAdmin.dialog.sortOrder")}
                  className="w-24"
                >
                  <Input
                    type="number"
                    min={0}
                    max={10000}
                    className="h-9 rounded-xl px-3 text-xs"
                    value={group.sortOrder}
                    disabled={disabled}
                    onChange={(event) =>
                      updateGroup(groupIndex, {
                        sortOrder: event.target.value,
                      })
                    }
                  />
                </CompactField>
              </div>

              <div className="mt-4 flex flex-col gap-2.5 border-t border-border/60 pt-3.5">
                {group.options.length === 0 ? (
                  <p className="text-xs text-muted-foreground">
                    {t("catalogAdmin.dialog.noOptions")}
                  </p>
                ) : null}

                {group.options.map((option, optionIndex) => {
                  const priceLabel =
                    kind === "variant"
                      ? t("catalogAdmin.dialog.optionPriceVariant", {
                          currency,
                        })
                      : t("catalogAdmin.dialog.optionPriceAddon", {
                          currency,
                        });
                  return (
                    <div
                      key={`${option.key || "new"}-${optionIndex}`}
                      className="rounded-2xl border border-border/70 bg-card p-3"
                    >
                      <div className="flex items-center justify-between gap-2">
                        <p className="truncate text-xs font-semibold text-foreground/85">
                          {option.name.trim() ||
                            option.key.trim() ||
                            `#${optionIndex + 1}`}
                        </p>
                        <Button
                          type="button"
                          variant="ghost"
                          size="icon-xs"
                          disabled={disabled}
                          aria-label={t("catalogAdmin.dialog.removeOption")}
                          title={t("catalogAdmin.dialog.removeOption")}
                          className="text-destructive hover:bg-[var(--priority-urgent-soft)]"
                          onClick={() =>
                            removeOption(groupIndex, optionIndex)
                          }
                        >
                          <Trash2 aria-hidden="true" />
                        </Button>
                      </div>

                      <div className="mt-2 grid gap-2.5 sm:grid-cols-2">
                        <CompactField
                          label={t("catalogAdmin.dialog.optionName")}
                        >
                          <Input
                            className="h-9 rounded-xl px-3 text-xs"
                            value={option.name}
                            disabled={disabled}
                            maxLength={160}
                            onChange={(event) =>
                              updateOption(groupIndex, optionIndex, {
                                name: event.target.value,
                              })
                            }
                            onBlur={() => {
                              if (
                                option.isNew &&
                                !option.key.trim() &&
                                option.name.trim()
                              ) {
                                updateOption(groupIndex, optionIndex, {
                                  key: slugifyKey(option.name),
                                });
                              }
                            }}
                          />
                        </CompactField>
                        <CompactField
                          label={t("catalogAdmin.dialog.optionKey")}
                        >
                          <Input
                            className="h-9 rounded-xl px-3 font-mono text-xs"
                            value={option.key}
                            disabled={disabled || !option.isNew}
                            maxLength={60}
                            onChange={(event) =>
                              updateOption(groupIndex, optionIndex, {
                                key: event.target.value,
                              })
                            }
                          />
                        </CompactField>
                        <CompactField
                          label={`${t("catalogAdmin.dialog.nameTranslations")} · ${t(
                            "catalogAdmin.dialog.localeEs",
                          )}`}
                        >
                          <Input
                            className="h-9 rounded-xl px-3 text-xs"
                            value={option.nameTranslationsEs}
                            disabled={disabled}
                            maxLength={160}
                            onChange={(event) =>
                              updateOption(groupIndex, optionIndex, {
                                nameTranslationsEs: event.target.value,
                              })
                            }
                          />
                        </CompactField>
                        <CompactField
                          label={`${t("catalogAdmin.dialog.nameTranslations")} · ${t(
                            "catalogAdmin.dialog.localeEn",
                          )}`}
                        >
                          <Input
                            className="h-9 rounded-xl px-3 text-xs"
                            value={option.nameTranslationsEn}
                            disabled={disabled}
                            maxLength={160}
                            onChange={(event) =>
                              updateOption(groupIndex, optionIndex, {
                                nameTranslationsEn: event.target.value,
                              })
                            }
                          />
                        </CompactField>
                        <CompactField
                          label={t("catalogAdmin.dialog.description")}
                        >
                          <Input
                            className="h-9 rounded-xl px-3 text-xs"
                            value={option.description}
                            disabled={disabled}
                            maxLength={500}
                            onChange={(event) =>
                              updateOption(groupIndex, optionIndex, {
                                description: event.target.value,
                              })
                            }
                          />
                        </CompactField>
                        <CompactField label={priceLabel}>
                          <Input
                            inputMode="decimal"
                            className="h-9 rounded-xl px-3 text-xs"
                            placeholder="0.00"
                            value={option.price}
                            disabled={disabled}
                            onChange={(event) =>
                              updateOption(groupIndex, optionIndex, {
                                price: event.target.value,
                              })
                            }
                          />
                        </CompactField>
                        <CompactField
                          label={t("catalogAdmin.dialog.sortOrder")}
                        >
                          <Input
                            type="number"
                            min={0}
                            max={10000}
                            className="h-9 rounded-xl px-3 text-xs"
                            value={option.sortOrder}
                            disabled={disabled}
                            onChange={(event) =>
                              updateOption(groupIndex, optionIndex, {
                                sortOrder: event.target.value,
                              })
                            }
                          />
                        </CompactField>
                        <div className="flex flex-wrap items-end gap-2">
                          <CheckboxField
                            label={t("catalogAdmin.dialog.optionAvailable")}
                            checked={option.isAvailable}
                            disabled={disabled}
                            onChange={(checked) =>
                              updateOption(groupIndex, optionIndex, {
                                isAvailable: checked,
                              })
                            }
                          />
                          <CheckboxField
                            label={t("catalogAdmin.dialog.optionActive")}
                            checked={option.isActive}
                            disabled={disabled}
                            onChange={(checked) =>
                              updateOption(groupIndex, optionIndex, {
                                isActive: checked,
                              })
                            }
                          />
                        </div>
                      </div>
                    </div>
                  );
                })}

                <div>
                  <Button
                    type="button"
                    variant="ghost"
                    size="sm"
                    disabled={disabled}
                    onClick={() => addOption(groupIndex)}
                  >
                    <Plus aria-hidden="true" />
                    {t("catalogAdmin.dialog.addOption")}
                  </Button>
                </div>
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
