"use client";

import { RotateCcw } from "lucide-react";

import { Button } from "@/components/ui/button";
import {
  Dialog,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { useI18n } from "@/lib/i18n/provider";

interface ResetDemoDialogProps {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onConfirm: () => void;
}

export function ResetDemoDialog({
  open,
  onOpenChange,
  onConfirm,
}: ResetDemoDialogProps) {
  const { t } = useI18n();

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent closeLabel={t("common.close")}>
        <DialogHeader>
          <span className="mb-2 flex size-11 items-center justify-center rounded-2xl bg-[var(--priority-urgent-soft)] text-[var(--priority-urgent)]">
            <RotateCcw className="size-5" aria-hidden="true" />
          </span>
          <DialogTitle>{t("common.resetDemoTitle")}</DialogTitle>
          <DialogDescription>{t("common.resetDemoDescription")}</DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <DialogClose asChild>
            <Button type="button" variant="outline">
              {t("common.cancel")}
            </Button>
          </DialogClose>
          <Button type="button" variant="destructive" onClick={onConfirm}>
            <RotateCcw aria-hidden="true" />
            {t("common.confirmReset")}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
