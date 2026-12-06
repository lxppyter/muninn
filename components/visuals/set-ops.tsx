"use client";

// Interactive visual for section 7.4 Combining Queries: how many copies of
// each name UNION, INTERSECT and EXCEPT keep, with and without ALL.
// Results come from a real PostgreSQL 19 server (generated/visuals.json);
// the build checks every count against the rule shown here.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Side = { id: string; left: string; right: string };
const s = (visuals as unknown as {
  setops: {
    input: Record<string, Record<string, number>>;
    names: string[];
    ops: { id: string; label: string }[];
    sides: Side[];
    results: Record<string, { sql: string; rows: string[] }>;
  };
}).setops;

const BRANCH: Record<string, string> = { kadikoy: "Kadıköy", besiktas: "Beşiktaş" };

const RULES: Record<string, { rule: string; note: string }> = {
  union: { rule: "en az birinde varsa → 1", note: "İki listenin birleşimi; tekrarlar atılır. Her isim bir kez." },
  "union-all": { rule: "a + b", note: "Satırlar olduğu gibi alt alta eklenir; tekrar kontrolü yok, bu yüzden en ucuzu." },
  intersect: { rule: "ikisinde de varsa → 1", note: "Yalnızca iki şubeye de gelmiş sahipler." },
  "intersect-all": { rule: "min(a, b)", note: "Her isim, iki taraftaki kopya sayısının küçüğü kadar kalır." },
  except: { rule: "solda var, sağda yok → 1", note: "Soldaki sorguda olup sağdakinde olmayanlar. Yönü değiştirmeyi dene." },
  "except-all": { rule: "max(a − b, 0)", note: "Soldaki her kopya, sağdaki bir kopyayla silinir; artan kopyalar kalır." },
};

export function SetOps() {
  const [op, setOp] = useState("union");
  const [side, setSide] = useState("kb");
  const sd = s.sides.find((x) => x.id === side)!;
  const r = s.results[`${side}|${op}`];
  const count = (n: string) => r.rows.filter((x) => x === n).length;
  const a = s.input[sd.left];
  const b = s.input[sd.right];
  return (
    <Frame label="Hangi isimler, kaç kez?" hint="Patili Veteriner · iki şube">
      <Chips label="İşlem" items={s.ops} value={op} onChange={setOp} />
      <Chips
        label="Yön"
        items={s.sides.map((x) => ({ id: x.id, label: `${BRANCH[x.left]} önce` }))}
        value={side}
        onChange={setSide}
      />
      <SqlCode sql={r.sql} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="rounded border border-rule bg-ground px-3 py-2">
        <div className="mb-1 grid grid-cols-4 gap-2 font-mono text-[10px] tracking-[0.1em] text-muted uppercase">
          <span>sahip</span>
          <span>a · {BRANCH[sd.left]}</span>
          <span>b · {BRANCH[sd.right]}</span>
          <span className="text-signal">sonuç</span>
        </div>
        {s.names.map((n) => {
          const c = count(n);
          return (
            <div key={n} className="grid grid-cols-4 gap-2 font-mono text-[12px]">
              <span className="text-pale">{n}</span>
              <span className="text-muted">{a[n] ?? 0}</span>
              <span className="text-muted">{b[n] ?? 0}</span>
              <span className={c ? "text-signal" : "text-muted"}>{c ? `${c} ×` : "—"}</span>
            </div>
          );
        })}
        <div className="mt-2 border-t border-rule pt-1 font-mono text-[11px] text-muted">
          kural: {RULES[op].rule} · toplam {r.rows.length} satır
        </div>
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{RULES[op].note}</p>
    </Frame>
  );
}
