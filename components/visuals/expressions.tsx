"use client";

// Interactive visuals for section 4.2 Value Expressions.
// Every result shown here comes from a real PostgreSQL 19 server:
// generated/visuals.json (npm run visuals) and generated/examples.json (npm run examples).

import { useState } from "react";
import { Frame, Chips, parsePgArray } from "./frame";
import { SqlCode } from "@/components/sql-code";
import visuals from "@/generated/visuals.json";
import examples from "@/generated/examples.json";

type ExampleResult = { fields: string[]; rows: (string | null)[][] };
const exampleRows = (id: string) =>
  (examples as unknown as { examples: Record<string, { results: ExampleResult[] }> }).examples[id].results.find(
    (r) => r.fields.length > 0,
  )!;

/* ------------------------------------------------------------------ */
/* 1. A map of value expression kinds, inside one real query           */
/* ------------------------------------------------------------------ */

type Kind =
  | "sabit"
  | "kolon"
  | "parametre"
  | "indis"
  | "alan"
  | "operator"
  | "fonksiyon"
  | "toplama"
  | "pencere"
  | "cast"
  | "collate"
  | "altsorgu"
  | "dizi"
  | "satir"
  | "parantez";

const KINDS: { id: Kind; t: string; d: string; doc: string }[] = [
  { id: "sabit", t: "Sabit", d: "Doğrudan yazılmış değer", doc: "4.1.2" },
  { id: "kolon", t: "Kolon referansı", d: "Bir tablonun kolonu", doc: "4.2.1" },
  { id: "parametre", t: "Parametre", d: "Dışarıdan gelen değer: $1", doc: "4.2.2" },
  { id: "indis", t: "İndis", d: "Diziden eleman: dizi[1]", doc: "4.2.3" },
  { id: "alan", t: "Alan seçimi", d: "Satırdan alan: (adres).sehir", doc: "4.2.4" },
  { id: "operator", t: "Operatör", d: "a * b, NOT a", doc: "4.2.5" },
  { id: "fonksiyon", t: "Fonksiyon", d: "upper(x)", doc: "4.2.6" },
  { id: "toplama", t: "Toplama (aggregate)", d: "Çok satırdan tek değer", doc: "4.2.7" },
  { id: "pencere", t: "Pencere fonksiyonu", d: "Satırları silmeden hesap", doc: "4.2.8" },
  { id: "cast", t: "Tip dönüşümü", d: "x::text", doc: "4.2.9" },
  { id: "collate", t: "Collation", d: "Sıralama kuralı seç", doc: "4.2.10" },
  { id: "altsorgu", t: "Skaler alt sorgu", d: "Tek değer döndüren SELECT", doc: "4.2.11" },
  { id: "dizi", t: "Dizi kurucu", d: "ARRAY[...]", doc: "4.2.12" },
  { id: "satir", t: "Satır kurucu", d: "ROW(...)", doc: "4.2.13" },
  { id: "parantez", t: "Parantez", d: "Gruplar, önceliği değiştirir", doc: "4.2" },
];

// The query, cut into pieces; each piece names the kinds it belongs to.
const MAP_QUERY: [string, Kind[]][] = [
  ["SELECT ", []],
  ["sube", ["kolon"]],
  [",\n       ", []],
  ["upper(", ["fonksiyon"]],
  ["kasiyer", ["fonksiyon", "kolon"]],
  [")", ["fonksiyon"]],
  [",\n       ", []],
  ["(", ["parantez", "operator"]],
  ["tutar", ["parantez", "operator", "kolon"]],
  [" * ", ["parantez", "operator"]],
  ["1.20", ["parantez", "operator", "sabit"]],
  [")", ["parantez", "operator"]],
  [",\n       ", []],
  ["kitaplar", ["indis", "kolon"]],
  ["[", ["indis"]],
  ["1", ["indis", "sabit"]],
  ["]", ["indis"]],
  [",\n       ", []],
  ["tarih", ["cast", "kolon"]],
  ["::text", ["cast"]],
  [",\n       ", []],
  ["sum(", ["pencere"]],
  ["tutar", ["pencere", "kolon"]],
  [") OVER (PARTITION BY ", ["pencere"]],
  ["sube", ["pencere", "kolon"]],
  [")", ["pencere"]],
  [",\n       ", []],
  ["(SELECT ", ["altsorgu"]],
  ["max(", ["altsorgu", "toplama"]],
  ["tutar", ["altsorgu", "toplama", "kolon"]],
  [")", ["altsorgu", "toplama"]],
  [" FROM satis)", ["altsorgu"]],
  [",\n       ", []],
  ["ARRAY[", ["dizi"]],
  ["sube", ["dizi", "kolon"]],
  [", ", ["dizi"]],
  ["kasiyer", ["dizi", "kolon"]],
  ["]", ["dizi"]],
  [",\n       ", []],
  ["ROW(", ["satir"]],
  ["id", ["satir", "kolon"]],
  [", ", ["satir"]],
  ["'Sayfa'", ["satir", "sabit"]],
  [")", ["satir"]],
  [",\n       ", []],
  ["(", ["alan"]],
  ["ROW(", ["alan", "satir"]],
  ["id", ["alan", "satir", "kolon"]],
  [", ", ["alan", "satir"]],
  ["kasiyer", ["alan", "satir", "kolon"]],
  [")", ["alan", "satir"]],
  [").f2", ["alan"]],
  [",\n       ", []],
  ["kasiyer", ["collate", "kolon"]],
  [" COLLATE \"tr-TR-x-icu\"", ["collate"]],
  [",\n       ", []],
  ["NOT ", ["operator"]],
  ["(", ["operator", "parantez"]],
  ["tutar", ["operator", "parantez", "kolon"]],
  [" > ", ["operator", "parantez"]],
  ["$1", ["operator", "parantez", "parametre"]],
  [")", ["operator", "parantez"]],
  ["\nFROM satis;", []],
];

export function ExpressionMap() {
  const [kind, setKind] = useState<Kind>("pencere");
  const k = KINDS.find((x) => x.id === kind)!;
  return (
    <Frame label="Bir sorguda kaç çeşit ifade var?" hint="bir türe tıkla, sorguda yerini gör">
      <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_220px]">
        <pre className="rounded border border-rule bg-ground p-4 font-mono text-[13px] leading-relaxed break-words whitespace-pre-wrap">
          {MAP_QUERY.map(([text, kinds], i) => {
            const on = kinds.includes(kind);
            return (
              <span
                key={i}
                className={
                  on
                    ? "rounded-[3px] bg-signal/20 text-pale shadow-[0_0_0_1px_color-mix(in_srgb,var(--signal)_40%,transparent)]"
                    : kinds.length
                      ? "text-muted"
                      : "text-tk-comment"
                }
              >
                {text}
              </span>
            );
          })}
        </pre>
        <div className="flex flex-col gap-1">
          {KINDS.map((x) => (
            <button
              key={x.id}
              onClick={() => setKind(x.id)}
              className={`flex items-baseline justify-between gap-2 rounded border px-2.5 py-1 text-left text-[12.5px] ${
                x.id === kind ? "border-signal bg-tint text-pale" : "border-transparent text-muted hover:text-pale"
              }`}
            >
              <span>{x.t}</span>
              <span className="font-mono text-[10px] text-muted">{x.doc}</span>
            </button>
          ))}
        </div>
      </div>
      <p className="mt-3 text-[13.5px] text-muted">
        <span className="text-pale">{k.t}:</span> {k.d}. Dikkat et: ifadeler iç içe geçer. Bir kolon referansı bir
        fonksiyonun, o fonksiyon da bir operatörün içinde olabilir.
      </p>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 2. Aggregate funnel                                                 */
/* ------------------------------------------------------------------ */

const AGG = visuals.aggregate as {
  values: (number | null)[];
  funcs: string[];
  filters: string[];
  results: Record<string, { sql: string; value: string | null }>;
};

const FUNC_LABEL: Record<string, string> = {
  "count(*)": "count(*)",
  "count(f1)": "count(f1)",
  "count(DISTINCT f1)": "count(DISTINCT f1)",
  "sum(f1)": "sum",
  "avg(f1)": "avg",
  "min(f1)": "min",
  "max(f1)": "max",
  "array_agg(f1 ORDER BY id)": "array_agg",
  "string_agg(f1::text, ',' ORDER BY id)": "string_agg",
};

type Fate = "fed" | "filter" | "null" | "dup";

function fates(func: string, filter: string): Fate[] {
  const seen = new Set<number>();
  return AGG.values.map((v) => {
    const passes =
      !filter ||
      (filter === "f1 IS NULL" ? v === null : v !== null && (filter === "f1 > 2" ? v > 2 : v !== 3));
    if (!passes) return "filter";
    const keepsNull = func === "count(*)" || func.startsWith("array_agg");
    if (v === null && !keepsNull) return "null";
    if (func.includes("DISTINCT")) {
      if (seen.has(v as number)) return "dup";
      seen.add(v as number);
    }
    return "fed";
  });
}

const FATE_TEXT: Record<Fate, string> = {
  fed: "girdi",
  filter: "FILTER eledi",
  null: "NULL atlandı",
  dup: "tekrar, atlandı",
};

export function AggregateFunnel() {
  const [func, setFunc] = useState("count(f1)");
  const [filter, setFilter] = useState("");
  const result = AGG.results[`${func}|${filter}`];
  const f = fates(func, filter);
  return (
    <Frame label="Toplama fonksiyonu: çok satır girer, tek değer çıkar" hint="fonksiyonu ve filtreyi değiştir">
      <Chips label="Fonksiyon" items={AGG.funcs.map((x) => ({ id: x, label: FUNC_LABEL[x] }))} value={func} onChange={setFunc} />
      <Chips
        label="FILTER"
        items={AGG.filters.map((x) => ({ id: x, label: x ? `WHERE ${x}` : "yok" }))}
        value={filter}
        onChange={setFilter}
      />
      <div className="mt-4 grid items-center gap-5 md:grid-cols-[1fr_auto_220px]">
        <div className="grid grid-cols-3 gap-2 sm:grid-cols-6">
          {AGG.values.map((v, i) => (
            <div
              key={i}
              className={`rounded-md border p-2 text-center transition-all ${
                f[i] === "fed" ? "border-signal bg-tint" : "border-rule bg-ground opacity-45"
              }`}
            >
              <div className="font-mono text-[10px] text-muted">satır {i + 1}</div>
              <div className={`font-mono text-xl ${v === null ? "text-muted italic" : "text-tk-number"} ${f[i] !== "fed" ? "line-through" : ""}`}>
                {v === null ? "NULL" : v}
              </div>
              <div className={`mt-1 font-mono text-[9.5px] leading-tight ${f[i] === "fed" ? "text-signal" : "text-muted"}`}>
                {FATE_TEXT[f[i]]}
              </div>
            </div>
          ))}
        </div>
        <div className="hidden text-center font-mono text-signal md:block">
          <div className="text-[10px] tracking-[0.16em] uppercase">{FUNC_LABEL[func]}</div>
          <div className="text-3xl leading-none">⟶</div>
        </div>
        <div className="rounded-md border border-signal/60 bg-tint p-4">
          <div className="font-mono text-[10px] tracking-[0.16em] text-muted uppercase">Tek sonuç</div>
          <div className="mt-1 font-mono text-2xl break-all text-pale">
            {result.value === null ? <span className="text-muted italic">NULL</span> : result.value}
          </div>
        </div>
      </div>
      <SqlCode sql={result.sql} className="mt-4 rounded border border-rule bg-ground px-3 py-2" />
      <p className="mt-2 text-[13px] text-muted">
        Sonuç gerçek PostgreSQL 19 sunucusundan. {f.filter((x) => x === "fed").length} satır fonksiyona ulaştı.
      </p>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 3. GROUP BY versus window function                                  */
/* ------------------------------------------------------------------ */

export function GroupVsWindow() {
  const grouped = exampleRows("4.2/toplama-grup");
  const windowed = exampleRows("4.2/pencere-vs-grup");
  const shade: Record<string, string> = {
    Beşiktaş: "border-l-signal",
    Kadıköy: "border-l-signal",
    Çankaya: "border-l-tk-string",
  };
  return (
    <Frame label="GROUP BY satırları birleştirir, pencere fonksiyonu birleştirmez" hint="aynı veri, iki sorgu">
      <div className="grid gap-5 md:grid-cols-2">
        <div>
          <div className="mb-2 font-mono text-[11px] text-muted">
            <span className="text-pale">sum(tutar) … GROUP BY sube</span> → 8 satır 3&apos;e indi
          </div>
          <div className="space-y-1.5">
            {grouped.rows.map((r) => (
              <div key={r[0]} className={`flex justify-between rounded border border-rule border-l-4 bg-ground px-3 py-2.5 font-mono text-[13px] ${shade[r[0]!]}`}>
                <span className="text-pale">{r[0]}</span>
                <span className="text-muted">{r[1]} satış</span>
                <span className="text-tk-number">{r[2]}</span>
              </div>
            ))}
          </div>
        </div>
        <div>
          <div className="mb-2 font-mono text-[11px] text-muted">
            <span className="text-pale">sum(tutar) OVER (PARTITION BY sube)</span> → 8 satır 8 kaldı
          </div>
          <div className="space-y-1">
            {windowed.rows.map((r) => (
              <div key={r[0]} className={`grid grid-cols-[2rem_1fr_auto_auto] gap-3 rounded border border-rule border-l-4 bg-ground px-3 py-1 font-mono text-[12px] ${shade[r[1]!]}`}>
                <span className="text-muted">#{r[0]}</span>
                <span className="text-pale">{r[1]}</span>
                <span className="text-muted">{r[2] ?? "NULL"}</span>
                <span className="text-tk-number">{r[3]}</span>
              </div>
            ))}
          </div>
        </div>
      </div>
      <p className="mt-4 text-[13.5px] text-muted">
        Solda her şube tek satıra çöktü; tek tek satışları artık göremezsin. Sağda her satış yerinde duruyor ve yanına kendi
        şubesinin toplamı eklendi. Bu yüzden sağda &quot;bu satış, şube cirosunun yüzde kaçı?&quot; diye sorabilirsin.
      </p>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 4. Window frame explorer                                            */
/* ------------------------------------------------------------------ */

const WIN = visuals.window as {
  rows: { id: number; gun: number; tutar: number }[];
  modes: string[];
  bounds: string[];
  excludes: string[];
  frames: Record<string, { sql: string; error?: string; rows?: Record<string, { ids: number[]; toplam: string | null }> }>;
};

const BOUND_LABEL: Record<string, string> = {
  "UNBOUNDED PRECEDING": "en baştan",
  "1 PRECEDING": "1 önce",
  "CURRENT ROW": "bu satır",
  "1 FOLLOWING": "1 sonra",
  "UNBOUNDED FOLLOWING": "en sona",
};
const ERROR_TR: Record<string, string> = {
  "frame end cannot be UNBOUNDED PRECEDING": "Çerçeve 'en baştan' ile bitemez.",
  "frame start cannot be UNBOUNDED FOLLOWING": "Çerçeve 'en sona' ile başlayamaz.",
  "frame starting from current row cannot have preceding rows": "Bu satırdan başlayan çerçeve geriye uzanamaz.",
  "frame starting from following row cannot have preceding rows": "Sonraki satırdan başlayan çerçeve geriye uzanamaz.",
};

export function WindowFrame() {
  const [useDefault, setUseDefault] = useState(false);
  const [mode, setMode] = useState("ROWS");
  const [start, setStart] = useState("1 PRECEDING");
  const [end, setEnd] = useState("CURRENT ROW");
  const [excl, setExcl] = useState("");
  const [current, setCurrent] = useState(3);

  const key = useDefault ? "default" : `${mode}|${start}|${end}|${excl}`;
  const frame = WIN.frames[key];
  const cur = frame.rows?.[current];
  const peersOf = (id: number) => WIN.rows.filter((r) => r.gun === WIN.rows.find((x) => x.id === id)!.gun).map((r) => r.id);
  const peers = peersOf(current);

  return (
    <Frame label="Pencere çerçevesi: hesaba hangi satırlar giriyor?" hint="bir satıra tıkla, ayarları değiştir">
      <div className="mb-3 flex flex-wrap gap-2">
        <button
          onClick={() => setUseDefault(true)}
          className={`rounded border px-2.5 py-1 font-mono text-[12px] ${useDefault ? "border-rose text-pale" : "border-rule text-muted hover:text-pale"}`}
        >
          Varsayılan çerçeve
        </button>
        <button
          onClick={() => setUseDefault(false)}
          className={`rounded border px-2.5 py-1 font-mono text-[12px] ${!useDefault ? "border-rose text-pale" : "border-rule text-muted hover:text-pale"}`}
        >
          Kendim seçeyim
        </button>
      </div>
      {!useDefault && (
        <>
          <Chips label="Mod" items={WIN.modes.map((m) => ({ id: m, label: m }))} value={mode} onChange={setMode} />
          <Chips label="Başlangıç" items={WIN.bounds.map((b) => ({ id: b, label: BOUND_LABEL[b] }))} value={start} onChange={setStart} />
          <Chips label="Bitiş" items={WIN.bounds.map((b) => ({ id: b, label: BOUND_LABEL[b] }))} value={end} onChange={setEnd} />
          <Chips
            label="Hariç tut"
            items={WIN.excludes.map((x) => ({ id: x, label: x ? x.replace("EXCLUDE ", "") : "hiçbiri" }))}
            value={excl}
            onChange={setExcl}
          />
        </>
      )}

      <div className="mt-4 grid gap-5 md:grid-cols-[minmax(0,1fr)_240px]">
        <div className="space-y-1">
          <div className="grid grid-cols-[3rem_3rem_1fr] px-3 font-mono text-[10px] tracking-[0.14em] text-muted uppercase">
            <span>ID</span>
            <span>gun</span>
            <span>tutar</span>
          </div>
          {WIN.rows.map((r, i) => {
            const inFrame = cur?.ids.includes(r.id);
            const isCur = r.id === current;
            const newGroup = i > 0 && WIN.rows[i - 1].gun !== r.gun;
            return (
              <button
                key={r.id}
                onClick={() => setCurrent(r.id)}
                className={`grid w-full grid-cols-[3rem_3rem_1fr] items-center rounded border px-3 py-1.5 text-left font-mono text-[13px] transition-all ${
                  newGroup ? "mt-2" : ""
                } ${
                  isCur
                    ? "border-rose bg-rose/10"
                    : inFrame
                      ? "border-signal bg-tint"
                      : peers.includes(r.id)
                        ? "border-dashed border-muted/60 bg-ground"
                        : "border-rule bg-ground opacity-60"
                }`}
              >
                <span className="text-muted">{r.id}</span>
                <span className="text-tk-number">{r.gun}</span>
                <span className="flex items-center gap-2">
                  <span
                    className="inline-block h-2 rounded-sm bg-signal/70"
                    style={{ width: `${r.tutar * 1.4}px`, opacity: inFrame ? 1 : 0.25 }}
                  />
                  <span className={inFrame ? "text-pale" : "text-muted"}>{r.tutar}</span>
                  {isCur && <span className="ml-auto text-[10px] tracking-[0.14em] text-rose uppercase">şu anki satır</span>}
                </span>
              </button>
            );
          })}
          <p className="pt-2 font-mono text-[11px] text-muted">
            Aynı <span className="text-tk-number">gun</span> değerine sahip satırlar birbirinin <span className="text-pale">akranı</span>{" "}
            (peer); aralarında boşluk bıraktık. Kesik çerçeveli satırlar şu anki satırın akranları.
          </p>
        </div>
        <div className="space-y-3">
          {frame.error ? (
            <div className="rounded-md border border-danger/60 bg-danger/10 p-4">
              <div className="font-mono text-[10px] tracking-[0.16em] text-danger uppercase">PostgreSQL reddetti</div>
              <div className="mt-2 font-mono text-[12.5px] text-danger">ERROR: {frame.error}</div>
              <div className="mt-2 text-[13px] text-pale">{ERROR_TR[frame.error] ?? ""}</div>
            </div>
          ) : (
            <div className="rounded-md border border-signal/60 bg-tint p-4">
              <div className="font-mono text-[10px] tracking-[0.16em] text-muted uppercase">Satır {current} için sum(tutar)</div>
              <div className="mt-1 font-mono text-3xl text-pale">
                {cur?.toplam ?? <span className="text-muted italic">NULL</span>}
              </div>
              <div className="mt-2 font-mono text-[11.5px] text-muted">
                çerçeve: {cur && cur.ids.length ? `{${cur.ids.join(", ")}}` : "boş"}
              </div>
            </div>
          )}
          <SqlCode
            sql={`sum(tutar) OVER (\n  ${frame.sql.replace(" ROWS", "\n  ROWS").replace(" RANGE", "\n  RANGE").replace(" GROUPS", "\n  GROUPS").replace(" EXCLUDE", "\n  EXCLUDE")}\n)`}
            className="rounded border border-rule bg-ground px-3 py-2 text-[12px]"
          />
        </div>
      </div>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 5. Array subscripts and slices                                      */
/* ------------------------------------------------------------------ */

const SUB = visuals.subscript as { values: number[]; results: Record<string, { sql: string; value: string | null }> };
const IDX = ["", "0", "1", "2", "3", "4", "5", "6"];

export function ArraySlicer() {
  const [mode, setMode] = useState<"tek" | "dilim">("dilim");
  const [one, setOne] = useState("2");
  const [lo, setLo] = useState("2");
  const [hi, setHi] = useState("4");
  const key = mode === "tek" ? `[${one}]` : `[${lo}:${hi}]`;
  const r = SUB.results[key];
  const picked = (i: number) => {
    if (mode === "tek") return String(i) === one;
    const l = lo === "" ? 1 : Number(lo);
    const h = hi === "" ? SUB.values.length : Number(hi);
    return i >= l && i <= h;
  };
  return (
    <Frame label="Dizi indisi ve dilimi" hint="indisler 1'den başlar">
      <Chips
        items={[
          { id: "tek", label: "tek eleman  dizi[i]" },
          { id: "dilim", label: "dilim  dizi[a:b]" },
        ]}
        value={mode}
        onChange={(v) => setMode(v as "tek" | "dilim")}
      />
      {mode === "tek" ? (
        <Chips label="i" items={IDX.filter(Boolean).map((x) => ({ id: x, label: x }))} value={one} onChange={setOne} />
      ) : (
        <>
          <Chips label="a (alt)" items={IDX.map((x) => ({ id: x, label: x || "boş" }))} value={lo} onChange={setLo} />
          <Chips label="b (üst)" items={IDX.map((x) => ({ id: x, label: x || "boş" }))} value={hi} onChange={setHi} />
        </>
      )}
      <div className="mt-4 flex flex-wrap items-end gap-1.5">
        {[0, 1, 2, 3, 4, 5, 6].map((i) => {
          const exists = i >= 1 && i <= SUB.values.length;
          const on = picked(i);
          return (
            <div key={i} className="flex flex-col items-center gap-1">
              <div
                className={`flex h-14 w-14 items-center justify-center rounded border font-mono text-lg ${
                  !exists
                    ? `border-dashed ${on ? "border-danger/70 text-danger" : "border-rule text-rule"}`
                    : on
                      ? "border-signal bg-tint text-pale"
                      : "border-rule bg-ground text-muted"
                }`}
              >
                {exists ? SUB.values[i - 1] : "–"}
              </div>
              <div className={`font-mono text-[11px] ${on ? "text-signal" : "text-muted"}`}>[{i}]</div>
            </div>
          );
        })}
      </div>
      <div className="mt-4 grid gap-3 md:grid-cols-[1fr_auto] md:items-center">
        <SqlCode sql={r.sql} className="rounded border border-rule bg-ground px-3 py-2" />
        <div className="rounded border border-signal/60 bg-tint px-4 py-2 font-mono text-lg text-pale">
          {r.value === null ? <span className="text-muted italic">NULL</span> : r.value}
        </div>
      </div>
      <p className="mt-2 text-[13px] text-muted">
        Kesik kutular dizide olmayan konumlar. Dışarıdaki tek bir indis hata vermez, NULL döner. Dilimde dizinin dışına taşan
        kısım sessizce kırpılır.
      </p>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 6. Scalar subquery: must be one row, one column                     */
/* ------------------------------------------------------------------ */

export function SubqueryShapes() {
  const cases = [
    { t: "1 satır · 1 kolon", rows: 1, cols: 1, ok: true, out: "o değer", d: "Skaler alt sorgu tam olarak bu." },
    { t: "0 satır", rows: 0, cols: 1, ok: true, out: "NULL", d: "Hata değil: sonuç NULL olur." },
    { t: "2+ satır", rows: 2, cols: 1, ok: false, out: "ERROR", d: "more than one row returned…" },
    { t: "2+ kolon", rows: 1, cols: 2, ok: false, out: "ERROR", d: "subquery must return only one column" },
  ];
  return (
    <Frame label="Skaler alt sorgunun şekli" hint="bir hücre bekleniyor">
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {cases.map((c) => (
          <div key={c.t} className={`rounded-md border p-4 ${c.ok ? "border-rule bg-ground" : "border-danger/50 bg-danger/5"}`}>
            <div className="font-serif text-[17px] text-pale">{c.t}</div>
            <div className="my-4 flex h-16 items-center justify-center">
              {c.rows === 0 ? (
                <div className="h-8 w-12 rounded-sm border border-dashed border-muted/60" />
              ) : (
                <div className="grid gap-1" style={{ gridTemplateColumns: `repeat(${c.cols}, 2.5rem)` }}>
                  {Array.from({ length: c.rows * c.cols }).map((_, i) => (
                    <div
                      key={i}
                      className={`h-6 rounded-sm border ${c.ok ? "border-signal bg-signal/30" : "border-danger/70 bg-danger/20"}`}
                    />
                  ))}
                </div>
              )}
            </div>
            <div className={`font-mono text-[13px] ${c.ok ? "text-tk-string" : "text-danger"}`}>→ {c.out}</div>
            <div className="mt-1 text-[12.5px] text-muted">{c.d}</div>
          </div>
        ))}
      </div>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 7. Turkish sorting, C versus tr-TR                                  */
/* ------------------------------------------------------------------ */

export function CollationCompare() {
  const r = exampleRows("4.2/collate-siralama").rows[0];
  const c = parsePgArray(r[0]) as string[];
  const tr = parsePgArray(r[1]) as string[];
  const [hover, setHover] = useState<string | null>(null);
  const turkish = (w: string) => /[çğıöşüİ]/i.test(w);
  const col = (title: string, sub: string, list: string[]) => (
    <div>
      <div className="mb-2 font-mono text-[12px] text-pale">{title}</div>
      <div className="mb-3 font-mono text-[10.5px] text-muted">{sub}</div>
      <ol className="space-y-1">
        {list.map((w, i) => (
          <li
            key={w}
            onMouseEnter={() => setHover(w)}
            onMouseLeave={() => setHover(null)}
            className={`flex items-center gap-3 rounded border px-3 py-1 font-mono text-[13.5px] ${
              hover === w ? "border-rose bg-rose/10 text-pale" : "border-rule bg-ground"
            }`}
          >
            <span className="w-5 text-right text-[11px] text-muted">{i + 1}</span>
            <span className={turkish(w) ? "text-tk-qident" : "text-pale"}>{w}</span>
          </li>
        ))}
      </ol>
    </div>
  );
  return (
    <Frame label="Aynı 12 kelime, iki sıralama kuralı" hint="bir kelimenin üzerine gel">
      <div className="grid gap-6 sm:grid-cols-2">
        {col('COLLATE "C"', "bayt değerine göre", c)}
        {col('COLLATE "tr-TR-x-icu"', "Türk alfabesine göre", tr)}
      </div>
      <p className="mt-4 text-[13.5px] text-muted">
        <span className="text-tk-qident">Sarı</span> kelimeler Türkçe harf içeriyor. &quot;C&quot; kuralı harflere değil, UTF-8
        baytlarına bakar; Türkçe harflerin baytları İngilizce harflerden büyük olduğu için hepsi sona düşer.
      </p>
    </Frame>
  );
}

/* ------------------------------------------------------------------ */
/* 8. Planning time versus run time                                    */
/* ------------------------------------------------------------------ */

export function PlanVsRun() {
  return (
    <Frame label="1/0 neden CASE'e rağmen patlıyor?" hint="iki aşama">
      <div className="grid gap-3 md:grid-cols-[1fr_auto_1fr] md:items-stretch">
        <div className="rounded-md border border-danger/60 bg-danger/5 p-4">
          <div className="font-mono text-[10px] tracking-[0.16em] text-danger uppercase">1 · Planlama</div>
          <div className="mt-2 font-serif text-lg text-pale">Planner sorguya bakar</div>
          <p className="mt-2 text-[13px] text-muted">
            İçinde değişken olmayan <code className="font-mono text-tk-number">1/0</code> parçasını &quot;nasılsa hep aynı sonucu
            verir&quot; diye <span className="text-pale">önceden hesaplamaya</span> çalışır. Hiçbir satır okunmadan hata çıkar.
          </p>
          <div className="mt-3 font-mono text-[12.5px] text-danger">ERROR: division by zero</div>
        </div>
        <div className="hidden items-center font-mono text-2xl text-muted md:flex">→</div>
        <div className="rounded-md border border-rule bg-ground p-4 opacity-60">
          <div className="font-mono text-[10px] tracking-[0.16em] text-muted uppercase">2 · Çalıştırma</div>
          <div className="mt-2 font-serif text-lg text-pale">Executor satırları okur</div>
          <p className="mt-2 text-[13px] text-muted">
            CASE burada çalışırdı ve <code className="font-mono">id &gt; 0</code> her satırda doğru olduğu için ELSE kısmına
            hiç girilmezdi. Ama sıra buraya hiç gelmedi.
          </p>
        </div>
      </div>
    </Frame>
  );
}
