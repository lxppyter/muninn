"use client";

// Interactive visual for section 6.2 Updating Data.
// Each UPDATE ran on a real PostgreSQL 19 server against the same four
// accounts, in its own rolled-back transaction (generated/visuals.json).

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Stmt = { id: string; label: string; sql: string };
type Res = { tag?: string; rows?: (string | null)[][]; error?: string; detail?: string | null };
const d = (visuals as unknown as {
  updates: { cols: string[]; before: (string | null)[][]; stmts: Stmt[]; results: Record<string, Res> };
}).updates;

const NOTES: Record<string, string> = {
  tek: "WHERE birincil anahtarla tek satırı seçti; yalnızca o satırın bakiyesi değişti.",
  faiz: "Yeni değer bir ifade: her satır kendi eski bakiyesiyle hesaplandı. Doruk'un hesabı kapalı, WHERE onu almadı.",
  eski: "SET'teki bütün ifadeler satırın ESKİ değerlerini görür. onceki_bakiye = bakiye, düşülmeden önceki 5400.00'ı aldı; sıranın önemi yok.",
  "null-esit": "kampanya = NULL hiçbir satırda doğru değil, sonucu NULL. UPDATE 0: hata yok, değişiklik de yok.",
  "null-is": "NULL'u aramak için IS NULL. Üç hesap kampanyasızdı, üçü de güncellendi.",
  wheresiz: "WHERE yoksa tablodaki bütün satırlar güncellenir. Sunucu sormaz, uyarmaz.",
  check: "Barış'ın bakiyesi -920'ye düşecekti; CHECK reddetti. Tek komut olduğu için diğer üç hesap da değişmedi.",
};

export function UpdateDiff() {
  const [id, setId] = useState("eski");
  const s = d.stmts.find((x) => x.id === id)!;
  const r = d.results[id];
  const fields = d.cols.slice(2);
  return (
    <Frame label="Hangi hücreler değişti?" hint="Cüzdan · her UPDATE aynı dört hesaba, sonra ROLLBACK">
      <Chips label="UPDATE" items={d.stmts.map(({ id, label }) => ({ id, label }))} value={id} onChange={setId} />
      <SqlCode sql={s.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="mb-3 font-mono text-[12px] break-words">
        {r.error ? (
          <>
            <div className="text-signal">ERROR: {r.error}</div>
            {r.detail && <div className="text-pale">DETAIL: {r.detail}</div>}
          </>
        ) : (
          <span className="text-signal">{r.tag}</span>
        )}
      </div>
      <div className="grid gap-2 sm:grid-cols-2">
        {d.before.map((before, i) => {
          const after = r.rows ? r.rows[i] : before;
          return (
            <div key={i} className="rounded border border-rule bg-ground px-3 py-2">
              <div className="mb-1 font-mono text-[12px] text-pale">
                {before[0]} · {before[1]}
              </div>
              {fields.map((c, j) => {
                const k = j + 2;
                const changed = after[k] !== before[k];
                return (
                  <div key={c} className="flex justify-between gap-3 font-mono text-[11.5px]">
                    <span className="text-muted">{c}</span>
                    <span className={`text-right break-words ${changed ? "text-signal" : "text-pale"}`}>
                      {changed ? `${before[k] ?? "NULL"} → ${after[k] ?? "NULL"}` : (before[k] ?? "NULL")}
                    </span>
                  </div>
                );
              })}
            </div>
          );
        })}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
