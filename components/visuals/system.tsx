"use client";

// Interactive visual for section 5.6 System Columns.
// Every row version comes from pageinspect on a real PostgreSQL 19 server
// (generated/visuals.json). Transaction ids are shown as T1, T2, ... because
// the real numbers change from run to run.

import { useState } from "react";
import { Frame } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Version = {
  lp: string;
  xmin: string;
  xmax: string;
  t_ctid: string;
  takip_no: string;
  durum: string;
  gorunur: string;
};
const steps = (visuals as unknown as { pageVersions: { sql: string; rows: Version[] }[] }).pageVersions;

const LABELS = ["INSERT", "UPDATE", "UPDATE", "DELETE", "ROLLBACK", "VACUUM FULL"];
const NOTES = [
  "T1 üç satır ekledi. Her sürümün xmin'i T1, xmax'ı 0: kimse silmedi. ctid sırayla (0,1), (0,2), (0,3).",
  "UPDATE satırı yerinde değiştirmedi. (0,2)'deki eski sürüm duruyor, xmax'ına T2 yazıldı ve (0,4)'teki yeni sürümü gösteriyor. HK-1002'nin ctid'i artık (0,4).",
  "İkinci güncelleme bir sürüm daha ekledi. Sayfada HK-1002'nin üç sürümü var, ama SELECT yalnızca (0,5)'tekini görüyor. Eski sürümler bir zincir oluşturuyor: (0,2) → (0,4) → (0,5).",
  "DELETE de satırı silmedi: (0,3)'teki sürümün xmax'ına T4 yazdı. Yeni bir sürüm oluşmadı, bu yüzden ctid kendini gösteriyor.",
  "T5, HK-1001'i silmeye çalıştı ama geri aldı. xmax'a T5 yazıldı ve orada kaldı, satır yine de görünüyor. Dokümandaki 'görünen satırda sıfırdan farklı xmax' durumu bu.",
  "VACUUM FULL tabloyu yeniden yazdı: ölü sürümler gitti, yalnızca görünen iki satır kaldı. HK-1002, (0,5)'ten (0,2)'ye taşındı. Eski ctid'i saklayan biri artık yanlış satıra bakar.",
];

export function RowVersions() {
  const [i, setI] = useState(0);
  const s = steps[i];
  const visible = s.rows.filter((r) => r.gorunur === "t");
  return (
    <Frame label="Bir sayfanın içi: satır sürümleri" hint={`Adım ${i + 1} / ${steps.length}`}>
      <div className="mb-3 flex flex-wrap gap-2">
        {steps.map((_, k) => (
          <button
            key={k}
            onClick={() => setI(k)}
            className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
              i === k ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
            }`}
          >
            {k + 1}. {LABELS[k]}
          </button>
        ))}
      </div>
      <SqlCode sql={s.sql} className="mb-4 rounded border border-rule bg-ground px-3 py-2" />

      <div className="mb-2 font-mono text-[10.5px] tracking-[0.14em] text-muted uppercase">Sayfa 0 · diskte duranlar</div>
      <div className="grid gap-2 sm:grid-cols-2 lg:grid-cols-3">
        {s.rows.map((r) => {
          const dead = r.gorunur !== "t";
          const self = r.t_ctid === `(0,${r.lp})`;
          return (
            <div
              key={r.lp}
              className={`rounded border px-3 py-2 font-mono text-[12px] ${
                dead ? "border-dashed border-rule bg-ground text-muted" : "border-rule bg-raised text-pale"
              }`}
            >
              <div className="mb-1 flex items-baseline justify-between gap-2">
                <span className={dead ? "" : "text-signal"}>(0,{r.lp})</span>
                <span className="text-[10.5px] text-muted">{dead ? "görünmez" : "görünür"}</span>
              </div>
              <div className={dead ? "line-through decoration-muted/60" : ""}>
                {r.takip_no} · {r.durum}
              </div>
              <div className="mt-1.5 grid grid-cols-2 gap-x-2 text-[11px]">
                <span>
                  <span className="text-muted">xmin </span>
                  {r.xmin}
                </span>
                <span>
                  <span className="text-muted">xmax </span>
                  <span className={r.xmax !== "0" ? "text-tk-number" : ""}>{r.xmax}</span>
                </span>
              </div>
              {!self && (
                <div className="mt-1 text-[11px] text-tk-string">→ yeni sürüm {r.t_ctid}</div>
              )}
            </div>
          );
        })}
      </div>

      <div className="mt-4 mb-2 font-mono text-[10.5px] tracking-[0.14em] text-muted uppercase">
        SELECT CTID, * FROM KARGO; GÖRÜYOR
      </div>
      <div className="flex flex-wrap gap-2">
        {visible.map((r) => (
          <span key={r.lp} className="rounded border border-rule bg-ground px-2 py-1 font-mono text-[12px] text-pale">
            <span className="text-signal">(0,{r.lp})</span> {r.takip_no} · {r.durum}
          </span>
        ))}
      </div>
      <p className="mt-4 text-[13.5px] leading-relaxed text-muted">{NOTES[i]}</p>
    </Frame>
  );
}
