"use client";

import Link from "next/link";
import { useEffect, useMemo, useSyncExternalStore } from "react";
import { clearProgress, markRead, onProgress, parseProgress, progressSnapshot } from "@/lib/progress";
import { LEVEL_HINT, LEVEL_LABEL, type Level } from "@/lib/levels";

export interface RoadmapLesson {
  id: string;
  tr: string;
  href: string;
  level?: Level;
}
export interface RoadmapStage {
  slug: string;
  title: string;
  goal: string;
  lessons: RoadmapLesson[];
}

/** Opened lessons are ticked; the reader can tick or untick by hand. */
export function OpenedMark({ id }: { id: string }) {
  useEffect(() => markRead(id), [id]);
  return null;
}

export function Roadmap({ stages }: { stages: RoadmapStage[] }) {
  // Empty until mounted, so the static HTML and the first render agree.
  const raw = useSyncExternalStore(onProgress, progressSnapshot, () => null);
  const mounted = raw !== null;
  const read = useMemo(() => (raw === null ? new Set<string>() : parseProgress(raw)), [raw]);

  const all = stages.flatMap((s) => s.lessons);
  const done = all.filter((l) => read.has(l.id)).length;
  const next = all.find((l) => !read.has(l.id));
  const nextStage = next && stages.findIndex((s) => s.lessons.includes(next));

  return (
    <>
      <div className="mt-10 grid gap-6 border-y border-rule py-6 md:grid-cols-[1fr_auto] md:items-center">
        <div>
          <div className="font-mono text-[10.5px] tracking-[0.18em] text-muted uppercase">İlerlemen</div>
          <div className="mt-2 flex items-baseline gap-3">
            <span className="font-serif text-4xl text-pale tabular-nums">{mounted ? done : "–"}</span>
            <span className="text-muted">/ {all.length} sayfa</span>
          </div>
          <div className="mt-3 h-1.5 w-full max-w-md overflow-hidden rounded-full bg-raised-2">
            <div className="h-full bg-signal transition-[width]" style={{ width: `${(done / all.length) * 100}%` }} />
          </div>
          <p className="mt-3 max-w-xl text-[13px] leading-relaxed text-muted">
            Açtığın sayfalar kendiliğinden işaretlenir; işarete tıklayarak değiştirebilirsin. Bilgi yalnızca bu
            tarayıcıda tutulur.
            {mounted && done > 0 && (
              <>
                {" "}
                <button
                  type="button"
                  onClick={() => confirm("Bütün işaretler silinsin mi?") && clearProgress()}
                  className="underline decoration-rule underline-offset-4 hover:text-pale"
                >
                  Sıfırla
                </button>
              </>
            )}
          </p>
        </div>
        {mounted && next && nextStage !== undefined && (
          <Link
            href={next.href}
            className="group block rounded-lg border border-signal/50 bg-tint px-5 py-4 hover:border-signal"
          >
            <div className="font-mono text-[10.5px] tracking-[0.18em] text-signal uppercase">
              {done === 0 ? "Buradan başla" : "Kaldığın yer"} · Aşama {nextStage + 1}
            </div>
            <div className="mt-1 text-pale group-hover:text-bright">
              <span className="font-mono text-[13px] text-rose">{next.id}</span> {next.tr} →
            </div>
          </Link>
        )}
        {mounted && !next && (
          <div className="rounded-lg border border-rule px-5 py-4 text-pale">Bütün sayfaları açtın.</div>
        )}
      </div>

      <ol className="mt-4">
        {stages.map((st, i) => {
          const n = st.lessons.filter((l) => read.has(l.id)).length;
          const complete = mounted && n === st.lessons.length;
          return (
            <li key={st.slug} id={st.slug} className="grid scroll-mt-24 gap-6 border-b border-rule py-10 lg:grid-cols-[minmax(0,5fr)_minmax(0,7fr)]">
              <div className="lg:sticky lg:top-24 lg:self-start">
                <div className="flex items-baseline gap-4">
                  <span className={`font-serif text-5xl tabular-nums ${complete ? "text-tk-string" : "text-signal"}`}>
                    {String(i + 1).padStart(2, "0")}
                  </span>
                  <span className="font-mono text-[11px] tracking-[0.16em] text-muted uppercase tabular-nums">
                    {mounted ? n : 0} / {st.lessons.length}
                  </span>
                </div>
                <h2 className="mt-3 font-serif text-3xl leading-tight text-pale">{st.title}</h2>
                <p className="mt-3 max-w-md text-[14.5px] leading-relaxed text-muted">
                  <span className="font-accent text-[16px] text-pale">Bu aşamadan sonra: </span>
                  {st.goal}
                </p>
                <LevelMix lessons={st.lessons} />
              </div>
              <ul className="space-y-0.5">
                {st.lessons.map((l) => {
                  const isRead = read.has(l.id);
                  return (
                    <li key={l.id} className="group flex items-center gap-3 rounded px-2 py-1.5 hover:bg-raised">
                      <button
                        type="button"
                        onClick={() => markRead(l.id, !isRead)}
                        aria-pressed={isRead}
                        aria-label={isRead ? `${l.id} işaretini kaldır` : `${l.id} okundu olarak işaretle`}
                        className={`flex h-4 w-4 shrink-0 items-center justify-center rounded-sm border text-[10px] leading-none ${
                          isRead ? "border-tk-string bg-tk-string/15 text-tk-string" : "border-rule-strong text-transparent hover:border-signal"
                        }`}
                      >
                        ✓
                      </button>
                      <Link href={l.href} className={`flex-1 ${isRead ? "text-muted" : "text-pale"} hover:text-bright`}>
                        <span className="font-mono text-[12px] text-rose">{l.id}</span> {l.tr}
                      </Link>
                      {l.level && (
                        <span title={LEVEL_HINT[l.level]} className={`level-badge level-sm level-${l.level}`}>
                          {LEVEL_LABEL[l.level]}
                        </span>
                      )}
                    </li>
                  );
                })}
              </ul>
            </li>
          );
        })}
      </ol>
    </>
  );
}

function LevelMix({ lessons }: { lessons: RoadmapLesson[] }) {
  const count = (lv: Level) => lessons.filter((l) => l.level === lv).length;
  return (
    <div className="mt-5 flex gap-4 font-mono text-[10.5px] tracking-[0.12em] text-muted uppercase">
      {(["junior", "mid", "senior"] as Level[]).map((lv) =>
        count(lv) ? (
          <span key={lv} className="flex items-center gap-1.5">
            <span className={`level-dot level-${lv}`} /> {count(lv)} {LEVEL_LABEL[lv].toUpperCase()}
          </span>
        ) : null,
      )}
    </div>
  );
}
