"use client";

// Interactive visual for section 6.3 Deleting Data.
// Each DELETE ran on a real PostgreSQL 19 server against the same six
// shipments, in its own rolled-back transaction (generated/visuals.json).

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Stmt = { id: string; label: string; sql: string };
type Res = { tag: string; gone: string[] };
const d = (visuals as unknown as {
  deletes: { before: (string | null)[][]; stmts: Stmt[]; results: Record<string, Res> };
}).deletes;

const NOTES: Record<string, string> = {
  iptal: "WHERE'e uyan iki iptal gönderisi silindi, diğerleri yerinde.",
  tek: "Birincil anahtarla tek satır. Silmede de bir satırı güvenle seçmenin yolu bu.",
  eski: "Tarihi Aralık'tan önce olan iki gönderi gitti. Tarihi NULL olanlar karşılaştırmaya hiç girmedi.",
  not: "Niyet 'Aralık teslimleri dışında her şeyi sil'di. Ama NULL tarihli üç gönderi kaldı: NULL >= tarih NULL, NOT NULL da NULL. WHERE yalnızca doğru olan satırları alır.",
  "not-null": "NULL'u açıkça sormak gerekiyor. Şimdi yalnızca Aralık'ta teslim edilen HK-106 kaldı.",
  wheresiz: "WHERE yoksa bütün satırlar silinir. Tablo durur, ama içi boş.",
};

export function DeleteFilter() {
  const [id, setId] = useState("not");
  const s = d.stmts.find((x) => x.id === id)!;
  const r = d.results[id];
  return (
    <Frame label="Hangi satırlar gidiyor?" hint="Hızlı Kargo · her DELETE aynı altı gönderiye, sonra ROLLBACK">
      <Chips label="DELETE" items={d.stmts.map(({ id, label }) => ({ id, label }))} value={id} onChange={setId} />
      <SqlCode sql={s.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="mb-2 font-mono text-[12px] text-signal">{r.tag}</div>
      <div className="grid gap-1.5 sm:grid-cols-2">
        {d.before.map((row) => {
          const gone = r.gone.includes(row[0]!);
          return (
            <div
              key={row[0]}
              className={`flex flex-wrap justify-between gap-x-3 rounded border px-3 py-1.5 font-mono text-[12px] ${
                gone ? "border-signal/60 bg-tint text-signal line-through" : "border-rule bg-ground text-pale"
              }`}
            >
              <span>
                {row[0]} · {row[1]}
              </span>
              <span className={gone ? "" : "text-muted"}>
                {row[2]} · {row[3] ?? "NULL"}
              </span>
            </div>
          );
        })}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
