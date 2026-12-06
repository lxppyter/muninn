"use client";

// Interactive visual for section 5.12 Inheritance.
// Every command ran on a real PostgreSQL 19 server, in a rolled-back
// transaction (generated/visuals.json).

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Row = { id: number; ad: string };
type Hit = { t: string; id: number };
type Cell = { sql: string; rows?: Hit[]; columns?: string[]; error?: string };
const d = (visuals as unknown as {
  inheritance: {
    tables: string[];
    rows: Record<string, Row[]>;
    targets: { id: string; sql: string }[];
    cmds: { id: string; label: string }[];
    results: Record<string, Cell>;
  };
}).inheritance;

const VERB: Record<string, string> = { select: "okundu", update: "güncellendi", delete: "silindi", insert: "eklendi" };

function TableBox({ name, rows, hits, cmd, extra }: { name: string; rows: Row[]; hits: Set<number>; cmd: string; extra?: string }) {
  const touched = hits.size > 0;
  return (
    <div className={`rounded border px-2.5 py-2 transition-colors ${touched ? "border-signal bg-tint" : "border-rule bg-ground"}`}>
      <div className="mb-1.5 flex items-baseline justify-between gap-2 font-mono text-[12px]">
        <span className="text-pale">{name}</span>
        {extra && <span className="text-[10px] text-muted">{extra}</span>}
      </div>
      {rows.map((r) => {
        const hit = hits.has(r.id);
        return (
          <div
            key={r.id}
            className={`truncate font-mono text-[11.5px] ${hit ? (cmd === "delete" ? "text-signal line-through" : "text-signal") : "text-muted"}`}
          >
            <span className="inline-block w-6">{r.id}</span>
            {r.ad}
          </div>
        );
      })}
      {cmd === "insert" && hits.has(99) && (
        <div className="font-mono text-[11.5px] text-signal">
          <span className="inline-block w-6">99</span>Yeni
        </div>
      )}
    </div>
  );
}

export function InheritanceTree() {
  const [cmd, setCmd] = useState("select");
  const [target, setTarget] = useState("urun");
  const cell = d.results[`${cmd}|${target}`];
  const hitsFor = (t: string) => new Set((cell.rows ?? []).filter((h) => h.t === t).map((h) => h.id));
  const counts = d.tables
    .map((t) => [t, (cell.rows ?? []).filter((h) => h.t === t).length] as const)
    .filter(([, n]) => n > 0);
  return (
    <Frame label="Komut hangi tablolara iner?" hint="Sayfa kitapçısı">
      <Chips label="Komut" items={d.cmds} value={cmd} onChange={setCmd} />
      <Chips label="Hedef" items={d.targets.map((t) => ({ id: t.id, label: t.sql }))} value={target} onChange={setTarget} />
      <SqlCode sql={cell.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />

      <div className="mx-auto max-w-[30rem]">
        <TableBox name="urun" rows={d.rows.urun} hits={hitsFor("urun")} cmd={cmd} extra="ebeveyn" />
        <div className="flex justify-around py-1 font-mono text-[11px] text-muted" aria-hidden>
          <span>│ INHERITS</span>
          <span>│ INHERITS</span>
        </div>
        <div className="grid grid-cols-2 gap-2">
          <TableBox name="kitap" rows={d.rows.kitap} hits={hitsFor("kitap")} cmd={cmd} extra="+ yazar" />
          <TableBox name="dergi" rows={d.rows.dergi} hits={hitsFor("dergi")} cmd={cmd} extra="+ sayi" />
        </div>
      </div>

      <div className="mt-4 font-mono text-[12px]">
        {cell.error ? (
          <span className="text-signal">ERROR: {cell.error}</span>
        ) : (
          <span className="text-pale">
            {cell.rows!.length} satır {VERB[cmd]}
            {counts.length > 0 && (
              <span className="text-muted"> · {counts.map(([t, n]) => `${t} ${n}`).join(", ")}</span>
            )}
          </span>
        )}
        {cell.columns && <div className="mt-1 text-muted">Kolonlar: {cell.columns.join(", ")}</div>}
      </div>
    </Frame>
  );
}
