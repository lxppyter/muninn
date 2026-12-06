"use client";

// Interactive visual for section 8.0: "what are you storing?" -> a type.
// Every sample value was stored in a real PostgreSQL 19 column of that type
// (generated/visuals.json); the size is pg_column_size of the stored value
// and the build checks the type name against the catalog.

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Pick = { id: string; need: string; type: string; value: string; avoid: string; sec: string; size: number };
const picks = (visuals as unknown as { typePicks: Pick[] }).typePicks;

export function TypePicker() {
  const [id, setId] = useState("para");
  const p = picks.find((x) => x.id === id)!;
  return (
    <Frame label="Ne saklıyorsun?" hint="Martı Otel · 16 ihtiyaç">
      <Chips label="İhtiyaç" items={picks.map((x) => ({ id: x.id, label: x.need }))} value={id} onChange={setId} />
      <div className="grid gap-3 sm:grid-cols-[1fr_1fr]">
        <div className="rounded border border-signal/60 bg-tint px-3 py-2">
          <div className="font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Önerilen tip</div>
          <div className="mt-1 font-mono text-[18px] break-words text-signal">{p.type}</div>
          <div className="mt-2 font-mono text-[11.5px] text-muted">
            Örnek değer diskte <span className="text-pale">{p.size} bayt</span> · ayrıntı: {p.sec}
          </div>
        </div>
        <div className="rounded border border-rule bg-ground px-3 py-2">
          <div className="font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Kaçın</div>
          <p className="mt-1 text-[13px] leading-relaxed text-pale">{p.avoid}</p>
        </div>
      </div>
      <SqlCode
        sql={`${p.id === "durum" ? "CREATE TYPE rez_durumu AS ENUM ('beklemede', 'onaylandi', 'iptal');\n" : ""}CREATE TABLE ornek (deger ${p.type});\nINSERT INTO ornek VALUES (${p.value});`}
        className="mt-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]"
      />
    </Frame>
  );
}
