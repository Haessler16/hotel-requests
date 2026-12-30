import * as React from "react";
import { cva, type VariantProps } from "class-variance-authority";

import { cn } from "@/lib/utils/cn";

const badgeVariants = cva(
  "inline-flex w-fit shrink-0 items-center justify-center gap-1 whitespace-nowrap rounded-full border px-2.5 py-0.5 text-[11px] font-semibold tracking-[0.01em] [&_svg]:pointer-events-none [&_svg]:size-3",
  {
    variants: {
      variant: {
        default: "border-transparent bg-primary text-primary-foreground",
        secondary:
          "border-transparent bg-secondary text-secondary-foreground",
        outline: "border-border bg-card/70 text-foreground/80",
        muted: "border-transparent bg-muted text-muted-foreground",
        accent:
          "border-transparent bg-accent text-accent-foreground",
        success:
          "border-transparent bg-[var(--status-completed-soft)] text-[var(--status-completed)]",
        warning:
          "border-transparent bg-[var(--status-pending-soft)] text-[var(--status-pending)]",
        danger:
          "border-transparent bg-[var(--priority-urgent-soft)] text-[var(--priority-urgent)]",
      },
      size: {
        default: "h-5.5",
        sm: "h-5 px-2 text-[10px]",
        lg: "h-6.5 px-3 text-xs",
      },
    },
    defaultVariants: {
      variant: "default",
      size: "default",
    },
  },
);

export interface BadgeProps
  extends React.ComponentProps<"span">,
    VariantProps<typeof badgeVariants> {}

function Badge({ className, variant, size, ...props }: BadgeProps) {
  return (
    <span
      data-slot="badge"
      className={cn(badgeVariants({ variant, size }), className)}
      {...props}
    />
  );
}

export { Badge, badgeVariants };
