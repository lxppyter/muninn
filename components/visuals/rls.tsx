"use client";

// Interactive visual for section 5.10 Row Security Policies.
// Every state was run on a real PostgreSQL 19 server, as that role, in a
// rolled-back transaction (generated/visuals.json).

import { useState } from "react";
import { Frame, Chips } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";

type Role = { id: string; label: string };
type Row = { no: number; sube: string; kurye: string; alici: string; arsiv: boolean };
type Policy = { id: string; sql: string };
const d = (visuals as unknown as {
  rls: { roles: Role[]; rows: Row[]; policies: Policy[]; results: Record<string, number[]> };
}).rls;

const COURIER: Record<string, string> = { ali: "Ali", ayse: "Ayşe", can: "Can" };

function note(role: string, rls: boolean, on: string[]) {
  if (!rls) return "RLS kapalı: yalnızca GRANT'ler geçerli. SELECT yetkisi olan herkes bütün satırları görüyor.";
  if (role === "merkez") return "Tablonun sahibi politikalara tabi değil. FORCE ROW LEVEL SECURITY olmadan her şeyi görür.";
  if (role === "yedek") return "BYPASSRLS özniteliği olan rol, politikaları hiç hesaba katmaz.";
  const courier = role in COURIER;
  const permissive = courier ? on.filter((p) => p !== "arsiv") : [];
  if (!permissive.length)
    return on.includes("arsiv")
      ? "Bu role uyan izin veren (permissive) politika yok. Kısıtlayıcı politika tek başına hiçbir satır açmaz: sonuç boş."
      : "Bu role uyan politika yok: varsayılan ret. Hata yok, sadece boş sonuç.";
  const parts = [];
  if (permissive.length > 1) parts.push("İki izin veren politika OR ile birleşiyor: satır birine uyması yeterli.");
  if (on.includes("arsiv")) parts.push("Kısıtlayıcı arsiv_gizli AND ile ekleniyor: arşivdeki satırlar düşüyor.");
  return parts.join(" ") || "Satır, politikanın USING ifadesi true olduğunda görünür.";
}

export function RlsPlayground() {
  const [role, setRole] = useState(d.roles[0].id);
  const [rls, setRls] = useState(true);
  const [on, setOn] = useState<string[]>(["kurye"]);
  const toggle = (id: string) => setOn((cur) => (cur.includes(id) ? cur.filter((x) => x !== id) : [...cur, id]));
  const key = rls ? "on:" + d.policies.filter((p) => on.includes(p.id)).map((p) => p.id).join("+") : "off";
  const visible = new Set(d.results[`${key}|${role}`]);
  const active = d.policies.filter((p) => on.includes(p.id));
  return (
    <Frame label="Kim hangi satırı görüyor?" hint="Hızlı Kargo">
      <Chips label="Rol" items={d.roles} value={role} onChange={setRole} />
      <div className="mb-3 flex flex-wrap items-center gap-2">
        <span className="mr-1 w-full font-mono text-[10px] tracking-[0.16em] text-muted uppercase sm:w-auto">Tablo</span>
        <button
          onClick={() => setRls(!rls)}
          className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors ${
            rls ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
          }`}
        >
          {rls ? "✓ " : ""}ROW LEVEL SECURITY
        </button>
        {d.policies.map((p) => (
          <button
            key={p.id}
            disabled={!rls}
            onClick={() => toggle(p.id)}
            className={`rounded border px-2.5 py-1 font-mono text-[12px] transition-colors disabled:opacity-40 ${
              on.includes(p.id) ? "border-signal bg-tint text-pale" : "border-rule text-muted hover:border-muted hover:text-pale"
            }`}
          >
            {on.includes(p.id) ? "✓ " : ""}
            {p.sql.split(" ")[2]}
          </button>
        ))}
      </div>

      <div className="rounded border border-rule bg-ground">
        <div className="grid grid-cols-[2.2rem_1fr_1fr_1fr] gap-2 border-b border-rule px-3 py-1.5 font-mono text-[10px] tracking-[0.12em] text-muted uppercase">
          <span>no</span>
          <span>şube</span>
          <span>kurye</span>
          <span>alıcı</span>
        </div>
        {d.rows.map((r) => {
          const v = visible.has(r.no);
          return (
            <div
              key={r.no}
              className={`grid grid-cols-[2.2rem_1fr_1fr_1fr] gap-2 px-3 py-1.5 font-mono text-[12px] transition-opacity ${
                v ? "text-pale" : "text-muted line-through opacity-35"
              }`}
            >
              <span>{r.no}</span>
              <span>{r.sube}</span>
              <span>{COURIER[r.kurye]}</span>
              <span>
                {r.alici}
                {r.arsiv && <span className="ml-1.5 text-[10px] text-signal no-underline">arşiv</span>}
              </span>
            </div>
          );
        })}
      </div>
      <p className="mt-2 font-mono text-[12px] text-muted">
        Görünen: <span className="text-pale">{visible.size}</span> / {d.rows.length} satır
      </p>
      <p className="mt-2 text-[13px] leading-relaxed text-muted">{note(role, rls, on)}</p>
      {rls && active.length > 0 && (
        <SqlCode sql={active.map((p) => p.sql).join("\n")} className="mt-3 rounded border border-rule bg-ground px-3 py-2 text-[12px]" />
      )}
    </Frame>
  );
}
