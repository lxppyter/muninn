import type { ReactNode } from "react";
import { DOCS_BASE } from "@/lib/toc";

// Labels are uppercased by CSS with lang="tr", which turns an English or SQL
// "i" into "İ". So English words in a label are written in capitals in the
// source (JUNIOR), and a free-form title is shown as written.
function Box({
  label,
  title,
  icon,
  tone,
  children,
}: {
  label: ReactNode;
  title?: string;
  icon: string;
  tone: "signal" | "pale" | "amber" | "green";
  children: ReactNode;
}) {
  const tones = {
    signal: "border-signal/45 bg-tint",
    pale: "border-rule bg-raised",
    amber: "border-tk-qident/33 bg-tk-qident/4",
    green: "border-tk-string/33 bg-tk-string/4",
  } as const;
  const labelTone = {
    signal: "text-signal",
    pale: "text-muted",
    amber: "text-tk-qident",
    green: "text-tk-string",
  } as const;
  return (
    <aside className={`my-8 rounded-lg border p-5 ${tones[tone]}`}>
      <div className={`mb-2 font-mono text-[11px] ${labelTone[tone]}`}>
        <span className="tracking-[0.18em] uppercase">
          {icon} {label}
        </span>
        {title && <span className="ml-2 text-[12.5px] text-pale">{title}</span>}
      </div>
      <div className="prose-lesson text-[1rem] [&>*+*]:mt-3">{children}</div>
    </aside>
  );
}

/** A real-life situation that opens a topic. */
export const Senaryo = ({ children }: { children: ReactNode }) => (
  <Box label="Senaryo" icon="◆" tone="pale">
    {children}
  </Box>
);

/** An analogy or picture to hold in your head. */
// Pages write titles as "Zihnindeki resim: huni"; the part after the colon is the title.
export const Zihin = ({
  children,
  title = "Zihnindeki resim",
}: {
  children: ReactNode;
  title?: string;
}) => (
  <Box
    label="Zihnindeki resim"
    title={title.replace(/^Zihnindeki resim:?\s*/, "") || undefined}
    icon="◎"
    tone="green"
  >
    {children}
  </Box>
);

/** A common mistake. */
export const Tuzak = ({ children }: { children: ReactNode }) => (
  <Box label="Tuzak" icon="⚠" tone="amber">
    {children}
  </Box>
);

/** What to remember. */
export const Ozet = ({ children }: { children: ReactNode }) => (
  <Box label="Akılda kalsın" icon="✱" tone="signal">
    {children}
  </Box>
);

/** A sentence you can say in an interview. */
// Interview questions come in three levels: junior (concepts), mid
// (troubleshooting) and senior (design and trade-offs).
const SEVIYE = { junior: "JUNIOR", mid: "MID", senior: "SENIOR" } as const;
export const Mulakat = ({
  seviye,
  children,
}: {
  seviye?: keyof typeof SEVIYE;
  children: ReactNode;
}) => (
  <Box
    label={
      seviye ? (
        <>
          Mülakatta · {SEVIYE[seviye]}
        </>
      ) : (
        "Mülakatta"
      )
    }
    icon="🎤"
    tone="pale"
  >
    {children}
  </Box>
);

/** Link to the official PostgreSQL 19 docs. */
export function Kaynak({
  page,
  anchor,
  label,
}: {
  page: string;
  anchor?: string;
  label: string;
}) {
  const href = DOCS_BASE + page + (anchor ? `#${anchor}` : "");
  return (
    <a
      data-pagefind-ignore
      href={href}
      target="_blank"
      rel="noreferrer"
      className="not-prose my-4 inline-flex items-center gap-2 rounded border border-rule bg-raised px-3 py-1.5 font-mono text-[11px] tracking-[0.14em] text-muted uppercase no-underline hover:border-signal hover:text-pale"
    >
      <span className="text-signal">§</span> Resmi doküman:{" "}
      {label.toUpperCase()} ↗
    </a>
  );
}

// A deep-dive block: goes one step beyond the main explanation.
export function Derin({
  title,
  children,
}: {
  title?: string;
  children: ReactNode;
}) {
  return (
    <aside className="my-8 rounded-lg border border-dashed border-rule bg-raised/60 p-5">
      <div className="mb-2 font-mono text-[11px] text-signal">
        <span className="tracking-[0.18em] uppercase">⌁ Derine in</span>
        {title && <span className="ml-2 text-[12.5px] text-pale">{title}</span>}
      </div>
      <div className="prose-lesson text-[0.98rem] [&>*+*]:mt-3">{children}</div>
    </aside>
  );
}
