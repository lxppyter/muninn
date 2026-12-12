"use client";

import { useRouter } from "next/navigation";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { searchTitles, type TitleHit } from "@/lib/search";
import { PARTS, sectionHref } from "@/lib/toc";
import { LevelBadge } from "./level-badge";

// Page path → section id, to show the level of full-text results.
const ID_OF = new Map(PARTS.flatMap((p) => p.chapters.flatMap((c) => (c.sections ?? []).map((s) => [sectionHref(s.id), s.id] as const))));

const BASE = process.env.NEXT_PUBLIC_BASE_PATH ?? "";

// Pagefind: the full-text index is built after `next build` (see the
// postbuild script) into out/pagefind. Its script is loaded only when the
// search box is first opened, and it downloads only the index chunks for the
// words being searched, so the site does not pay for search until it is used.
interface PagefindResult {
  url: string;
  excerpt: string;
  meta: { title?: string };
  sub_results?: { title: string; url: string; excerpt: string }[];
}
interface Pagefind {
  search: (q: string) => Promise<{ results: { data: () => Promise<PagefindResult> }[] } | null>;
}
let pagefindPromise: Promise<Pagefind | null> | null = null;
function loadPagefind(): Promise<Pagefind | null> {
  if (!pagefindPromise) {
    // A plain dynamic import the bundler must not touch: the file only exists in the built site.
    const importUrl = new Function("u", "return import(u)") as (u: string) => Promise<Pagefind & {
      options: (o: object) => Promise<void>;
      init: () => void;
    }>;
    pagefindPromise = importUrl(`${BASE}/pagefind/pagefind.js`)
      .then(async (pf) => {
        await pf.options({ baseUrl: `${BASE}/`, excerptLength: 22 });
        pf.init();
        return pf;
      })
      .catch(() => null);
  }
  return pagefindPromise;
}

interface TextHit {
  title: string;
  href: string;
  excerpt: string;
  section?: string;
}

const stripBase = (u: string) => (BASE && u.startsWith(BASE) ? u.slice(BASE.length) || "/" : u);

export function Search() {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState("");
  const titles: TitleHit[] = useMemo(() => searchTitles(q), [q]);
  const [texts, setTexts] = useState<TextHit[]>([]);
  const [fullText, setFullText] = useState<"loading" | "ready" | "missing">("loading");
  const [active, setActive] = useState(0);
  const input = useRef<HTMLInputElement>(null);
  const list = useRef<HTMLDivElement>(null);
  const searchId = useRef(0);

  const close = useCallback(() => {
    setOpen(false);
    setQ("");
    setTexts([]);
  }, []);

  // Ctrl+K / Cmd+K anywhere, or "/" when not typing in a field.
  useEffect(() => {
    function onKey(e: KeyboardEvent) {
      const typing = e.target instanceof HTMLElement && /^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName);
      if ((e.key === "k" || e.key === "K") && (e.ctrlKey || e.metaKey)) {
        e.preventDefault();
        setOpen((o) => !o);
      } else if (e.key === "/" && !typing && !open) {
        e.preventDefault();
        setOpen(true);
      }
    }
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open]);

  useEffect(() => {
    if (!open) return;
    input.current?.focus();
    loadPagefind().then((pf) => setFullText(pf ? "ready" : "missing"));
  }, [open]);

  // Title matches are instant; full-text results follow after a short pause.
  useEffect(() => {
    const id = ++searchId.current;
    if (q.trim().length < 2) return;
    const timer = setTimeout(async () => {
      const pf = await loadPagefind();
      if (!pf || id !== searchId.current) return;
      const res = await pf.search(q.trim());
      if (!res || id !== searchId.current) return;
      const data = await Promise.all(res.results.slice(0, 8).map((r) => r.data()));
      if (id !== searchId.current) return;
      setTexts(
        data.map((d) => {
          // Pagefind splits a page by headings; point to the best-matching heading when there is one.
          const sub = d.sub_results?.find((s) => s.url !== d.url);
          return {
            title: d.meta.title ?? d.url,
            href: stripBase(sub?.url ?? d.url),
            excerpt: sub?.excerpt ?? d.excerpt,
            section: sub?.title,
          };
        }),
      );
    }, 120);
    return () => clearTimeout(timer);
  }, [q]);

  // Titles that also appear in the full-text list are shown only once, as titles.
  const titleHrefs = new Set(titles.map((t) => t.href));
  const textOnly = (q.trim().length < 2 ? [] : texts).filter((t) => !titleHrefs.has(t.href.split("#")[0]));
  const items = [...titles.map((t) => t.href), ...textOnly.map((t) => t.href)];

  function go(href: string) {
    close();
    router.push(href);
  }

  function onInputKey(e: React.KeyboardEvent) {
    if (e.key === "ArrowDown") {
      e.preventDefault();
      setActive((a) => Math.min(a + 1, items.length - 1));
    } else if (e.key === "ArrowUp") {
      e.preventDefault();
      setActive((a) => Math.max(a - 1, 0));
    } else if (e.key === "Enter" && items[active]) {
      e.preventDefault();
      go(items[active]);
    } else if (e.key === "Escape") {
      close();
    }
  }

  useEffect(() => {
    list.current?.querySelector(`[data-i="${active}"]`)?.scrollIntoView({ block: "nearest" });
  }, [active]);

  const row = (i: number) =>
    `block w-full rounded px-3 py-2.5 text-left ${i === active ? "bg-raised-2 text-bright" : "text-pale hover:bg-raised-2/60"}`;

  return (
    <>
      <button
        type="button"
        onClick={() => setOpen(true)}
        className="flex h-8 items-center gap-2 rounded border border-rule px-2.5 text-muted hover:border-signal hover:text-pale"
        aria-label="Sitede ara"
      >
        <svg viewBox="0 0 24 24" width="15" height="15" fill="none" stroke="currentColor" strokeWidth="1.8" aria-hidden="true">
          <circle cx="11" cy="11" r="6.5" />
          <path d="m16 16 4.5 4.5" />
        </svg>
        <span className="hidden text-[13px] md:inline">Ara</span>
        <kbd className="hidden rounded border border-rule px-1.5 font-mono text-[10px] text-muted md:inline">Ctrl K</kbd>
      </button>

      {open && (
        <div
          className="fixed inset-0 z-50 flex items-start justify-center bg-ground/70 px-4 pt-[12vh] backdrop-blur-sm"
          onMouseDown={(e) => e.target === e.currentTarget && close()}
        >
          <div role="dialog" aria-modal="true" aria-label="Arama" className="w-full max-w-2xl overflow-hidden rounded-lg border border-rule-strong bg-raised shadow-2xl">
            <div className="flex items-center gap-3 border-b border-rule px-4">
              <svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" strokeWidth="1.8" className="text-muted" aria-hidden="true">
                <circle cx="11" cy="11" r="6.5" />
                <path d="m16 16 4.5 4.5" />
              </svg>
              <input
                ref={input}
                value={q}
                onChange={(e) => {
                  setQ(e.target.value);
                  setActive(0);
                }}
                onKeyDown={onInputKey}
                placeholder="Başlık, komut, ayar ya da hata mesajı ara…"
                className="h-14 w-full bg-transparent text-[15px] text-bright outline-none placeholder:text-muted"
                aria-label="Arama"
                spellCheck={false}
                autoComplete="off"
              />
              <kbd className="rounded border border-rule px-1.5 font-mono text-[10px] text-muted">Esc</kbd>
            </div>

            <div ref={list} className="max-h-[60vh] overflow-y-auto p-2">
              {!q.trim() && (
                <p className="px-3 py-6 text-center text-[13px] text-muted">
                  Örnek: <span className="text-pale">19.6</span>, <span className="text-pale">vacuum</span>,{" "}
                  <span className="text-pale">pg_upgrade</span>, <span className="text-pale">sisme</span>,{" "}
                  <span className="text-pale">too many replication slots</span>
                </p>
              )}

              {titles.length > 0 && (
                <>
                  <div className="px-3 pt-2 pb-1 font-mono text-[10px] tracking-[0.16em] text-muted uppercase">Başlıklar</div>
                  {titles.map((t, i) => (
                    <button key={t.href} data-i={i} className={row(i)} onMouseEnter={() => setActive(i)} onClick={() => go(t.href)}>
                      <span className="font-mono text-[13px] text-rose">{t.id}</span> <span className="text-[14.5px]">{t.tr}</span>
                      <span className="ml-2 font-accent text-[15px] text-muted">{t.title}</span>
                      <span className="ml-2 align-middle"><LevelBadge id={t.id} size="sm" /></span>
                      <span className="block text-[12px] text-muted">{t.where}</span>
                    </button>
                  ))}
                </>
              )}

              {textOnly.length > 0 && (
                <>
                  <div className="px-3 pt-3 pb-1 font-mono text-[10px] tracking-[0.16em] text-muted uppercase">Sayfa içeriği</div>
                  {textOnly.map((t, j) => {
                    const i = titles.length + j;
                    return (
                      <button key={t.href + j} data-i={i} className={row(i)} onMouseEnter={() => setActive(i)} onClick={() => go(t.href)}>
                        <span className="text-[14.5px]">{t.title}</span>
                        {t.section && <span className="ml-2 text-[12.5px] text-muted">› {t.section}</span>}
                        {ID_OF.get(t.href.split("#")[0]) && (
                          <span className="ml-2 align-middle"><LevelBadge id={ID_OF.get(t.href.split("#")[0])!} size="sm" /></span>
                        )}
                        <span
                          className="search-excerpt mt-0.5 block text-[12.5px] leading-relaxed text-muted"
                          dangerouslySetInnerHTML={{ __html: t.excerpt }}
                        />
                      </button>
                    );
                  })}
                </>
              )}

              {q.trim() && !titles.length && !textOnly.length && (
                <p className="px-3 py-6 text-center text-[13px] text-muted">
                  {fullText === "missing" ? "Başlıklarda bulunamadı. Tam metin araması yalnızca derlenmiş sitede çalışır." : "Sonuç yok."}
                </p>
              )}
            </div>

            <div className="flex gap-4 border-t border-rule px-4 py-2 font-mono text-[10.5px] text-muted">
              <span>↑↓ seç</span>
              <span>Enter aç</span>
              <span>Esc kapat</span>
              <span className="ml-auto">{fullText === "missing" ? "yalnızca başlıklar" : "başlık + tam metin"}</span>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
