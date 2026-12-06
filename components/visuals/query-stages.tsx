"use client";

// Interactive visual for section 7.1 Overview: the logical order in which a
// SELECT is evaluated. Every stage's rows come from a real PostgreSQL 19
// server; the build checks that the last stage equals the real query.

import { useState } from "react";
import { Frame } from "./frame";
import visuals from "@/generated/visuals.json";

type Stage = { id: string; label: string; line: number };
type Res = { fields: string[]; rows: (string | null)[][] };
const d = (visuals as unknown as { stages: { query: string; stages: Stage[]; results: Record<string, Res> } }).stages;

const NOTES: Record<string, string> = {
  from: "Önce kaynak: FROM, kitap tablosunun bütün satırlarını getirir.",
  where: "WHERE satır satır eler: 400 TL ve üstü iki kitap gitti. Burada henüz grup yok, toplam yok.",
  group: "GROUP BY kalan satırları yazara göre gruplar. Artık her satır bir grup; parantezdeki sayılar stoklar.",
  having: "HAVING grupları eler: Tanpınar'ın kalan tek kitabının stoğu 1, toplam > 1 değil.",
  select: "SELECT ancak şimdi çalışır: sum(stok) hesaplanır, toplam_stok adı burada doğar. Sıra henüz yok.",
  order: "ORDER BY, SELECT'ten sonra geldiği için toplam_stok adını kullanabilir.",
  limit: "En son LIMIT: ilk iki satır kalır. Sıralama olmadan 'ilk iki' anlamsız olurdu.",
};

export function QueryStages() {
  const [i, setI] = useState(0);
  const s = d.stages[i];
  const r = d.results[s.id];
  const lines = d.query.split("\n");
  // The SELECT line (index 0) becomes active only at the SELECT stage.
  const active = new Set(d.stages.slice(0, i + 1).map((x) => x.line));
  return (
    <Frame label="Sorgu hangi sırayla işlenir?" hint="Sayfa kitapçısı · her adımın satırları sunucudan">
      <div className="mb-3 flex flex-wrap gap-1.5">
        {d.stages.map((x, j) => (
          <button
            key={x.id}
            type="button"
            onClick={() => setI(j)}
            className={`rounded border px-2 py-0.5 font-mono text-[11.5px] ${
              j === i ? "border-signal bg-tint text-signal" : j < i ? "border-rule text-pale" : "border-rule text-muted"
            }`}
          >
            {j + 1}. {x.label}
          </button>
        ))}
      </div>
      <div className="mb-4 rounded border border-rule bg-ground px-3 py-2 font-mono text-[12.5px] leading-relaxed">
        {lines.map((l, j) => (
          <div key={j} className={j === s.line ? "text-signal" : active.has(j) ? "text-pale" : "text-muted/50"}>
            {l}
          </div>
        ))}
      </div>
      <div className="mb-1.5 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">
        {r.rows.length} satır
      </div>
      <div className="space-y-1">
        {r.rows.map((row, j) => (
          <div key={j} className="rounded border border-rule bg-ground px-3 py-1 font-mono text-[12px] break-words text-pale">
            {row.join(" · ")}
          </div>
        ))}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[s.id]}</p>
    </Frame>
  );
}
