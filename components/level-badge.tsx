import { LEVEL_HINT, LEVEL_LABEL, levelOf } from "@/lib/levels";

/** Level pill (Junior / Mid / Senior); colors in globals.css (.level-*). */
export function LevelBadge({ id, size = "md" }: { id: string; size?: "sm" | "md" }) {
  const level = levelOf(id);
  if (!level) return null;
  return (
    <span data-pagefind-ignore title={LEVEL_HINT[level]} className={`level-badge level-${level} level-${size}`}>
      {LEVEL_LABEL[level]}
    </span>
  );
}

/** A small colored dot for tight lists like the sidebar. */
export function LevelDot({ id }: { id: string }) {
  const level = levelOf(id);
  if (!level) return null;
  return <span title={LEVEL_HINT[level]} aria-label={LEVEL_LABEL[level]} className={`level-dot level-${level}`} />;
}
