import {
  ARTICLE_ICONS,
  FALLBACK_ARTICLE_ICON,
  type KnownArticleIconKey,
} from "@/config/article-icons";
import { cn } from "@/lib/utils/cn";

interface ArticleIconProps {
  articleKey: string;
  /** Clases para la ficha que envuelve al glifo. */
  className?: string;
  /** Clases para el SVG del icono (tamaño, trazo…). */
  iconClassName?: string;
}

/** Icono semántico de un artículo dentro de una ficha de color suave. */
export function ArticleIcon({
  articleKey,
  className,
  iconClassName,
}: ArticleIconProps) {
  const Icon = Object.prototype.hasOwnProperty.call(ARTICLE_ICONS, articleKey)
    ? ARTICLE_ICONS[articleKey as KnownArticleIconKey]
    : FALLBACK_ARTICLE_ICON;

  return (
    <span
      aria-hidden="true"
      data-article-icon={articleKey}
      className={cn(
        "inline-flex size-10 shrink-0 items-center justify-center rounded-2xl bg-secondary/80 text-foreground/75",
        className,
      )}
    >
      <Icon className={cn("size-5", iconClassName)} />
    </span>
  );
}
