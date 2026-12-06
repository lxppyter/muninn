"use client";

// Interactive visual for section 5.13 Table Partitioning.
// The scanned partitions come from EXPLAIN on a real PostgreSQL 19 server
// (generated/visuals.json).

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Part = { name: string; bound: string; rows: number };
type Cond = { id: string; sql: string };
type Result = { scanned: string[]; count: number };
const d = (visuals as unknown as {
  pruning: { parts: Part[]; conds: Cond[]; results: Record<string, Result> };
}).pruning;

const NOTES: Record<string, string> = {
  yok: "WHERE yok: bütün bölümler okunmak zorunda.",
  gun: "Tek bir gün, tek bir bölümün aralığına düşüyor. Diğer bölümler plana hiç girmiyor.",
  aralik: "Aralık iki ayı kapsıyor; yalnızca o iki bölüm taranıyor.",
  sonrasi: "Aralık'tan sonraki tarihler için açık bir bölüm yok, o yüzden default bölüm de taranıyor: 2027 tarihli bir satır orada olabilir.",
  oncesi: "Eylül'den önceki tarihleri hiçbir aylık bölüm tutamaz. Ama default bölüm tutabilir; planlayıcı yalnızca onu tarıyor.",
  veya: "OR ile iki ayrı gün: iki bölüm. Planlayıcı koşulun her parçasını ayrı ayrı değerlendiriyor.",
  hesap: "hesap_no bölümleme anahtarı değil. Planlayıcı hangi bölümde olduğunu bilemez: hepsi taranıyor.",
  fonksiyon: "Anahtar bir fonksiyonun içinde. date_trunc(...) sonucunu bölüm sınırlarıyla karşılaştıramıyor: hepsi taranıyor. Aynı soruyu tarih aralığıyla sor.",
};

export function PruningMap() {
  const [cond, setCond] = useState("gun");
  const [on, setOn] = useState(true);
  const res = d.results[`${cond}|${on ? "on" : "off"}`];
  const c = d.conds.find((x) => x.id === cond)!;
  const scanned = new Set(res.scanned);
  const scannedRows = d.parts.filter((p) => scanned.has(p.name)).reduce((s, p) => s + p.rows, 0);
  const total = d.parts.reduce((s, p) => s + p.rows, 0);
  return (
    <Frame label="Hangi bölümler taranıyor?" hint="Cüzdan · islem">
      <Chips
        label="WHERE"
        items={d.conds.map((x) => ({ id: x.id, label: x.sql || "(yok)" }))}
        value={cond}
        onChange={setCond}
      />
      <div className="mb-3 flex flex-wrap items-center gap-2">
        <span className="mr-1 w-full font-mono text-[10px] tracking-[0.16em] text-muted uppercase sm:w-auto">Ayar</span>
        <button
          onClick={() => setOn(!on)}
          className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
            on ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
          }`}
        >
          enable_partition_pruning = {on ? "on" : "off"}
        </button>
      </div>
      <SqlCode
        sql={`SELECT count(*) FROM islem${c.sql ? `\nWHERE ${c.sql}` : ""};`}
        className="mb-4 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]"
      />

      <div className="grid grid-cols-2 gap-2 sm:grid-cols-5">
        {d.parts.map((p) => {
          const hit = scanned.has(p.name);
          return (
            <div
              key={p.name}
              className={`rounded border px-2.5 py-2 transition-all ${
                hit ? "border-signal bg-tint" : "border-rule/50 opacity-40"
              }`}
            >
              <div className="font-mono text-[11.5px] break-all text-pale">{p.name.replace("islem_", "")}</div>
              <div className="mt-0.5 font-mono text-[10px] leading-snug whitespace-pre-line text-muted">
                {p.bound === "DEFAULT" ? "DEFAULT" : p.bound.replace(/FROM \('(.+?)'\) TO \('(.+?)'\)/, "$1 →\n$2")}
              </div>
              <div className="mt-1.5 font-mono text-[11px] text-muted">{p.rows} satır</div>
              <div className={`mt-1 font-mono text-[10.5px] ${hit ? "text-signal" : "text-muted"}`}>
                {hit ? "Seq Scan" : "budandı"}
              </div>
            </div>
          );
        })}
      </div>

      <p className="mt-3 font-mono text-[12px] text-muted">
        Taranan: <span className="text-pale">{res.scanned.length}</span> / {d.parts.length} bölüm ·{" "}
        <span className="text-pale">{scannedRows}</span> / {total} satır okunuyor · sonuç: <span className="text-pale">{res.count}</span>
      </p>
      <p className="mt-2 text-[13px] leading-relaxed text-muted">
        {on ? NOTES[cond] : "Budama kapalı: planlayıcı bölüm sınırlarına bakmıyor, her bölümü tarayıp filtreliyor. Sonuç aynı, iş çok daha fazla."}
      </p>
    </Frame>
  );
}
