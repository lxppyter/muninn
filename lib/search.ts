// Title search over the table of contents. Runs in the browser on every
// keystroke, so it is small and has no dependencies. Full-text search over
// the page contents is done by Pagefind (see components/search.tsx).
import { PARTS, sectionHref } from "./toc";

export interface TitleHit {
  id: string;
  tr: string;
  title: string;
  where: string; // "Kısım III · 19 Sunucu Yapılandırması"
  href: string;
  score: number;
}

// Lower-case with Turkish rules (İ→i, I→ı), then drop the Turkish letters to
// their ASCII base, so "sisme", "şişme" and "ŞİŞME" all match the same word.
const FOLD: Record<string, string> = { ı: "i", ç: "c", ğ: "g", ö: "o", ş: "s", ü: "u", â: "a", î: "i", û: "u" };
export function fold(s: string): string {
  return s.toLocaleLowerCase("tr").replace(/[ıçğöşüâîû]/g, (c) => FOLD[c]);
}

// Words: letters, digits, dots (section ids like 19.6) and underscores
// (pg_stat_statements stays one word, but its parts are added too).
function words(s: string): string[] {
  const out = new Set<string>();
  for (const w of fold(s).split(/[^a-z0-9._]+/)) {
    if (!w) continue;
    out.add(w);
    if (w.includes("_")) for (const p of w.split("_")) if (p) out.add(p);
  }
  return [...out];
}

// Damerau-Levenshtein distance with an early exit: we only care whether it is
// at most `max`, so a row whose minimum passes `max` stops the loop.
function within(a: string, b: string, max: number): boolean {
  if (Math.abs(a.length - b.length) > max) return false;
  let prev2: number[] = [];
  let prev = Array.from({ length: b.length + 1 }, (_, j) => j);
  for (let i = 1; i <= a.length; i++) {
    const cur = [i];
    let rowMin = i;
    for (let j = 1; j <= b.length; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1;
      let v = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost);
      if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) v = Math.min(v, prev2[j - 2] + 1);
      cur.push(v);
      rowMin = Math.min(rowMin, v);
    }
    if (rowMin > max) return false;
    prev2 = prev;
    prev = cur;
  }
  return prev[b.length] <= max;
}

interface Field {
  text: string; // folded
  words: string[];
  weight: number;
}
interface Entry {
  hit: Omit<TitleHit, "score">;
  id: string;
  fields: Field[];
  order: number;
}

let INDEX: Entry[] | null = null;
function index(): Entry[] {
  if (INDEX) return INDEX;
  const out: Entry[] = [];
  for (const part of PARTS)
    for (const ch of part.chapters)
      for (const s of ch.sections ?? []) {
        if (!s.ready) continue;
        const chapterLabel = part.id === "VIII" ? `Ek ${ch.no} · ${ch.tr}` : typeof ch.no === "number" ? `Bölüm ${ch.no} · ${ch.tr}` : ch.tr;
        const field = (text: string, weight: number): Field => ({ text: fold(text), words: words(text), weight });
        out.push({
          hit: {
            id: s.id,
            tr: s.tr,
            title: s.title,
            where: `Kısım ${part.id} · ${chapterLabel}`,
            href: sectionHref(s.id),
          },
          id: fold(s.id),
          fields: [field(s.tr, 6), field(s.title, 5), field(`${ch.tr} ${ch.title}`, 2), field(part.tr, 1)],
          order: out.length,
        });
      }
  INDEX = out;
  return out;
}

// Score of one query token against one entry; 0 means "does not match".
function tokenScore(t: string, e: Entry): number {
  // Section ids: "19.6" exact, "19." or "66" as a chapter prefix.
  if (e.id === t) return 100;
  if (/\d/.test(t) && (e.id.startsWith(t + ".") || e.id.startsWith(t))) return 30;
  let best = 0;
  for (const f of e.fields) {
    for (const w of f.words) {
      let s = 0;
      if (w === t) s = 10;
      else if (w.startsWith(t)) s = 7;
      else if (t.length >= 4 && within(t, w.slice(0, t.length), t.length >= 7 ? 2 : 1)) s = 3; // a typo in what was typed so far
      if (s) best = Math.max(best, s * f.weight);
    }
    if (!best && t.length >= 3 && f.text.includes(t)) best = Math.max(best, 4 * f.weight); // inside a word
  }
  return best;
}

/** Ranked title matches: every word of the query must match somewhere. */
export function searchTitles(query: string, limit = 8): TitleHit[] {
  const tokens = fold(query).split(/\s+/).filter(Boolean);
  if (!tokens.length) return [];
  const hits: (TitleHit & { order: number })[] = [];
  for (const e of index()) {
    let total = 0;
    for (const t of tokens) {
      const s = tokenScore(t, e);
      if (!s) {
        total = 0;
        break;
      }
      total += s;
    }
    if (total) hits.push({ ...e.hit, score: total, order: e.order });
  }
  hits.sort((a, b) => b.score - a.score || a.order - b.order);
  return hits.slice(0, limit);
}
