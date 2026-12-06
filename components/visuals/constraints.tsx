"use client";

// Interactive visuals for section 5.5 Constraints.
// Every outcome comes from a real PostgreSQL 19 server (generated/visuals.json):
// each DELETE and each booking was run in its own transaction and rolled back.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Row = Record<string, string | null>;
type FkTable = { table: string; key: string; cols: string };
type FkDelete = { id: string; table: string; where: string; label: string };
type FkResult = { sql: string; after?: Record<string, Row[]>; error?: string; detail?: string | null };

const fk = (visuals as unknown as {
  fk: { tables: FkTable[]; deletes: FkDelete[]; before: Record<string, Row[]>; results: Record<string, FkResult> };
}).fk;

// What the foreign key on each table does when its parent row goes away.
const RULE: Record<string, string> = {
  musteri: "",
  evcil: "musteri_id → RESTRICT",
  muayene: "evcil_id → CASCADE · vet_id → SET NULL",
  veteriner: "",
};

const NOTES: Record<string, string> = {
  kerem:
    "Kerem'in evcil hayvanı Zeytin hâlâ kayıtlı. evcil.musteri_id kısıtı RESTRICT olduğu için silme reddedildi ve hiçbir tablo değişmedi.",
  pamuk:
    "Pamuk silindi. muayene.evcil_id kısıtı CASCADE: Pamuk'un iki muayenesi (100 ve 101) de kendiliğinden silindi. Sahibi Elif yerinde duruyor.",
  murat:
    "Dr. Murat silindi. muayene.vet_id kısıtı SET NULL: onun yaptığı muayeneler (101 ve 103) silinmedi, yalnızca vet_id boşaldı. Muayene geçmişi kaybolmadı.",
  m102:
    "Muayene 102'ye hiçbir tablo başvurmuyor, bu yüzden yalnızca o satır gitti. Kısıtlar çocuktan ebeveyne doğru değil, ebeveynden çocuğa doğru çalışır.",
};

function rowState(table: FkTable, row: Row, res: FkResult): "kept" | "gone" | "nulled" {
  if (!res.after) return "kept";
  const after = res.after[table.table].find((r) => r[table.key] === row[table.key]);
  if (!after) return "gone";
  return Object.keys(row).some((k) => row[k] !== after[k]) ? "nulled" : "kept";
}

export function DeleteRipple() {
  const [pick, setPick] = useState(fk.deletes[0].id);
  const res = fk.results[pick];
  const target = fk.deletes.find((d) => d.id === pick)!;
  return (
    <Frame label="Bir satırı silince ne olur?" hint="Patili Veteriner Kliniği">
      <Chips label="Sil" items={fk.deletes.map((d) => ({ id: d.id, label: d.label }))} value={pick} onChange={setPick} />
      <SqlCode sql={res.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2" />
      <div className="grid gap-3 sm:grid-cols-2">
        {fk.tables.map((t) => {
          const cols = t.cols.split(", ");
          return (
            <div
              key={t.table}
              className={`rounded border bg-ground p-3 ${t.table === target.table ? "border-signal/60" : "border-rule"}`}
            >
              <div className="mb-2 flex flex-wrap items-baseline justify-between gap-x-2 font-mono">
                <span className="text-[12.5px] font-medium text-pale">{t.table}</span>
                {RULE[t.table] && <span className="text-[10px] text-muted">{RULE[t.table]}</span>}
              </div>
              <table className="w-full font-mono text-[12px]">
                <thead>
                  <tr className="text-left text-muted">
                    {cols.map((c) => (
                      <th key={c} className="pb-1 pr-2 font-normal whitespace-nowrap">
                        {c}
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {fk.before[t.table].map((row) => {
                    const st = rowState(t, row, res);
                    const after = res.after?.[t.table].find((r) => r[t.key] === row[t.key]);
                    return (
                      <tr
                        key={row[t.key]}
                        className={
                          st === "gone"
                            ? "bg-signal/10 text-signal line-through decoration-signal/70"
                            : st === "nulled"
                              ? "bg-tk-number/10 text-pale"
                              : "text-pale"
                        }
                      >
                        {cols.map((c) => {
                          const changed = st === "nulled" && after && after[c] !== row[c];
                          return (
                            <td key={c} className="py-0.5 pr-2">
                              {changed ? (
                                <span className="text-tk-number">
                                  <span className="text-muted line-through">{row[c]}</span> NULL
                                </span>
                              ) : (
                                (row[c] ?? <span className="text-muted">NULL</span>)
                              )}
                            </td>
                          );
                        })}
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
          );
        })}
      </div>
      {res.error && (
        <div className="mt-3 rounded border border-signal/50 bg-tint px-3 py-2 font-mono text-[12px] text-pale">
          <span className="text-signal">ERROR:</span> {res.error}
          {res.detail && <div className="mt-1 text-muted">DETAIL: {res.detail}</div>}
        </div>
      )}
      <p className="mt-4 text-[13.5px] leading-relaxed text-muted">{NOTES[pick]}</p>
      <div className="mt-3 flex flex-wrap gap-x-4 gap-y-1 font-mono text-[11px] text-muted">
        <span>
          <span className="text-signal line-through">satır</span> silindi
        </span>
        <span>
          <span className="text-tk-number">NULL</span> SET NULL ile boşaldı
        </span>
      </div>
    </Frame>
  );
}

/* ---------------- Hotel timeline ---------------- */

type Booking = { oda: string; misafir: string; bas: string; bit: string };
type Candidate = { oda: number; bas: string; bit: string; sql: string; ok: boolean; error?: string; detail?: string | null };
const hotel = (visuals as unknown as { hotel: { bookings: Booking[]; candidates: Candidate[] } }).hotel;

const FIRST = Date.UTC(2026, 5, 29); // 29 June: first night shown
const NIGHTS = 11; // 29 June – 9 July
const night = (d: string) => Math.round((Date.parse(d + "T00:00:00Z") - FIRST) / 86400000);
const dayLabel = (i: number) => new Date(FIRST + i * 86400000).getUTCDate();
const ROOMS = ["101", "102", "103"];
const short = (d: string) => `${Number(d.slice(8))}.${Number(d.slice(5, 7))}`;

function Bar({ bas, bit, className, children }: { bas: string; bit: string; className: string; children?: React.ReactNode }) {
  const a = night(bas);
  const b = night(bit);
  return (
    <div
      className={`absolute top-1 bottom-1 flex items-center overflow-hidden rounded-sm px-1 font-mono text-[9px] whitespace-nowrap sm:px-1.5 sm:text-[10.5px] ${className}`}
      style={{ left: `${(a / NIGHTS) * 100}%`, width: `${((b - a) / NIGHTS) * 100}%` }}
    >
      <span className="truncate">{children}</span>
    </div>
  );
}

export function HotelTimeline() {
  const [i, setI] = useState(1);
  const c = hotel.candidates[i];
  return (
    <Frame label="Bu rezervasyon kabul edilir mi?" hint="Martı Otel · Temmuz 2026">
      <div className="mb-3 flex flex-wrap gap-2">
        {hotel.candidates.map((x, k) => (
          <button
            key={k}
            onClick={() => setI(k)}
            className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
              i === k ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
            }`}
          >
            {x.oda} · {short(x.bas)}–{short(x.bit)}
          </button>
        ))}
      </div>

      <div className="rounded border border-rule bg-ground p-3">
        <div className="flex">
          <div className="w-10 shrink-0" />
          <div className="grid flex-1" style={{ gridTemplateColumns: `repeat(${NIGHTS}, minmax(0, 1fr))` }}>
            {Array.from({ length: NIGHTS }, (_, k) => (
              <div key={k} className="text-center font-mono text-[10px] text-muted">
                {dayLabel(k)}
              </div>
            ))}
          </div>
        </div>
        {ROOMS.map((oda) => (
          <div key={oda} className="mt-1.5 flex items-stretch">
            <div className="flex w-10 shrink-0 items-center font-mono text-[11.5px] text-pale">{oda}</div>
            <div className="relative h-14 flex-1 rounded-sm bg-raised/60">
              <div className="absolute inset-0 grid" style={{ gridTemplateColumns: `repeat(${NIGHTS}, minmax(0, 1fr))` }}>
                {Array.from({ length: NIGHTS }, (_, k) => (
                  <div key={k} className="border-l border-rule/50 first:border-l-0" />
                ))}
              </div>
              <div className="absolute inset-x-0 top-0 h-7">
                {hotel.bookings
                  .filter((b) => b.oda === oda)
                  .map((b) => (
                    <Bar key={b.misafir} bas={b.bas} bit={b.bit} className="border border-muted/40 bg-[#2b2f36] text-pale">
                      {b.misafir}
                    </Bar>
                  ))}
              </div>
              {String(c.oda) === oda && (
                <div className="absolute inset-x-0 bottom-0 h-7">
                  <Bar
                    bas={c.bas}
                    bit={c.bit}
                    className={
                      c.ok
                        ? "border border-dashed border-tk-string bg-[#8bd5a61a] text-tk-string"
                        : "border border-dashed border-signal bg-signal/15 text-signal"
                    }
                  >
                    {c.ok ? "✓" : "✕"}<span className="hidden sm:inline"> yeni</span>
                  </Bar>
                </div>
              )}
            </div>
          </div>
        ))}
        <p className="mt-2 font-mono text-[10.5px] text-muted">Her sütun bir gece. Aralık [giriş, çıkış): çıkış günü dahil değil.</p>
      </div>

      <SqlCode sql={c.sql} className="mt-4 rounded border border-rule bg-ground px-3 py-2" />
      {c.ok ? (
        <div className="mt-3 rounded border border-tk-string/50 bg-[#8bd5a60d] px-3 py-2 font-mono text-[12px] text-pale">
          INSERT 0 1 <span className="text-muted">· kabul edildi (sonra geri alındı)</span>
        </div>
      ) : (
        <div className="mt-3 rounded border border-signal/50 bg-tint px-3 py-2 font-mono text-[12px] text-pale">
          <span className="text-signal">ERROR:</span> {c.error}
          {c.detail && <div className="mt-1 break-words text-muted">DETAIL: {c.detail}</div>}
        </div>
      )}
    </Frame>
  );
}
