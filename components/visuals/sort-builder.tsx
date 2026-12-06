"use client";

// Interactive visual for section 7.5 Sorting Rows: one ORDER BY key, a
// direction and a NULLS choice. Results come from a real PostgreSQL 19 server
// (generated/visuals.json); the build checks NULL placement and city orders.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Opt = { id: string; label: string };
const s = (visuals as unknown as {
  sorts: {
    keys: (Opt & { col: number })[];
    dirs: Opt[];
    nulls: Opt[];
    results: Record<string, { sql: string; rows: (string | null)[][] }>;
  };
}).sorts;

const HEAD = ["no", "şehir", "kg", "teslim"];

function note(key: string, dir: string, nulls: string) {
  if (key === "teslim") {
    const last = nulls === "last" || (nulls === "def" && dir === "asc");
    return nulls === "def"
      ? `NULL en büyük değer gibi sıralanır: ASC'de sona, DESC'te başa düşer. Şu an ${last ? "sonda" : "başta"}.`
      : `${nulls === "first" ? "NULLS FIRST" : "NULLS LAST"} yönden bağımsız olarak NULL'ları ${last ? "sona" : "başa"} koyar.`;
  }
  if (key === "sehir") return "Örnek veritabanı C.UTF-8 harmanlamasıyla sıralar: Ç ve İ bayt değerine göre Z'den sonra gelir.";
  if (key === "sehir-tr") return "COLLATE \"tr-TR-x-icu\" Türk alfabesini kullanır: Çorum C'den, İzmir I'dan sonra, Zonguldak sonda.";
  return "101 ile 103 aynı ağırlıkta (2,5 kg). Aralarındaki sırayı ikinci anahtar gonderi_no belirliyor; o olmasaydı bu sıra tanımsız olurdu.";
}

export function SortBuilder() {
  const [key, setKey] = useState("teslim");
  const [dir, setDir] = useState("desc");
  const [nulls, setNulls] = useState("def");
  const k = s.keys.find((x) => x.id === key)!;
  const r = s.results[`${key}|${dir}|${nulls}`];
  return (
    <Frame label="ORDER BY kur" hint="Hızlı Kargo · yedi gönderi">
      <Chips label="Anahtar" items={s.keys} value={key} onChange={setKey} />
      <Chips label="Yön" items={s.dirs} value={dir} onChange={setDir} />
      <Chips label="NULL" items={s.nulls} value={nulls} onChange={setNulls} />
      <SqlCode sql={r.sql} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="rounded border border-signal/60 bg-tint px-3 py-2">
        <div className="mb-1 grid grid-cols-[2.5rem_1fr_3rem_1fr] gap-2 font-mono text-[10px] tracking-[0.1em] text-muted uppercase">
          {HEAD.map((h, i) => (
            <span key={h} className={i === k.col ? "text-signal" : ""}>{h}</span>
          ))}
        </div>
        {r.rows.map((row) => (
          <div key={row[0]} className="grid grid-cols-[2.5rem_1fr_3rem_1fr] gap-2 font-mono text-[12px]">
            {row.map((v, i) => (
              <span key={i} className={`break-words ${i === k.col ? "text-signal" : v === null ? "text-muted" : "text-pale"}`}>
                {v ?? "NULL"}
              </span>
            ))}
          </div>
        ))}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{note(key, dir, nulls)}</p>
    </Frame>
  );
}
