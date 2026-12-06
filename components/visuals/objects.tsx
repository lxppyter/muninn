"use client";

// Interactive visual for section 5.15 Other Database Objects.
// Each command ran on a real PostgreSQL 19 server in its own rolled-back
// transaction; results and row counts come from generated/visuals.json.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Cmd = { id: string; label: string; sql: string; objs: string[] };
type Res = { tag?: string; rows?: string[][]; error?: string; counts: Record<string, string> };
const d = (visuals as unknown as {
  objects: { tables: string[]; before: Record<string, string>; cmds: Cmd[]; results: Record<string, Res> };
}).objects;

const KINDS: { kind: string; objs: string[] }[] = [
  { kind: "Görünüm", objs: ["asi_takvimi"] },
  { kind: "Fonksiyon · prosedür · operatör", objs: ["ayni_ad", "asi_yap", "==="] },
  { kind: "Tip · domain", objs: ["kilo_t"] },
  { kind: "Tetikleyici · kural", objs: ["kilo_degisti", "kilo_kaydet", "asi_silinmez"] },
];

const NOTES: Record<string, string> = {
  gorunum: "asi_takvimi veri tutmaz. PostgreSQL sorguyu görünümün tanımıyla açar ve hayvan ile asi tablolarını birleştirir.",
  operator: "=== bizim operatörümüz. Arkasında ayni_ad() fonksiyonu çalışır: iki adı küçük harfe çevirip karşılaştırır.",
  prosedur: "CALL, prosedürün içindeki INSERT'i çalıştırdı: asi tablosu bir satır büyüdü. Komutun kendisi satır döndürmez.",
  "domain-ok": "4.3 sıfırdan büyük. kilo_t domain'inin CHECK'i geçti, satır yazıldı.",
  "domain-hata": "-1, kilo_t'nin CHECK'ine takıldı. Kural tablo üstünde değil, tipin kendisinde: kilo_t kullanan her kolon bunu korur.",
  "tetik-kilo": "kilo değişti, kilo_degisti tetikleyicisi kilo_kaydet() fonksiyonunu çalıştırdı. kilo_gecmisi'ne kimse elle yazmadı.",
  "tetik-ad": "Yalnızca ad değişti. Tetikleyici 'UPDATE OF kilo' ve WHEN koşulu yüzünden hiç çalışmadı; kilo_gecmisi aynı kaldı.",
  kural: "asi_silinmez kuralı DELETE'i 'hiçbir şey yapma' ile değiştirdi. Hata yok, ama silinen satır da yok: DELETE 0.",
};

export function ObjectMap() {
  const [id, setId] = useState("tetik-kilo");
  const c = d.cmds.find((x) => x.id === id)!;
  const r = d.results[id];
  return (
    <Frame label="Komutun arkasındaki nesneler" hint="Patili · her komut ayrı işlemde, sonra ROLLBACK">
      <Chips label="Komut" items={d.cmds.map(({ id, label }) => ({ id, label }))} value={id} onChange={setId} />
      <SqlCode sql={c.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="mb-4 grid gap-2 sm:grid-cols-2">
        {KINDS.map((k) => (
          <div key={k.kind} className="rounded border border-rule bg-ground px-3 py-2">
            <div className="mb-1.5 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">{k.kind}</div>
            <div className="flex flex-wrap gap-1.5">
              {k.objs.map((o) => {
                const on = c.objs.includes(o);
                return (
                  <span
                    key={o}
                    className={`rounded border px-2 py-0.5 font-mono text-[12px] ${on ? "border-signal bg-tint text-signal" : "border-rule text-muted"}`}
                  >
                    {o}
                  </span>
                );
              })}
            </div>
          </div>
        ))}
      </div>
      <div className="grid gap-3 sm:grid-cols-2">
        <div className="rounded border border-rule bg-ground px-3 py-2">
          <div className="mb-1.5 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Sunucunun cevabı</div>
          {r.error ? (
            <div className="font-mono text-[12px] break-words text-signal">ERROR: {r.error}</div>
          ) : (
            <div className="font-mono text-[12px] text-pale">
              <div className="text-muted">{r.tag}</div>
              {r.rows?.map((row, i) => (
                <div key={i} className="break-words">{row.join(" · ")}</div>
              ))}
            </div>
          )}
        </div>
        <div className="rounded border border-rule bg-ground px-3 py-2">
          <div className="mb-1.5 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Tablolardaki satır sayısı</div>
          {d.tables.map((t) => {
            const diff = Number(r.counts[t]) - Number(d.before[t]);
            return (
              <div key={t} className="flex justify-between gap-3 font-mono text-[12px]">
                <span className={diff ? "text-signal" : "text-pale"}>{t}</span>
                <span className={diff ? "text-signal" : "text-muted"}>
                  {d.before[t]} → {r.counts[t]}
                  {diff ? ` (+${diff})` : ""}
                </span>
              </div>
            );
          })}
        </div>
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
