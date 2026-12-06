"use client";

// Interactive visual for section 6.4 Returning Data from Modified Rows.
// Each command ran on a real PostgreSQL 19 server with RETURNING old.*, new.*
// in its own rolled-back transaction (generated/visuals.json).

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Cmd = { id: string; label: string; sql: string };
type Res = { tag: string; old: (string | null)[]; new: (string | null)[] };
const d = (visuals as unknown as { returning: { cols: string[]; cmds: Cmd[]; results: Record<string, Res> } }).returning;

const NOTES: Record<string, string> = {
  insert: "INSERT'te eski satır yok: old'un bütün kolonları NULL. new, eklenen satırın kendisi; sunucunun ürettiği hayvan_id dahil.",
  update: "UPDATE'te ikisi de dolu. Yalnızca kilo farklı; eski değeri almak için ikinci bir sorguya gerek yok.",
  delete: "DELETE'te yeni satır yok: new NULL. old, silinen satırın son hali.",
  "conflict-var": "C-01 zaten vardı, INSERT bir UPDATE'e dönüştü. Bu yüzden old dolu: ON CONFLICT'te old'a bakarak satırın eklendiğini mi güncellendiğini mi anlarsın.",
  "conflict-yok": "C-09 yoktu, satır eklendi: old NULL. Kimlik 6, çünkü önceki denemeler geri alındı ama sıra (sequence) geri alınmaz; çakışan INSERT de bir değer harcar.",
  "do-select": "PostgreSQL 19'daki DO SELECT: çakışan satır değiştirilmez, sadece döndürülür. old ve new aynı; var olan kaydın kimliğini tek komutta alırsın.",
};

export function ReturningOldNew() {
  const [id, setId] = useState("conflict-var");
  const c = d.cmds.find((x) => x.id === id)!;
  const r = d.results[id];
  const side = (title: string, vals: (string | null)[], other: (string | null)[]) => (
    <div className="rounded border border-rule bg-ground px-3 py-2">
      <div className="mb-1.5 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">{title}</div>
      {d.cols.map((col, i) => {
        const diff = vals[i] !== other[i] && vals[i] !== null && other[i] !== null;
        return (
          <div key={col} className="flex justify-between gap-3 font-mono text-[12px]">
            <span className="text-muted">{col}</span>
            <span className={vals[i] === null ? "text-muted italic" : diff ? "text-signal" : "text-pale"}>{vals[i] ?? "NULL"}</span>
          </div>
        );
      })}
    </div>
  );
  return (
    <Frame label="old ve new ne tutuyor?" hint="Patili · RETURNING old.*, new.* · her komut sonra ROLLBACK">
      <Chips label="Komut" items={d.cmds.map(({ id, label }) => ({ id, label }))} value={id} onChange={setId} />
      <SqlCode sql={`${c.sql}\nRETURNING old.*, new.*;`} className="mb-3 rounded border border-rule bg-ground px-3 py-2 text-[12.5px]" />
      <div className="mb-2 font-mono text-[12px] text-signal">{r.tag}</div>
      <div className="grid gap-3 sm:grid-cols-2">
        {side("old", r.old, r.new)}
        {side("new", r.new, r.old)}
      </div>
      <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[id]}</p>
    </Frame>
  );
}
