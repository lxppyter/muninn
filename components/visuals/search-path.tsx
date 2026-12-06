"use client";

// Interactive visual for section 5.11 Schemas.
// Every search_path was set on a real PostgreSQL 19 server, as a role that
// owns a schema named after itself (generated/visuals.json).

import { useState } from "react";
import { Frame } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Schema = { id: string; sql: string; tables: string[] };
type Result = { create: string | null; names: Record<string, string | null> };
const d = (visuals as unknown as {
  searchPath: { schemas: Schema[]; names: string[]; results: Record<string, Result> };
}).searchPath;

const label = (id: string) => (id === "user" ? "selin" : id);

export function SearchPathLab() {
  const [path, setPath] = useState<string[]>(["user", "public"]);
  const toggle = (id: string) => setPath((p) => (p.includes(id) ? p.filter((x) => x !== id) : [...p, id]));
  const res = d.results[path.join(",")];
  const sql = path.length
    ? `SET search_path TO ${path.map((id) => d.schemas.find((s) => s.id === id)!.sql).join(", ")};`
    : "SET search_path = '';";
  return (
    <Frame label="Bu ad hangi tabloya gider?" hint="Martı Otel · rol: selin">
      <div className="mb-3 flex flex-wrap items-center gap-2">
        <span className="mr-1 w-full font-mono text-[10px] tracking-[0.16em] text-muted uppercase sm:w-auto">
          Yola ekle / çıkar
        </span>
        {d.schemas.map((s) => {
          const i = path.indexOf(s.id);
          return (
            <button
              key={s.id}
              onClick={() => toggle(s.id)}
              className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
                i >= 0 ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
              }`}
            >
              {i >= 0 && <span className="mr-1.5 text-signal">{i + 1}</span>}
              {s.sql}
            </button>
          );
        })}
      </div>
      <SqlCode sql={sql} className="mb-1 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <p className="mb-3 font-mono text-[11px] text-muted">
        Gerçek yol: pg_catalog{path.length ? ", " + path.map(label).join(", ") : ""}
      </p>

      <div className="grid grid-cols-2 gap-2 sm:grid-cols-4">
        {d.schemas.map((s) => {
          const i = path.indexOf(s.id);
          return (
            <div
              key={s.id}
              className={`rounded border px-2.5 py-2 transition-opacity ${i >= 0 ? "border-rule" : "border-rule/50 opacity-45"}`}
            >
              <div className="mb-1.5 flex items-baseline justify-between gap-1 font-mono text-[11.5px]">
                <span className="text-pale">{label(s.id)}</span>
                <span className="text-[10px] text-muted">{i >= 0 ? `${i + 1}.` : "yolda değil"}</span>
              </div>
              {s.tables.map((t) => {
                const hit = res.names[t] === s.id;
                return (
                  <div
                    key={t}
                    className={`font-mono text-[12px] ${hit ? "text-signal" : "text-muted"}`}
                  >
                    <span className="inline-block w-3">{hit ? "▸" : ""}</span>
                    {t}
                  </div>
                );
              })}
            </div>
          );
        })}
      </div>

      <div className="mt-4 space-y-1.5">
        {d.names.map((n) => {
          const r = res.names[n];
          return (
            <div key={n} className="flex flex-wrap items-baseline gap-x-2 font-mono text-[12px]">
              <span className="text-muted">FROM</span>
              <span className="w-14 text-pale">{n}</span>
              <span className="text-muted">→</span>
              {r ? (
                <span className="text-pale">
                  {label(r)}.{n}
                </span>
              ) : (
                <span className="text-signal">ERROR: relation &quot;{n}&quot; does not exist</span>
              )}
            </div>
          );
        })}
        <div className="flex flex-wrap items-baseline gap-x-2 border-t border-rule pt-2 font-mono text-[12px]">
          <span className="text-muted">CREATE TABLE yeni</span>
          <span className="text-muted">→</span>
          {res.create ? (
            <span className="text-pale">{label(res.create)}.yeni</span>
          ) : (
            <span className="text-signal">ERROR: no schema has been selected to create in</span>
          )}
        </div>
      </div>
    </Frame>
  );
}
