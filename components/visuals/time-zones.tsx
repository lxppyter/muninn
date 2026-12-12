"use client";

// Interactive visual for section 8.5 Date/Time Types: one payment instant
// stored as timestamptz and as timestamp, read under different session time
// zones. Results come from a real PostgreSQL 19 server
// (generated/visuals.json); the build checks the instant never moves.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

const t = (visuals as unknown as {
  timeZones: {
    zones: string[];
    moments: { id: string; label: string; input: string }[];
    results: Record<string, { tz: string; plain: string; epoch: string }>;
  };
}).timeZones;

const NOTES: Record<string, string> = {
  "Europe/Istanbul": "Türkiye bütün yıl +03 kullanıyor; iki tip de aynı saati gösteriyor. Fark ancak başka bir saat diliminde ortaya çıkıyor.",
  UTC: "timestamptz aynı anı UTC olarak gösterdi: 11:00. timestamp ise +03 bilgisini girişte attığı için hâlâ 14:00 diyor; artık hangi saat dilimindeki 14:00 olduğu bilinmiyor.",
  "Europe/Berlin": "Berlin kışın +01, yazın +02. Tarihi değiştir: timestamptz yaz saati farkını kendisi hesaplıyor.",
  "America/New_York": "New York'ta ödeme sabah saatlerinde yapılmış görünüyor. timestamp'teki 14:00, New York için 7–8 saat yanlış.",
  "Asia/Tokyo": "Tokyo +09: aynı an akşam 20:00. timestamp her oturumda aynı metni gösterir, anlamı ise oturuma göre değişir.",
};

export function TimeZones() {
  const [zone, setZone] = useState("UTC");
  const [moment, setMoment] = useState("kis");
  const m = t.moments.find((x) => x.id === moment)!;
  const r = t.results[`${moment}|${zone}`];
  return (
    <Frame label="Aynı an, farklı saat dilimleri" hint="Martı Otel · bir ödeme">
      <Chips label="Oturumun saat dilimi" items={t.zones.map((z) => ({ id: z, label: z }))} value={zone} onChange={setZone} />
      <Chips label="Ödeme günü" items={t.moments.map(({ id, label }) => ({ id, label }))} value={moment} onChange={setMoment} />
      <SqlCode
        sql={`INSERT INTO odeme (an, an_dilimsiz)\nVALUES ('${m.input}', '${m.input}');\nSET TIME ZONE '${zone}';\nSELECT an, an_dilimsiz FROM odeme;`}
        className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]"
      />
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="rounded border border-signal/60 bg-tint px-3 py-2">
          <div className="font-mono text-[10px] tracking-[0.14em] text-muted uppercase">TIMESTAMPTZ</div>
          <div className="mt-1 font-mono text-[15px] break-all text-signal">{r.tz}</div>
          <div className="mt-1 font-mono text-[11px] text-muted">aynı an, bu dilimin saatiyle</div>
        </div>
        <div className="rounded border border-rule bg-ground px-3 py-2">
          <div className="font-mono text-[10px] tracking-[0.14em] text-muted uppercase">TIMESTAMP</div>
          <div className="mt-1 font-mono text-[15px] break-all text-pale">{r.plain}</div>
          <div className="mt-1 font-mono text-[11px] text-muted">+03 girişte atıldı</div>
        </div>
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[zone]}</p>
    </Frame>
  );
}
