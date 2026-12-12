"use client";

// Interactive visual for section 7.3 Select Lists: DISTINCT and DISTINCT ON.
// Results come from a real PostgreSQL 19 server (generated/visuals.json);
// the build checks row counts and which rows DISTINCT ON keeps.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Row = (string | null)[];
type Mode = { id: string; label: string; sql: string };
const d = (visuals as unknown as {
  distincts: { source: Row[]; modes: Mode[]; results: Record<string, { fields: string[]; rows: Row[] }> };
}).distincts;

const NOTES: Record<string, string> = {
  tumu: "DISTINCT yoksa her satır sonuçta: aynı tür altı kez tekrar edebilir.",
  tur: "Altı satırdan iki farklı tür kaldı. DISTINCT, seçim listesindeki değerlere bakar; hangi satırdan geldiklerine değil.",
  "musteri-tur": "İki kolon birlikte karşılaştırılır: (1, yatırma) üç kez vardı, bir kez kaldı.",
  kanal: "İki NULL kanal tek bir NULL satırına indi. DISTINCT için NULL'lar birbirine eşit sayılır; = ile karşılaştırmanın aksine.",
  "on-son": "Her müşteriden bir satır: ORDER BY'a göre ilk gelen. tarih DESC olduğu için en yeni işlem kaldı.",
  "on-ilk": "Aynı DISTINCT ON, ama tarih artan: bu kez her müşterinin en eski işlemi.",
  "on-kucuk": "Hangi satırın kalacağına ORDER BY karar verir. Tutara göre sıralayınca her müşterinin en küçük işlemi kaldı.",
};

export function DistinctPicker() {
  const [id, setId] = useState("on-son");
  const m = d.modes.find((x) => x.id === id)!;
  const r = d.results[id];
  const on = id.startsWith("on-");
  const kept = new Set(on ? r.rows.map((x) => x[0]) : []);
  return (
    <Frame label="Hangi satırlar kalıyor?" hint="Cüzdan · altı işlem">
      <Chips label="Sorgu" items={d.modes.map(({ id, label }) => ({ id, label }))} value={id} onChange={setId} />
      <SqlCode sql={m.sql} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="rounded border border-rule bg-ground px-3 py-2">
          <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">islem · 6 satır</div>
          {d.source.map((s) => (
            <div key={s[0]} className={`font-mono text-[11.5px] break-words ${on ? (kept.has(s[0]) ? "text-signal" : "text-muted") : "text-pale"}`}>
              #{s[0]} · m{s[1]} · {s[2]} · {s[3] ?? "NULL"} · {s[4]} · {s[5]}
            </div>
          ))}
        </div>
        <div className="rounded border border-signal/60 bg-tint px-3 py-2">
          <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">
            Sonuç · {r.rows.length} satır · {r.fields.join(", ").toUpperCase()}
          </div>
          {r.rows.map((row, i) => (
            <div key={i} className="font-mono text-[12px] break-words text-pale">
              {row.map((v) => v ?? "NULL").join(" · ")}
            </div>
          ))}
        </div>
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
