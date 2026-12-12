"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { PARTS, sectionHref } from "@/lib/toc";
import { LevelDot } from "./level-badge";

// "/bolum/9/2/" → 9, "/referans/psql/1/" → "II": the chapter holding the page.
const chapterOf = (path: string) => {
  const p = path.endsWith("/") ? path : path + "/";
  for (const part of PARTS)
    for (const ch of part.chapters)
      if (ch.sections?.some((s) => sectionHref(s.id) === p)) return ch.no;
  return null;
};

// Scrolls the menu's own scroll box so the current page sits in the middle.
function centerActive(nav: HTMLElement | null) {
  const link = nav?.querySelector<HTMLElement>("[data-active]");
  if (!nav || !link) return;
  let box: HTMLElement | null = nav.parentElement;
  while (box && getComputedStyle(box).overflowY !== "auto") box = box.parentElement;
  if (!box || box.clientHeight === 0) return;
  const b = box.getBoundingClientRect();
  const l = link.getBoundingClientRect();
  if (l.top >= b.top + 40 && l.bottom <= b.bottom - 40) return; // already in view
  box.scrollTop += l.top - b.top - (b.height - l.height) / 2;
}

/**
 * The chapter menu. Each chapter folds open to show its sections; the
 * chapter of the current page starts open, and the menu scrolls to the
 * current page whenever it is shown.
 */
export function Sidebar() {
  const path = usePathname();
  const current = chapterOf(path);
  const [open, setOpen] = useState<Set<number | string>>(() => new Set(current ? [current] : []));
  const nav = useRef<HTMLElement>(null);

  // Moving to a page in another chapter opens that chapter too.
  const [lastCurrent, setLastCurrent] = useState(current);
  if (current !== lastCurrent) {
    setLastCurrent(current);
    if (current && !open.has(current)) setOpen(new Set(open).add(current));
  }
  useEffect(() => {
    setTimeout(() => centerActive(nav.current), 0);
  }, [current, path]);

  // The wide-screen sidebar is hidden and shown with <html data-sidebar>;
  // a hidden box loses its scroll position, so center again when it returns.
  useEffect(() => {
    const html = document.documentElement;
    const obs = new MutationObserver(() => {
      if (html.dataset.sidebar !== "closed") setTimeout(() => centerActive(nav.current), 0);
    });
    obs.observe(html, { attributes: true, attributeFilter: ["data-sidebar"] });
    return () => obs.disconnect();
  }, []);

  const toggle = (no: number | string) =>
    setOpen((s) => {
      const next = new Set(s);
      if (next.has(no)) next.delete(no);
      else next.add(no);
      return next;
    });

  return (
    <nav ref={nav} className="space-y-4 text-sm">
      <div className="flex items-center gap-3 pt-5 font-mono text-[10px] tracking-[0.12em] text-muted uppercase" title="Her başlığın seviyesi">
        <span className="flex items-center gap-1.5"><span className="level-dot level-junior" /> JUNIOR</span>
        <span className="flex items-center gap-1.5"><span className="level-dot level-mid" /> MID</span>
        <span className="flex items-center gap-1.5"><span className="level-dot level-senior" /> SENIOR</span>
      </div>
      {PARTS.map((part) => (
        <div key={part.id}>
          {/* The part title stays at the top while its chapters scroll under it. */}
          <div className="sticky top-0 z-10 mb-1 bg-ground pt-5 pb-2 font-mono text-[10.5px] tracking-[0.2em] uppercase text-muted">
            Kısım {part.id} · {part.tr}
          </div>
          <ul className="space-y-0.5">
            {part.chapters.map((ch) => {
              const ready = ch.sections?.some((s) => s.ready);
              const isOpen = open.has(ch.no);
              const head = (
                <>
                  <span className="w-6 shrink-0 text-right font-mono text-[12px] text-signal/80">{ch.no}</span>
                  <span className="flex-1">{ch.tr}</span>
                </>
              );
              return (
                <li key={ch.no}>
                  {ready ? (
                    <button
                      type="button"
                      onClick={() => toggle(ch.no)}
                      aria-expanded={isOpen}
                      title={ch.title}
                      className={`flex w-full gap-2 py-1 text-left hover:text-bright ${
                        current === ch.no ? "-mx-2 rounded bg-raised-2 px-2 text-bright" : "text-pale"
                      }`}
                    >
                      {head}
                      <span
                        aria-hidden
                        className={`mr-1 font-mono text-[11px] text-muted transition-transform ${isOpen ? "rotate-90" : ""}`}
                      >
                        ›
                      </span>
                    </button>
                  ) : (
                    <div className="flex gap-2 py-1 text-muted/60" title={ch.title}>
                      {head}
                    </div>
                  )}
                  {ready && isOpen && (
                    <ul className="mb-2 ml-8 border-l border-rule">
                      {ch.sections!.map((s) => {
                        const href = sectionHref(s.id);
                        const active = path === href || path === href.slice(0, -1);
                        return (
                          <li key={s.id}>
                            {s.ready ? (
                              <Link
                                href={href}
                                data-active={active || undefined}
                                aria-current={active ? "page" : undefined}
                                className={`-ml-px flex items-baseline gap-2 border-l py-1 pl-3 ${
                                  active ? "border-rose text-pale" : "border-transparent text-muted hover:text-pale"
                                }`}
                              >
                                <span className="flex-1">
                                  <span className="font-mono text-[11px] text-muted">{s.id}</span> {s.tr}
                                </span>
                                <span className="mr-1 self-center leading-none">
                                  <LevelDot id={s.id} />
                                </span>
                              </Link>
                            ) : (
                              <span className="block py-1 pl-3 text-muted/50">
                                <span className="font-mono text-[11px]">{s.id}</span> {s.tr}
                              </span>
                            )}
                          </li>
                        );
                      })}
                    </ul>
                  )}
                </li>
              );
            })}
          </ul>
        </div>
      ))}
    </nav>
  );
}
