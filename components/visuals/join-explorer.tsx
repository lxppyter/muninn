"use client";

// Interactive visual for section 7.2 Table Expressions: join types.
// Every result comes from a real PostgreSQL 19 server (generated/visuals.json);
// the build checks each row pair against the notes.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Row = (string | null)[];
type Kind = { id: string; label: string; sql: string };
const d = (visuals as unknown as {
  joins: { left: Row[]; right: Row[]; kinds: Kind[]; results: Record<string, Row[]> };
}).joins;

const NOTES: Record<string, string> = {
  inner: "Yalnızca eşleşen çiftler. Rezervasyonu olmayan 301 ve odası atanmamış 5 numaralı rezervasyon sonuçta yok.",
  left: "Soldaki (oda) her satır en az bir kez çıkar. 301'in eşi yok: rezervasyon tarafı NULL ile dolduruldu.",
  right: "Bu kez sağdaki (rezervasyon) her satır korunur: 5 numaralı rezervasyonun odası yok, oda tarafı NULL.",
  full: "İki tarafın da eşleşmeyen satırları korunur: hem 301 hem 5 numaralı rezervasyon.",
  on: "Tarih koşulu ON'da: birleşmeden ÖNCE uygulanır. Eski rezervasyonlar eşleşmez ama odalar yine de korunur; beş oda da sonuçta.",
  where: "Aynı koşul WHERE'de: birleşmeden SONRA uygulanır. NULL tarihli satırlar koşulu geçemez; LEFT JOIN fiilen INNER JOIN'e döndü.",
  anti: "LEFT JOIN + WHERE sağ taraf IS NULL: hiç rezervasyonu olmayan odalar. 'Eşi olmayanları bul' kalıbı.",
};

export function JoinExplorer() {
  const [id, setId] = useState("on");
  const k = d.kinds.find((x) => x.id === id)!;
  const rows = d.results[id];
  const leftIn = new Set(rows.map((r) => r[0]));
  const rightIn = new Set(rows.map((r) => r[2]));
  const src = (title: string, list: Row[], used: Set<string | null>) => (
    <div className="rounded border border-rule bg-ground px-3 py-2">
      <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">{title}</div>
      {list.map((r) => (
        <div key={r[0]} className={`font-mono text-[11.5px] ${used.has(r[0]) ? "text-pale" : "text-muted line-through"}`}>
          {r.map((v) => v ?? "NULL").join(" · ")}
        </div>
      ))}
    </div>
  );
  return (
    <Frame label="Hangi satırlar birleşiyor?" hint="Martı Otel · oda ve rezervasyon">
      <Chips label="Birleşim" items={d.kinds.map(({ id, label }) => ({ id, label }))} value={id} onChange={setId} />
      <SqlCode sql={k.sql + ";"} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="mb-3 grid gap-2 sm:grid-cols-2">
        {src("oda (sol)", d.left, leftIn)}
        {src("rezervasyon (sağ) · rez_no · oda_no · giris", d.right, rightIn)}
      </div>
      <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Sonuç · {rows.length} satır</div>
      <div className="space-y-1">
        {rows.map((r, i) => (
          <div key={i} className="grid grid-cols-2 gap-2 font-mono text-[12px]">
            <div className={`rounded border px-2 py-0.5 ${r[0] === null ? "border-dashed border-rule text-muted italic" : "border-rule bg-ground text-pale"}`}>
              {r[0] === null ? "NULL · NULL" : `${r[0]} · ${r[1]}`}
            </div>
            <div className={`rounded border px-2 py-0.5 ${r[2] === null ? "border-dashed border-rule text-muted italic" : "border-rule bg-ground text-pale"}`}>
              {r[2] === null ? "NULL · NULL" : `${r[2]} · ${r[3]}`}
            </div>
          </div>
        ))}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
