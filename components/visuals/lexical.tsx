"use client";

// Interactive visuals for section 4.1 Lexical Structure.

import { useMemo, useState } from "react";
import { Frame, Chips } from "./frame";
import { tokenize, TOKEN_LABELS, type TokenKind } from "@/lib/sql-tokenizer";
import { TOKEN_CLASS } from "@/components/sql-code";
import { fold, classify, byteCells, NAME_LIMIT } from "@/lib/lexical-logic";

/* ------------------------------------------------------------------ */
/* 1. Where the lexer sits                                             */
/* ------------------------------------------------------------------ */

export function Pipeline() {
  const steps = [
    { t: "Senin yazdığın metin", d: "SELECT * FROM my_table;", on: false },
    { t: "Lexer", d: "Metni parçalara (token) böler", on: true },
    { t: "Parser", d: "Parçalardan cümle kurar, kurallara uyuyor mu bakar", on: false },
    { t: "Planner", d: "En ucuz çalışma yolunu seçer", on: false },
    { t: "Executor", d: "Çalıştırır, sonucu döndürür", on: false },
  ];
  return (
    <Frame label="Bir sorgunun yolculuğu" hint="bu sayfa: ilk durak">
      <ol className="grid gap-3 md:grid-cols-5">
        {steps.map((s, i) => (
          <li
            key={s.t}
            className={`relative rounded-md border p-3 ${
              s.on ? "border-signal bg-tint shadow-[0_0_30px_color-mix(in_srgb,var(--signal)_13%,transparent)]" : "border-rule bg-ground/60"
            }`}
          >
            <div className="font-mono text-[10px] tracking-[0.16em] text-muted uppercase">Adım {i + 1}</div>
            <div className={`mt-1 font-serif text-lg ${s.on ? "text-signal" : "text-pale"}`}>{s.t}</div>
            <div className={`mt-1 text-[13px] leading-snug ${i === 0 ? "font-mono text-pale" : "text-muted"}`}>
              {s.d}
            </div>
            {i < steps.length - 1 && (
              <span className="absolute top-1/2 -right-2.5 hidden -translate-y-1/2 text-signal md:block">›</span>
            )}
          </li>
        ))}
      </ol>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 2. Token viewer                                                     */
/* ------------------------------------------------------------------ */

const TOKEN_PRESETS = [
  { id: "doc", label: "Dokümandaki örnek", sql: "SELECT * FROM MY_TABLE;\nUPDATE MY_TABLE SET A = 5;\nINSERT INTO MY_TABLE VALUES (3, 'hi there');" },
  { id: "tr", label: "Türkçe adlar", sql: `SELECT ad, "sipariş tarihi" FROM şehir WHERE nüfus > 1_000_000;` },
  { id: "str", label: "Metin çeşitleri", sql: `SELECT 'Ali''nin', E'satır\\n', $$Ali'nin$$, B'1001', X'1FF';` },
  { id: "op", label: "Operatörler", sql: "SELECT -2 ^ 2, 10 % 3, 'a' || 'b', '2026-12-05'::date;" },
  { id: "cmt", label: "Yorumlar", sql: "SELECT 1 /* dış /* iç */ yorum */ + 1; -- satır yorumu" },
  { id: "param", label: "Parametre", sql: "SELECT * FROM siparis WHERE id = $1 AND durum = $2;" },
] as const;

type PresetId = (typeof TOKEN_PRESETS)[number]["id"];

export function TokenViewer() {
  const [preset, setPreset] = useState<PresetId>("doc");
  const [sql, setSql] = useState<string>(TOKEN_PRESETS[0].sql);
  const [hover, setHover] = useState<number | null>(null);
  const tokens = useMemo(() => tokenize(sql), [sql]);
  const visible = tokens.filter((t) => t.kind !== "whitespace");
  const counts = visible.reduce<Partial<Record<TokenKind, number>>>((acc, t) => {
    acc[t.kind] = (acc[t.kind] ?? 0) + 1;
    return acc;
  }, {});

  return (
    <Frame label="SQL'i lexer'ın gözüyle gör" hint="kendi sorgunu da yazabilirsin">
      <Chips
        items={TOKEN_PRESETS.map((p) => ({ id: p.id, label: p.label }))}
        value={preset}
        onChange={(id) => {
          setPreset(id);
          setSql(TOKEN_PRESETS.find((p) => p.id === id)!.sql);
        }}
      />
      <textarea
        value={sql}
        onChange={(e) => setSql(e.target.value)}
        spellCheck={false}
        rows={3}
        className="w-full resize-y rounded border border-rule bg-ground p-3 font-mono text-[13px] text-pale outline-none focus:border-signal"
      />

      <div className="mt-4 flex flex-wrap items-start gap-1.5 rounded border border-rule bg-ground p-3 font-mono text-[13px]">
        {tokens.map((t, i) =>
          t.kind === "whitespace" ? (
            t.text.includes("\n") ? <span key={i} className="basis-full" /> : null
          ) : (
            <span
              key={i}
              onMouseEnter={() => setHover(i)}
              onMouseLeave={() => setHover(null)}
              className={`relative cursor-default rounded border px-1.5 py-0.5 ${TOKEN_CLASS[t.kind]} ${
                hover === i ? "border-pale bg-raised-2" : "border-rule/70 bg-raised"
              }`}
            >
              {t.text}
              {hover === i && (
                <span className="absolute top-full left-0 z-10 mt-1 rounded border border-rule bg-ground px-2 py-1 text-[11px] whitespace-nowrap text-muted not-italic">
                  {TOKEN_LABELS[t.kind]}
                </span>
              )}
            </span>
          ),
        )}
      </div>

      <div className="mt-4 flex flex-wrap gap-x-5 gap-y-2 font-mono text-[11.5px]">
        <span className="text-muted">{visible.length} token:</span>
        {(Object.keys(counts) as TokenKind[]).map((k) => (
          <span key={k} className={TOKEN_CLASS[k]}>
            ■ {TOKEN_LABELS[k]} <span className="text-muted">×{counts[k]}</span>
          </span>
        ))}
      </div>
      <p className="mt-3 text-[13px] text-muted">
        Yorumlar token sayılmaz: lexer onları boşluk gibi atar. Burada yalnızca görebilesin diye gösteriliyorlar.
      </p>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 3. Case folding                                                     */
/* ------------------------------------------------------------------ */

const FOLD_PRESETS = ["MUSTERI", "Musteri", '"Musteri"', "ŞEHİR", "Şehir", '"Sipariş Tarihi"', "my_TabLE"];

export function CaseFolding() {
  const [name, setName] = useState("ŞEHİR");
  const r = fold(name.trim() || "x");
  const keptUpper = r.marks.includes("kept-upper");
  return (
    <Frame label="Yazdığın ad → kaydedilen ad" hint="tırnaklı veya tırnaksız dene">
      <div className="mb-4 flex flex-wrap gap-2">
        {FOLD_PRESETS.map((p) => (
          <button
            key={p}
            onClick={() => setName(p)}
            className={`rounded border px-2.5 py-1 font-mono text-[12px] ${
              name === p ? "border-signal text-pale" : "border-rule text-muted hover:text-pale"
            }`}
          >
            {p}
          </button>
        ))}
      </div>
      <input
        value={name}
        onChange={(e) => setName(e.target.value)}
        spellCheck={false}
        className="w-full rounded border border-rule bg-ground px-3 py-2 font-mono text-[15px] text-pale outline-none focus:border-signal"
      />

      <div className="mt-5 grid items-center gap-4 md:grid-cols-[1fr_auto_1fr]">
        <div className="rounded border border-rule bg-ground p-4">
          <div className="font-mono text-[10px] tracking-[0.16em] text-muted uppercase">Sen yazdın</div>
          <div className="mt-2 font-mono text-2xl text-pale">{name || " "}</div>
          <div className="mt-2 font-mono text-[11px] text-muted">
            {r.quoted ? "Çift tırnaklı → olduğu gibi kalır" : "Tırnaksız → A–Z küçük harfe çevrilir"}
          </div>
        </div>
        <div className="text-center font-mono text-signal">
          <div className="text-[10px] tracking-[0.16em] uppercase">lexer</div>
          <div className="text-2xl">→</div>
        </div>
        <div className="rounded border border-signal/50 bg-tint p-4">
          <div className="font-mono text-[10px] tracking-[0.16em] text-muted uppercase">Katalogda kayıtlı ad</div>
          <div className="mt-2 font-mono text-2xl">
            {[...r.stored].map((c, i) => (
              <span
                key={i}
                className={
                  r.marks[i] === "lowered"
                    ? "text-tk-string underline decoration-tk-string/50 underline-offset-4"
                    : r.marks[i] === "kept-upper"
                      ? "text-tk-qident underline decoration-wavy decoration-tk-qident underline-offset-4"
                      : "text-pale"
                }
              >
                {c === " " ? " " : c}
              </span>
            ))}
          </div>
          <div className="mt-2 font-mono text-[11px] text-muted">
            <span className="text-tk-string">■</span> küçültüldü
            {keptUpper && (
              <>
                {"  "}
                <span className="text-tk-qident">■</span> Türkçe büyük harf olduğu gibi kaldı
              </>
            )}
          </div>
        </div>
      </div>
      {keptUpper && (
        <p className="mt-4 text-[13.5px] text-tk-qident">
          Dikkat: PostgreSQL UTF-8 veritabanında tırnaksız adlarda yalnızca İngilizce A–Z harflerini küçültür. Ş, İ, Ğ, Ü, Ö, Ç
          olduğu gibi kalır.
        </p>
      )}
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 4. 63-byte identifier limit                                         */
/* ------------------------------------------------------------------ */


export function ByteMeter() {
  const [name, setName] = useState("müşteri_sipariş_geçmişi_çok_uzun_bir_tablo_adı_ğüşiöç_ğüşiöç");
  const LIMIT = NAME_LIMIT;
  const chars = [...name];
  const { cells, stored, bytes: allBytes, cut } = byteCells(name);

  return (
    <Frame label="Ad uzunluğu: karakter değil bayt sayılır" hint="sınır: 63 bayt">
      <input
        value={name}
        onChange={(e) => setName(e.target.value)}
        spellCheck={false}
        className="w-full rounded border border-rule bg-ground px-3 py-2 font-mono text-[14px] text-pale outline-none focus:border-signal"
      />
      <div className="mt-4 flex flex-wrap gap-y-2">
        {cells.map((x, i) => (
          <div key={i} className="flex flex-col items-center" style={{ width: `${x.b * 14}px` }}>
            <div
              className={`flex h-9 w-full items-center justify-center border-y border-l font-mono text-[13px] ${
                x.kept
                  ? x.b > 1
                    ? "border-tk-qident/60 bg-tk-qident/9 text-tk-qident"
                    : "border-rule bg-ground text-pale"
                  : "border-danger/40 bg-danger/10 text-danger line-through"
              }`}
            >
              {x.c}
            </div>
            <div className="font-mono text-[9.5px] text-muted">{x.b}</div>
          </div>
        ))}
      </div>
      <div className="mt-4 grid gap-3 font-mono text-[12.5px] md:grid-cols-3">
        <div className="rounded border border-rule bg-ground p-3">
          <div className="text-muted">Karakter</div>
          <div className="text-xl text-pale">{chars.length}</div>
        </div>
        <div className={`rounded border p-3 ${cut ? "border-danger/60 bg-danger/10" : "border-rule bg-ground"}`}>
          <div className="text-muted">Bayt (UTF-8)</div>
          <div className={`text-xl ${cut ? "text-danger" : "text-pale"}`}>
            {allBytes} <span className="text-[12px] text-muted">/ {LIMIT}</span>
          </div>
        </div>
        <div className="rounded border border-rule bg-ground p-3">
          <div className="text-muted">Türkçe harf (2 bayt)</div>
          <div className="text-xl text-tk-qident">{cells.filter((x) => x.b === 2).length}</div>
        </div>
      </div>
      <div className="mt-3 font-mono text-[12.5px] [overflow-wrap:anywhere]">
        <span className="text-muted">Kaydedilecek ad: </span>
        <span className={cut ? "text-danger" : "text-tk-string"}>{stored}</span>
        {cut && <span className="text-muted"> (sondan {chars.length - [...stored].length} karakter kesildi)</span>}
      </div>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 5. Anatomy of string constants                                      */
/* ------------------------------------------------------------------ */

type Part = { t: string; k: "delim" | "text" | "escape" | "prefix" };

const STRING_FORMS: { name: string; note: string; parts: Part[] }[] = [
  {
    name: "Standart",
    note: "İçerideki tek tırnak iki kez yazılır.",
    parts: [
      { t: "'", k: "delim" },
      { t: "Ali", k: "text" },
      { t: "''", k: "escape" },
      { t: 'nin "kitabı"', k: "text" },
      { t: "'", k: "delim" },
    ],
  },
  {
    name: "E'' (C tarzı kaçış)",
    note: "Ters bölü bir kaçış dizisi başlatır: \\' tırnak, \\n yeni satır.",
    parts: [
      { t: "E", k: "prefix" },
      { t: "'", k: "delim" },
      { t: "Ali", k: "text" },
      { t: "\\'", k: "escape" },
      { t: 'nin "kitabı"', k: "text" },
      { t: "'", k: "delim" },
    ],
  },
  {
    name: "Dolar tırnağı",
    note: "İçeride hiçbir şey kaçırılmaz; ne yazdıysan o.",
    parts: [
      { t: "$$", k: "delim" },
      { t: `Ali'nin "kitabı"`, k: "text" },
      { t: "$$", k: "delim" },
    ],
  },
  {
    name: "Etiketli dolar tırnağı",
    note: "Dolarların arasına bir ad koyarsın. İçeride $ geçse bile karışmaz.",
    parts: [
      { t: "$t$", k: "delim" },
      { t: `Ali'nin "kitabı"`, k: "text" },
      { t: "$t$", k: "delim" },
    ],
  },
];

const PART_CLASS = {
  delim: "text-signal border-signal/60 bg-tint",
  text: "text-tk-string border-tk-string/27 bg-tk-string/5",
  escape: "text-tk-qident border-tk-qident/40 bg-tk-qident/8",
  prefix: "text-tk-param border-tk-param/40 bg-tk-param/7",
};

export function StringAnatomy() {
  return (
    <Frame label="Aynı metin, dört yazılış" hint="sonuç hep aynı: Ali'nin &quot;kitabı&quot;">
      <div className="space-y-4">
        {STRING_FORMS.map((f) => (
          <div key={f.name} className="grid gap-2 md:grid-cols-[170px_1fr] md:items-center">
            <div>
              <div className="font-serif text-[17px] text-pale">{f.name}</div>
              <div className="text-[12.5px] leading-snug text-muted">{f.note}</div>
            </div>
            <div className="flex flex-wrap font-mono text-[15px]">
              {f.parts.map((p, i) => (
                <span key={i} className={`border px-1.5 py-1 ${PART_CLASS[p.k]}`}>
                  {p.t}
                </span>
              ))}
            </div>
          </div>
        ))}
      </div>
      <div className="mt-5 flex flex-wrap gap-x-5 gap-y-1 font-mono text-[11.5px]">
        <span className="text-signal">■ sınırlayıcı</span>
        <span className="text-tk-string">■ içerik</span>
        <span className="text-tk-qident">■ kaçış</span>
        <span className="text-tk-param">■ ön ek</span>
      </div>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 6. Which type does a number constant get?                           */
/* ------------------------------------------------------------------ */

const NUM_PRESETS = ["42", "2147483647", "2147483648", "9223372036854775808", "3.5", "4.", "5e2", "1_500_000", "0x42f", "1__500"];

export function NumberLadder() {
  const [raw, setRaw] = useState("2147483648");
  const r = classify(raw);
  const bands = [
    { id: "integer", t: "integer", d: "32 bit · en fazla 2.147.483.647" },
    { id: "bigint", t: "bigint", d: "64 bit · en fazla 9.223.372.036.854.775.807" },
    { id: "numeric", t: "numeric", d: "Sınırsıza yakın · ondalıklı her sayı" },
  ];
  return (
    <Frame label="Bir sayı hangi tipte doğar?" hint="kendi sayını yaz">
      <div className="mb-3 flex flex-wrap gap-2">
        {NUM_PRESETS.map((p) => (
          <button
            key={p}
            onClick={() => setRaw(p)}
            className={`rounded border px-2.5 py-1 font-mono text-[12px] ${
              raw === p ? "border-signal text-pale" : "border-rule text-muted hover:text-pale"
            }`}
          >
            {p}
          </button>
        ))}
      </div>
      <input
        value={raw}
        onChange={(e) => setRaw(e.target.value)}
        spellCheck={false}
        className="w-full rounded border border-rule bg-ground px-3 py-2 font-mono text-[16px] text-tk-number outline-none focus:border-signal"
      />
      <div className="mt-5 grid gap-2 md:grid-cols-3">
        {bands.map((b, i) => {
          const on = r.type === b.id;
          return (
            <div
              key={b.id}
              className={`relative rounded-md border p-4 transition-all ${
                on ? "border-signal bg-tint shadow-[0_0_30px_color-mix(in_srgb,var(--signal)_13%,transparent)]" : "border-rule bg-ground opacity-60"
              }`}
            >
              <div className="font-mono text-[10px] tracking-[0.16em] text-muted uppercase">Basamak {i + 1}</div>
              <div className={`font-mono text-xl ${on ? "text-signal" : "text-pale"}`}>{b.t}</div>
              <div className="mt-1 text-[12.5px] text-muted">{b.d}</div>
            </div>
          );
        })}
      </div>
      <div
        className={`mt-4 rounded border px-3 py-2 font-mono text-[12.5px] ${
          r.type === "hata" ? "border-danger/60 text-danger" : "border-rule text-pale"
        }`}
      >
        {r.type === "hata" ? "ERROR → " : `pg_typeof(${raw.trim()}) = ${r.type} → `}
        <span className="text-muted">{r.why}</span>
      </div>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 7. Operator precedence as nested boxes                              */
/* ------------------------------------------------------------------ */

type Node = { op: string; args: (Node | string)[]; value: string };

const N = (op: string, value: string, ...args: (Node | string)[]): Node => ({ op, args, value });

const PREC_PRESETS: { id: string; expr: string; tree: Node; note: string }[] = [
  { id: "a", expr: "2 + 3 * 4", tree: N("+", "14", "2", N("*", "12", "3", "4")), note: "* toplamadan önce gelir." },
  { id: "b", expr: "2 ^ 3 ^ 2", tree: N("^", "64", N("^", "8", "2", "3"), "2"), note: "^ soldan gruplanır: (2^3)^2 = 64. Matematikte 2^(3^2) = 512 olurdu!" },
  { id: "c", expr: "-2 ^ 2", tree: N("^", "4", N("−", "-2", "2"), "2"), note: "Tekli eksi, üs almadan önce gelir: (-2)^2 = 4." },
  {
    id: "d",
    expr: "true OR false AND false",
    tree: N("OR", "true", "true", N("AND", "false", "false", "false")),
    note: "AND, OR'dan önce gelir.",
  },
  { id: "e", expr: "NOT 1 = 2", tree: N("NOT", "true", N("=", "false", "1", "2")), note: "NOT en zayıflardan: önce 1 = 2 hesaplanır." },
  {
    id: "f",
    expr: "5 BETWEEN 1 AND 10 = true",
    tree: N("=", "true", N("BETWEEN", "true", "5", "1", "10"), "true"),
    note: "BETWEEN karşılaştırmadan (=) önce gelir.",
  },
];

function depthOf(n: Node | string): number {
  return typeof n === "string" ? 0 : 1 + Math.max(...n.args.map(depthOf));
}

function Box({ n, step, max }: { n: Node | string; step: number; max: number }) {
  if (typeof n === "string") return <span className="px-1 font-mono text-[15px] text-tk-number">{n}</span>;
  const d = depthOf(n);
  const done = step >= d; // inner boxes finish first
  const isBetween = n.op === "BETWEEN";
  return (
    <span
      className={`inline-flex flex-wrap items-center justify-center gap-1.5 rounded-md border px-2 py-1.5 align-middle transition-all ${
        done ? "border-tk-string/60 bg-tk-string/5" : "border-rule bg-ground"
      }`}
    >
      {done && step < max + 1 && d === step ? null : null}
      {n.op === "NOT" || n.op === "−" ? (
        <>
          <span className="font-mono text-[14px] text-tk-operator">{n.op === "−" ? "-" : "NOT"}</span>
          <Box n={n.args[0]} step={step} max={max} />
        </>
      ) : isBetween ? (
        <>
          <Box n={n.args[0]} step={step} max={max} />
          <span className="font-mono text-[14px] text-tk-operator">BETWEEN</span>
          <Box n={n.args[1]} step={step} max={max} />
          <span className="font-mono text-[14px] text-tk-operator">AND</span>
          <Box n={n.args[2]} step={step} max={max} />
        </>
      ) : (
        <>
          <Box n={n.args[0]} step={step} max={max} />
          <span className="font-mono text-[14px] text-tk-operator">{n.op}</span>
          <Box n={n.args[1]} step={step} max={max} />
        </>
      )}
      {done && <span className="ml-1 rounded bg-tk-string/15 px-1.5 font-mono text-[12px] text-tk-string">= {n.value}</span>}
    </span>
  );
}

export function PrecedenceBoxes() {
  const [id, setId] = useState("a");
  const p = PREC_PRESETS.find((x) => x.id === id)!;
  const max = depthOf(p.tree);
  const [step, setStep] = useState(0);
  return (
    <Frame label="Parser ifadeyi nasıl kutular?" hint="iç kutu önce hesaplanır">
      <Chips
        items={PREC_PRESETS.map((x) => ({ id: x.id, label: x.expr }))}
        value={id}
        onChange={(v) => {
          setId(v);
          setStep(0);
        }}
      />
      <div className="flex min-h-24 items-center justify-center rounded border border-rule bg-ground p-5">
        <Box n={p.tree} step={step} max={max} />
      </div>
      <div className="mt-4 flex flex-wrap items-center gap-3">
        <button
          onClick={() => setStep((s) => Math.min(s + 1, max))}
          disabled={step >= max}
          className="rounded border border-signal bg-tint px-3 py-1.5 font-mono text-[12px] tracking-[0.12em] text-pale uppercase disabled:opacity-40"
        >
          Bir adım hesapla
        </button>
        <button
          onClick={() => setStep(0)}
          className="rounded border border-rule px-3 py-1.5 font-mono text-[12px] tracking-[0.12em] text-muted uppercase hover:text-pale"
        >
          Baştan
        </button>
        <span className="font-mono text-[12px] text-muted">
          Adım {step} / {max}
        </span>
      </div>
      <p className="mt-3 text-[14px] text-muted">{p.note}</p>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 8. Precedence ladder (Table 4.2)                                    */
/* ------------------------------------------------------------------ */

const LADDER = [
  { op: ".", assoc: "sol", d: "tablo/kolon adı ayırıcı" },
  { op: "::", assoc: "sol", d: "PostgreSQL tarzı tip dönüşümü" },
  { op: "[ ]", assoc: "sol", d: "dizi elemanı seçimi" },
  { op: "+ -", assoc: "sağ", d: "tekli artı, tekli eksi" },
  { op: "COLLATE", assoc: "sol", d: "karşılaştırma kuralı (collation) seçimi" },
  { op: "AT", assoc: "sol", d: "AT TIME ZONE, AT LOCAL" },
  { op: "^", assoc: "sol", d: "üs alma" },
  { op: "* / %", assoc: "sol", d: "çarpma, bölme, mod" },
  { op: "+ -", assoc: "sol", d: "toplama, çıkarma" },
  { op: "(diğer operatörler)", assoc: "sol", d: "||, @, |/ ve kullanıcı tanımlı operatörler" },
  { op: "BETWEEN IN LIKE ILIKE SIMILAR", assoc: "", d: "aralık, küme üyeliği, metin eşleştirme" },
  { op: "< > = <= >= <>", assoc: "", d: "karşılaştırma" },
  { op: "IS ISNULL NOTNULL", assoc: "", d: "IS TRUE, IS NULL, IS DISTINCT FROM…" },
  { op: "NOT", assoc: "sağ", d: "mantıksal değil" },
  { op: "AND", assoc: "sol", d: "mantıksal ve" },
  { op: "OR", assoc: "sol", d: "mantıksal veya" },
];

export function PrecedenceLadder() {
  return (
    <Frame label="Öncelik merdiveni (Tablo 4.2)" hint="yukarıdaki önce bağlanır">
      <ol className="space-y-1">
        {LADDER.map((r, i) => (
          <li key={i} className="grid grid-cols-[2.2rem_1fr] items-center gap-3">
            <span className="text-right font-mono text-[11px] text-muted">{i + 1}</span>
            <div
              className="flex flex-wrap items-center gap-x-4 gap-y-0.5 rounded border border-rule bg-ground px-3 py-1.5"
              style={{ marginRight: `${i * 1.4}%`, borderLeft: `3px solid color-mix(in srgb, var(--signal) ${Math.round((1 - i * 0.055) * 100)}%, transparent)` }}
            >
              <span className="min-w-28 font-mono text-[13.5px] text-tk-operator">{r.op}</span>
              <span className="text-[13px] text-muted">{r.d}</span>
              {r.assoc && <span className="ml-auto font-mono text-[10.5px] text-muted uppercase">{r.assoc}dan</span>}
            </div>
          </li>
        ))}
      </ol>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 9. Special characters                                               */
/* ------------------------------------------------------------------ */

const SPECIALS = [
  { c: "$", n: "Dolar", d: "Rakamla gelirse parametre ($1); aksi hâlde ad ya da dolar tırnağının parçası.", ex: "WHERE id = $1" },
  { c: "( )", n: "Parantez", d: "Grupla, önceliği zorla; bazı komutlarda sözdiziminin parçası.", ex: "(2 + 3) * 4" },
  { c: "[ ]", n: "Köşeli parantez", d: "Dizi elemanı seç.", ex: "fiyatlar[1]" },
  { c: ",", n: "Virgül", d: "Liste elemanlarını ayır.", ex: "SELECT ad, soyad" },
  { c: ";", n: "Noktalı virgül", d: "Komutu bitirir. Metin veya tırnaklı ad içinde değilse komutun ortasında olamaz.", ex: "SELECT 1;" },
  { c: ":", n: "İki nokta", d: "Diziden dilim (slice) al.", ex: "fiyatlar[1:3]" },
  { c: "*", n: "Yıldız", d: "Bütün kolonlar; count(*) içinde 'parametre yok'.", ex: "SELECT * … count(*)" },
  { c: ".", n: "Nokta", d: "Sayılarda ondalık; şema.tablo.kolon ayırıcı.", ex: "public.siparis.id" },
];

export function SpecialChars() {
  return (
    <Frame label="Özel karakterler haritası" hint="operatör değiller">
      <div className="grid gap-2 sm:grid-cols-2">
        {SPECIALS.map((s) => (
          <div key={s.c} className="flex gap-4 rounded border border-rule bg-ground p-3">
            <div className="flex h-12 w-14 shrink-0 items-center justify-center rounded border border-signal/40 bg-tint font-mono text-xl text-signal">
              {s.c}
            </div>
            <div>
              <div className="font-serif text-[16px] text-pale">{s.n}</div>
              <div className="text-[13px] leading-snug text-muted">{s.d}</div>
              <code className="mt-1 inline-block font-mono text-[12px] text-tk-number">{s.ex}</code>
            </div>
          </div>
        ))}
      </div>
    </Frame>
  );
}
