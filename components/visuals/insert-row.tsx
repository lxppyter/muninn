"use client";

// Interactive visual for section 6.1 Inserting Data.
// Each INSERT ran on a real PostgreSQL 19 server in its own rolled-back
// transaction (generated/visuals.json); the build checks every cell's source.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Form = { id: string; label: string; sql: string; src: string | null; wrong?: string[] };
type Res = { row?: (string | null)[]; error?: string; detail?: string | null };
const d = (visuals as unknown as { inserts: { cols: string[]; forms: Form[]; results: Record<string, Res> } }).inserts;

const SRC: Record<string, { label: string; cls: string }> = {
  v: { label: "verilen değer", cls: "border-rule bg-ground text-pale" },
  d: { label: "DEFAULT", cls: "border-signal/60 bg-tint text-signal" },
  n: { label: "NULL (varsayılanı yok)", cls: "border-dashed border-rule bg-ground text-muted" },
};

const NOTES: Record<string, string> = {
  sirali: "Değerler tablo tanımındaki sırayla kolonlara gidiyor. Çalışıyor, ama tablonun kolon sırasını ezbere bilmeyi gerektiriyor.",
  adli: "Kolonları istediğin sırada yazabilirsin; her değer adını verdiğin kolona gider. Doküman bu biçimi öneriyor.",
  eksik: "Yazılmayan gece ve durum, varsayılan değerlerini aldı.",
  soldan: "Kolon listesi yok, iki değer var: soldaki iki kolona gitti, gerisi varsayılanını aldı. oda'nın varsayılanı olmadığı için NULL. Bu biçim bir PostgreSQL eklentisi.",
  default: "DEFAULT kelimesi, kolonu listede tutarken 'buraya varsayılanı koy' der.",
  karisik: "Niyet 104 numaralı odada 2 geceydi. Kolon adı yazılmadığı için 2 oda'ya, 104 gece'ye gitti. İkisi de integer: sunucu hiçbir şey demedi.",
  misafirsiz: "misafir NOT NULL ve varsayılanı yok. Yazılmayan kolon NULL olur ve kısıta takılır. Satırın yarısını eklemek diye bir şey yok: her INSERT tam bir satır oluşturur.",
};

export function InsertRow() {
  const [id, setId] = useState("eksik");
  const f = d.forms.find((x) => x.id === id)!;
  const r = d.results[id];
  return (
    <Frame label="Bu hücre nereden geldi?" hint="Martı Otel · her INSERT boş tabloya, sonra ROLLBACK">
      <Chips label="INSERT" items={d.forms.map(({ id, label }) => ({ id, label }))} value={id} onChange={setId} />
      <SqlCode sql={f.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      {r.error ? (
        <div className="rounded border border-signal/60 bg-ground px-3 py-2 font-mono text-[12px] break-words">
          <div className="text-signal">ERROR: {r.error}</div>
          {r.detail && <div className="text-pale">DETAIL: {r.detail}</div>}
        </div>
      ) : (
        <>
          <div className="grid grid-cols-2 gap-2 sm:grid-cols-5">
            {d.cols.map((c, i) => {
              const s = f.src![i];
              const wrong = f.wrong?.includes(c);
              return (
                <div key={c} className={`rounded border px-2.5 py-1.5 ${wrong ? "border-signal bg-tint text-signal" : SRC[s].cls}`}>
                  <div className="font-mono text-[10px] tracking-[0.1em] text-muted uppercase">{c}</div>
                  <div className="font-mono text-[13px] break-words">{r.row![i] ?? "NULL"}</div>
                  <div className="text-[10.5px] text-muted">{wrong ? "verilen · yanlış kolon" : SRC[s].label}</div>
                </div>
              );
            })}
          </div>
        </>
      )}
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
