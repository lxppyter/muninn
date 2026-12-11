"use client";

// Interactive visuals for section 5.2 Default Values.
// Every INSERT and resulting row was run on a real PostgreSQL 19 server
// (generated/visuals.json, built by npm run visuals from examples/5.2.sql).

import { useState } from "react";
import { Frame } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Choice = "omit" | "default" | "null" | "value";
const FILL = visuals.fill as {
  cols: { col: string; value: string }[];
  choices: Choice[];
  results: Record<string, { sql: string; row: Record<string, string | null> }>;
};

const CHOICE_LABEL: Record<Choice, string> = {
  omit: "yazma",
  default: "DEFAULT",
  null: "NULL",
  value: "değer ver",
};

// From the kurulum block of examples/5.2.sql
const DEFAULTS: Record<string, string | null> = { adet: "1", durum: "'yeni'", notlar: null };

type Source = "default" | "nodefault" | "null" | "value";
const SOURCE_STYLE: Record<Source, string> = {
  default: "border-tk-string/60 bg-tk-string/5",
  nodefault: "border-dashed border-muted/60 bg-ground",
  null: "border-tk-qident/60 bg-tk-qident/6",
  value: "border-signal/60 bg-tint",
};
const SOURCE_TEXT: Record<Source, string> = {
  default: "varsayılandan geldi",
  nodefault: "varsayılanı yok → NULL",
  null: "NULL'ı sen yazdın",
  value: "senin değerin",
};

export function DefaultFill() {
  const [picks, setPicks] = useState<Choice[]>(["omit", "omit", "omit"]);
  const r = FILL.results[picks.join("|")];
  const source = (i: number): Source => {
    const p = picks[i];
    if (p === "value") return "value";
    if (p === "null") return "null";
    return DEFAULTS[FILL.cols[i].col] === null ? "nodefault" : "default";
  };

  return (
    <Frame label="Satır nasıl doluyor?" hint="Her kolon için seç">
      <div className="mb-4 rounded border border-rule bg-ground px-3 py-2 font-mono text-[12.5px] text-muted">
        <div className="text-pale">siparis</div>
        <div>kitap text</div>
        <div>
          adet integer <span className="text-tk-string">DEFAULT 1</span>
        </div>
        <div>
          durum text <span className="text-tk-string">DEFAULT &apos;yeni&apos;</span>
        </div>
        <div>
          notlar text <span className="text-muted/70">(varsayılan yok)</span>
        </div>
      </div>

      <div className="mb-4 space-y-2">
        {FILL.cols.map((c, i) => (
          <div key={c.col} className="flex flex-wrap items-center gap-2">
            <span className="w-16 font-mono text-[12px] text-pale">{c.col}</span>
            {FILL.choices.map((ch) => (
              <button
                key={ch}
                onClick={() => setPicks((cur) => cur.map((p, j) => (j === i ? ch : p)))}
                className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
                  picks[i] === ch ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
                }`}
              >
                {ch === "value" ? c.value : CHOICE_LABEL[ch]}
              </button>
            ))}
          </div>
        ))}
      </div>

      <SqlCode sql={r.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2" />

      <div className="mb-1 font-mono text-[10.5px] tracking-[0.16em] text-muted uppercase">Tabloya giren satır</div>
      <div className="grid grid-cols-2 gap-1.5 sm:grid-cols-4">
        <div className="rounded border border-signal/60 bg-tint px-2.5 py-2 font-mono">
          <div className="text-[10.5px] text-muted">kitap</div>
          <div className="text-[13px] text-pale">{r.row.kitap}</div>
          <div className="text-[10px] text-pale/70">senin değerin</div>
        </div>
        {FILL.cols.map((c, i) => {
          const v = r.row[c.col];
          const s = source(i);
          return (
            <div key={c.col} className={`rounded border px-2.5 py-2 font-mono ${SOURCE_STYLE[s]}`}>
              <div className="text-[10.5px] text-muted">{c.col}</div>
              <div className="text-[13px] text-pale">{v === null ? <span className="text-muted italic">NULL</span> : v}</div>
              <div className="text-[10px] text-muted">{SOURCE_TEXT[s]}</div>
            </div>
          );
        })}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">
        &quot;yazma&quot; ile &quot;DEFAULT&quot; hep aynı sonucu verir. &quot;NULL&quot; ise varsayılanı ezer. Bu kurulum 64 farklı
        biçimde sunucuda çalıştırıldı; gördüğün satır sunucunun cevabı.
      </p>
    </Frame>
  );
}

/** When is each kind of default evaluated? Backed by examples now-tuzagi and zaman-ayni-islem. */
export function WhenEvaluated() {
  const lanes = [
    {
      sql: "DEFAULT 'now'",
      color: "text-danger",
      marks: ["●", "", "", ""],
      label: "Tablo kurulurken bir kez. Bütün satırlar o anı alır.",
    },
    {
      sql: "DEFAULT now()",
      color: "text-tk-string",
      marks: ["", "●", "●", "●"],
      label: "Her işlemin (transaction) başında. Aynı işlemdeki satırlar aynı anı alır.",
    },
    {
      sql: "DEFAULT clock_timestamp()",
      color: "text-tk-number",
      marks: ["", "●", "●●", "●"],
      label: "Her satır eklenirken, o anki saat.",
    },
  ];
  const cols = ["CREATE TABLE", "1. işlem", "2. işlem (iki INSERT)", "3. işlem"];
  return (
    <Frame label="Varsayılan ne zaman hesaplanır?" hint="Soldan sağa zaman akıyor">
      <div className="space-y-3">
        <div className="hidden grid-cols-[minmax(0,13rem)_repeat(4,minmax(0,1fr))] gap-2 font-mono text-[10.5px] tracking-[0.1em] text-muted uppercase sm:grid">
          <div />
          {cols.map((c) => (
            <div key={c} className="text-center">
              {c}
            </div>
          ))}
        </div>
        {lanes.map((l) => (
          <div key={l.sql} className="rounded border border-rule bg-ground px-3 py-2.5 sm:grid sm:grid-cols-[minmax(0,13rem)_repeat(4,minmax(0,1fr))] sm:items-center sm:gap-2">
            <div className={`font-mono text-[12.5px] ${l.color}`}>{l.sql}</div>
            {l.marks.map((m, i) => (
              <div key={i} className="hidden h-6 items-center justify-center border-l border-rule/60 sm:flex">
                <span className={`font-mono tracking-[0.3em] ${l.color}`}>{m}</span>
              </div>
            ))}
            <div className="mt-1 text-[12.5px] text-muted sm:col-span-5 sm:mt-2">{l.label}</div>
          </div>
        ))}
      </div>
    </Frame>
  );
}
