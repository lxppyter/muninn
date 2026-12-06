"use client";

// Interactive visual for section 5.9 Privileges.
// Every cell was run as that role on a real PostgreSQL 19 server, in a
// rolled-back transaction (generated/visuals.json).

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Role = { id: string; label: string };
type Op = { id: string; sql: string };
type Cell = { ok: boolean; error?: string };
const p = (visuals as unknown as {
  privileges: { roles: Role[]; grants: string[]; ops: Op[]; results: Record<string, Cell> };
}).privileges;

const NOTES: Record<string, string> = {
  "veteriner|m2": "SELECT * bütün kolonları ister; veterinerin ucret kolonunu okuma yetkisi yok. İzin verilen kolonları adıyla yazınca çalışıyor.",
  "veteriner|m4": "Veteriner yalnızca tani kolonunu güncelleyebilir.",
  "muhasebe|m1": "Muhasebe muayene tablosunda yalnızca muayene_id ve ucret kolonlarını görebilir.",
  "muhasebe|f2": "UPDATE yetkisi DELETE'i kapsamaz. Her işlem ayrı bir yetki.",
  "resepsiyon|s2": "INSERT ayrı bir yetki, açıkça verildi.",
};

export function PrivilegeMatrix() {
  const [role, setRole] = useState(p.roles[0].id);
  const [op, setOp] = useState(p.ops[0].id);
  const roleGrants = p.grants.filter((g) => g.includes(` TO ${role};`));
  const cell = p.results[`${role}|${op}`];
  const sel = p.ops.find((o) => o.id === op)!;
  return (
    <Frame label="Kim neyi yapabilir?" hint="Patili Veteriner Kliniği">
      <Chips label="Rol" items={p.roles} value={role} onChange={setRole} />
      <div className="mb-3 rounded border border-rule bg-ground px-3 py-2">
        <div className="mb-1 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">Bu role verilen yetkiler</div>
        <SqlCode sql={roleGrants.join("\n")} className="text-[12.5px]" />
      </div>
      <div className="grid gap-1.5 sm:grid-cols-2">
        {p.ops.map((o) => {
          const c = p.results[`${role}|${o.id}`];
          return (
            <button
              key={o.id}
              onClick={() => setOp(o.id)}
              className={`flex items-start gap-2 rounded border px-2.5 py-1.5 text-left font-mono text-[11.5px] transition-colors ${
                op === o.id ? "border-signal bg-tint" : "border-rule hover:border-muted"
              }`}
            >
              <span className={`mt-px shrink-0 ${c.ok ? "text-tk-string" : "text-signal"}`}>{c.ok ? "✓" : "✕"}</span>
              <span className={c.ok ? "text-pale" : "text-muted"}>{o.sql.replace(/\n/g, " ")}</span>
            </button>
          );
        })}
      </div>
      <SqlCode sql={`SET ROLE ${role};\n${sel.sql}`} className="mt-4 rounded border border-rule bg-ground px-3 py-2" />
      {cell.ok ? (
        <div className="mt-3 rounded border border-tk-string/50 bg-[#8bd5a60d] px-3 py-2 font-mono text-[12px] text-pale">
          Çalıştı <span className="text-muted">· sonra geri alındı</span>
        </div>
      ) : (
        <div className="mt-3 rounded border border-signal/50 bg-tint px-3 py-2 font-mono text-[12px] text-pale">
          <span className="text-signal">ERROR:</span> {cell.error}
        </div>
      )}
      {NOTES[`${role}|${op}`] && <p className="mt-3 text-[13px] leading-relaxed text-muted">{NOTES[`${role}|${op}`]}</p>}
    </Frame>
  );
}
