"use client";

// Interactive visual for section 5.4 Generated Columns.
// All values are read from real PostgreSQL 19 output (generated/examples.json).

import { useState } from "react";
import { Frame } from "./frame";
import { SqlCode } from "@/components/sql-code";
import examples from "@/generated/examples.json";

type Res = { fields: string[]; rows: (string | null)[][] };
const ex = (examples as unknown as { examples: Record<string, { results: Res[] }> }).examples;
const lastRows = (id: string) => ex[id].results.filter((r) => r.fields.length).at(-1)!;
const dune = (id: string) => {
  const r = lastRows(id);
  const row = r.rows.find((x) => x[0] === "Dune")!;
  return Object.fromEntries(r.fields.map((f, i) => [f, row[i]])) as Record<string, string>;
};

const before = dune("5.4/kurulum");
const after = dune("5.4/guncelleme");
const sizes = lastRows("5.4/boyut").rows as [string, string][];

const STEPS = [
  {
    sql: "INSERT INTO fiyat (kitap, net) VALUES ('Dune', 250);",
    row: before,
    stored: "computed",
    virtual: "none",
    note: "Satır yazılırken STORED kolon hesaplandı ve diske yazıldı. VIRTUAL kolon için diskte hiçbir şey yok.",
  },
  {
    sql: "UPDATE fiyat SET net = 275 WHERE kitap = 'Dune';",
    row: after,
    stored: "computed",
    virtual: "none",
    note: "Taban kolon değişti, STORED kolon yeniden hesaplanıp yeniden yazıldı. VIRTUAL kolonun yine diskte yeri yok.",
  },
  {
    sql: "SELECT kdvli, raf_etiketi FROM fiyat;",
    row: after,
    stored: "read",
    virtual: "computed",
    note: "Okurken STORED kolon diskten olduğu gibi okundu. VIRTUAL kolon tam bu anda, satırdaki kitap ve net'ten hesaplandı.",
  },
] as const;

function Lane({
  title,
  col,
  value,
  state,
  kind,
}: {
  title: string;
  col: string;
  value: string;
  state: "computed" | "read" | "none";
  kind: "stored" | "virtual";
}) {
  const onDisk = kind === "stored";
  return (
    <div className="rounded border border-rule bg-ground p-3">
      <div className="mb-2 flex items-baseline justify-between font-mono text-[10.5px] tracking-[0.14em] uppercase">
        <span className="text-pale">{title}</span>
        <span className="text-muted">{col}</span>
      </div>
      <div className="mb-2 font-mono text-[10px] tracking-[0.12em] text-muted uppercase">Diskte</div>
      <div
        className={`mb-3 rounded border px-2.5 py-2 font-mono text-[13px] ${
          onDisk ? "border-rule bg-raised text-pale" : "border-dashed border-rule text-muted/70 italic"
        }`}
      >
        {onDisk ? value : "yer kaplamıyor"}
      </div>
      <div className="mb-2 font-mono text-[10px] tracking-[0.12em] text-muted uppercase">Bu adımda</div>
      <div
        className={`rounded border px-2.5 py-2 font-mono text-[12.5px] ${
          state === "computed"
            ? "border-signal bg-tint text-pale"
            : state === "read"
              ? "border-tk-string/50 bg-[#8bd5a60d] text-pale"
              : "border-rule text-muted"
        }`}
      >
        {state === "computed" ? `✱ hesaplandı → ${value}` : state === "read" ? `↑ diskten okundu → ${value}` : "— hiçbir şey yapılmadı"}
      </div>
    </div>
  );
}

export function StoredVsVirtual() {
  const [step, setStep] = useState(0);
  const s = STEPS[step];
  return (
    <Frame label="STORED ve VIRTUAL ne zaman hesaplanır?" hint={`Adım ${step + 1} / ${STEPS.length}`}>
      <div className="mb-4 flex flex-wrap gap-2">
        {STEPS.map((st, i) => (
          <button
            key={i}
            onClick={() => setStep(i)}
            className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
              step === i ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
            }`}
          >
            {i + 1}. {st.sql.split(" ")[0]}
          </button>
        ))}
      </div>
      <SqlCode sql={s.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2" />
      <div className="grid gap-3 sm:grid-cols-2">
        <Lane title="STORED" col="kdvli" value={s.row.kdvli} state={s.stored} kind="stored" />
        <Lane title="VIRTUAL" col="raf_etiketi" value={s.row.raf_etiketi} state={s.virtual} kind="virtual" />
      </div>
      <p className="mt-4 text-[13.5px] leading-relaxed text-muted">{s.note}</p>

      <div className="mt-5 border-t border-rule pt-4">
        <div className="mb-2 font-mono text-[10.5px] tracking-[0.14em] text-muted uppercase">
          Bedeli: 10.000 satırlık iki tablonun diskteki boyutu
        </div>
        {sizes.map(([tur, boyut]) => {
          const kb = Number(boyut.replace(/[^\d]/g, ""));
          const max = Math.max(...sizes.map(([, b]) => Number(b.replace(/[^\d]/g, ""))));
          return (
            <div key={tur} className="mb-1.5 flex items-center gap-3 font-mono text-[12px]">
              <span className="w-16 text-muted">{tur}</span>
              <div className="h-4 flex-1 rounded-sm bg-ground">
                <div
                  className={`h-4 rounded-sm ${tur === "STORED" ? "bg-signal/70" : "bg-tk-number/60"}`}
                  style={{ width: `${(kb / max) * 100}%` }}
                />
              </div>
              <span className="w-16 text-right text-pale">{boyut}</span>
            </div>
          );
        })}
        <p className="mt-2 text-[12.5px] text-muted">
          STORED disk harcar, okuması ucuzdur. VIRTUAL disk harcamaz, her okumada hesaplanır.
        </p>
      </div>
    </Frame>
  );
}
