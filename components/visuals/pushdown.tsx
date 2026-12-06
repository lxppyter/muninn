"use client";

// Interactive visual for section 5.14 Foreign Data.
// Each plan is EXPLAIN (VERBOSE) output from a real PostgreSQL 19 server
// using postgres_fdw (generated/visuals.json).

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Query = { id: string; label: string; sql: string };
type Plan = { remote: string[]; local: string[] };
const d = (visuals as unknown as { pushdown: { queries: Query[]; results: Record<string, Plan> } }).pushdown;

const NOTES: Record<string, string> = {
  hepsi: "Yalnızca gereken kolonlar istenir. Satırların hepsi ağ üzerinden gelir.",
  where: "Koşul uzak sunucuya gitti: yalnızca eşleşen satırlar ağdan geçiyor.",
  yerlesik: "lower() yerleşik ve IMMUTABLE bir fonksiyon. postgres_fdw onun uzak tarafta aynı davrandığını bildiği için koşulu gönderdi.",
  kendi: "kritik_mi() bizim fonksiyonumuz; uzak sunucuda yok. Bütün satırlar geliyor, filtre yerelde uygulanıyor (Filter satırı).",
  volatile: "random() yerleşik ama IMMUTABLE değil. İki sunucuda farklı sonuç verir, bu yüzden yerelde hesaplanıyor.",
  limit: "Sıralama ve LIMIT de uzak sunucuda yapılıyor: ağdan yalnızca iki satır geçiyor.",
  group: "Toplama uzak sunucuda yapıldı. Yerel plan tek bir Foreign Scan: satırlar değil, sonuç geliyor.",
  "join-uzak": "İki tablo da aynı sunucuda. Birleştirme ve WHERE tek bir uzak sorguya dönüştü.",
  "join-filtresiz": "Aynı birleştirme, ama bu kez planlayıcı iki tabloyu ayrı ayrı çekip yerelde birleştirmeyi daha ucuz buldu. Birleştirmeyi uzağa göndermek bir maliyet kararı.",
  "join-yerel": "sevkiyat yerel bir tablo. Uzak sunucu onu göremez, birleştirme yerelde yapılmak zorunda.",
  update: "UPDATE doğrudan uzak sunucuda çalışıyor (Foreign Update). Satırlar önce buraya çekilmiyor.",
};

export function FdwPushdown() {
  const [id, setId] = useState("where");
  const q = d.queries.find((x) => x.id === id)!;
  const p = d.results[id];
  return (
    <Frame label="İş nerede yapılıyor?" hint="Hızlı Kargo · postgres_fdw">
      <Chips label="Sorgu" items={d.queries.map(({ id, label }) => ({ id, label }))} value={id} onChange={setId} />
      <SqlCode sql={q.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="rounded border border-rule bg-ground px-3 py-2">
          <div className="mb-1.5 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Yerel sunucu · plan</div>
          <div className="font-mono text-[11.5px] leading-relaxed whitespace-pre-wrap text-pale">
            {p.local.map((l, i) => (
              <div key={i} className={/Filter|Join|Sort|Hash/.test(l) ? "text-signal" : ""}>
                {l}
              </div>
            ))}
          </div>
        </div>
        <div className="rounded border border-signal/60 bg-tint px-3 py-2">
          <div className="mb-1.5 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">
            Uzak sunucuya giden SQL{p.remote.length > 1 ? ` · ${p.remote.length} sorgu` : ""}
          </div>
          {p.remote.map((r) => (
            <div key={r} className="mb-1 font-mono text-[11.5px] leading-relaxed break-words text-pale">
              {r}
            </div>
          ))}
        </div>
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
