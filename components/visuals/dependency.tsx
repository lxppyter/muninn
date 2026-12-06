"use client";

// Interactive visual for section 5.16 Dependency Tracking.
// Every DROP ran on a real PostgreSQL 19 server in its own rolled-back
// transaction (generated/visuals.json). The build checks that following the
// drawn edges predicts exactly what the server dropped.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import visuals from "@/generated/visuals.json";

type Node = { id: string; kind: string; col: number };
type Target = { id: string; sql: string };
type Res = { gone?: string[]; error?: string; detail?: string[] };
const d = (visuals as unknown as {
  dependency: { nodes: Node[]; edges: [string, string][]; targets: Target[]; results: Record<string, Res> };
}).dependency;

const COLS = ["Temel nesneler", "Onlara bağlı", "Bağlıya bağlı"];

const NOTES: Record<string, string> = {
  "kitap|CASCADE": "kitap'la birlikte yabancı anahtar ve iki görünüm gitti. siparis tablosu ve satırları yerinde: ona bağlı olan sadece kısıttı, tablo değil.",
  "siparis|CASCADE": "siparis silinince onun üstündeki yabancı anahtar da gider. kitap etkilenmez: kitap kimseye bağlı değil.",
  "kitap_satis|RESTRICT": "Görünüm de bağımlılık zincirinin parçası: cok_satan onun üstüne kurulu.",
  "cok_satan|RESTRICT": "cok_satan'a hiçbir şey bağlı değil. RESTRICT ile de silinir; CASCADE'in fazladan götürdüğü bir şey yok.",
  "tur_notu|RESTRICT": "Yalnızca BEGIN ATOMIC fonksiyon itiraz ediyor. Metin gövdeli tur_notu_getir de bu tabloyu okuyor, ama PostgreSQL bunu bilmiyor.",
  "tur_notu|CASCADE": "tur_notu_atomik gitti; tur_notu_getir kaldı. Bir sonraki çağrısında 'relation does not exist' hatası verecek.",
  "tur|CASCADE": "Dikkat: tur_notu tablosu silinmedi, sadece tur kolonu silindi. Tablo notu kolonuyla yaşamaya devam ediyor. İki fonksiyon da gitti, çünkü argüman tipleri artık yok.",
};

export function DependencyNet() {
  const [target, setTarget] = useState("kitap");
  const [mode, setMode] = useState("RESTRICT");
  const t = d.targets.find((x) => x.id === target)!;
  const r = d.results[`${target}|${mode}`];
  // On a refused RESTRICT, show what CASCADE would take with it.
  const wouldGo = d.results[`${target}|CASCADE`].gone ?? [];
  const deps = (id: string) => d.edges.filter(([from]) => from === id).map(([, to]) => to);
  const state = (id: string) => {
    if (r.gone?.includes(id)) return id === target ? "target-gone" : "gone";
    if (r.error && id === target) return "target";
    if (r.error && wouldGo.includes(id)) return "blocker";
    return "";
  };
  const cls: Record<string, string> = {
    "": "border-rule bg-ground text-pale",
    target: "border-signal bg-ground text-pale",
    "target-gone": "border-signal bg-tint text-signal line-through",
    gone: "border-signal bg-tint text-signal line-through",
    blocker: "border-signal/60 border-dashed bg-ground text-signal",
  };
  return (
    <Frame label="Neyi silersen ne gider?" hint="Sayfa kitapçısı · her DROP ayrı işlemde, sonra ROLLBACK">
      <Chips label="Silinecek" items={d.targets.map(({ id }) => ({ id, label: id }))} value={target} onChange={setTarget} />
      <Chips
        label="Mod"
        items={[
          { id: "RESTRICT", label: "RESTRICT (varsayılan)" },
          { id: "CASCADE", label: "CASCADE" },
        ]}
        value={mode}
        onChange={setMode}
      />
      <div className="mb-4 rounded border border-rule bg-ground px-3 py-2 font-mono text-[12.5px] text-pale">
        {t.sql} {mode};
      </div>
      <div className="mb-4 grid gap-3 sm:grid-cols-3">
        {COLS.map((title, col) => (
          <div key={title}>
            <div className="mb-1.5 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">{title}</div>
            <div className="space-y-2">
              {d.nodes
                .filter((n) => n.col === col)
                .map((n) => (
                  <div key={n.id} className={`rounded border px-2.5 py-1.5 ${cls[state(n.id)]}`}>
                    <div className="font-mono text-[12px] break-words">{n.id}</div>
                    <div className="text-[11px] text-muted no-underline">{n.kind}</div>
                    {deps(n.id).length > 0 && (
                      <div className="font-mono text-[10.5px] break-words text-muted">→ {deps(n.id).join(", ")}</div>
                    )}
                  </div>
                ))}
            </div>
          </div>
        ))}
      </div>
      <div className="rounded border border-rule bg-ground px-3 py-2 font-mono text-[12px]">
        {r.error ? (
          <>
            <div className="break-words text-signal">ERROR: {r.error}</div>
            {r.detail?.map((l, i) => (
              <div key={i} className="break-words text-pale">
                {i === 0 ? "DETAIL: " : "        "}
                {l}
              </div>
            ))}
          </>
        ) : (
          <>
            <div className="text-muted">DROP</div>
            <div className="break-words text-pale">
              Silinen: <span className="text-signal">{r.gone?.join(", ")}</span>
            </div>
          </>
        )}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">
        {NOTES[`${target}|${mode}`] ??
          (r.error
            ? "RESTRICT reddetti. Kesik çizgili kutular, CASCADE ile birlikte silinecek nesneler: DETAIL tam olarak onları sayıyor."
            : "Silinenler kırmızı ve üstü çizili. Oklar 'bağlı olduğu nesne' yönünde; silme, okların tersine yayılıyor.")}
      </p>
    </Frame>
  );
}
