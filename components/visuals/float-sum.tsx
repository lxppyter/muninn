"use client";

// Interactive visual for section 8.1 Numeric Types: the same amount added n
// times as real, double precision and numeric. Results come from a real
// PostgreSQL 19 server (generated/visuals.json); the build checks that
// numeric is always exact and that 0.25 is exact in every type.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

const f = (visuals as unknown as {
  floatSums: {
    amounts: string[];
    counts: number[];
    results: Record<string, { sql: string; values: string[]; exact: string; ok: boolean[] }>;
  };
}).floatSums;

const TYPES = ["real", "double precision", "numeric"];

export function FloatSum() {
  const [amount, setAmount] = useState("0.1");
  const [count, setCount] = useState("10");
  const r = f.results[`${amount}|${count}`];
  return (
    <Frame label="Aynı tutarı n kez topla" hint="CÜZDAN · KAYAN NOKTA VE NUMERIC">
      <Chips label="Tutar" items={f.amounts.map((a) => ({ id: a, label: a.replace(".", ",") }))} value={amount} onChange={setAmount} />
      <Chips label="Kaç kez" items={f.counts.map((n) => ({ id: String(n), label: `${n} kez` }))} value={count} onChange={setCount} />
      <SqlCode sql={r.sql} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="grid gap-2 sm:grid-cols-3">
        {TYPES.map((t, i) => (
          <div key={t} className={`rounded border px-3 py-2 ${r.ok[i] ? "border-rule bg-ground" : "border-signal/60 bg-tint"}`}>
            <div className="font-mono text-[10px] tracking-[0.14em] text-muted uppercase">{t.toUpperCase()}</div>
            <div className={`mt-1 font-mono text-[15px] break-all ${r.ok[i] ? "text-pale" : "text-signal"}`}>{r.values[i]}</div>
            <div className="mt-1 font-mono text-[11px] text-muted">{r.ok[i] ? "tam doğru" : `olması gereken ${r.exact}`}</div>
          </div>
        ))}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">
        {amount === "0.25"
          ? "0,25 = 1/4, ikili tabanda tam yazılabilen bir kesir. Bu yüzden üç tip de doğru topladı. Ama 0,1 ya da 0,01 gibi çoğu ondalık sayı ikili tabanda tam yazılamaz."
          : "0,1 ikili tabanda sonsuz bir kesirdir; real ve double precision onu yaklaşık saklar ve her toplamada hata birikir. real (4 bayt) daha az basamak tuttuğu için daha çabuk sapar. numeric ondalık değeri tam saklar."}
      </p>
    </Frame>
  );
}
