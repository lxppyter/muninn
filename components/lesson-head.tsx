import Link from "next/link";
import { DOCS_BASE, PARTS, findSection, sectionHref } from "@/lib/toc";
import { PG_VERSION } from "./sql-example";
import { LevelBadge } from "./level-badge";
import { OpenedMark } from "./roadmap";
import { STAGES, stageOf } from "@/lib/roadmap";

/** Title block at the top of every lesson page. */
export function Baslik({ id, lead }: { id: string; lead?: string }) {
  const f = findSection(id);
  if (!f) return null;
  const st = stageOf(id);
  return (
    <header className="not-prose mb-12 border-b border-rule pb-10">
      <OpenedMark id={id} />
      <div data-pagefind-ignore className="font-mono text-[11px] tracking-[0.18em] text-muted uppercase">
        Kısım {f.part.id} · {f.part.tr} <span className="text-signal">/</span> {f.part.id === "VIII" ? "Ek" : "Bölüm"} {f.chapter.no} · {f.chapter.upper ?? f.chapter.tr}
      </div>
      <h1 className="mt-5 font-serif text-5xl leading-[1.05] text-pale md:text-6xl">
        <span className="text-rose">{f.section.id}</span> {f.section.tr}
      </h1>
      <div className="mt-3 font-accent text-2xl text-muted">{f.section.title}</div>
      {lead && <p className="mt-6 max-w-2xl text-[1.12rem] leading-relaxed text-prose">{lead}</p>}
      <div data-pagefind-ignore className="mt-6 flex flex-wrap items-center gap-3 font-mono text-[11px] tracking-[0.14em] uppercase">
        <LevelBadge id={f.section.id} />
        {st && (
          <Link
            href={`/yol-haritasi/#${st.stage.slug}`}
            title="Bu sayfanın yol haritasındaki yeri"
            className="rounded border border-rule px-3 py-1.5 text-muted hover:border-signal hover:text-pale"
          >
            <span className="text-signal">↳</span> Aşama {st.no}/{STAGES.length} · <span className="tracking-normal normal-case">{st.stage.title}</span>
          </Link>
        )}
        <a
          href={DOCS_BASE + f.section.docs}
          target="_blank"
          rel="noreferrer"
          className="rounded border border-rule px-3 py-1.5 text-muted hover:border-signal hover:text-pale"
        >
          <span className="text-signal">§</span> Resmi doküman ↗
        </a>
        <span className="rounded border border-rule px-3 py-1.5 text-muted">
          Çıktılar: PostgreSQL {PG_VERSION}
        </span>
      </div>
    </header>
  );
}

/** Previous / next links at the bottom of a lesson. */
export function Gezinti({ id }: { id: string }) {
  const all = PARTS.flatMap((p) => p.chapters.flatMap((c) => c.sections ?? []));
  const i = all.findIndex((s) => s.id === id);
  const prev = all[i - 1];
  const next = all[i + 1];
  const card = (s: (typeof all)[number] | undefined, dir: "←" | "→") =>
    s ? (
      s.ready ? (
        <Link
          href={sectionHref(s.id)}
          className="block rounded-lg border border-rule bg-raised p-4 no-underline hover:border-signal"
        >
          <div className="font-mono text-[10.5px] tracking-[0.16em] text-muted uppercase">
            {dir === "←" ? "← Önceki" : "Sonraki →"}
          </div>
          <div className="mt-1 font-serif text-lg text-pale">
            {s.id} {s.tr}
          </div>
        </Link>
      ) : (
        <div className="rounded-lg border border-dashed border-rule p-4">
          <div className="font-mono text-[10.5px] tracking-[0.16em] text-muted uppercase">
            {dir === "←" ? "← Önceki" : "Sonraki →"} · yakında
          </div>
          <div className="mt-1 font-serif text-lg text-muted">
            {s.id} {s.tr}
          </div>
        </div>
      )
    ) : (
      <div />
    );
  return (
    <nav data-pagefind-ignore className="not-prose mt-20 grid gap-3 border-t border-rule pt-8 sm:grid-cols-2">
      {card(prev, "←")}
      <div className="sm:text-right">{card(next, "→")}</div>
    </nav>
  );
}
