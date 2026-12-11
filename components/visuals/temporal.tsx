"use client";

// Interactive visual for section 5.7 Temporal Tables.
// Rooms, bookings and every candidate's outcome come from a real PostgreSQL 19
// server (generated/visuals.json); each candidate was inserted and rolled back.

import { useState } from "react";
import { Frame } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Span = { oda_no: string; bas: string; bit: string | null };
type Room = Span & { tip: string };
type Booking = Span & { misafir: string };
type Candidate = { oda: number; bas: string; bit: string; sql: string; ok: boolean; error?: string; detail?: string | null };
const t = (visuals as unknown as { temporal: { rooms: Room[]; bookings: Booking[]; candidates: Candidate[] } }).temporal;

const FIRST = Date.UTC(2026, 5, 28); // 28 June
const NIGHTS = 40; // 28 June – 6 August
const day = (d: string | null) =>
  d === null ? NIGHTS : Math.max(0, Math.min(NIGHTS, Math.round((Date.parse(d + "T00:00:00Z") - FIRST) / 86400000)));
const short = (d: string) => `${Number(d.slice(8))}.${Number(d.slice(5, 7))}`;
const TICKS = ["2026-07-01", "2026-07-10", "2026-07-20", "2026-08-01"];
const ROOMS = ["101", "102"];

function Bar({ bas, bit, className, children }: { bas: string; bit: string | null; className: string; children?: React.ReactNode }) {
  const a = day(bas);
  const b = day(bit);
  if (b <= a) return null;
  return (
    <div
      className={`absolute top-0.5 bottom-0.5 flex items-center overflow-hidden rounded-sm px-1 font-mono text-[9px] whitespace-nowrap sm:px-1.5 sm:text-[10.5px] ${className}`}
      style={{ left: `${(a / NIGHTS) * 100}%`, width: `${((b - a) / NIGHTS) * 100}%` }}
    >
      <span className="truncate">{children}</span>
    </div>
  );
}

export function TemporalCoverage() {
  const [i, setI] = useState(2);
  const c = t.candidates[i];
  return (
    <Frame label="Oda o tarihlerde hizmette mi?" hint="Martı Otel · temporal yabancı anahtar">
      <div className="mb-3 flex flex-wrap gap-2">
        {t.candidates.map((x, k) => (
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
          <div className="w-12 shrink-0" />
          <div className="relative h-4 flex-1">
            {TICKS.map((d) => (
              <span
                key={d}
                className="absolute -translate-x-1/2 font-mono text-[10px] text-muted"
                style={{ left: `${(day(d) / NIGHTS) * 100}%` }}
              >
                {short(d)}
              </span>
            ))}
          </div>
        </div>
        {ROOMS.map((oda) => (
          <div key={oda} className="mt-2 flex items-stretch">
            <div className="flex w-12 shrink-0 items-center font-mono text-[11.5px] text-pale">{oda}</div>
            <div className="flex-1 space-y-1">
              {/* oda: service periods. Gaps show as a hatched band. */}
              <div className="relative h-6 rounded-sm bg-[repeating-linear-gradient(135deg,var(--rule)_0_4px,transparent_4px_8px)]">
                {t.rooms
                  .filter((r) => r.oda_no === oda)
                  .map((r) => (
                    <Bar key={r.bas} bas={r.bas} bit={r.bit} className="border border-tk-string/40 bg-tk-string/15 text-tk-string">
                      {r.tip}
                    </Bar>
                  ))}
              </div>
              {/* rezervasyon: existing bookings and the candidate. */}
              <div className="relative h-6 rounded-sm bg-raised/50">
                {t.bookings
                  .filter((b) => b.oda_no === oda)
                  .map((b) => (
                    <Bar key={b.misafir} bas={b.bas} bit={b.bit} className="border border-muted/40 bg-rule text-pale">
                      {b.misafir}
                    </Bar>
                  ))}
              </div>
              {String(c.oda) === oda && (
                <div className="relative h-6">
                  <Bar
                    bas={c.bas}
                    bit={c.bit}
                    className={
                      c.ok
                        ? "border border-dashed border-tk-string bg-tk-string/10 text-tk-string"
                        : "border border-dashed border-signal bg-signal/15 text-signal"
                    }
                  >
                    {c.ok ? "✓" : "✕"}
                    <span className="hidden sm:inline"> yeni</span>
                  </Bar>
                </div>
              )}
            </div>
          </div>
        ))}
        <div className="mt-3 flex flex-wrap gap-x-4 gap-y-1 font-mono text-[10.5px] text-muted">
          <span>
            <span className="text-tk-string">■</span> oda hizmette (oda.hizmette)
          </span>
          <span>
            <span className="text-muted">▨</span> hizmet dışı (tadilat)
          </span>
          <span>
            <span className="text-pale">■</span> mevcut rezervasyon
          </span>
        </div>
      </div>

      <SqlCode sql={c.sql} className="mt-4 rounded border border-rule bg-ground px-3 py-2" />
      {c.ok ? (
        <div className="mt-3 rounded border border-tk-string/50 bg-tk-string/5 px-3 py-2 font-mono text-[12px] text-pale">
          INSERT 0 1 <span className="text-muted">· kabul edildi (sonra geri alındı)</span>
        </div>
      ) : (
        <div className="mt-3 rounded border border-signal/50 bg-tint px-3 py-2 font-mono text-[12px] break-words text-pale">
          <span className="text-signal">ERROR:</span> {c.error}
          {c.detail && <div className="mt-1 text-muted">DETAIL: {c.detail}</div>}
        </div>
      )}
      <p className="mt-3 text-[13px] leading-relaxed text-muted">
        Kural: kalış aralığının <span className="text-pale">her gecesi</span> oda.hizmette satırlarından birinin içinde olmalı.
        Tek bir satırın bütün aralığı kapsaması gerekmiyor; satırlar birlikte kapsayabilir.
      </p>
    </Frame>
  );
}
