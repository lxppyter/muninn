"use client";

// Interactive visual for section 5.8 Modifying Tables.
// Each ALTER ran on a fresh 20,000-row copy of the table on a real PostgreSQL 19
// server (generated/visuals.json): a changed pg_relation_filenode means the
// table was rewritten, a seq_scan in pg_stat_xact_user_tables means it was read,
// and pg_locks shows the lock the command took.

import { useState } from "react";
import { Chips } from "./frame";
import { Frame } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Op = { id: string; sql: string; rewrite: boolean; scanned: boolean; lock: string[] };
const ops = (visuals as unknown as { alterOps: Op[] }).alterOps;

type Filter = "hepsi" | "anlik" | "tarar" | "yazar";
const FILTERS: { id: Filter; label: string }[] = [
  { id: "hepsi", label: "Hepsi" },
  { id: "anlik", label: "Yalnızca katalog" },
  { id: "tarar", label: "Satırları okur" },
  { id: "yazar", label: "Tabloyu yeniden yazar" },
];

const NOTES: Record<string, string> = {
  "add-const": "Sabit varsayılan satırlara yazılmadı, katalogda saklandı (attmissingval). Satır okunurken oradan gelir.",
  "add-now": "now() işlem başına tek bir değer verir; PostgreSQL onu bir kez hesaplayıp sabit gibi saklayabildi.",
  "add-volatile": "clock_timestamp() her satır için farklı bir değer verir; her satıra ayrı ayrı yazmak için tablo baştan yazıldı.",
  "add-stored": "STORED kolonun değeri diskte durur; her satır için hesaplanıp yazılması gerekti.",
  "add-virtual": "VIRTUAL kolon diskte yer kaplamaz (5.4), yalnızca katalog değişti.",
  drop: "Kolon yalnızca katalogda 'silindi' diye işaretlendi; veri, satırlar yeniden yazılana kadar diskte kalır.",
  "set-not-null": "Hiçbir şey yazılmadı ama NULL olmadığını görmek için bütün satırlar okundu.",
  "add-check": "Kısıt hemen kontrol edilir: bütün satırlar okundu.",
  "add-check-nv": "NOT VALID: mevcut satırlara bakılmadı, yalnızca bundan sonraki yazmalar kontrol edilecek.",
  validate: "Satırlar okundu, ama okumaları ve yazmaları engellemeyen daha hafif bir kilitle.",
  "type-varchar-wider": "Daha geniş bir sınır, mevcut değerlerin hiçbirini geçersiz kılmaz: dönüştürülecek bir şey yok.",
  "type-text": "varchar ile text diskte aynı biçimde saklanır.",
  "type-numeric-wider": "Ölçek (virgülden sonrası) aynı kaldı; saklanan değerler değişmedi.",
  "type-numeric-scale": "Ölçek değişti: her değer yeniden hesaplanıp yazıldı.",
  "type-bigint": "integer 4, bigint 8 bayt: her satırın biçimi değişti.",
  rename: "Yalnızca katalogdaki ad değişti.",
};

const lockOf = (o: Op) => (o.lock.includes("AccessExclusiveLock") ? "AccessExclusiveLock" : o.lock[0]);

function Badge({ on, label, tone }: { on: boolean; label: string; tone: "red" | "amber" | "muted" }) {
  const cls = !on
    ? "border-rule text-muted/60"
    : tone === "red"
      ? "border-signal/60 bg-signal/10 text-signal"
      : tone === "amber"
        ? "border-tk-number/50 bg-tk-number/10 text-tk-number"
        : "border-rule text-pale";
  return <span className={`rounded border px-1.5 py-0.5 font-mono text-[10.5px] whitespace-nowrap ${cls}`}>{label}</span>;
}

export function AlterCost() {
  const [f, setF] = useState<Filter>("hepsi");
  const shown = ops.filter((o) =>
    f === "hepsi" ? true : f === "anlik" ? !o.scanned && !o.rewrite : f === "tarar" ? o.scanned && !o.rewrite : o.rewrite,
  );
  return (
    <Frame label="Bu ALTER TABLE ne kadar iş yapar?" hint="20.000 satırlık hesap tablosu">
      <Chips label="Göster" items={FILTERS} value={f} onChange={setF} />
      <div className="space-y-2">
        {shown.map((o) => {
          const lock = lockOf(o);
          return (
            <div key={o.id} className="rounded border border-rule bg-ground p-3">
              <SqlCode sql={o.sql} className="text-[12.5px]" />
              <div className="mt-2 flex flex-wrap gap-1.5">
                <Badge on={o.rewrite} label={o.rewrite ? "yeniden yazıldı" : "yeniden yazılmadı"} tone="red" />
                <Badge on={o.scanned} label={o.scanned ? "satırlar okundu" : "satırlara bakılmadı"} tone="amber" />
                <Badge on label={lock} tone={lock === "AccessExclusiveLock" ? "muted" : "amber"} />
              </div>
              {NOTES[o.id] && <p className="mt-2 text-[12.5px] leading-relaxed text-muted">{NOTES[o.id]}</p>}
            </div>
          );
        })}
      </div>
      <p className="mt-4 text-[12.5px] leading-relaxed text-muted">
        AccessExclusiveLock, komut bitene kadar tabloyu okumayı bile engeller. Kısa bir katalog değişikliğinde bu bir anlık
        beklemedir; tablo yeniden yazılırken ise yazma süresi kadar.
      </p>
    </Frame>
  );
}
