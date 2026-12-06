"use client";

// Interactive visuals for section 4.3 Calling Functions.
// Every call and result shown here was run on a real PostgreSQL 19 server
// (generated/visuals.json, built by npm run visuals from examples/4.3.sql).

import { useState } from "react";
import { Frame } from "./frame";
import visuals from "@/generated/visuals.json";

type Role = "pos" | "forced" | "named";
type Call = { sql: string; parts: { param: string; text: string; role: Role }[]; value: string };
type Notation = "positional" | "named" | "mixed";

const CALLS = visuals.calls as unknown as {
  optional: { param: string; value: string; def: string }[];
  results: Record<string, Record<Notation, Call>>;
};

const NOTATION_INFO: { id: Notation; title: string; doc: string }[] = [
  { id: "positional", title: "Konumsal", doc: "4.3.1" },
  { id: "named", title: "Adlı", doc: "4.3.2" },
  { id: "mixed", title: "Karışık", doc: "4.3.3" },
];

const PARAMS = [
  { param: "kitap", type: "text", def: null as string | null },
  { param: "fiyat", type: "numeric", def: null },
  { param: "indirim", type: "int", def: "0" },
  { param: "para", type: "text", def: "'TL'" },
  { param: "buyuk", type: "boolean", def: "false" },
];

const ROLE_STYLE: Record<Role, string> = {
  pos: "border-signal/60 bg-tint text-pale",
  named: "border-tk-number/60 bg-[#7fb4ff14] text-pale",
  forced: "border-dashed border-tk-qident/70 bg-[#f5b97112] text-tk-qident",
};

/** Builds the same call three ways and shows which slot each argument fills. */
export function CallNotations() {
  const [given, setGiven] = useState<boolean[]>([false, false, true]);
  const key = given.map((g) => (g ? 1 : 0)).join("");
  const set = CALLS.results[key];

  return (
    <Frame label="Aynı çağrı, üç yazılış" hint="Hangi isteğe bağlı parametreyi vermek istiyorsun?">
      <div className="mb-4 flex flex-wrap gap-2">
        {CALLS.optional.map((o, i) => (
          <button
            key={o.param}
            onClick={() => setGiven((cur) => cur.map((g, j) => (j === i ? !g : g)))}
            className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
              given[i] ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
            }`}
          >
            {given[i] ? "✓" : "+"} {o.param} = {o.value}
          </button>
        ))}
      </div>

      {/* The function's parameter slots */}
      <div className="mb-5 grid grid-cols-2 gap-1.5 sm:grid-cols-5">
        {PARAMS.map((p, i) => {
          const opt = i >= 2 ? CALLS.optional[i - 2] : null;
          const on = opt ? given[i - 2] : true;
          return (
            <div
              key={p.param}
              className={`rounded border px-2.5 py-2 font-mono ${on ? "border-signal/60 bg-ground" : "border-rule bg-ground/60"}`}
            >
              <div className="text-[10.5px] tracking-[0.12em] text-muted uppercase">
                {i + 1}. {p.param}
              </div>
              <div className="text-[11px] text-muted">{p.type}</div>
              <div className={`mt-1 text-[13px] ${on ? "text-pale" : "text-muted"}`}>
                {i < 2 ? (i === 0 ? "'Dune'" : "250") : on ? opt!.value : p.def}
              </div>
              <div className={`text-[10px] ${i < 2 ? "text-signal" : on ? "text-pale/70" : "text-muted/70"}`}>
                {i < 2 ? "zorunlu" : on ? "senin değerin" : "varsayılan"}
              </div>
            </div>
          );
        })}
      </div>

      {/* The three calls */}
      <div className="space-y-2.5">
        {NOTATION_INFO.map((n) => {
          const c = set[n.id];
          const forced = c.parts.filter((x) => x.role === "forced").length;
          return (
            <div key={n.id} className="rounded border border-rule bg-ground px-3 py-2.5">
              <div className="mb-1.5 flex flex-wrap items-baseline justify-between gap-2 font-mono text-[10.5px] tracking-[0.14em] text-muted uppercase">
                <span>
                  <span className="text-pale">{n.title}</span> · {n.doc}
                </span>
                <span className={forced ? "text-tk-qident" : ""}>
                  {forced ? `${forced} varsayılanı elle yazmak zorunda kaldın` : `${c.parts.length} argüman`}
                </span>
              </div>
              <div className="flex flex-wrap items-center gap-1 font-mono text-[13px]">
                <span className="text-tk-keyword">SELECT</span>
                <span className="text-pale">etiket(</span>
                {c.parts.map((part, i) => (
                  <span key={i} className="flex items-center">
                    <span className={`rounded border px-1.5 py-0.5 ${ROLE_STYLE[part.role]}`} title={part.param}>
                      {part.text}
                    </span>
                    {i < c.parts.length - 1 && <span className="text-muted">,</span>}
                  </span>
                ))}
                <span className="text-pale">);</span>
              </div>
            </div>
          );
        })}
      </div>

      <div className="mt-4 flex flex-wrap items-center gap-3">
        <span className="font-mono text-[10.5px] tracking-[0.14em] text-muted uppercase">Üçünün de sonucu</span>
        <span className="rounded border border-signal/60 bg-tint px-3 py-1.5 font-mono text-[14px] text-pale">
          {set.positional.value}
        </span>
      </div>

      <div className="mt-4 flex flex-wrap gap-x-4 gap-y-1.5 text-[12.5px] text-muted">
        <span className="flex items-center gap-1.5">
          <span className={`inline-block h-3 w-3 rounded-sm border ${ROLE_STYLE.pos}`} /> konumla verildi
        </span>
        <span className="flex items-center gap-1.5">
          <span className={`inline-block h-3 w-3 rounded-sm border ${ROLE_STYLE.named}`} /> adla verildi
        </span>
        <span className="flex items-center gap-1.5">
          <span className={`inline-block h-3 w-3 rounded-sm border ${ROLE_STYLE.forced}`} /> varsayılan ama yazmak zorundasın
        </span>
      </div>
    </Frame>
  );
}

/** Mixed notation: positional arguments first, then named ones. Never the other way round. */
export function OrderRule() {
  const rows = [
    { parts: [["'Hello'", "pos"], ["'World'", "pos"], ["uppercase => true", "named"]], ok: true, note: "Önce konumsal, sonra adlı" },
    { parts: [["a => 'Hello'", "named"], ["'World'", "pos"]], ok: false, note: "positional argument cannot follow named argument" },
    { parts: [["'Hello'", "pos"], ["'World'", "pos"], ["a => 'Hi'", "named"]], ok: false, note: "a ikinci kez verildi: önce konumla, sonra adla" },
  ] as const;
  return (
    <Frame label="Karışık yazılışın tek kuralı" hint="Sol taraf konumsal, sağ taraf adlı">
      <div className="space-y-2">
        {rows.map((r, i) => (
          <div
            key={i}
            className={`rounded border px-3 py-2.5 ${r.ok ? "border-tk-string/40 bg-[#8bd5a60d]" : "border-danger/40 bg-danger/5"}`}
          >
            <div className="flex flex-wrap items-center gap-1 font-mono text-[13px]">
              <span className={`mr-1 ${r.ok ? "text-tk-string" : "text-danger"}`}>{r.ok ? "✓" : "✕"}</span>
              <span className="text-pale">concat_lower_or_upper(</span>
              {r.parts.map(([t, role], j) => (
                <span key={j} className="flex items-center">
                  <span className={`rounded border px-1.5 py-0.5 ${ROLE_STYLE[role as Role]}`}>{t}</span>
                  {j < r.parts.length - 1 && <span className="text-muted">,</span>}
                </span>
              ))}
              <span className="text-pale">)</span>
            </div>
            <div className={`mt-1.5 text-[12.5px] ${r.ok ? "text-muted" : "text-danger/90"}`}>{r.note}</div>
          </div>
        ))}
      </div>
    </Frame>
  );
}
