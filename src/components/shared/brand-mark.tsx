import { cn } from "@/lib/utils/cn";

interface BrandMarkProps {
  className?: string;
}

/**
 * Marca de Aurora: arcos superpuestos y un sol naciente, guiño al nombre.
 * Es decorativa; el texto accesible lo aporta el wordmark que la acompaña.
 */
export function BrandMark({ className }: BrandMarkProps) {
  return (
    <span
      aria-hidden="true"
      className={cn(
        "relative inline-flex size-9 shrink-0 items-center justify-center overflow-hidden rounded-[13px] bg-primary text-primary-foreground shadow-[0_8px_18px_-10px_rgba(31,77,63,0.8)] ring-1 ring-white/10",
        className,
      )}
    >
      <svg
        viewBox="0 0 24 24"
        fill="none"
        className="size-[22px]"
        aria-hidden="true"
      >
        <path
          d="M4.5 19.5v-7.2C4.5 8.07 7.86 5 12 5s7.5 3.07 7.5 7.3v7.2"
          stroke="currentColor"
          strokeWidth="1.6"
          strokeLinecap="round"
        />
        <path
          d="M9.1 19.5v-5.1a2.9 2.9 0 0 1 5.8 0v5.1"
          stroke="currentColor"
          strokeWidth="1.6"
          strokeLinecap="round"
        />
        <circle cx="12" cy="10.4" r="1.25" fill="currentColor" />
      </svg>
    </span>
  );
}
