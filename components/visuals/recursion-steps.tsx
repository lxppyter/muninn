"use client";

// Interactive visual for section 7.8 WITH Queries: a recursive query one
// iteration at a time. Results come from a real PostgreSQL 19 server
// (generated/visuals.json); the build checks rows per iteration, SEARCH
// orders and which rows CYCLE marks.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Row = [string, string, number, boolean];
const v = (visuals as unknown as {
  recursion: { modes: { id: string; label: string; sql: string }[]; results: Record<string, Row[]> };
}).recursion;

function note(mode: string, step: number, last: number, work: Row[]) {
  if (step === 0) return "Adım 0: özyinelemesiz kısım bir kez çalışır. Sonucu hem çıktıya eklenir hem de ilk çalışma tablosu olur.";
  if (step > last)
    return mode === "cycle"
      ? "Döngü olarak işaretlenen satırlar bir daha genişletilmez. Çalışma tablosu boş kaldı ve sorgu durdu."
      : "Son şubelerin altında merkez yok: özyinelemeli kısım hiç satır üretmedi, çalışma tablosu boş, sorgu durdu.";
  const cyc = work.filter((r) => r[3]).length;
  if (cyc) return `Adım ${step}: ${cyc} satır, yolunda zaten bulunan bir şehre (İstanbul) döndü. CYCLE bu satırları dongu = true ile işaretliyor.`;
  return `Adım ${step}: özyinelemeli kısım yalnızca bir önceki adımın satırlarını (çalışma tablosu) görür ve ${work.length} yeni satır üretir.`;
}

export function RecursionSteps() {
  const [mode, setMode] = useState("genislik");
  const [step, setStep] = useState(0);
  const m = v.modes.find((x) => x.id === mode)!;
  const rows = v.results[mode];
  const last = Math.max(...rows.map((r) => r[2]));
  const s = Math.min(step, last + 1);
  const work = rows.filter((r) => r[2] === s);
  const done = rows.filter((r) => r[2] <= s);
  const steps = Array.from({ length: last + 2 }, (_, i) => ({ id: String(i), label: i > last ? `${i} · boş` : `Adım ${i}` }));
  return (
    <Frame label="Özyineleme adım adım" hint="Hızlı Kargo · merkezler ve hatlar">
      <Chips label="Sorgu" items={v.modes} value={mode} onChange={(x) => { setMode(x); setStep(0); }} />
      <Chips label="Adım" items={steps} value={String(s)} onChange={(x) => setStep(Number(x))} />
      <SqlCode sql={m.sql} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="rounded border border-signal/60 bg-tint px-3 py-2">
          <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Çalışma tablosu · {work.length} satır</div>
          {work.length === 0 && <div className="font-mono text-[12px] text-muted">(boş)</div>}
          {work.map((r, i) => (
            <div key={i} className={`font-mono text-[12px] break-words ${r[3] ? "text-signal" : "text-pale"}`}>
              {r[0]} · {r[1]}{r[3] && " · döngü"}
            </div>
          ))}
        </div>
        <div className="rounded border border-rule bg-ground px-3 py-2">
          <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">
            Sonuç · {done.length} satır{s > last && mode !== "cycle" ? " · SEARCH sırasıyla" : ""}
          </div>
          {(s > last ? rows : done).map((r, i) => (
            <div key={i} className={`font-mono text-[11.5px] break-words ${r[2] === s ? "text-signal" : r[3] ? "text-signal/70" : "text-pale"}`}>
              {r[0]} · {r[1]} · adım {r[2]}
            </div>
          ))}
        </div>
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{note(mode, s, last, work)}</p>
    </Frame>
  );
}
