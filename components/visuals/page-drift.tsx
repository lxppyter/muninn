"use client";

// Interactive visual for section 7.6 LIMIT and OFFSET: three pages read with
// OFFSET or with a keyset, optionally with a new book added after page 1.
// Results come from a real PostgreSQL 19 server (generated/visuals.json);
// the build checks which books repeat.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Opt = { id: string; label: string };
type Page = { sql: string; rows: string[][] };
const v = (visuals as unknown as {
  pagination: { modes: Opt[]; inserts: Opt[]; insertSql: string; results: Record<string, Page[]> };
}).pagination;

const NOTES: Record<string, string> = {
  "yok|offset": "Liste değişmediği sürece OFFSET de doğru çalışır: 3'er satır atlayarak sekiz kitabın hepsi bir kez görünür.",
  "yok|keyset": "Her sayfa, bir önceki sayfanın son satırından (satis, kitap_id) sonra başlar. Sonuç OFFSET ile aynı.",
  "var|offset": "Beyaz Gemi ikinci sıraya girdi ve her şeyi bir sıra aşağı itti. OFFSET 3 artık Saatleri Ayarlama Enstitüsü'nü (4) yeniden gösteriyor.",
  "var|keyset": "Keyset, son görülen satırdan devam eder; araya giren kitap tekrar ya da kayma yaratmaz. Beyaz Gemi daha önceki bir sayfaya düştüğü için bu gezintide görünmez.",
};

export function PageDrift() {
  const [mode, setMode] = useState("offset");
  const [ins, setIns] = useState("var");
  const [page, setPage] = useState("1");
  const pages = v.results[`${ins}|${mode}`];
  const p = Number(page);
  const seen = new Set(pages.slice(0, p).flatMap((pg) => pg.rows.map((r) => r[0])));
  return (
    <Frame label="Sayfalar kayıyor mu?" hint="Sayfa kitapçısı · sayfa başına 3 kitap">
      <Chips label="Yöntem" items={v.modes} value={mode} onChange={setMode} />
      <Chips label="Sayfa 1'den sonra" items={v.inserts} value={ins} onChange={setIns} />
      <Chips label="Sayfa" items={["1", "2", "3"].map((id) => ({ id, label: `${id}. sayfa` }))} value={page} onChange={setPage} />
      {ins === "var" && p > 1 && (
        <SqlCode sql={v.insertSql} className="mb-2 rounded border border-rule bg-ground px-3 py-2 text-[12px]" />
      )}
      <SqlCode sql={pages[p - 1].sql} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="grid gap-2 sm:grid-cols-3">
        {pages.map((pg, i) => (
          <div
            key={i}
            className={`rounded border px-3 py-2 ${i === p - 1 ? "border-signal/60 bg-tint" : "border-rule bg-ground"} ${i >= p ? "opacity-40" : ""}`}
          >
            <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">{i + 1}. sayfa</div>
            {i < p &&
              pg.rows.map((r) => {
                const repeat = pages.slice(0, i).some((prev) => prev.rows.some((x) => x[0] === r[0]));
                return (
                  <div key={r[0]} className={`font-mono text-[11.5px] break-words ${repeat ? "text-signal" : "text-pale"}`}>
                    {r[0]} · {r[1]} · {r[2]}
                    {repeat && " · tekrar"}
                  </div>
                );
              })}
          </div>
        ))}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">
        Şu ana kadar {seen.size} farklı kitap görüldü. {p > 1 ? NOTES[`${ins}|${mode}`] : "Sonraki sayfaya geç ve ne olduğuna bak."}
      </p>
    </Frame>
  );
}
