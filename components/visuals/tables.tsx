"use client";

// Interactive visuals for section 5.1 Table Basics.
// Type gate answers and the physical row order come from a real PostgreSQL 19
// server (generated/visuals.json, built by npm run visuals).

import { useState } from "react";
import { Frame } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

/* ------------------------------------------------------------------ */
/* 1. Spreadsheet vs table                                             */
/* ------------------------------------------------------------------ */

/** What changes when a spreadsheet becomes a table. Conceptual, no server data. */
export function SheetVsTable() {
  const sheet = [
    ["Dune", "250", "4"],
    ["Sefiller", "yok", "2"],
    ["Simyacı", "120", "iki"],
  ];
  return (
    <Frame label="Tablolama programı ve PostgreSQL tablosu" hint="Aynı stok listesi, iki dünya">
      <div className="grid gap-5 md:grid-cols-2">
        <div>
          <div className="mb-2 font-mono text-[10.5px] tracking-[0.16em] text-muted uppercase">Tablolama programı</div>
          <div className="overflow-hidden rounded border border-rule font-mono text-[12.5px]">
            <div className="grid grid-cols-[2rem_repeat(3,minmax(0,1fr))] bg-raised-2 text-muted">
              <div className="border-r border-rule px-2 py-1" />
              {["A", "B", "C"].map((c) => (
                <div key={c} className="border-r border-rule px-2 py-1 text-center last:border-r-0">
                  {c}
                </div>
              ))}
            </div>
            {sheet.map((row, i) => (
              <div key={i} className="grid grid-cols-[2rem_repeat(3,minmax(0,1fr))] border-t border-rule">
                <div className="border-r border-rule bg-raised-2 px-2 py-1.5 text-center text-muted">{i + 1}</div>
                {row.map((v, j) => {
                  const odd = (j === 1 && v === "yok") || (j === 2 && v === "iki");
                  return (
                    <div
                      key={j}
                      className={`truncate border-r border-rule px-2 py-1.5 last:border-r-0 ${odd ? "bg-tk-qident/8 text-tk-qident" : "text-pale"}`}
                    >
                      {v}
                    </div>
                  );
                })}
              </div>
            ))}
          </div>
          <ul className="mt-3 space-y-1.5 text-[13px] text-muted">
            <li>
              <span className="text-pale">Satır numarası var.</span> &quot;3. satır&quot; diye bir yer tarif edebilirsin.
            </li>
            <li>
              <span className="text-pale">Hücre her şeyi kabul eder.</span> Fiyat kolonuna &quot;yok&quot;, adede &quot;iki&quot; yazılabilir.
            </li>
            <li>
              <span className="text-pale">Kolonların adı harf:</span> A, B, C. Ne olduklarını başlık satırına bakıp tahmin edersin.
            </li>
          </ul>
        </div>

        <div>
          <div className="mb-2 font-mono text-[10.5px] tracking-[0.16em] text-signal uppercase">PostgreSQL tablosu</div>
          <div className="overflow-hidden rounded border border-signal/50 font-mono text-[12.5px]">
            <div className="grid grid-cols-3 bg-tint">
              {[
                ["ad", "text"],
                ["fiyat", "numeric"],
                ["adet", "integer"],
              ].map(([n, t]) => (
                <div key={n} className="border-r border-signal/30 px-2 py-1 last:border-r-0">
                  <div className="text-pale">{n}</div>
                  <div className="text-[10.5px] text-signal">{t}</div>
                </div>
              ))}
            </div>
            {[
              ["Dune", "250", "4"],
              ["Simyacı", "120", "2"],
              ["Sefiller", "NULL", "2"],
            ].map((row, i) => (
              <div key={i} className="grid grid-cols-3 border-t border-rule">
                {row.map((v, j) => (
                  <div key={j} className={`truncate border-r border-rule px-2 py-1.5 last:border-r-0 ${v === "NULL" ? "text-muted italic" : "text-pale"}`}>
                    {v}
                  </div>
                ))}
              </div>
            ))}
            <div className="border-t border-dashed border-danger/50 bg-danger/5 px-2 py-1.5 text-[12px] text-danger">
              ✕ fiyat = &apos;yok&apos; → invalid input syntax for type numeric
            </div>
          </div>
          <ul className="mt-3 space-y-1.5 text-[13px] text-muted">
            <li>
              <span className="text-pale">Satır numarası yok, sıra da yok.</span> Satırlar istediğin sırayla gelmez; sıralama
              istersen söylersin.
            </li>
            <li>
              <span className="text-pale">Her kolonun bir tipi var.</span> Tipine uymayan değer kapıdan geri döner.
            </li>
            <li>
              <span className="text-pale">Kolonların adı ve sırası sabit.</span> Satır sayısı ise her an değişir.
            </li>
          </ul>
        </div>
      </div>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 2. Type gate                                                        */
/* ------------------------------------------------------------------ */

const GATE = visuals.gate as {
  types: string[];
  values: string[];
  dateStyle: string;
  results: Record<string, { sql: string; value?: string; error?: string }>;
};

const GATE_NOTES: Record<string, string> = {
  "42": "Tam sayı. date dışında her kapıdan geçti; 42 bir tarih olarak okunamadı.",
  "3.7": "Kesirli. integer kapısı metindeki kesiri kabul etmiyor; yuvarlamıyor da.",
  " 7 ": "Baştaki ve sondaki boşluklar sayı tiplerinde atıldı. text ise boşlukları olduğu gibi sakladı.",
  "1e3": "Bilimsel yazım: 1 × 10³. numeric bunu 1000 olarak okudu, integer okumadı.",
  "kırk iki": "Yazıyla sayı. Yalnızca text kabul etti; PostgreSQL yazıyı sayıya çevirmez.",
  "2026-12-06": "ISO tarih biçimi (yıl-ay-gün). date bunu her ayarda aynı okur.",
  "06.12.2026": "Türkiye'de 6 Aralık. Ama sunucunun DateStyle ayarı MDY (ay-gün-yıl): 12 Haziran olarak okundu!",
  "": "Boş metin. text için geçerli bir değer; sayı ve tarih için değil. Boş metin NULL demek değildir.",
};

export function TypeGate() {
  const [v, setV] = useState("06.12.2026");
  return (
    <Frame label="Tip kapısı" hint="Formdan gelen metin hangi kolona girer?">
      <div className="mb-4 flex flex-wrap gap-2">
        {GATE.values.map((x) => (
          <button
            key={x}
            onClick={() => setV(x)}
            className={`rounded border px-2.5 py-1 font-mono text-[12px] whitespace-pre transition-colors ${
              v === x ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
            }`}
          >
            &apos;{x}&apos;
          </button>
        ))}
      </div>

      <div className="grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-4">
        {GATE.types.map((t) => {
          const r = GATE.results[`${v}|${t}`];
          const ok = r.error === undefined;
          return (
            <div
              key={t}
              className={`rounded border px-3 py-2.5 ${ok ? "border-tk-string/50 bg-tk-string/5" : "border-danger/50 bg-danger/5"}`}
            >
              <div className="flex items-baseline justify-between font-mono text-[11px] tracking-[0.12em] uppercase">
                <span className="text-pale">{t.toUpperCase()}</span>
                <span className={ok ? "text-tk-string" : "text-danger"}>{ok ? "✓ girdi" : "✕ girmedi"}</span>
              </div>
              <div className="mt-2 font-mono text-[13px] break-words whitespace-pre-wrap">
                {ok ? (
                  <span className="text-pale">
                    {r.value === "" ? <span className="text-muted italic">(boş metin)</span> : <>&apos;{r.value}&apos;</>}
                  </span>
                ) : (
                  <span className="text-[12px] text-danger/90">{r.error}</span>
                )}
              </div>
            </div>
          );
        })}
      </div>

      <p className="mt-4 text-[13.5px] leading-relaxed text-muted">{GATE_NOTES[v]}</p>
      <p className="mt-2 font-mono text-[11px] text-muted">
        Sunucudaki her deneme: <span className="text-pale">{GATE.results[`${v}|integer`].sql.replace("::integer", "::tip")}</span> ·
        DateStyle = {GATE.dateStyle}
      </p>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 3. Physical row order                                               */
/* ------------------------------------------------------------------ */

const HEAP = visuals.heap as { sql: string; rows: { ctid: string; id: string; kitap: string }[] }[];
const slotOf = (ctid: string) => Number(ctid.replace(/[()]/g, "").split(",")[1]);

const HEAP_NOTES = [
  "Üç satır eklendi. Diskteki sayfada 1, 2 ve 3 numaralı yuvalara yerleştiler. SELECT * şimdilik eklenme sırasıyla geliyor.",
  "UPDATE satırı yerinde değiştirmedi: yeni sürümü sayfanın sonundaki boş yuvaya (4) yazdı, eskisi görünmez oldu. SELECT * artık Dune'u en sona koyuyor.",
  "DELETE satırı sildi ama yuvası hemen boşalmadı; satır yalnızca görünmez oldu.",
  "Yeni satır boşalan yuvalara değil, sayfanın sonuna (5) eklendi.",
  "VACUUM görünmez satırların yerini temizledi. Tabloda görünen hiçbir şey değişmedi.",
  "Yeni satır, VACUUM'un açtığı bir yuvaya (2) yerleşti ve SELECT * listesinin en başına çıktı. Son eklenen satır ilk sırada!",
];

export function HeapOrder() {
  const [step, setStep] = useState(0);
  const cur = HEAP[step];
  const prev = step > 0 ? HEAP[step - 1] : null;
  const maxSlot = Math.max(...HEAP.slice(0, step + 1).flatMap((s) => s.rows.map((r) => slotOf(r.ctid))));
  const bySlot = new Map(cur.rows.map((r) => [slotOf(r.ctid), r]));
  const isNew = (r: { ctid: string; id: string; kitap: string }) =>
    !prev?.rows.some((p) => p.ctid === r.ctid && p.id === r.id && p.kitap === r.kitap);
  const sorted = [...cur.rows].sort((a, b) => Number(a.id) - Number(b.id));

  return (
    <Frame label="Satırların diskteki yeri" hint={`Adım ${step + 1} / ${HEAP.length}`}>
      <div className="mb-4 flex flex-wrap items-center gap-2">
        <button
          onClick={() => setStep(Math.max(0, step - 1))}
          disabled={step === 0}
          className="rounded border border-rule px-3 py-1 font-mono text-[12px] text-muted hover:text-pale disabled:opacity-40"
        >
          ← Geri
        </button>
        <button
          onClick={() => setStep(Math.min(HEAP.length - 1, step + 1))}
          disabled={step === HEAP.length - 1}
          className="rounded border border-signal bg-tint px-3 py-1 font-mono text-[12px] text-pale disabled:opacity-40"
        >
          Sonraki komut →
        </button>
      </div>

      <SqlCode sql={cur.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2" />

      <div className="mb-1 font-mono text-[10.5px] tracking-[0.16em] text-muted uppercase">Diskteki sayfa (yuvalar)</div>
      <div className="mb-5 grid grid-cols-2 gap-1.5 sm:grid-cols-5">
        {Array.from({ length: maxSlot }, (_, i) => i + 1).map((slot) => {
          const r = bySlot.get(slot);
          return (
            <div
              key={slot}
              className={`rounded border px-2.5 py-2 font-mono text-[12px] ${
                r ? (isNew(r) ? "border-signal bg-tint" : "border-rule bg-ground") : "border-dashed border-rule bg-ground/40"
              }`}
            >
              <div className="text-[10px] text-muted">yuva {slot}</div>
              {r ? (
                <div className="mt-0.5 truncate text-pale">
                  <span className="text-tk-number">{r.id}</span> {r.kitap}
                </div>
              ) : (
                <div className="mt-0.5 text-muted/70 italic">görünmüyor</div>
              )}
            </div>
          );
        })}
      </div>

      <div className="grid gap-4 sm:grid-cols-2">
        <div>
          <div className="mb-1.5 font-mono text-[11px] text-pale">
            SELECT * FROM raf; <span className="text-muted">(sıra istenmedi)</span>
          </div>
          <ol className="space-y-1 font-mono text-[12.5px]">
            {cur.rows.map((r) => (
              <li key={r.ctid} className="rounded border border-rule bg-ground px-2.5 py-1 text-pale">
                <span className="text-tk-number">{r.id}</span> {r.kitap}
              </li>
            ))}
          </ol>
        </div>
        <div>
          <div className="mb-1.5 font-mono text-[11px] text-pale">
            SELECT * FROM raf ORDER BY id;
          </div>
          <ol className="space-y-1 font-mono text-[12.5px]">
            {sorted.map((r) => (
              <li key={r.ctid} className="rounded border border-tk-string/40 bg-ground px-2.5 py-1 text-pale">
                <span className="text-tk-number">{r.id}</span> {r.kitap}
              </li>
            ))}
          </ol>
        </div>
      </div>

      <p className="mt-4 text-[13.5px] leading-relaxed text-muted">{HEAP_NOTES[step]}</p>
    </Frame>
  );
}
