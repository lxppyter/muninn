"use client";

// Interactive visual for section 7.7 VALUES Lists: how one type is chosen for
// a VALUES column. Results come from a real PostgreSQL 19 server
// (generated/visuals.json); the build checks every resolved type.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

const v = (visuals as unknown as {
  valueTypes: {
    cases: { id: string; items: string[] }[];
    results: Record<string, { sql: string; each: string[]; rows?: (string | null)[][]; error?: string }>;
  };
}).valueTypes;

const NOTES: Record<string, string> = {
  int: "İki değer de integer; kolon integer.",
  "int-num": "integer ile numeric birlikte numeric'e çıkar: her integer kayıpsız numeric olabilir.",
  "unknown-int": "Tırnaklı '1' henüz tipsizdir (unknown). Tipi belli tek değer integer olduğu için '1' de integer'a çevrilir.",
  "metin-int": "'USD' de unknown; kolon integer seçilir ve 'USD' integer'a çevrilemez. Hata, tip seçildikten sonra, değer dönüştürülürken çıkar.",
  "tarih-metin": "İki değer de tipsiz; başka bir ipucu yoksa unknown değerler text olur. Tarih gibi görünmeleri önemsiz.",
  "tarih-cast": "Yalnızca ilk değere ::date yazmak yeter; ikinci, tipsiz değer de date'e çevrilir.",
  null: "NULL tipsizdir; kolonun tipini diğer değer belirler.",
  "hep-null": "Tipi belli hiçbir değer yok; kolon text olur.",
  "int-text": "integer ile text arasında örtük bir dönüşüm yok. İki tip de belli olduğunda PostgreSQL birini diğerine zorlamaz.",
};

export function ValuesTypes() {
  const [id, setId] = useState("unknown-int");
  const c = v.cases.find((x) => x.id === id)!;
  const r = v.results[id];
  return (
    <Frame label="Kolonun tipi ne olur?" hint="VALUES · iki satır, bir kolon">
      <Chips label="Değerler" items={v.cases.map((x) => ({ id: x.id, label: x.items.join(" , ") }))} value={id} onChange={setId} />
      <SqlCode sql={r.sql} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="rounded border border-rule bg-ground px-3 py-2">
          <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Tek başına tipleri</div>
          {c.items.map((x, i) => (
            <div key={i} className="font-mono text-[12px] break-words text-pale">
              {x} → <span className={r.each[i] === "unknown" ? "text-muted" : "text-pale"}>{r.each[i]}</span>
            </div>
          ))}
        </div>
        <div className="rounded border border-signal/60 bg-tint px-3 py-2">
          <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Kolon</div>
          {r.error ? (
            <div className="font-mono text-[12px] break-words text-signal">ERROR: {r.error}</div>
          ) : (
            r.rows!.map((row, i) => (
              <div key={i} className="font-mono text-[12px] break-words text-pale">
                {row[0] ?? "NULL"} → <span className="text-signal">{row[1]}</span>
              </div>
            ))
          )}
        </div>
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
