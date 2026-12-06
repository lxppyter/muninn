"use client";

// Building blocks shared by every interactive visual.

import type { ReactNode } from "react";

export function Frame({ label, hint, children }: { label: string; hint?: string; children: ReactNode }) {
  return (
    <figure className="not-prose bg-grid my-8 rounded-lg border border-rule bg-raised p-5">
      <div className="mb-4 flex flex-wrap items-baseline justify-between gap-2">
        <div className="font-mono text-[11px] tracking-[0.18em] text-signal uppercase">▣ {label}</div>
        {hint && <div className="font-mono text-[10.5px] tracking-[0.12em] text-muted uppercase">{hint}</div>}
      </div>
      {children}
    </figure>
  );
}

export function Chips<T extends string>({
  items,
  value,
  onChange,
  label,
}: {
  items: { id: T; label: string }[];
  value: T;
  onChange: (v: T) => void;
  label?: string;
}) {
  return (
    <div className="mb-3 flex flex-wrap items-center gap-2">
      {label && <span className="mr-1 w-full font-mono text-[10px] tracking-[0.16em] text-muted uppercase sm:w-auto">{label}</span>}
      {items.map((it) => (
        <button
          key={it.id}
          onClick={() => onChange(it.id)}
          className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
            value === it.id
              ? "border-signal bg-tint text-pale"
              : "border-rule text-muted hover:border-muted hover:text-pale"
          }`}
        >
          {it.label}
        </button>
      ))}
    </div>
  );
}

/** Turns PostgreSQL's array text output, like {a,"b c",NULL}, into a list. */
export function parsePgArray(text: string | null): (string | null)[] {
  if (!text || text === "{}") return [];
  const inner = text.slice(1, -1);
  const out: (string | null)[] = [];
  let cur = "";
  let quoted = false;
  let wasQuoted = false;
  for (let i = 0; i < inner.length; i++) {
    const c = inner[i];
    if (quoted) {
      if (c === "\\") cur += inner[++i];
      else if (c === '"') quoted = false;
      else cur += c;
    } else if (c === '"') {
      quoted = true;
      wasQuoted = true;
    } else if (c === ",") {
      out.push(!wasQuoted && cur === "NULL" ? null : cur);
      cur = "";
      wasQuoted = false;
    } else cur += c;
  }
  out.push(!wasQuoted && cur === "NULL" ? null : cur);
  return out;
}
