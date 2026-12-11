"use client";

// Interactive visual for section 5.3 Identity Columns.
// Every cell was run on a real PostgreSQL 19 server (generated/visuals.json,
// npm run visuals); the script also checks that the notes below still match.

import { useState } from "react";
import { Frame } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

const ID = visuals.identity as {
  kinds: { id: string; ddl: string }[];
  actions: { id: string; sql: string }[];
  results: Record<string, { sql: string; rows?: { id: string; ad: string }[]; error?: string; detail?: string | null }>;
};

const KIND_LABEL: Record<string, string> = {
  serial: "serial",
  bydefault: "BY DEFAULT",
  always: "ALWAYS",
};

const ACTION_LABEL: Record<string, string> = {
  yok: "id yazılmadı",
  default: "id = DEFAULT",
  elle: "id = 10",
  system: "OVERRIDING SYSTEM VALUE",
  user: "OVERRIDING USER VALUE",
  null: "id = NULL",
  upd: "UPDATE id = 99",
  upddef: "UPDATE id = DEFAULT",
};

const ACTION_NOTE: Record<string, string> = {
  yok: "Üçü de sayaçtan bir sonraki numarayı verdi. Günlük kullanımda fark yok.",
  default: "DEFAULT, değeri yazmamakla aynı: sayaçtan numara iste.",
  elle:
    "Asıl fark burada. serial ve BY DEFAULT elle verilen 10'u sessizce kabul etti; sayaç ise 2'de kaldı. ALWAYS bunu reddetti.",
  system: "OVERRIDING SYSTEM VALUE 'evet, bu numarayı bilerek veriyorum' demek. Üçü de kabul etti; ALWAYS'ta elle numara vermenin tek yolu bu.",
  user:
    "OVERRIDING USER VALUE 'verdiğim numarayı yok say' demek. Kimlik kolonları 10'u yok sayıp sayaçtan 2 verdi. serial bir kimlik kolonu olmadığı için bu ifadeyi dikkate almadı ve 10'u yazdı!",
  null: "Kimlik kolonu otomatik olarak NOT NULL. serial da NOT NULL kuruyor. ALWAYS, NULL'ı da 'elle verilmiş değer' sayıp kendi hatasını veriyor.",
  upd: "Var olan bir numarayı değiştirmek: serial ve BY DEFAULT izin verdi, ALWAYS yalnızca DEFAULT'a izin veriyor.",
  upddef: "UPDATE ... SET id = DEFAULT satıra sayaçtan yeni bir numara verir. Üçünde de 1 numara 2 oldu.",
};

export function IdentityMatrix() {
  const [cell, setCell] = useState("always|elle");
  const [kind, action] = cell.split("|");
  const r = ID.results[cell];
  const ddl = ID.kinds.find((k) => k.id === kind)!.ddl;

  return (
    <Frame label="Üç numaralandırma, sekiz deneme" hint="Bir hücreye tıkla">
      <div className="grid grid-cols-[minmax(0,1.6fr)_repeat(3,minmax(0,1fr))] gap-1 font-mono text-[11.5px]">
        <div />
        {ID.kinds.map((k) => (
          <div key={k.id} className="px-1 pb-1 text-center text-[10.5px] tracking-[0.08em] text-muted uppercase">
            {KIND_LABEL[k.id]}
          </div>
        ))}
        {ID.actions.map((a) => (
          <div key={a.id} className="contents">
            <div className="flex items-center py-1 pr-2 text-pale">{ACTION_LABEL[a.id]}</div>
            {ID.kinds.map((k) => {
              const key = `${k.id}|${a.id}`;
              const c = ID.results[key];
              const ok = !c.error;
              const shown = ok ? (a.id.startsWith("upd") ? c.rows![0].id : c.rows![c.rows!.length - 1].id) : "✕";
              const on = key === cell;
              return (
                <button
                  key={key}
                  onClick={() => setCell(key)}
                  className={`rounded border py-1.5 text-center transition-colors ${
                    ok ? "border-tk-string/40 text-pale" : "border-danger/50 text-danger"
                  } ${on ? "ring-2 ring-signal" : "hover:border-muted"} ${ok ? "bg-tk-string/4" : "bg-danger/5"}`}
                  title={ok ? `id ${shown}` : c.error}
                >
                  {ok ? `✓ ${shown}` : "✕"}
                </button>
              );
            })}
          </div>
        ))}
      </div>

      <div className="mt-5 space-y-2">
        <SqlCode
          sql={`CREATE TABLE t (${ddl}, ad text);\nINSERT INTO t (ad) VALUES ('ilk');   -- id 1\n${r.sql}`}
          className="rounded border border-rule bg-ground px-3 py-2"
        />
        {r.error ? (
          <div className="rounded border border-danger/50 bg-danger/10 px-3 py-2 font-mono text-[12.5px] break-words text-danger">
            ERROR: {r.error}
            {r.detail ? <div className="mt-1 text-danger/80">DETAIL: {r.detail}</div> : null}
          </div>
        ) : (
          <div className="flex flex-wrap gap-1.5">
            {r.rows!.map((row) => (
              <span key={row.id + row.ad} className="rounded border border-rule bg-ground px-2.5 py-1 font-mono text-[12.5px] text-pale">
                <span className="text-tk-number">{row.id}</span> {row.ad}
              </span>
            ))}
          </div>
        )}
        <p className="text-[13.5px] leading-relaxed text-muted">{ACTION_NOTE[action]}</p>
      </div>
    </Frame>
  );
}
