// Runs every state of the interactive 4.2 visuals on a real PostgreSQL 19
// server and saves the answers to generated/visuals.json. The visuals then
// show what the server said, not what JavaScript guessed.
//
// It also checks the few things the visuals compute themselves (which rows
// reach an aggregate) against the server, and fails if they disagree.
//
// Usage: npm run visuals   (needs the container from npm run examples)

import pg from "pg";
import { writeFileSync, mkdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

const ROOT = new URL("..", import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, "$1");
const conn = { host: "127.0.0.1", port: 55419, user: "postgres" };

const admin = new pg.Client({ ...conn, database: "postgres" });
await admin.connect();
await admin.query("DROP DATABASE IF EXISTS visual_data WITH (FORCE)");
await admin.query("CREATE DATABASE visual_data TEMPLATE template0 ENCODING 'UTF8' LOCALE 'C.UTF-8'");
const version = (await admin.query("SHOW server_version")).rows[0].server_version;
await admin.end();

const db = new pg.Client({ ...conn, database: "visual_data" });
await db.connect();
const raw = { getTypeParser: () => (v) => v };
const q = (text) => db.query({ text, types: raw });
const problems = [];

/* ---------------- Window frames ---------------- */

const WINDOW_ROWS = [
  [1, 1, 10], [2, 2, 20], [3, 2, 30], [4, 3, 40], [5, 5, 50], [6, 5, 60], [7, 6, 70],
];
await q("CREATE TABLE gunluk (id int, gun int, tutar int)");
await q(`INSERT INTO gunluk VALUES ${WINDOW_ROWS.map((r) => `(${r.join(",")})`).join(",")}`);

const MODES = ["ROWS", "RANGE", "GROUPS"];
const BOUNDS = ["UNBOUNDED PRECEDING", "1 PRECEDING", "CURRENT ROW", "1 FOLLOWING", "UNBOUNDED FOLLOWING"];
const EXCLUDES = ["", "EXCLUDE CURRENT ROW", "EXCLUDE GROUP", "EXCLUDE TIES"];

const frames = {};
async function runFrame(key, frameSql) {
  try {
    const r = await q(
      `SELECT id, array_agg(id) OVER w AS ids, sum(tutar) OVER w AS toplam
       FROM gunluk WINDOW w AS (ORDER BY gun ${frameSql}) ORDER BY gun, id`,
    );
    const byRow = {};
    for (const row of r.rows) {
      const ids = row.ids ? row.ids.replace(/[{}]/g, "").split(",").filter(Boolean).map(Number).sort((a, b) => a - b) : [];
      byRow[row.id] = { ids, toplam: row.toplam };
    }
    frames[key] = { sql: `ORDER BY gun ${frameSql}`.trim(), rows: byRow };
  } catch (e) {
    frames[key] = { sql: `ORDER BY gun ${frameSql}`.trim(), error: e.message };
  }
}

await runFrame("default", "");
for (const m of MODES)
  for (const s of BOUNDS)
    for (const e of BOUNDS)
      for (const x of EXCLUDES) await runFrame(`${m}|${s}|${e}|${x}`, `${m} BETWEEN ${s} AND ${e} ${x}`.trim());

// In ROWS mode a frame without exclusions must be one unbroken run of rows in the
// displayed order (gun, id). If the server ordered peers differently, the picture
// would be misleading, so stop.
const order = WINDOW_ROWS.map((r) => r[0]);
for (const [key, f] of Object.entries(frames)) {
  if (!key.startsWith("ROWS|") || !key.endsWith("|") || f.error) continue;
  for (const [id, { ids }] of Object.entries(f.rows)) {
    if (!ids.length) continue;
    const pos = ids.map((i) => order.indexOf(i)).sort((a, b) => a - b);
    if (pos[pos.length - 1] - pos[0] + 1 !== pos.length) problems.push(`frame ${key} row ${id}: not contiguous`);
  }
}

/* ---------------- Aggregate funnel ---------------- */

const AGG_VALUES = [1, 3, 4, 3, 2, null];
await q("CREATE TABLE vals (id int, f1 int)");
await q(`INSERT INTO vals VALUES ${AGG_VALUES.map((v, i) => `(${i + 1}, ${v ?? "NULL"})`).join(",")}`);

const FUNCS = [
  "count(*)", "count(f1)", "count(DISTINCT f1)", "sum(f1)", "avg(f1)", "min(f1)", "max(f1)",
  "array_agg(f1 ORDER BY id)", "string_agg(f1::text, ',' ORDER BY id)",
];
const FILTERS = ["", "f1 > 2", "f1 <> 3", "f1 IS NULL"];
const aggregates = {};
for (const f of FUNCS)
  for (const w of FILTERS) {
    const expr = `${f}${w ? ` FILTER (WHERE ${w})` : ""}`;
    const r = await q(`SELECT ${expr} AS v FROM vals`);
    aggregates[`${f}|${w}`] = { sql: `SELECT ${expr} FROM vals;`, value: r.rows[0].v };
  }

// Which rows reach the function: the visual works this out itself; check it here.
function fed(func, filter) {
  const pass = (v) => {
    if (!filter) return true;
    if (filter === "f1 IS NULL") return v === null;
    if (v === null) return false; // NULL > 2 and NULL <> 3 are NULL, not true
    return filter === "f1 > 2" ? v > 2 : v !== 3;
  };
  let rows = AGG_VALUES.map((v, i) => ({ id: i + 1, v })).filter((r) => pass(r.v));
  const keepsNull = func === "count(*)" || func.startsWith("array_agg");
  if (!keepsNull) rows = rows.filter((r) => r.v !== null);
  if (func.includes("DISTINCT")) rows = rows.filter((r, i, a) => a.findIndex((x) => x.v === r.v) === i);
  return rows;
}
for (const f of FUNCS)
  for (const w of FILTERS) {
    const rows = fed(f, w);
    const vals = rows.map((r) => r.v);
    const nums = vals.filter((v) => v !== null);
    const expect = {
      "count(*)": String(rows.length),
      "count(f1)": String(rows.length),
      "count(DISTINCT f1)": String(rows.length),
      "sum(f1)": nums.length ? String(nums.reduce((a, b) => a + b, 0)) : null,
      "min(f1)": nums.length ? String(Math.min(...nums)) : null,
      "max(f1)": nums.length ? String(Math.max(...nums)) : null,
      "array_agg(f1 ORDER BY id)": rows.length ? `{${vals.map((v) => (v === null ? "NULL" : v)).join(",")}}` : null,
      "string_agg(f1::text, ',' ORDER BY id)": nums.length ? nums.join(",") : null,
    }[f];
    if (f in { "avg(f1)": 1 }) continue;
    const got = aggregates[`${f}|${w}`].value;
    if (expect !== got) problems.push(`aggregate ${f} FILTER ${w || "-"}: visual expects ${expect}, server says ${got}`);
  }

/* ---------------- Array subscripts ---------------- */

const ARRAY_VALUES = [10, 20, 30, 40, 50];
const arr = `(ARRAY[${ARRAY_VALUES.join(",")}])`;
const subscripts = {};
const BOUNDS_IDX = ["", "0", "1", "2", "3", "4", "5", "6"];
for (const i of BOUNDS_IDX.filter(Boolean)) {
  const r = await q(`SELECT ${arr}[${i}] AS v`);
  subscripts[`[${i}]`] = { sql: `SELECT ${arr}[${i}];`, value: r.rows[0].v };
}
for (const lo of BOUNDS_IDX)
  for (const hi of BOUNDS_IDX) {
    const r = await q(`SELECT ${arr}[${lo}:${hi}] AS v`);
    subscripts[`[${lo}:${hi}]`] = { sql: `SELECT ${arr}[${lo}:${hi}];`, value: r.rows[0].v };
  }

/* ---------------- Call notations (4.3) ---------------- */

// Use the very same function the 4.3 page defines: run that page's kurulum block.
const setup43 = /-- @example kurulum\r?\n([\s\S]*?)\r?\n-- @example /.exec(
  readFileSync(join(ROOT, "examples", "4.3.sql"), "utf8"),
)[1];
await q(setup43);

// etiket(kitap, fiyat, indirim DEFAULT 0, para DEFAULT 'TL', buyuk DEFAULT false)
const REQUIRED = [["kitap", "'Dune'"], ["fiyat", "250"]];
const OPTIONAL = [
  ["indirim", "10", "0"],
  ["para", "'EUR'", "'TL'"],
  ["buyuk", "true", "false"],
];
const NOTATIONS = ["positional", "named", "mixed"];
const calls = {};
for (let mask = 0; mask < 8; mask++) {
  const given = OPTIONAL.map((_, i) => !!(mask & (1 << i)));
  const key = given.map((g) => (g ? 1 : 0)).join("");
  calls[key] = {};
  for (const notation of NOTATIONS) {
    // parts: what is written in the call, in order.
    // role: "pos" = by position, "forced" = a default you must type anyway, "named" = name => value
    const parts = [];
    if (notation === "named") for (const [p, v] of REQUIRED) parts.push({ param: p, text: `${p} => ${v}`, role: "named" });
    else for (const [p, v] of REQUIRED) parts.push({ param: p, text: v, role: "pos" });
    if (notation === "positional") {
      const last = given.lastIndexOf(true);
      for (let i = 0; i <= last; i++) {
        const [p, v, d] = OPTIONAL[i];
        parts.push(given[i] ? { param: p, text: v, role: "pos" } : { param: p, text: d, role: "forced" });
      }
    } else {
      OPTIONAL.forEach(([p, v], i) => given[i] && parts.push({ param: p, text: `${p} => ${v}`, role: "named" }));
    }
    const sql = `SELECT etiket(${parts.map((x) => x.text).join(", ")});`;
    const r = await q(sql.replace(/;$/, " AS v"));
    calls[key][notation] = { sql, parts, value: r.rows[0].v };
  }
  const values = new Set(NOTATIONS.map((n) => calls[key][n].value));
  if (values.size !== 1) problems.push(`call notations ${key}: results differ: ${[...values].join(" / ")}`);
}

/* ---------------- Type gate (5.1) ---------------- */

// Text typed into a form or a CSV file, offered to columns of different types.
const GATE_TYPES = ["integer", "numeric", "text", "date"];
const GATE_VALUES = ["42", "3.7", " 7 ", "1e3", "kırk iki", "2026-12-06", "06.12.2026", ""];
const gate = {};
const dateStyle = (await q("SHOW DateStyle")).rows[0].DateStyle;
for (const v of GATE_VALUES)
  for (const t of GATE_TYPES) {
    const lit = `'${v.replace(/'/g, "''")}'`;
    const sql = `SELECT ${lit}::${t};`;
    try {
      const r = await q(`SELECT ${lit}::${t} AS v`);
      gate[`${v}|${t}`] = { sql, value: r.rows[0].v };
    } catch (e) {
      gate[`${v}|${t}`] = { sql, error: e.message };
    }
  }

/* ---------------- Physical row order (5.1) ---------------- */

// What "SELECT * FROM raf" returns (no ORDER BY) after each step, with each
// row's physical address (ctid = page, slot).
await q("CREATE TABLE heap_raf (id integer, kitap text)");
const HEAP_STEPS = [
  { sql: "INSERT INTO heap_raf VALUES (1, 'Dune'), (2, 'Sefiller'), (3, 'Simyacı');" },
  { sql: "UPDATE heap_raf SET kitap = 'Dune (2. baskı)' WHERE id = 1;" },
  { sql: "DELETE FROM heap_raf WHERE id = 2;" },
  { sql: "INSERT INTO heap_raf VALUES (4, 'Vakıf');" },
  { sql: "VACUUM heap_raf;" },
  { sql: "INSERT INTO heap_raf VALUES (5, 'Hobbit');" },
];
const heap = [];
for (const step of HEAP_STEPS) {
  await q(step.sql);
  const r = await q("SELECT ctid::text AS ctid, id, kitap FROM heap_raf");
  // Shown on the page as "raf"; the visual database already has a raf table from 4.3.
  step.sql = step.sql.replace("heap_raf", "raf");
  heap.push({ sql: step.sql, rows: r.rows });
}

// The notes under the visual describe these exact placements. If the server
// ever places rows differently, the notes would be wrong, so stop.
const slot = (s, id) => heap[s].rows.find((r) => r.id === String(id))?.ctid;
const heapExpect = [
  [0, 1, "(0,1)"], [0, 2, "(0,2)"], [0, 3, "(0,3)"],
  [1, 1, "(0,4)"],
  [3, 4, "(0,5)"],
  [5, 5, "(0,2)"],
];
for (const [s, id, ctid] of heapExpect)
  if (slot(s, id) !== ctid) problems.push(`heap step ${s + 1}: row ${id} at ${slot(s, id)}, notes say ${ctid}`);
if (heap[5].rows[0].id !== "5") problems.push("heap step 6: notes say the new row comes first in SELECT *");
if (JSON.stringify(heap[4].rows) !== JSON.stringify(heap[3].rows)) problems.push("heap step 5: notes say VACUUM changes nothing visible");

/* ---------------- INSERT builder (5.2) ---------------- */

// The 5.2 page's own siparis table: run that page's kurulum block, then empty it.
const setup52 = /-- @example kurulum\r?\n([\s\S]*?)\r?\n-- =/.exec(readFileSync(join(ROOT, "examples", "5.2.sql"), "utf8"))[1];
await q(setup52);
await q("TRUNCATE siparis");
const FILL_COLS = [
  { col: "adet", value: "3" },
  { col: "durum", value: "'kargoda'" },
  { col: "notlar", value: "'hediye paketi'" },
];
const FILL_CHOICES = ["omit", "default", "null", "value"];
const fill = {};
for (const a of FILL_CHOICES)
  for (const b of FILL_CHOICES)
    for (const c of FILL_CHOICES) {
      const picks = [a, b, c];
      const cols = ["kitap"];
      const vals = ["'Dune'"];
      picks.forEach((p, i) => {
        if (p === "omit") return;
        cols.push(FILL_COLS[i].col);
        vals.push(p === "default" ? "DEFAULT" : p === "null" ? "NULL" : FILL_COLS[i].value);
      });
      const sql = `INSERT INTO siparis (${cols.join(", ")})\nVALUES (${vals.join(", ")});`;
      await q("BEGIN");
      await q(sql);
      const r = await q("SELECT kitap, adet, durum, notlar FROM siparis");
      await q("ROLLBACK");
      fill[picks.join("|")] = { sql, row: r.rows[0] };
    }

/* ---------------- Identity matrix (5.3) ---------------- */

// Three ways to number rows, eight things you can do to the number column.
// Each cell starts from a fresh table holding one row (id 1, 'ilk').
const ID_KINDS = [
  { id: "serial", ddl: "id serial" },
  { id: "bydefault", ddl: "id integer GENERATED BY DEFAULT AS IDENTITY" },
  { id: "always", ddl: "id integer GENERATED ALWAYS AS IDENTITY" },
];
const ID_ACTIONS = [
  { id: "yok", sql: "INSERT INTO t (ad) VALUES ('yeni');" },
  { id: "default", sql: "INSERT INTO t (id, ad) VALUES (DEFAULT, 'yeni');" },
  { id: "elle", sql: "INSERT INTO t (id, ad) VALUES (10, 'yeni');" },
  { id: "system", sql: "INSERT INTO t (id, ad) OVERRIDING SYSTEM VALUE VALUES (10, 'yeni');" },
  { id: "user", sql: "INSERT INTO t (id, ad) OVERRIDING USER VALUE VALUES (10, 'yeni');" },
  { id: "null", sql: "INSERT INTO t (id, ad) VALUES (NULL, 'yeni');" },
  { id: "upd", sql: "UPDATE t SET id = 99 WHERE ad = 'ilk';" },
  { id: "upddef", sql: "UPDATE t SET id = DEFAULT WHERE ad = 'ilk';" },
];
const identity = {};
for (const k of ID_KINDS)
  for (const a of ID_ACTIONS) {
    await q("DROP TABLE IF EXISTS t");
    await q(`CREATE TABLE t (${k.ddl}, ad text)`);
    await q("INSERT INTO t (ad) VALUES ('ilk')");
    const cell = { sql: a.sql };
    try {
      await q(a.sql);
      const r = await q("SELECT id, ad FROM t ORDER BY id");
      cell.rows = r.rows;
    } catch (e) {
      cell.error = e.message;
      cell.detail = e.detail ?? null;
    }
    identity[`${k.id}|${a.id}`] = cell;
  }
await q("DROP TABLE IF EXISTS t");

/* ---------------- Foreign key deletes (5.5) ---------------- */

// The clinic tables from examples/5.5.sql: veteriner (pk-kurulum), then
// musteri, evcil, muayene (fk-kurulum). Each DELETE runs in its own
// transaction and is rolled back, so every choice starts from the same data.
const src55 = readFileSync(join(ROOT, "examples", "5.5.sql"), "utf8");
const block55 = (id) => new RegExp(`-- @example ${id}\\r?\\n([\\s\\S]*?)\\r?\\n\\r?\\n-- [@=]`).exec(src55)[1];
await q(block55("pk-kurulum"));
await q(block55("fk-kurulum"));
const FK_TABLES = [
  { table: "musteri", key: "musteri_id", cols: "musteri_id, ad" },
  { table: "evcil", key: "evcil_id", cols: "evcil_id, ad, musteri_id" },
  { table: "muayene", key: "muayene_id", cols: "muayene_id, evcil_id, vet_id" },
  { table: "veteriner", key: "vet_id", cols: "vet_id, ad" },
];
const FK_DELETES = [
  { id: "kerem", table: "musteri", where: "musteri_id = 2", label: "Kerem (müşteri)" },
  { id: "pamuk", table: "evcil", where: "evcil_id = 10", label: "Pamuk (evcil)" },
  { id: "murat", table: "veteriner", where: "vet_id = 2", label: "Dr. Murat (veteriner)" },
  { id: "m102", table: "muayene", where: "muayene_id = 102", label: "Muayene 102" },
];
const snapshot = async () => {
  const s = {};
  for (const t of FK_TABLES) s[t.table] = (await q(`SELECT ${t.cols} FROM ${t.table} ORDER BY ${t.key}`)).rows;
  return s;
};
const fkBefore = await snapshot();
const fkDeletes = {};
for (const d of FK_DELETES) {
  const sql = `DELETE FROM ${d.table} WHERE ${d.where};`;
  await q("BEGIN");
  try {
    await q(sql);
    fkDeletes[d.id] = { sql, after: await snapshot() };
  } catch (e) {
    fkDeletes[d.id] = { sql, error: e.message, detail: e.detail ?? null };
  }
  await q("ROLLBACK");
}
// The visual's notes describe these outcomes: rows left in each table, or an error.
const fkExpect = {
  kerem: "err",
  pamuk: "musteri:1,2 evcil:11,12 muayene:102,103 veteriner:1,2",
  murat: "musteri:1,2 evcil:10,11,12 muayene:100,101,102,103 veteriner:1",
  m102: "musteri:1,2 evcil:10,11,12 muayene:100,101,103 veteriner:1,2",
};
for (const [id, want] of Object.entries(fkExpect)) {
  const c = fkDeletes[id];
  const got = c.error
    ? "err"
    : FK_TABLES.map((t) => `${t.table}:${c.after[t.table].map((r) => r[t.key]).join(",")}`).join(" ");
  if (got !== want) problems.push(`fk ${id}: server ${got}, notes expect ${want}`);
}
// SET NULL: after deleting Dr. Murat, his two visits keep their rows with vet_id NULL.
const muratVisits = fkDeletes.murat.after?.muayene.filter((r) => r.vet_id === null).map((r) => r.muayene_id).join(",");
if (muratVisits !== "101,103") problems.push(`fk murat: visits with NULL vet ${muratVisits}, notes expect 101,103`);

/* ---------------- Hotel bookings (5.5) ---------------- */

await q(block55("otel-kurulum"));
const bookings = (await q("SELECT oda, misafir, lower(kalis)::text AS bas, upper(kalis)::text AS bit FROM rezervasyon ORDER BY oda, kalis")).rows;
const CANDIDATES = [
  { oda: 101, bas: "2026-07-08", bit: "2026-07-10", expect: "ok" },
  { oda: 101, bas: "2026-07-04", bit: "2026-07-06", expect: "err" },
  { oda: 101, bas: "2026-07-02", bit: "2026-07-03", expect: "err" },
  { oda: 102, bas: "2026-07-01", bit: "2026-07-03", expect: "ok" },
  { oda: 102, bas: "2026-07-05", bit: "2026-07-07", expect: "err" },
  { oda: 102, bas: "2026-06-29", bit: "2026-07-10", expect: "err" },
  { oda: 103, bas: "2026-07-02", bit: "2026-07-07", expect: "ok" },
];
const hotel = [];
for (const c of CANDIDATES) {
  const sql = `INSERT INTO rezervasyon VALUES\n  (${c.oda}, 'Yeni misafir', '[${c.bas},${c.bit})');`;
  await q("BEGIN");
  const cell = { oda: c.oda, bas: c.bas, bit: c.bit, sql };
  try {
    await q(sql);
    cell.ok = true;
  } catch (e) {
    cell.ok = false;
    cell.error = e.message;
    cell.detail = e.detail ?? null;
  }
  await q("ROLLBACK");
  if ((cell.ok ? "ok" : "err") !== c.expect) problems.push(`hotel ${c.oda} ${c.bas}: server ${cell.ok ? "ok" : "err"}, notes expect ${c.expect}`);
  hotel.push(cell);
}

/* ---------------- Row versions on a heap page (5.6) ---------------- */

// Hızlı Kargo's shipments. Each step runs as its own transaction; after each
// step pageinspect shows every row version on page 0, dead ones included.
await q("CREATE EXTENSION IF NOT EXISTS pageinspect");
await q("CREATE TABLE kargo (takip_no text, durum text)");
const VERSION_STEPS = [
  { sql: "INSERT INTO kargo VALUES\n  ('HK-1001', 'kabul'), ('HK-1002', 'kabul'), ('HK-1003', 'kabul');" },
  { sql: "UPDATE kargo SET durum = 'yolda'\nWHERE takip_no = 'HK-1002';" },
  { sql: "UPDATE kargo SET durum = 'teslim'\nWHERE takip_no = 'HK-1002';" },
  { sql: "DELETE FROM kargo\nWHERE takip_no = 'HK-1003';" },
  { sql: "BEGIN;\nDELETE FROM kargo WHERE takip_no = 'HK-1001';\nROLLBACK;" },
  { sql: "VACUUM FULL kargo;" },
];
const pageVersions = [];
for (const step of VERSION_STEPS) {
  await q(step.sql);
  const r = await q(`
    WITH canli AS (SELECT ctid FROM kargo)
    SELECT p.lp, p.t_xmin::text AS xmin, p.t_xmax::text AS xmax, p.t_ctid::text AS t_ctid,
           convert_from(substring(p.t_attrs[1] FROM 2), 'UTF8') AS takip_no,
           convert_from(substring(p.t_attrs[2] FROM 2), 'UTF8') AS durum,
           EXISTS (SELECT 1 FROM canli c WHERE c.ctid = ('(0,' || p.lp || ')')::tid) AS gorunur
    FROM heap_page_item_attrs(get_raw_page('kargo', 0), 'kargo'::regclass) p
    WHERE p.lp_flags = 1
    ORDER BY p.lp`);
  pageVersions.push({ sql: step.sql, rows: r.rows });
}
// Label transactions T1, T2, ... in the order they first appear, so the page
// does not show raw xids that change from run to run.
const xidLabel = new Map();
for (const s of pageVersions)
  for (const row of s.rows)
    for (const x of [row.xmin, row.xmax]) if (x !== "0" && !xidLabel.has(x)) xidLabel.set(x, `T${xidLabel.size + 1}`);
for (const s of pageVersions)
  for (const row of s.rows) {
    row.xmin = xidLabel.get(row.xmin) ?? row.xmin;
    row.xmax = row.xmax === "0" ? "0" : xidLabel.get(row.xmax);
  }
// The notes describe each step as: lp:takip_no:durum:visible, in page order.
const pvExpect = [
  "1:HK-1001:kabul:+ 2:HK-1002:kabul:+ 3:HK-1003:kabul:+",
  "1:HK-1001:kabul:+ 2:HK-1002:kabul:- 3:HK-1003:kabul:+ 4:HK-1002:yolda:+",
  "1:HK-1001:kabul:+ 2:HK-1002:kabul:- 3:HK-1003:kabul:+ 4:HK-1002:yolda:- 5:HK-1002:teslim:+",
  "1:HK-1001:kabul:+ 2:HK-1002:kabul:- 3:HK-1003:kabul:- 4:HK-1002:yolda:- 5:HK-1002:teslim:+",
  "1:HK-1001:kabul:+ 2:HK-1002:kabul:- 3:HK-1003:kabul:- 4:HK-1002:yolda:- 5:HK-1002:teslim:+",
  "1:HK-1001:kabul:+ 2:HK-1002:teslim:+",
];
pageVersions.forEach((s, i) => {
  const got = s.rows.map((r) => `${r.lp}:${r.takip_no}:${r.durum}:${r.gorunur === "t" ? "+" : "-"}`).join(" ");
  if (got !== pvExpect[i]) problems.push(`page versions step ${i + 1}: server ${got}, notes expect ${pvExpect[i]}`);
});
// Step 5: the rolled-back delete leaves a nonzero xmax on a visible row.
const rb = pageVersions[4].rows.find((r) => r.lp === "1");
if (rb.xmax === "0" || rb.gorunur !== "t") problems.push("page versions step 5: expected visible HK-1001 with nonzero xmax");

/* ---------------- Temporal foreign key coverage (5.7) ---------------- */

// Rooms and bookings from examples/5.7.sql. Each candidate booking is
// inserted in its own transaction and rolled back.
const src57 = readFileSync(join(ROOT, "examples", "5.7.sql"), "utf8");
const block57 = (id) => new RegExp(`-- @example ${id}\\r?\\n([\\s\\S]*?)\\r?\\n\\r?\\n-- [@=]`).exec(src57)[1];
await q("DROP TABLE IF EXISTS rezervasyon");
await q(block57("oda-kurulum"));
await q(block57("rez-kurulum"));
const tRooms = (await q("SELECT oda_no::text, tip, lower(hizmette)::text AS bas, upper(hizmette)::text AS bit FROM oda ORDER BY oda_no, hizmette")).rows;
const tBookings = (await q("SELECT oda_no::text, misafir, lower(kalis)::text AS bas, upper(kalis)::text AS bit FROM rezervasyon ORDER BY rez_no")).rows;
const T_CANDIDATES = [
  { oda: 101, bas: "2026-07-06", bit: "2026-07-10", expect: "ok" },
  { oda: 101, bas: "2026-06-30", bit: "2026-07-06", expect: "ok" },
  { oda: 102, bas: "2026-07-12", bit: "2026-07-18", expect: "err" },
  { oda: 102, bas: "2026-07-15", bit: "2026-07-16", expect: "err" },
  { oda: 102, bas: "2026-07-14", bit: "2026-07-15", expect: "ok" },
  { oda: 102, bas: "2026-07-31", bit: "2026-08-03", expect: "err" },
  { oda: 102, bas: "2026-08-01", bit: "2026-08-04", expect: "ok" },
];
const temporal = [];
for (const c of T_CANDIDATES) {
  const sql = `INSERT INTO rezervasyon VALUES\n  (9, ${c.oda}, 'Yeni misafir', '[${c.bas},${c.bit})');`;
  await q("BEGIN");
  const cell = { oda: c.oda, bas: c.bas, bit: c.bit, sql };
  try {
    await q(sql);
    cell.ok = true;
  } catch (e) {
    cell.ok = false;
    cell.error = e.message;
    cell.detail = e.detail ?? null;
  }
  await q("ROLLBACK");
  if ((cell.ok ? "ok" : "err") !== c.expect) problems.push(`temporal ${c.oda} ${c.bas}: server ${cell.ok ? "ok" : "err"}, notes expect ${c.expect}`);
  temporal.push(cell);
}

/* ---------------- ALTER TABLE: rewrite and lock (5.8) ---------------- */

// Each operation runs on a fresh copy of a 20,000-row Cüzdan table, inside a
// transaction that is rolled back. pg_relation_filenode changes only when the
// table is rewritten into a new file; pg_locks shows the lock the ALTER took.
await q(`CREATE TABLE alter_kaynak AS
  SELECT i AS hesap_no, ('Müşteri ' || i)::varchar(20) AS sahibi,
         ((i % 1000) * 1.5)::numeric(10,2) AS bakiye, ('0532' || i) AS telefon
  FROM generate_series(1, 20000) AS i`);
const ALTER_OPS = [
  { id: "add", sql: "ALTER TABLE hesap ADD COLUMN eposta text;", rewrite: false },
  { id: "add-const", sql: "ALTER TABLE hesap ADD COLUMN para_birimi text DEFAULT 'TRY';", rewrite: false },
  { id: "add-now", sql: "ALTER TABLE hesap ADD COLUMN acilis timestamptz DEFAULT now();", rewrite: false },
  { id: "add-volatile", sql: "ALTER TABLE hesap ADD COLUMN kayit_ani timestamptz DEFAULT clock_timestamp();", rewrite: true },
  { id: "add-stored", sql: "ALTER TABLE hesap ADD COLUMN cift integer\n  GENERATED ALWAYS AS (hesap_no * 2) STORED;", rewrite: true },
  { id: "add-virtual", sql: "ALTER TABLE hesap ADD COLUMN cift integer\n  GENERATED ALWAYS AS (hesap_no * 2) VIRTUAL;", rewrite: false },
  { id: "drop", sql: "ALTER TABLE hesap DROP COLUMN telefon;", rewrite: false },
  { id: "set-default", sql: "ALTER TABLE hesap ALTER COLUMN bakiye SET DEFAULT 0;", rewrite: false },
  { id: "set-not-null", sql: "ALTER TABLE hesap ALTER COLUMN telefon SET NOT NULL;", rewrite: false },
  { id: "add-check", sql: "ALTER TABLE hesap ADD CHECK (bakiye >= 0);", rewrite: false },
  { id: "add-check-nv", sql: "ALTER TABLE hesap ADD CHECK (bakiye >= 0) NOT VALID;", rewrite: false },
  { id: "validate", sql: "ALTER TABLE hesap VALIDATE CONSTRAINT bakiye_kontrol;", rewrite: false },
  { id: "type-varchar-wider", sql: "ALTER TABLE hesap ALTER COLUMN sahibi TYPE varchar(40);", rewrite: false },
  { id: "type-text", sql: "ALTER TABLE hesap ALTER COLUMN sahibi TYPE text;", rewrite: false },
  { id: "type-numeric-wider", sql: "ALTER TABLE hesap ALTER COLUMN bakiye TYPE numeric(14,2);", rewrite: false },
  { id: "type-numeric-scale", sql: "ALTER TABLE hesap ALTER COLUMN bakiye TYPE numeric(12,3);", rewrite: true },
  { id: "type-bigint", sql: "ALTER TABLE hesap ALTER COLUMN hesap_no TYPE bigint;", rewrite: true },
  { id: "rename", sql: "ALTER TABLE hesap RENAME COLUMN sahibi TO musteri_adi;", rewrite: false },
];
const alterOps = [];
for (const op of ALTER_OPS) {
  await q("DROP TABLE IF EXISTS hesap CASCADE");
  await q("CREATE TABLE hesap AS SELECT * FROM alter_kaynak");
  if (op.id === "validate") await q("ALTER TABLE hesap ADD CONSTRAINT bakiye_kontrol CHECK (bakiye >= 0) NOT VALID");
  await q("BEGIN");
  const before = (await q("SELECT pg_relation_filenode('hesap') AS f")).rows[0].f;
  const scansSql = "SELECT coalesce((SELECT seq_scan FROM pg_stat_xact_user_tables WHERE relid = 'hesap'::regclass), 0) AS n";
  const scansBefore = Number((await q(scansSql)).rows[0].n);
  await q(op.sql);
  const scanned = Number((await q(scansSql)).rows[0].n) > scansBefore;
  const after = (await q("SELECT pg_relation_filenode('hesap') AS f")).rows[0].f;
  const lock = (await q("SELECT mode FROM pg_locks WHERE relation = 'hesap'::regclass AND granted AND pid = pg_backend_pid() ORDER BY mode")).rows.map((r) => r.mode);
  await q("ROLLBACK");
  const rewrite = before !== after;
  if (rewrite !== op.rewrite) problems.push(`alter ${op.id}: server rewrite=${rewrite}, notes expect ${op.rewrite}`);
  // A rewrite reads every row; so do the checks that verify existing rows.
  const expectScan = op.rewrite || ["set-not-null", "add-check", "validate"].includes(op.id);
  if (scanned !== expectScan) problems.push(`alter ${op.id}: server scanned=${scanned}, notes expect ${expectScan}`);
  // Only VALIDATE CONSTRAINT runs without the lock that blocks readers.
  const strongest = lock.includes("AccessExclusiveLock") ? "AccessExclusiveLock" : lock[0];
  if ((strongest === "AccessExclusiveLock") !== (op.id !== "validate")) problems.push(`alter ${op.id}: lock ${strongest}`);
  alterOps.push({ id: op.id, sql: op.sql, rewrite, scanned, lock });
}
await q("DROP TABLE IF EXISTS hesap CASCADE");

/* ---------------- Privilege matrix (5.9) ---------------- */

// Three clinic roles, each statement run as that role in a rolled-back
// transaction. Roles are cluster-wide, so leftovers from an earlier run are
// dropped first (their objects lived only in visual_data, dropped above).
const PRIV_ROLES = [
  { id: "vis_resepsiyon", label: "Resepsiyon" },
  { id: "vis_veteriner", label: "Veteriner" },
  { id: "vis_muhasebe", label: "Muhasebe" },
];
for (const r of PRIV_ROLES) {
  const exists = (await q(`SELECT 1 FROM pg_roles WHERE rolname = '${r.id}'`)).rows.length;
  if (exists) await q(`DROP ROLE ${r.id}`);
  await q(`CREATE ROLE ${r.id}`);
}
await q(`CREATE TABLE p_sahip (sahip_id integer PRIMARY KEY, ad text, telefon text);
  CREATE TABLE p_muayene (muayene_id integer PRIMARY KEY, hayvan text, tani text, ucret numeric);
  CREATE TABLE p_fatura (fatura_no integer PRIMARY KEY, tutar numeric, odendi boolean);
  INSERT INTO p_sahip VALUES (1, 'Elif', '0532 111 22 33');
  INSERT INTO p_muayene VALUES (100, 'Pamuk', 'kontrol', 450);
  INSERT INTO p_fatura VALUES (500, 450, false);`);
const PRIV_GRANTS = [
  "GRANT SELECT, INSERT ON sahip TO resepsiyon;",
  "GRANT SELECT ON sahip TO veteriner;",
  "GRANT SELECT (muayene_id, hayvan, tani), UPDATE (tani) ON muayene TO veteriner;",
  "GRANT SELECT (muayene_id, ucret) ON muayene TO muhasebe;",
  "GRANT SELECT, UPDATE ON fatura TO muhasebe;",
];
const toReal = (sql) =>
  sql.replace(/\b(sahip|muayene|fatura)\b(?!_)/g, "p_$1").replace(/\b(resepsiyon|veteriner|muhasebe)\b/g, "vis_$1");
for (const g of PRIV_GRANTS) await q(toReal(g));
const PRIV_OPS = [
  { id: "s1", sql: "SELECT ad, telefon FROM sahip;" },
  { id: "s2", sql: "INSERT INTO sahip VALUES (2, 'Kerem', NULL);" },
  { id: "m1", sql: "SELECT hayvan, tani FROM muayene;" },
  { id: "m2", sql: "SELECT * FROM muayene;" },
  { id: "m3", sql: "UPDATE muayene SET tani = 'aşı'\nWHERE muayene_id = 100;" },
  { id: "m4", sql: "UPDATE muayene SET ucret = 0\nWHERE muayene_id = 100;" },
  { id: "f1", sql: "UPDATE fatura SET odendi = true\nWHERE fatura_no = 500;" },
  { id: "f2", sql: "DELETE FROM fatura\nWHERE fatura_no = 500;" },
];
const privMatrix = {};
for (const r of PRIV_ROLES)
  for (const op of PRIV_OPS) {
    await q("BEGIN");
    await q(`SET LOCAL ROLE ${r.id}`);
    const cell = {};
    try {
      await q(toReal(op.sql));
      cell.ok = true;
    } catch (e) {
      cell.ok = false;
      cell.error = e.message.replace(/\bp_(sahip|muayene|fatura)\b/g, "$1");
    }
    await q("ROLLBACK");
    privMatrix[`${r.id}|${op.id}`] = cell;
  }
// The visual's notes describe this matrix.
const privExpect = {
  vis_resepsiyon: "s1 s2",
  vis_veteriner: "s1 m1 m3",
  vis_muhasebe: "f1",
};
for (const r of PRIV_ROLES) {
  const got = PRIV_OPS.filter((op) => privMatrix[`${r.id}|${op.id}`].ok).map((op) => op.id).join(" ");
  if (got !== privExpect[r.id]) problems.push(`privileges ${r.id}: server allows "${got}", notes expect "${privExpect[r.id]}"`);
}
for (const t of ["p_sahip", "p_muayene", "p_fatura"]) await q(`DROP TABLE ${t}`);
for (const r of PRIV_ROLES) await q(`DROP ROLE ${r.id}`);

// 5.10: which gonderi rows each role sees, for every combination of
// "RLS on/off" and three policies. Run in a rolled-back transaction each.
const RLS_ROLES = [
  { id: "vis_ali", label: "Ali (kurye)" },
  { id: "vis_ayse", label: "Ayşe (kurye)" },
  { id: "vis_can", label: "Can (kurye)" },
  { id: "vis_stajyer", label: "Stajyer" },
  { id: "vis_merkez", label: "Merkez (sahip)" },
  { id: "vis_yedek", label: "Yedek (BYPASSRLS)" },
];
for (const r of RLS_ROLES) {
  const exists = (await q(`SELECT 1 FROM pg_roles WHERE rolname = '${r.id}'`)).rows.length;
  if (exists) await q(`DROP ROLE ${r.id}`);
  await q(`CREATE ROLE ${r.id}${r.id === "vis_yedek" ? " BYPASSRLS" : ""}`);
}
const RLS_ROWS = [
  [1, "Kadıköy", "ali", "Elif", false],
  [2, "Kadıköy", "ali", "Kerem", false],
  [3, "Kadıköy", "ayse", "Zeynep", false],
  [4, "Beşiktaş", "can", "Mert", false],
  [5, "Beşiktaş", "can", "Selin", true],
  [6, "Kadıköy", "ayse", "Deniz", true],
];
await q(`CREATE TABLE r_gonderi (gonderi_no integer PRIMARY KEY, sube text, kurye text, alici text, arsiv boolean);
  INSERT INTO r_gonderi VALUES ${RLS_ROWS.map(([n, s, k, a, ar]) => `(${n}, '${s}', 'vis_${k}', '${a}', ${ar})`).join(", ")};
  CREATE TABLE r_personel (rol text PRIMARY KEY, sube text);
  INSERT INTO r_personel VALUES ('vis_ali', 'Kadıköy'), ('vis_ayse', 'Kadıköy'), ('vis_can', 'Beşiktaş');
  ALTER TABLE r_gonderi OWNER TO vis_merkez;
  GRANT SELECT ON r_gonderi TO ${RLS_ROLES.map((r) => r.id).join(", ")};
  GRANT SELECT ON r_personel TO vis_ali, vis_ayse, vis_can;`);
const RLS_POLICIES = [
  {
    id: "kurye",
    sql: "CREATE POLICY kurye_kendi ON gonderi\n  TO ali, ayse, can\n  USING (kurye = current_user);",
    real: "CREATE POLICY kurye_kendi ON r_gonderi TO vis_ali, vis_ayse, vis_can USING (kurye = current_user)",
  },
  {
    id: "sube",
    sql: "CREATE POLICY sube_gor ON gonderi FOR SELECT\n  TO ali, ayse, can\n  USING (sube = (SELECT sube FROM personel\n                WHERE rol = current_user));",
    real: "CREATE POLICY sube_gor ON r_gonderi FOR SELECT TO vis_ali, vis_ayse, vis_can USING (sube = (SELECT sube FROM r_personel WHERE rol = current_user))",
  },
  {
    id: "arsiv",
    sql: "CREATE POLICY arsiv_gizli ON gonderi\n  AS RESTRICTIVE\n  USING (NOT arsiv);",
    real: "CREATE POLICY arsiv_gizli ON r_gonderi AS RESTRICTIVE USING (NOT arsiv)",
  },
];
// Key: "off" or "on:" + the enabled policy ids joined with "+" (in RLS_POLICIES order).
const rlsKeys = ["off"];
for (let m = 0; m < 1 << RLS_POLICIES.length; m++)
  rlsKeys.push("on:" + RLS_POLICIES.filter((_, i) => m & (1 << i)).map((p) => p.id).join("+"));
const rlsResults = {};
for (const key of rlsKeys) {
  await q("BEGIN");
  if (key !== "off") {
    await q("ALTER TABLE r_gonderi ENABLE ROW LEVEL SECURITY");
    for (const p of RLS_POLICIES) if (key.slice(3).split("+").includes(p.id)) await q(p.real);
  }
  for (const r of RLS_ROLES) {
    await q(`SET LOCAL ROLE ${r.id}`);
    const rows = (await q("SELECT gonderi_no FROM r_gonderi ORDER BY gonderi_no")).rows.map((x) => Number(x.gonderi_no));
    await q("RESET ROLE");
    rlsResults[`${key}|${r.id.replace("vis_", "")}`] = rows;
  }
  await q("ROLLBACK");
}
// The visual's notes describe these outcomes.
const rlsExpect = {
  "off|ali": "1,2,3,4,5,6",
  "on:|ali": "",
  "on:|merkez": "1,2,3,4,5,6",
  "on:|yedek": "1,2,3,4,5,6",
  "on:kurye|ali": "1,2",
  "on:kurye|ayse": "3,6",
  "on:kurye|stajyer": "",
  "on:kurye+sube|ali": "1,2,3,6",
  "on:kurye+sube|can": "4,5",
  "on:kurye+arsiv|ayse": "3",
  "on:arsiv|ali": "",
  "on:kurye+sube+arsiv|ali": "1,2,3",
  "on:kurye+sube+arsiv|merkez": "1,2,3,4,5,6",
};
for (const [k, want] of Object.entries(rlsExpect))
  if (rlsResults[k].join(",") !== want) problems.push(`rls ${k}: server shows "${rlsResults[k].join(",")}", notes expect "${want}"`);
await q("DROP TABLE r_gonderi; DROP TABLE r_personel");
for (const r of RLS_ROLES) await q(`DROP ROLE ${r.id}`);

// 5.11: how every ordered search_path built from four schemas resolves four
// table names, and where CREATE TABLE would put a new table. Run as a role
// that owns a schema named after itself, so "$user" matters.
{
  const exists = (await q("SELECT 1 FROM pg_roles WHERE rolname = 'vis_selin'")).rows.length;
  if (exists) await q("DROP OWNED BY vis_selin; DROP ROLE vis_selin");
}
await q(`CREATE ROLE vis_selin;
  CREATE SCHEMA on_buro; CREATE SCHEMA restoran; CREATE SCHEMA AUTHORIZATION vis_selin;
  CREATE TABLE on_buro.misafir (x int); CREATE TABLE on_buro.fatura (x int);
  CREATE TABLE restoran.fatura (x int); CREATE TABLE restoran.menu (x int);
  CREATE TABLE public.menu (x int); CREATE TABLE public.duyuru (x int);
  CREATE TABLE vis_selin.notlar (x int); CREATE TABLE vis_selin.menu (x int);
  GRANT USAGE ON SCHEMA on_buro, restoran TO vis_selin;`);
const SP_SCHEMAS = [
  { id: "user", sql: '"$user"', real: "vis_selin" },
  { id: "public", sql: "public", real: "public" },
  { id: "on_buro", sql: "on_buro", real: "on_buro" },
  { id: "restoran", sql: "restoran", real: "restoran" },
];
const SP_NAMES = ["fatura", "menu", "misafir", "notlar"];
const spTables = {};
for (const s of SP_SCHEMAS)
  spTables[s.id] = (await q(`SELECT tablename FROM pg_tables WHERE schemaname = '${s.real}' ORDER BY tablename`)).rows.map((r) => r.tablename);
const spPaths = [[]];
for (let k = 1; k <= SP_SCHEMAS.length; k++)
  for (const prev of spPaths.filter((p) => p.length === k - 1))
    for (const s of SP_SCHEMAS) if (!prev.includes(s.id)) spPaths.push([...prev, s.id]);
const spDisplay = (nsp) => (nsp === "vis_selin" ? "user" : nsp);
const searchPath = {};
await q("SET ROLE vis_selin");
for (const p of spPaths) {
  const list = p.map((id) => SP_SCHEMAS.find((s) => s.id === id).sql).join(", ");
  await q(p.length ? `SET search_path TO ${list}` : "SET search_path = ''");
  const cur = (await q("SELECT current_schema() AS s")).rows[0].s;
  const names = {};
  for (const n of SP_NAMES) {
    const r = (await q(`SELECT n.nspname FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE c.oid = to_regclass('${n}')`)).rows[0];
    names[n] = r ? spDisplay(r.nspname) : null;
  }
  searchPath[p.join(",")] = { create: cur ? spDisplay(cur) : null, names };
}
await q("RESET search_path; RESET ROLE");
// The visual's notes describe these outcomes.
const spExpect = {
  "user,public": { create: "user", fatura: null, menu: "user", misafir: null, notlar: "user" },
  "public,user": { create: "public", fatura: null, menu: "public", misafir: null, notlar: "user" },
  "restoran,public": { create: "restoran", fatura: "restoran", menu: "restoran", misafir: null, notlar: null },
  "on_buro,restoran": { create: "on_buro", fatura: "on_buro", menu: "restoran", misafir: "on_buro", notlar: null },
  "": { create: null, fatura: null, menu: null, misafir: null, notlar: null },
};
for (const [k, want] of Object.entries(spExpect)) {
  const got = searchPath[k];
  for (const f of ["create", ...SP_NAMES]) {
    const g = f === "create" ? got.create : got.names[f];
    if (g !== want[f]) problems.push(`search_path "${k}" ${f}: server ${g}, notes expect ${want[f]}`);
  }
}
await q("DROP SCHEMA on_buro, restoran, vis_selin CASCADE; DROP TABLE public.menu, public.duyuru; DROP OWNED BY vis_selin; DROP ROLE vis_selin");

// 5.12: which tables of an inheritance tree each command touches. Each
// command runs in a rolled-back transaction, in its own schema so the
// short table names cannot collide with other sections.
await q(`CREATE SCHEMA miras;
  CREATE TABLE miras.urun (urun_id integer PRIMARY KEY, ad text NOT NULL, fiyat numeric CHECK (fiyat > 0));
  CREATE TABLE miras.kitap (yazar text) INHERITS (miras.urun);
  CREATE TABLE miras.dergi (sayi integer) INHERITS (miras.urun);
  INSERT INTO miras.urun VALUES (1, 'Ayraç', 25), (2, 'Defter', 60);
  INSERT INTO miras.kitap VALUES (10, 'Dune', 450, 'Frank Herbert'), (11, 'Kürk Mantolu Madonna', 180, 'Sabahattin Ali');
  INSERT INTO miras.dergi VALUES (20, 'Bilim Dünyası', 90, 214);`);
const INH_TABLES = ["urun", "kitap", "dergi"];
const inhRows = {};
for (const t of INH_TABLES)
  inhRows[t] = (await q(`SELECT urun_id, ad FROM ONLY miras.${t} ORDER BY urun_id`)).rows.map((r) => ({ id: Number(r.urun_id), ad: r.ad }));
const INH_TARGETS = [
  { id: "urun", sql: "urun" },
  { id: "only", sql: "ONLY urun" },
  { id: "kitap", sql: "kitap" },
  { id: "dergi", sql: "dergi" },
];
const INH_CMDS = [
  { id: "select", label: "SELECT", sql: (t) => `SELECT * FROM ${t};` },
  { id: "update", label: "UPDATE", sql: (t) => `UPDATE ${t} SET fiyat = fiyat + 10;` },
  { id: "delete", label: "DELETE", sql: (t) => `DELETE FROM ${t};` },
  { id: "insert", label: "INSERT", sql: (t) => `INSERT INTO ${t} (urun_id, ad, fiyat)\nVALUES (99, 'Yeni', 50);` },
];
const inheritance = {};
for (const c of INH_CMDS)
  for (const t of INH_TARGETS) {
    const shown = c.sql(t.sql);
    const run =
      c.id === "select"
        ? `SELECT tableoid::regclass AS t, urun_id FROM ${t.sql}`
        : shown.replace(/;$/, "") + " RETURNING tableoid::regclass AS t, urun_id";
    const cell = { sql: shown };
    await q("BEGIN");
    await q("SET LOCAL search_path TO miras");
    try {
      cell.rows = (await q(run)).rows.map((r) => ({ t: r.t, id: Number(r.urun_id) }));
      if (c.id === "select") cell.columns = (await db.query(`SELECT * FROM ${t.sql} LIMIT 0`)).fields.map((f) => f.name);
    } catch (e) {
      cell.error = e.message;
    }
    await q("ROLLBACK");
    inheritance[`${c.id}|${t.id}`] = cell;
  }
// The visual's notes describe these outcomes ("table:id ..." or "err").
const inhExpect = {
  "select|urun": "urun:1 urun:2 kitap:10 kitap:11 dergi:20",
  "select|only": "urun:1 urun:2",
  "select|kitap": "kitap:10 kitap:11",
  "update|urun": "urun:1 urun:2 kitap:10 kitap:11 dergi:20",
  "delete|only": "urun:1 urun:2",
  "insert|urun": "urun:99",
  "insert|only": "err",
  "insert|kitap": "kitap:99",
};
for (const [k, want] of Object.entries(inhExpect)) {
  const c = inheritance[k];
  const got = c.error ? "err" : c.rows.map((r) => `${r.t}:${r.id}`).sort().join(" ");
  if (got !== want.split(" ").sort().join(" ")) problems.push(`inheritance ${k}: server "${got}", notes expect "${want}"`);
}
await q("DROP SCHEMA miras CASCADE");

// 5.13: which partitions the planner keeps for each WHERE clause, read from
// EXPLAIN's JSON plan, with partition pruning on and off.
await q(`CREATE SCHEMA bolme;
  CREATE TABLE bolme.islem (islem_id bigint NOT NULL, hesap_no integer NOT NULL, tarih date NOT NULL, tutar numeric NOT NULL) PARTITION BY RANGE (tarih);
  CREATE TABLE bolme.islem_2026_09 PARTITION OF bolme.islem FOR VALUES FROM ('2026-09-01') TO ('2026-10-01');
  CREATE TABLE bolme.islem_2026_10 PARTITION OF bolme.islem FOR VALUES FROM ('2026-10-01') TO ('2026-11-01');
  CREATE TABLE bolme.islem_2026_11 PARTITION OF bolme.islem FOR VALUES FROM ('2026-11-01') TO ('2026-12-01');
  CREATE TABLE bolme.islem_2026_12 PARTITION OF bolme.islem FOR VALUES FROM ('2026-12-01') TO ('2027-01-01');
  CREATE TABLE bolme.islem_diger PARTITION OF bolme.islem DEFAULT;
  INSERT INTO bolme.islem SELECT g, g % 40 + 1, DATE '2026-09-01' + (g % 122), (g * 37) % 500 + 10 FROM generate_series(1, 1200) AS g;
  INSERT INTO bolme.islem VALUES (5002, 1, '2027-01-05', 100), (5003, 2, '2027-01-20', 250);
  ANALYZE bolme.islem;`);
const PRUNE_PARTS = (await q(`SELECT c.relname, pg_get_expr(c.relpartbound, c.oid) AS bound,
    (SELECT count(*) FROM bolme.islem WHERE tableoid = c.oid) AS n
  FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
  WHERE i.inhparent = 'bolme.islem'::regclass ORDER BY c.relname`)).rows.map((r) => ({
  name: r.relname,
  bound: r.bound.replace(/^FOR VALUES /, ""),
  rows: Number(r.n),
}));
const PRUNE_CONDS = [
  { id: "yok", sql: "" },
  { id: "gun", sql: "tarih = '2026-10-15'" },
  { id: "aralik", sql: "tarih BETWEEN '2026-10-01' AND '2026-11-30'" },
  { id: "sonrasi", sql: "tarih >= '2026-12-01'" },
  { id: "oncesi", sql: "tarih < '2026-09-01'" },
  { id: "veya", sql: "tarih = '2026-10-15' OR tarih = '2026-12-24'" },
  { id: "hesap", sql: "hesap_no = 7" },
  { id: "fonksiyon", sql: "date_trunc('month', tarih) = '2026-10-01'" },
];
const relNames = (node, out = []) => {
  if (node["Relation Name"]) out.push(node["Relation Name"]);
  for (const k of node.Plans ?? []) relNames(k, out);
  return out;
};
const pruning = {};
for (const c of PRUNE_CONDS)
  for (const on of [true, false]) {
    const where = c.sql ? ` WHERE ${c.sql}` : "";
    await q(`SET enable_partition_pruning = ${on ? "on" : "off"}`);
    const plan = (await db.query(`EXPLAIN (FORMAT JSON, COSTS OFF) SELECT count(*) FROM bolme.islem${where}`)).rows[0]["QUERY PLAN"][0].Plan;
    const count = Number((await q(`SELECT count(*) AS n FROM bolme.islem${where}`)).rows[0].n);
    pruning[`${c.id}|${on ? "on" : "off"}`] = { scanned: relNames(plan).sort(), count };
  }
await q("RESET enable_partition_pruning");
// The visual's notes describe these outcomes.
const pruneExpect = {
  "yok|on": "islem_2026_09 islem_2026_10 islem_2026_11 islem_2026_12 islem_diger",
  "gun|on": "islem_2026_10",
  "gun|off": "islem_2026_09 islem_2026_10 islem_2026_11 islem_2026_12 islem_diger",
  "aralik|on": "islem_2026_10 islem_2026_11",
  "sonrasi|on": "islem_2026_12 islem_diger",
  "oncesi|on": "islem_diger",
  "veya|on": "islem_2026_10 islem_2026_12",
  "hesap|on": "islem_2026_09 islem_2026_10 islem_2026_11 islem_2026_12 islem_diger",
  "fonksiyon|on": "islem_2026_09 islem_2026_10 islem_2026_11 islem_2026_12 islem_diger",
};
for (const [k, want] of Object.entries(pruneExpect))
  if (pruning[k].scanned.join(" ") !== want) problems.push(`pruning ${k}: server scans "${pruning[k].scanned.join(" ")}", notes expect "${want}"`);
await q("DROP SCHEMA bolme CASCADE");

// 5.14: what postgres_fdw sends to the remote server and what it keeps
// local, read from EXPLAIN VERBOSE. The "remote" database lives in the same
// throwaway container; the local socket needs no password.
{
  const a = new pg.Client({ ...conn, database: "postgres" });
  await a.connect();
  await a.query("DROP DATABASE IF EXISTS visual_remote WITH (FORCE)");
  await a.query("CREATE DATABASE visual_remote TEMPLATE template0 ENCODING 'UTF8' LOCALE 'C.UTF-8'");
  await a.end();
  const r = new pg.Client({ ...conn, database: "visual_remote" });
  await r.connect();
  await r.query(`CREATE TABLE stok (urun_kodu text PRIMARY KEY, raf text NOT NULL, adet integer NOT NULL);
    INSERT INTO stok VALUES ('K-100', 'A1', 42), ('K-200', 'A2', 7), ('K-300', 'B1', 3), ('K-400', 'B2', 120);
    CREATE TABLE raf (raf text PRIMARY KEY, kat integer);
    INSERT INTO raf VALUES ('A1', 1), ('A2', 1), ('B1', 2), ('B2', 2);`);
  await r.end();
}
await q(`CREATE EXTENSION postgres_fdw;
  CREATE SERVER vis_depo FOREIGN DATA WRAPPER postgres_fdw OPTIONS (dbname 'visual_remote');
  CREATE USER MAPPING FOR postgres SERVER vis_depo OPTIONS (user 'postgres');
  CREATE SCHEMA fdw_vis;
  IMPORT FOREIGN SCHEMA public FROM SERVER vis_depo INTO fdw_vis;
  CREATE TABLE fdw_vis.sevkiyat (urun_kodu text, adres text);
  INSERT INTO fdw_vis.sevkiyat VALUES ('K-200', 'Kadıköy'), ('K-300', 'Beşiktaş');
  CREATE FUNCTION fdw_vis.kritik_mi(n integer) RETURNS boolean LANGUAGE plpgsql IMMUTABLE AS $$ BEGIN RETURN n < 10; END $$;`);
const FDW_QUERIES = [
  { id: "hepsi", label: "Hepsi", sql: "SELECT * FROM stok;" },
  { id: "where", label: "WHERE", sql: "SELECT * FROM stok\nWHERE adet < 10;" },
  { id: "yerlesik", label: "Yerleşik fonksiyon", sql: "SELECT * FROM stok\nWHERE lower(raf) = 'b1';" },
  { id: "kendi", label: "Kendi fonksiyonun", sql: "SELECT * FROM stok\nWHERE kritik_mi(adet);" },
  { id: "volatile", label: "random()", sql: "SELECT * FROM stok\nWHERE adet < random() * 100;" },
  { id: "limit", label: "ORDER BY + LIMIT", sql: "SELECT * FROM stok\nORDER BY adet DESC LIMIT 2;" },
  { id: "group", label: "GROUP BY", sql: "SELECT raf, sum(adet) FROM stok\nGROUP BY raf;" },
  { id: "join-uzak", label: "İki dış tablo + WHERE", sql: "SELECT s.urun_kodu, r.kat\nFROM stok s JOIN raf r USING (raf)\nWHERE r.kat = 2;" },
  { id: "join-filtresiz", label: "İki dış tablo", sql: "SELECT s.urun_kodu, r.kat\nFROM stok s JOIN raf r USING (raf);" },
  { id: "join-yerel", label: "Dış + yerel tablo", sql: "SELECT s.urun_kodu, v.adres\nFROM stok s JOIN sevkiyat v USING (urun_kodu);" },
  { id: "update", label: "UPDATE", sql: "UPDATE stok SET adet = adet - 1\nWHERE urun_kodu = 'K-100';" },
];
const pushdown = {};
await q("SET search_path TO fdw_vis");
for (const f of FDW_QUERIES) {
  const lines = (await q(`EXPLAIN (VERBOSE, COSTS OFF) ${f.sql}`)).rows.map((x) => x["QUERY PLAN"].replace(/fdw_vis\./g, ""));
  const remote = lines.filter((l) => l.trim().startsWith("Remote SQL:")).map((l) => l.trim().replace(/^Remote SQL: /, ""));
  const local = lines.filter((l) => !/^\s*(Remote SQL|Output|Relations):/.test(l));
  pushdown[f.id] = { remote, local };
}
await q("RESET search_path");
// The visual's notes describe these outcomes.
const pdExpect = {
  where: (c) => c.remote[0].includes("WHERE ((adet < 10))") && !c.local.some((l) => l.includes("Filter")),
  yerlesik: (c) => c.remote[0].includes("lower(") && !c.local.some((l) => l.includes("Filter")),
  kendi: (c) => c.local.some((l) => l.includes("Filter: kritik_mi")) && !c.remote[0].includes("WHERE"),
  volatile: (c) => c.local.some((l) => l.includes("Filter") && l.includes("random()")) && !c.remote[0].includes("WHERE"),
  limit: (c) => c.remote[0].includes("LIMIT 2"),
  group: (c) => c.remote[0].includes("GROUP BY"),
  "join-uzak": (c) => c.remote[0].includes("INNER JOIN"),
  "join-filtresiz": (c) => c.local.some((l) => /Join/.test(l)) && c.remote.length === 2,
  "join-yerel": (c) => c.local.some((l) => /Join/.test(l)) && !c.remote.some((s) => s.includes("JOIN")),
  update: (c) => c.local.some((l) => l.includes("Foreign Update")) && c.remote[0].startsWith("UPDATE"),
};
for (const [k, ok] of Object.entries(pdExpect))
  if (!ok(pushdown[k])) problems.push(`pushdown ${k}: plan does not match the notes: ${JSON.stringify(pushdown[k])}`);
await q("DROP SCHEMA fdw_vis CASCADE; DROP SERVER vis_depo CASCADE; DROP EXTENSION postgres_fdw");

// 5.15: one command, and the objects that quietly take part in it. Each
// command runs in its own transaction and is rolled back, so they do not
// affect each other; the row counts are read before the rollback.
await q(`CREATE SCHEMA nesne_vis; SET search_path TO nesne_vis;
  CREATE TABLE hayvan (hayvan_id integer PRIMARY KEY, ad text NOT NULL, tur text NOT NULL, kilo numeric(5,2));
  CREATE TABLE asi (hayvan_id integer REFERENCES hayvan, asi_adi text, tarih date);
  INSERT INTO hayvan VALUES (1, 'Pamuk', 'kedi', 4.2), (2, 'Karabaş', 'köpek', 31.5), (3, 'Limon', 'kuş', 0.08);
  INSERT INTO asi VALUES (1, 'Kuduz', '2026-03-10'), (2, 'Karma', '2026-06-01'), (2, 'Kuduz', '2026-06-01');
  CREATE VIEW asi_takvimi AS SELECT h.ad, a.asi_adi, a.tarih + 365 AS sonraki_doz FROM hayvan h JOIN asi a USING (hayvan_id);
  CREATE PROCEDURE asi_yap(p_hayvan integer, p_asi text, p_tarih date) LANGUAGE sql BEGIN ATOMIC INSERT INTO asi VALUES (p_hayvan, p_asi, p_tarih); END;
  CREATE FUNCTION ayni_ad(a text, b text) RETURNS boolean LANGUAGE sql IMMUTABLE RETURN lower(a) = lower(b);
  CREATE OPERATOR === (LEFTARG = text, RIGHTARG = text, FUNCTION = ayni_ad);
  CREATE DOMAIN kilo_t AS numeric(5,2) CHECK (VALUE > 0);
  CREATE TABLE tarti (hayvan_id integer, olcum kilo_t);
  CREATE TABLE kilo_gecmisi (hayvan_id integer, eski numeric, yeni numeric);
  CREATE FUNCTION kilo_kaydet() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN INSERT INTO kilo_gecmisi VALUES (OLD.hayvan_id, OLD.kilo, NEW.kilo); RETURN NEW; END $$;
  CREATE TRIGGER kilo_degisti AFTER UPDATE OF kilo ON hayvan FOR EACH ROW WHEN (OLD.kilo IS DISTINCT FROM NEW.kilo) EXECUTE FUNCTION kilo_kaydet();
  CREATE RULE asi_silinmez AS ON DELETE TO asi DO INSTEAD NOTHING;
  RESET search_path;`);
const OBJ_TABLES = ["hayvan", "asi", "tarti", "kilo_gecmisi"];
const OBJ_CMDS = [
  { id: "gorunum", label: "Görünümden oku", sql: "SELECT * FROM asi_takvimi\nORDER BY sonraki_doz, ad;", objs: ["asi_takvimi"] },
  { id: "operator", label: "Operatör", sql: "SELECT ad FROM hayvan\nWHERE ad === 'PAMUK';", objs: ["===", "ayni_ad"] },
  { id: "prosedur", label: "Prosedür", sql: "CALL asi_yap(3, 'Kuş gribi', '2026-12-06');", objs: ["asi_yap"] },
  { id: "domain-ok", label: "Domain · geçerli", sql: "INSERT INTO tarti VALUES (1, 4.3);", objs: ["kilo_t"] },
  { id: "domain-hata", label: "Domain · negatif", sql: "INSERT INTO tarti VALUES (2, -1);", objs: ["kilo_t"] },
  { id: "tetik-kilo", label: "Kilo değişir", sql: "UPDATE hayvan SET kilo = 4.6\nWHERE hayvan_id = 1;", objs: ["kilo_degisti", "kilo_kaydet"] },
  { id: "tetik-ad", label: "Yalnız ad değişir", sql: "UPDATE hayvan SET ad = 'Karabaş'\nWHERE hayvan_id = 2;", objs: [] },
  { id: "kural", label: "Aşı silme", sql: "DELETE FROM asi\nWHERE hayvan_id = 2;", objs: ["asi_silinmez"] },
];
const countSql = `SELECT ${OBJ_TABLES.map((t) => `(SELECT count(*) FROM ${t}) AS ${t}`).join(", ")}`;
const objects = {};
const objBefore = (await q(`SET search_path TO nesne_vis; ${countSql}`))[1].rows[0];
for (const c of OBJ_CMDS) {
  await q("BEGIN");
  let res = {};
  try {
    const r = await q(c.sql);
    res = { tag: `${r.command} ${r.command === "CALL" ? "" : r.rowCount}`.trim(), rows: r.rows.map((x) => Object.values(x)) };
  } catch (e) {
    res = { error: e.message };
    await q("ROLLBACK; BEGIN");
  }
  res.counts = (await q(countSql)).rows[0];
  await q("ROLLBACK");
  objects[c.id] = res;
}
await q("RESET search_path; DROP SCHEMA nesne_vis CASCADE");
// The visual's notes describe these outcomes: which table counts change.
const objExpect = {
  gorunum: { rows: 3 },
  operator: { rows: 1 },
  prosedur: { asi: 1 },
  "domain-ok": { tarti: 1 },
  "domain-hata": { error: "kilo_t_check" },
  "tetik-kilo": { kilo_gecmisi: 1 },
  "tetik-ad": {},
  kural: { tag: "DELETE 0" },
};
for (const [k, want] of Object.entries(objExpect)) {
  const got = objects[k];
  for (const t of OBJ_TABLES) {
    const diff = Number(got.counts[t]) - Number(objBefore[t]);
    if (diff !== (want[t] ?? 0)) problems.push(`objects ${k}: ${t} changed by ${diff}, notes expect ${want[t] ?? 0}`);
  }
  if (want.rows !== undefined && got.rows?.length !== want.rows) problems.push(`objects ${k}: ${got.rows?.length} rows, notes expect ${want.rows}`);
  if (want.error ? !got.error?.includes(want.error) : got.error) problems.push(`objects ${k}: error "${got.error}"`);
  if (want.tag && got.tag !== want.tag) problems.push(`objects ${k}: tag ${got.tag}, notes expect ${want.tag}`);
}

// 5.16: DROP with RESTRICT or CASCADE on each object of a small dependency
// net. Every DROP runs in its own transaction and is rolled back; we record
// the error DETAIL or which objects are gone afterwards.
await q(`CREATE SCHEMA bag_vis; SET search_path TO bag_vis;
  CREATE TABLE kitap (isbn text PRIMARY KEY, ad text NOT NULL);
  CREATE TABLE siparis (siparis_no integer PRIMARY KEY, isbn text, adet integer NOT NULL);
  ALTER TABLE siparis ADD CONSTRAINT siparis_isbn_fkey FOREIGN KEY (isbn) REFERENCES kitap;
  CREATE VIEW kitap_satis AS SELECT k.ad, sum(s.adet) AS satilan FROM kitap k JOIN siparis s USING (isbn) GROUP BY k.ad;
  CREATE VIEW cok_satan AS SELECT ad FROM kitap_satis WHERE satilan >= 3;
  CREATE TYPE tur AS ENUM ('roman', 'şiir', 'deneme');
  CREATE TABLE tur_notu (tur tur, notu text);
  CREATE FUNCTION tur_notu_getir(tur) RETURNS text AS 'SELECT notu FROM tur_notu WHERE tur = $1' LANGUAGE sql;
  CREATE FUNCTION tur_notu_atomik(tur) RETURNS text BEGIN ATOMIC SELECT notu FROM tur_notu WHERE tur = $1; END;
  RESET search_path;`);
// Edges are "dependent -> what it depends on". The visual draws these; the
// checks below confirm that following them predicts what CASCADE drops.
const DEP_NODES = [
  { id: "kitap", kind: "tablo", col: 0 },
  { id: "siparis", kind: "tablo", col: 0 },
  { id: "tur", kind: "enum tipi", col: 0 },
  { id: "tur_notu", kind: "tablo", col: 0 },
  { id: "siparis_isbn_fkey", kind: "yabancı anahtar", col: 1 },
  { id: "kitap_satis", kind: "görünüm", col: 1 },
  { id: "tur_notu.tur", kind: "kolon", col: 1 },
  { id: "cok_satan", kind: "görünüm", col: 2 },
  { id: "tur_notu_getir", kind: "fonksiyon · metin gövde", col: 2 },
  { id: "tur_notu_atomik", kind: "fonksiyon · BEGIN ATOMIC", col: 2 },
];
// The column belongs to its table (dropping the table drops it), and its
// type is tur: DROP TYPE tur CASCADE removes the column, not the table.
const DEP_EDGES = [
  ["siparis_isbn_fkey", "kitap"], ["siparis_isbn_fkey", "siparis"],
  ["kitap_satis", "kitap"], ["kitap_satis", "siparis"], ["cok_satan", "kitap_satis"],
  ["tur_notu.tur", "tur"], ["tur_notu.tur", "tur_notu"],
  ["tur_notu_getir", "tur"], ["tur_notu_atomik", "tur"], ["tur_notu_atomik", "tur_notu"],
];
const DEP_TARGETS = [
  { id: "kitap", sql: "DROP TABLE kitap" },
  { id: "siparis", sql: "DROP TABLE siparis" },
  { id: "kitap_satis", sql: "DROP VIEW kitap_satis" },
  { id: "cok_satan", sql: "DROP VIEW cok_satan" },
  { id: "tur_notu", sql: "DROP TABLE tur_notu" },
  { id: "tur", sql: "DROP TYPE tur" },
];
const depExisting = async () =>
  (await q(`SELECT relname AS n FROM pg_class WHERE relnamespace = 'bag_vis'::regnamespace AND relkind IN ('r', 'v')
    UNION ALL SELECT conname FROM pg_constraint WHERE connamespace = 'bag_vis'::regnamespace AND contype = 'f'
    UNION ALL SELECT proname FROM pg_proc WHERE pronamespace = 'bag_vis'::regnamespace
    UNION ALL SELECT typname FROM pg_type WHERE typnamespace = 'bag_vis'::regnamespace AND typtype = 'e'
    UNION ALL SELECT 'tur_notu.' || attname FROM pg_attribute
      WHERE attrelid = to_regclass('bag_vis.tur_notu') AND attname = 'tur' AND NOT attisdropped`)).rows.map((r) => r.n);
const depAll = await depExisting();
if (depAll.sort().join() !== DEP_NODES.map((n) => n.id).sort().join()) problems.push(`dependency nodes: server has ${depAll.join(",")}`);
const dependency = {};
await q("SET search_path TO bag_vis");
for (const t of DEP_TARGETS)
  for (const mode of ["RESTRICT", "CASCADE"]) {
    await q("BEGIN");
    const res = {};
    try {
      await q(`${t.sql} ${mode}`);
      const now = await depExisting();
      res.gone = depAll.filter((n) => !now.includes(n));
    } catch (e) {
      res.error = e.message;
      res.detail = (e.detail ?? "").split("\n").filter(Boolean);
    }
    await q("ROLLBACK");
    dependency[`${t.id}|${mode}`] = res;
  }
await q("RESET search_path; DROP SCHEMA bag_vis CASCADE");
// Following the edges backwards from the target predicts what CASCADE drops,
// and RESTRICT must fail exactly when something depends on the target.
for (const t of DEP_TARGETS) {
  const reach = new Set([t.id]);
  for (let grew = true; grew; ) {
    grew = false;
    for (const [from, to] of DEP_EDGES) if (reach.has(to) && !reach.has(from)) {
      reach.add(from);
      grew = true;
    }
  }
  const want = [...reach].sort().join(",");
  const c = dependency[`${t.id}|CASCADE`];
  if (c.error || c.gone.sort().join(",") !== want) problems.push(`dependency ${t.id} CASCADE: server ${c.error ?? c.gone.join(",")}, edges predict ${want}`);
  const r = dependency[`${t.id}|RESTRICT`];
  if (!!r.error !== reach.size > 1) problems.push(`dependency ${t.id} RESTRICT: server ${r.error ?? "ok"}, edges predict ${reach.size > 1 ? "error" : "ok"}`);
}

// 6.1: where each cell of an inserted row comes from. Each INSERT runs on an
// empty table in its own rolled-back transaction. "src" says what the visual
// claims for each column: v = the value we gave, d = the column default,
// n = NULL (no default). "wrong" marks values that landed in the wrong column.
await q(`CREATE SCHEMA ekle_vis;
  CREATE TABLE ekle_vis.rezervasyon (rez_no integer, misafir text NOT NULL, oda integer, gece integer DEFAULT 1, durum text DEFAULT 'beklemede');`);
const INS_COLS = ["rez_no", "misafir", "oda", "gece", "durum"];
const INS_DEFAULTS = { gece: "1", durum: "beklemede" };
const INS_FORMS = [
  { id: "sirali", label: "Sırayla, hepsi", sql: "INSERT INTO rezervasyon\nVALUES (1, 'Ayla Demir', 101, 3, 'onaylı');", src: "vvvvv", given: ["1", "Ayla Demir", "101", "3", "onaylı"] },
  { id: "adli", label: "Kolon adlarıyla", sql: "INSERT INTO rezervasyon (durum, misafir, rez_no, oda, gece)\nVALUES ('onaylı', 'Bora Şen', 2, 102, 2);", src: "vvvvv", given: ["2", "Bora Şen", "102", "2", "onaylı"] },
  { id: "eksik", label: "Bazı kolonlar", sql: "INSERT INTO rezervasyon (rez_no, misafir, oda)\nVALUES (5, 'Ece Tan', 105);", src: "vvvdd", given: ["5", "Ece Tan", "105"] },
  { id: "soldan", label: "Soldan kısa liste", sql: "INSERT INTO rezervasyon\nVALUES (6, 'Fırat Yıldız');", src: "vvndd", given: ["6", "Fırat Yıldız"] },
  { id: "default", label: "DEFAULT kelimesi", sql: "INSERT INTO rezervasyon (rez_no, misafir, oda, gece, durum)\nVALUES (8, 'Gül Ay', 108, DEFAULT, 'onaylı');", src: "vvvdv", given: ["8", "Gül Ay", "108", null, "onaylı"] },
  { id: "karisik", label: "Sıra karıştı", sql: "-- niyet: oda 104, 2 gece\nINSERT INTO rezervasyon\nVALUES (4, 'Deniz Er', 2, 104);", src: "vvvvd", given: ["4", "Deniz Er", "2", "104"], wrong: ["oda", "gece"] },
  { id: "misafirsiz", label: "Misafir yok", sql: "INSERT INTO rezervasyon (rez_no, oda)\nVALUES (7, 107);", src: null },
];
const inserts = {};
await q("SET search_path TO ekle_vis");
for (const f of INS_FORMS) {
  await q("BEGIN");
  try {
    await q(f.sql);
    inserts[f.id] = { row: (await db.query({ text: "SELECT * FROM rezervasyon", rowMode: "array", types: raw })).rows[0] };
  } catch (e) {
    inserts[f.id] = { error: e.message, detail: e.detail ?? null };
  }
  await q("ROLLBACK");
}
await q("RESET search_path; DROP SCHEMA ekle_vis CASCADE");
for (const f of INS_FORMS) {
  const r = inserts[f.id];
  if (!f.src) {
    if (!r.error) problems.push(`insert ${f.id}: expected an error`);
    continue;
  }
  if (r.error) {
    problems.push(`insert ${f.id}: ${r.error}`);
    continue;
  }
  INS_COLS.forEach((c, i) => {
    const got = r.row[i];
    const s = f.src[i];
    const want = s === "d" ? INS_DEFAULTS[c] : s === "n" ? null : f.given[i];
    if (got !== want) problems.push(`insert ${f.id} ${c}: server ${got}, visual says ${s}=${want}`);
  });
}

// 6.2: which cells an UPDATE changes. Each statement runs on the same four
// accounts in its own rolled-back transaction; "changed" is what the notes
// claim ("<hesap_no>:<column>").
await q(`CREATE SCHEMA guncelle_vis;
  CREATE TABLE guncelle_vis.hesap (hesap_no integer PRIMARY KEY, sahip text NOT NULL, bakiye numeric(12,2) NOT NULL CHECK (bakiye >= 0),
    onceki_bakiye numeric(12,2), durum text NOT NULL DEFAULT 'aktif', kampanya text);
  INSERT INTO guncelle_vis.hesap (hesap_no, sahip, bakiye, durum, kampanya) VALUES
    (1, 'Aslı', 1200.00, 'aktif', 'yaz'), (2, 'Barış', 80.00, 'aktif', NULL), (3, 'Ceren', 5400.00, 'aktif', NULL), (4, 'Doruk', 0.00, 'kapalı', NULL);`);
const UPD_COLS = ["hesap_no", "sahip", "bakiye", "onceki_bakiye", "durum", "kampanya"];
const UPD_STMTS = [
  { id: "tek", label: "Tek hesap", sql: "UPDATE hesap SET bakiye = 1500.00\nWHERE hesap_no = 1;", changed: ["1:bakiye"] },
  { id: "faiz", label: "Faiz (ifade)", sql: "UPDATE hesap SET bakiye = bakiye * 1.05\nWHERE durum = 'aktif';", changed: ["1:bakiye", "2:bakiye", "3:bakiye"] },
  { id: "eski", label: "Eski değer", sql: "UPDATE hesap SET bakiye = bakiye - 100,\n                 onceki_bakiye = bakiye\nWHERE hesap_no = 3;", changed: ["3:bakiye", "3:onceki_bakiye"] },
  { id: "null-esit", label: "= NULL", sql: "UPDATE hesap SET kampanya = 'kış'\nWHERE kampanya = NULL;", changed: [] },
  { id: "null-is", label: "IS NULL", sql: "UPDATE hesap SET kampanya = 'kış'\nWHERE kampanya IS NULL;", changed: ["2:kampanya", "3:kampanya", "4:kampanya"] },
  { id: "wheresiz", label: "WHERE yok", sql: "UPDATE hesap SET durum = 'kontrol';", changed: ["1:durum", "2:durum", "3:durum", "4:durum"] },
  { id: "check", label: "Herkesten 1000", sql: "UPDATE hesap SET bakiye = bakiye - 1000;", changed: null },
];
const updSelect = { text: "SELECT * FROM guncelle_vis.hesap ORDER BY hesap_no", rowMode: "array", types: raw };
const updBefore = (await db.query(updSelect)).rows;
const updates = {};
for (const s of UPD_STMTS) {
  await q("BEGIN; SET LOCAL search_path TO guncelle_vis");
  try {
    const r = await q(s.sql);
    updates[s.id] = { tag: `UPDATE ${r.rowCount}`, rows: (await db.query(updSelect)).rows };
  } catch (e) {
    updates[s.id] = { error: e.message, detail: e.detail ?? null };
  }
  await q("ROLLBACK");
}
await q("DROP SCHEMA guncelle_vis CASCADE");
for (const s of UPD_STMTS) {
  const r = updates[s.id];
  if (s.changed === null) {
    if (!r.error) problems.push(`update ${s.id}: expected an error`);
    continue;
  }
  if (r.error) {
    problems.push(`update ${s.id}: ${r.error}`);
    continue;
  }
  const got = [];
  r.rows.forEach((row, i) => row.forEach((v, j) => v !== updBefore[i][j] && got.push(`${row[0]}:${UPD_COLS[j]}`)));
  if (got.join() !== s.changed.join()) problems.push(`update ${s.id}: server changed ${got.join(",") || "nothing"}, notes say ${s.changed.join(",") || "nothing"}`);
}

// 6.3: which rows a DELETE removes. Each statement runs on the same six
// shipments in its own rolled-back transaction; "gone" is what the notes claim.
await q(`CREATE SCHEMA sil_vis;
  CREATE TABLE sil_vis.gonderi (takip_no text PRIMARY KEY, alici text NOT NULL, durum text NOT NULL, teslim_tarihi date);
  INSERT INTO sil_vis.gonderi VALUES ('HK-101', 'Ali', 'teslim', '2026-11-20'), ('HK-102', 'Berk', 'iptal', NULL),
    ('HK-103', 'Cansu', 'teslim', '2026-11-28'), ('HK-104', 'Dila', 'yolda', NULL), ('HK-105', 'Emre', 'iptal', NULL),
    ('HK-106', 'Feyza', 'teslim', '2026-12-04');`);
const DEL_STMTS = [
  { id: "iptal", label: "İptaller", sql: "DELETE FROM gonderi\nWHERE durum = 'iptal';", gone: ["HK-102", "HK-105"] },
  { id: "tek", label: "Tek gönderi", sql: "DELETE FROM gonderi\nWHERE takip_no = 'HK-106';", gone: ["HK-106"] },
  { id: "eski", label: "Kasım teslimleri", sql: "DELETE FROM gonderi\nWHERE teslim_tarihi < '2026-12-01';", gone: ["HK-101", "HK-103"] },
  { id: "not", label: "Aralık dışı (NOT)", sql: "-- niyet: Aralık teslimleri dışında her şey\nDELETE FROM gonderi\nWHERE NOT (teslim_tarihi >= '2026-12-01');", gone: ["HK-101", "HK-103"] },
  { id: "not-null", label: "Aralık dışı (doğru)", sql: "DELETE FROM gonderi\nWHERE teslim_tarihi IS NULL\n   OR teslim_tarihi < '2026-12-01';", gone: ["HK-101", "HK-102", "HK-103", "HK-104", "HK-105"] },
  { id: "wheresiz", label: "WHERE yok", sql: "DELETE FROM gonderi;", gone: ["HK-101", "HK-102", "HK-103", "HK-104", "HK-105", "HK-106"] },
];
const delSelect = { text: "SELECT * FROM sil_vis.gonderi ORDER BY takip_no", rowMode: "array", types: raw };
const delBefore = (await db.query(delSelect)).rows;
const deletes = {};
for (const s of DEL_STMTS) {
  await q("BEGIN; SET LOCAL search_path TO sil_vis");
  const r = await q(s.sql.split("\n").filter((l) => !l.startsWith("--")).join("\n"));
  const left = (await db.query(delSelect)).rows.map((x) => x[0]);
  await q("ROLLBACK");
  deletes[s.id] = { tag: `DELETE ${r.rowCount}`, gone: delBefore.map((x) => x[0]).filter((k) => !left.includes(k)) };
  if (deletes[s.id].gone.join() !== s.gone.join()) problems.push(`delete ${s.id}: server removed ${deletes[s.id].gone.join(",")}, notes say ${s.gone.join(",")}`);
}
await q("DROP SCHEMA sil_vis CASCADE");

// 6.4: what RETURNING old.* and new.* hold for each kind of command. Each
// runs on the same three animals in its own rolled-back transaction.
await q(`CREATE SCHEMA don_vis; SET search_path TO don_vis;
  CREATE TABLE hayvan (hayvan_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY, cip_no text UNIQUE NOT NULL, ad text NOT NULL, tur text NOT NULL, kilo numeric(5,2));
  INSERT INTO hayvan (cip_no, ad, tur, kilo) VALUES ('C-01', 'Pamuk', 'kedi', 4.20), ('C-02', 'Karabaş', 'köpek', 31.50), ('C-03', 'Tekir', 'kedi', 5.10);
  RESET search_path;`);
const RET_COLS = ["hayvan_id", "cip_no", "ad", "tur", "kilo"];
const RET_CMDS = [
  { id: "insert", label: "INSERT", sql: "INSERT INTO hayvan (cip_no, ad, tur, kilo)\nVALUES ('C-04', 'Limon', 'kuş', 0.08)", expect: "new" },
  { id: "update", label: "UPDATE", sql: "UPDATE hayvan SET kilo = 4.80\nWHERE cip_no = 'C-01'", expect: "both" },
  { id: "delete", label: "DELETE", sql: "DELETE FROM hayvan\nWHERE cip_no = 'C-03'", expect: "old" },
  { id: "conflict-var", label: "ON CONFLICT · çakışma", sql: "INSERT INTO hayvan (cip_no, ad, tur, kilo)\nVALUES ('C-01', 'Pamuk', 'kedi', 5.00)\nON CONFLICT (cip_no) DO UPDATE SET kilo = EXCLUDED.kilo", expect: "both" },
  { id: "conflict-yok", label: "ON CONFLICT · yeni", sql: "INSERT INTO hayvan (cip_no, ad, tur, kilo)\nVALUES ('C-09', 'Kömür', 'kedi', 2.70)\nON CONFLICT (cip_no) DO UPDATE SET kilo = EXCLUDED.kilo", expect: "new" },
  { id: "do-select", label: "DO SELECT", sql: "INSERT INTO hayvan (cip_no, ad, tur)\nVALUES ('C-02', 'Karabaş', 'köpek')\nON CONFLICT (cip_no) DO SELECT", expect: "both" },
];
const returning = {};
for (const c of RET_CMDS) {
  await q("BEGIN; SET LOCAL search_path TO don_vis");
  const r = await db.query({ text: `${c.sql}\nRETURNING old.*, new.*`, rowMode: "array", types: raw });
  await q("ROLLBACK");
  const row = r.rows[0];
  returning[c.id] = { tag: `${r.command} ${r.rowCount}`, old: row.slice(0, 5), new: row.slice(5) };
  const isNull = (a) => a.every((v) => v === null);
  const got = isNull(returning[c.id].old) ? (isNull(returning[c.id].new) ? "none" : "new") : isNull(returning[c.id].new) ? "old" : "both";
  if (got !== c.expect) problems.push(`returning ${c.id}: server fills ${got}, notes say ${c.expect}`);
}
await q("DROP SCHEMA don_vis CASCADE");

// 7.1: the logical order a SELECT is evaluated in. Each stage is a query
// that shows the rows at that point; the last stage must equal the real query.
await q(`CREATE SCHEMA sorgu_vis;
  CREATE TABLE sorgu_vis.kitap (isbn text PRIMARY KEY, ad text NOT NULL, yazar text NOT NULL, fiyat numeric(8,2) NOT NULL, stok integer NOT NULL);
  INSERT INTO sorgu_vis.kitap VALUES ('978-1', 'Kürk Mantolu Madonna', 'Sabahattin Ali', 180.00, 12), ('978-2', 'İçimizdeki Şeytan', 'Sabahattin Ali', 210.00, 4),
    ('978-3', 'Tutunamayanlar', 'Oğuz Atay', 420.00, 3), ('978-4', 'Tehlikeli Oyunlar', 'Oğuz Atay', 390.00, 2),
    ('978-5', 'İnce Memed', 'Yaşar Kemal', 260.00, 7), ('978-6', 'Yer Demir Gök Bakır', 'Yaşar Kemal', 240.00, 1),
    ('978-7', 'Saatleri Ayarlama Enstitüsü', 'Ahmet Hamdi Tanpınar', 450.00, 6), ('978-8', 'Huzur', 'Ahmet Hamdi Tanpınar', 280.00, 1);`);
const STAGE_QUERY = "SELECT yazar, sum(stok) AS toplam_stok\nFROM kitap\nWHERE fiyat < 400\nGROUP BY yazar\nHAVING sum(stok) > 1\nORDER BY toplam_stok DESC\nLIMIT 2;";
const grp = "SELECT yazar, string_agg(ad || ' (' || stok || ')', ', ' ORDER BY isbn) AS kitaplar FROM kitap WHERE fiyat < 400 GROUP BY yazar";
const STAGES = [
  { id: "from", label: "FROM", line: 1, sql: "SELECT ad, yazar, fiyat, stok FROM kitap ORDER BY isbn" },
  { id: "where", label: "WHERE", line: 2, sql: "SELECT ad, yazar, fiyat, stok FROM kitap WHERE fiyat < 400 ORDER BY isbn" },
  { id: "group", label: "GROUP BY", line: 3, sql: `${grp} ORDER BY yazar` },
  { id: "having", label: "HAVING", line: 4, sql: `${grp} HAVING sum(stok) > 1 ORDER BY yazar` },
  { id: "select", label: "SELECT", line: 0, sql: "SELECT yazar, sum(stok) AS toplam_stok FROM kitap WHERE fiyat < 400 GROUP BY yazar HAVING sum(stok) > 1 ORDER BY yazar" },
  { id: "order", label: "ORDER BY", line: 5, sql: "SELECT yazar, sum(stok) AS toplam_stok FROM kitap WHERE fiyat < 400 GROUP BY yazar HAVING sum(stok) > 1 ORDER BY toplam_stok DESC" },
  { id: "limit", label: "LIMIT", line: 6, sql: STAGE_QUERY },
];
const stages = {};
await q("SET search_path TO sorgu_vis");
for (const s of STAGES) {
  const r = await db.query({ text: s.sql, rowMode: "array", types: raw });
  stages[s.id] = { fields: r.fields.map((f) => f.name), rows: r.rows };
}
const stageReal = (await db.query({ text: STAGE_QUERY, rowMode: "array", types: raw })).rows;
await q("RESET search_path; DROP SCHEMA sorgu_vis CASCADE");
if (JSON.stringify(stages.limit.rows) !== JSON.stringify(stageReal)) problems.push("stages: last stage differs from the real query");
const stageCounts = STAGES.map((s) => stages[s.id].rows.length).join(",");
if (stageCounts !== "8,6,4,3,3,3,2") problems.push(`stages: row counts ${stageCounts}, notes expect 8,6,4,3,3,3,2`);

// 7.2: join types between rooms and reservations. Room 301 has no
// reservation; reservation 5 has no room yet. "pairs" is what the notes
// claim: "<oda_no>-<rez_no>" with "_" for the NULL side.
await q(`CREATE SCHEMA join_vis;
  CREATE TABLE join_vis.oda (oda_no integer PRIMARY KEY, tip text NOT NULL);
  CREATE TABLE join_vis.rezervasyon (rez_no integer PRIMARY KEY, oda_no integer, giris date NOT NULL);
  INSERT INTO join_vis.oda VALUES (101, 'tek'), (102, 'çift'), (201, 'çift'), (202, 'süit'), (301, 'süit');
  INSERT INTO join_vis.rezervasyon VALUES (1, 101, '2026-12-01'), (2, 202, '2026-12-10'), (3, 102, '2026-12-03'), (4, 201, '2026-12-05'), (5, NULL, '2026-12-20');`);
const JOIN_SEL = "SELECT o.oda_no, o.tip, r.rez_no, r.giris\nFROM oda o";
const JOIN_KINDS = [
  { id: "inner", label: "INNER", sql: `${JOIN_SEL} JOIN rezervasyon r\n  ON r.oda_no = o.oda_no`, pairs: "101-1 102-3 201-4 202-2" },
  { id: "left", label: "LEFT", sql: `${JOIN_SEL} LEFT JOIN rezervasyon r\n  ON r.oda_no = o.oda_no`, pairs: "101-1 102-3 201-4 202-2 301-_" },
  { id: "right", label: "RIGHT", sql: `${JOIN_SEL} RIGHT JOIN rezervasyon r\n  ON r.oda_no = o.oda_no`, pairs: "101-1 102-3 201-4 202-2 _-5" },
  { id: "full", label: "FULL", sql: `${JOIN_SEL} FULL JOIN rezervasyon r\n  ON r.oda_no = o.oda_no`, pairs: "101-1 102-3 201-4 202-2 301-_ _-5" },
  { id: "on", label: "LEFT + koşul ON'da", sql: `${JOIN_SEL} LEFT JOIN rezervasyon r\n  ON r.oda_no = o.oda_no AND r.giris >= '2026-12-05'`, pairs: "101-_ 102-_ 201-4 202-2 301-_" },
  { id: "where", label: "LEFT + koşul WHERE'de", sql: `${JOIN_SEL} LEFT JOIN rezervasyon r\n  ON r.oda_no = o.oda_no\nWHERE r.giris >= '2026-12-05'`, pairs: "201-4 202-2" },
  { id: "anti", label: "Eşleşmeyenler", sql: `${JOIN_SEL} LEFT JOIN rezervasyon r\n  ON r.oda_no = o.oda_no\nWHERE r.rez_no IS NULL`, pairs: "301-_" },
];
const joins = {};
await q("SET search_path TO join_vis");
const joinLeft = (await db.query({ text: "SELECT oda_no, tip FROM oda ORDER BY oda_no", rowMode: "array", types: raw })).rows;
const joinRight = (await db.query({ text: "SELECT rez_no, oda_no, giris FROM rezervasyon ORDER BY rez_no", rowMode: "array", types: raw })).rows;
for (const k of JOIN_KINDS) {
  const r = await db.query({ text: `${k.sql}\nORDER BY o.oda_no NULLS LAST, r.rez_no`, rowMode: "array", types: raw });
  joins[k.id] = r.rows;
  const got = r.rows.map((x) => `${x[0] ?? "_"}-${x[2] ?? "_"}`).join(" ");
  if (got !== k.pairs) problems.push(`join ${k.id}: server ${got}, notes say ${k.pairs}`);
}
await q("RESET search_path; DROP SCHEMA join_vis CASCADE");

// 7.3: DISTINCT and DISTINCT ON on six transactions. "n" is the row count
// the notes claim; for DISTINCT ON, "kept" is which transactions survive.
await q(`CREATE SCHEMA distinct_vis;
  CREATE TABLE distinct_vis.islem (islem_id integer PRIMARY KEY, musteri_id integer NOT NULL, tur text NOT NULL, kanal text, tutar numeric(10,2) NOT NULL, tarih date NOT NULL);
  INSERT INTO distinct_vis.islem VALUES (1, 1, 'yatırma', 'mobil', 500.00, '2026-12-01'), (2, 1, 'çekme', 'şube', 120.00, '2026-12-03'),
    (3, 2, 'yatırma', 'mobil', 900.00, '2026-12-02'), (4, 2, 'yatırma', NULL, 300.00, '2026-12-05'), (5, 3, 'çekme', NULL, 60.00, '2026-12-04'),
    (6, 1, 'yatırma', 'mobil', 250.00, '2026-12-06');`);
const DIST_MODES = [
  { id: "tumu", label: "DISTINCT yok", sql: "SELECT tur FROM islem;", n: 6 },
  { id: "tur", label: "DISTINCT tur", sql: "SELECT DISTINCT tur FROM islem;", n: 2 },
  { id: "musteri-tur", label: "DISTINCT musteri_id, tur", sql: "SELECT DISTINCT musteri_id, tur FROM islem;", n: 4 },
  { id: "kanal", label: "DISTINCT kanal", sql: "SELECT DISTINCT kanal FROM islem;", n: 3 },
  { id: "on-son", label: "DISTINCT ON · en yeni", sql: "SELECT DISTINCT ON (musteri_id) islem_id, musteri_id, tarih, tutar\nFROM islem\nORDER BY musteri_id, tarih DESC;", kept: "6,4,5" },
  { id: "on-ilk", label: "DISTINCT ON · en eski", sql: "SELECT DISTINCT ON (musteri_id) islem_id, musteri_id, tarih, tutar\nFROM islem\nORDER BY musteri_id, tarih;", kept: "1,3,5" },
  { id: "on-kucuk", label: "DISTINCT ON · en küçük tutar", sql: "SELECT DISTINCT ON (musteri_id) islem_id, musteri_id, tarih, tutar\nFROM islem\nORDER BY musteri_id, tutar;", kept: "2,4,5" },
];
const distincts = {};
await q("SET search_path TO distinct_vis");
const distSource = (await db.query({ text: "SELECT islem_id, musteri_id, tur, kanal, tutar, tarih FROM islem ORDER BY islem_id", rowMode: "array", types: raw })).rows;
for (const m of DIST_MODES) {
  // Plain DISTINCT has no defined order; sort the result for a stable display.
  const sql = m.kept ? m.sql : `SELECT * FROM (${m.sql.replace(/;$/, "")}) x ORDER BY 1${m.id === "musteri-tur" ? ", 2" : ""}`;
  const r = await db.query({ text: sql, rowMode: "array", types: raw });
  distincts[m.id] = { fields: r.fields.map((f) => f.name), rows: r.rows };
  if (m.n !== undefined && r.rows.length !== m.n) problems.push(`distinct ${m.id}: ${r.rows.length} rows, notes say ${m.n}`);
  if (m.kept && r.rows.map((x) => x[0]).join() !== m.kept) problems.push(`distinct ${m.id}: kept ${r.rows.map((x) => x[0]).join()}, notes say ${m.kept}`);
}
await q("RESET search_path; DROP SCHEMA distinct_vis CASCADE");

// 7.4: set operations on owner names from two branches. The visual shows
// how many copies of each name survive; the counts must follow the rule
// the visual states (1 / a+b / min / max(a-b,0)), checked against the server.
await q(`CREATE SCHEMA setop_vis;
  CREATE TABLE setop_vis.kadikoy (sahip text NOT NULL);
  CREATE TABLE setop_vis.besiktas (sahip text NOT NULL);
  INSERT INTO setop_vis.kadikoy VALUES ('Deniz'), ('Ege'), ('Deniz'), ('Selin'), ('Deniz');
  INSERT INTO setop_vis.besiktas VALUES ('Ege'), ('Mert'), ('Deniz'), ('Ege'), ('Deniz');`);
const SET_OPS = [
  { id: "union", label: "UNION", rule: (a, b) => (a + b > 0 ? 1 : 0) },
  { id: "union-all", label: "UNION ALL", rule: (a, b) => a + b },
  { id: "intersect", label: "INTERSECT", rule: (a, b) => (a > 0 && b > 0 ? 1 : 0) },
  { id: "intersect-all", label: "INTERSECT ALL", rule: (a, b) => Math.min(a, b) },
  { id: "except", label: "EXCEPT", rule: (a, b) => (a > 0 && b === 0 ? 1 : 0) },
  { id: "except-all", label: "EXCEPT ALL", rule: (a, b) => Math.max(a - b, 0) },
];
const SET_SIDES = [
  { id: "kb", left: "kadikoy", right: "besiktas" },
  { id: "bk", left: "besiktas", right: "kadikoy" },
];
await q("SET search_path TO setop_vis");
const setCounts = async (t) => Object.fromEntries((await db.query({ text: `SELECT sahip, count(*)::int FROM ${t} GROUP BY sahip`, rowMode: "array" })).rows);
const setInput = { kadikoy: await setCounts("kadikoy"), besiktas: await setCounts("besiktas") };
const setNames = [...new Set([...Object.keys(setInput.kadikoy), ...Object.keys(setInput.besiktas)])].sort();
const setops = {};
for (const s of SET_SIDES)
  for (const o of SET_OPS) {
    const sql = `SELECT sahip FROM ${s.left}_ziyaret\n${o.label}\nSELECT sahip FROM ${s.right}_ziyaret\nORDER BY sahip;`;
    const r = await db.query({ text: sql.replaceAll("_ziyaret", ""), rowMode: "array" });
    const got = {};
    for (const [n] of r.rows) got[n] = (got[n] ?? 0) + 1;
    setops[`${s.id}|${o.id}`] = { sql, rows: r.rows.map((x) => x[0]) };
    for (const n of setNames) {
      const want = o.rule(setInput[s.left][n] ?? 0, setInput[s.right][n] ?? 0);
      if ((got[n] ?? 0) !== want) problems.push(`setop ${s.id}|${o.id} ${n}: server ${got[n] ?? 0}, rule says ${want}`);
    }
  }
await q("RESET search_path; DROP SCHEMA setop_vis CASCADE");

// 7.5: one ORDER BY key, a direction and a NULLS choice on seven shipments.
// gonderi_no breaks ties so every order is fully defined. The build checks
// where NULLs land, that numbers and dates are monotonic, and the city
// orders under C and Turkish collation.
await q(`CREATE SCHEMA sort_vis;
  CREATE TABLE sort_vis.gonderi (gonderi_no integer PRIMARY KEY, sehir text NOT NULL, agirlik_kg numeric(5,1) NOT NULL, teslim_tarihi date, ucret numeric(8,2) NOT NULL);
  INSERT INTO sort_vis.gonderi VALUES (101, 'İzmir', 2.5, '2026-12-03', 80.00), (102, 'Ankara', 12.0, NULL, 150.00), (103, 'Bursa', 2.5, '2026-12-01', 60.00),
    (104, 'Adana', 0.8, '2026-12-04', 45.00), (105, 'Ankara', 5.0, '2026-12-02', 90.00), (106, 'Çorum', 3.0, NULL, 70.00), (107, 'Zonguldak', 1.2, '2026-12-05', 55.00);`);
const SORT_KEYS = [
  { id: "agirlik", label: "agirlik_kg", expr: "agirlik_kg", col: 2 },
  { id: "teslim", label: "teslim_tarihi", expr: "teslim_tarihi", col: 3 },
  { id: "sehir", label: "sehir", expr: "sehir", col: 1, asc: "104,102,105,103,107,106,101", desc: "101,106,107,103,102,105,104" },
  { id: "sehir-tr", label: "sehir · tr-TR", expr: 'sehir COLLATE "tr-TR-x-icu"', col: 1, asc: "104,102,105,103,106,101,107", desc: "107,101,106,103,102,105,104" },
];
const SORT_DIRS = [{ id: "asc", label: "ASC" }, { id: "desc", label: "DESC" }];
const SORT_NULLS = [{ id: "def", label: "varsayılan" }, { id: "first", label: "NULLS FIRST" }, { id: "last", label: "NULLS LAST" }];
const sorts = {};
await q("SET search_path TO sort_vis");
for (const k of SORT_KEYS)
  for (const d of SORT_DIRS)
    for (const nl of SORT_NULLS) {
      const sql = `SELECT gonderi_no, sehir, agirlik_kg, teslim_tarihi\nFROM gonderi\nORDER BY ${k.expr}${d.id === "desc" ? " DESC" : ""}${nl.id === "def" ? "" : " " + nl.label}, gonderi_no;`;
      const r = await db.query({ text: sql, rowMode: "array", types: raw });
      const key = `${k.id}|${d.id}|${nl.id}`;
      sorts[key] = { sql, rows: r.rows };
      const ids = r.rows.map((x) => x[0]).join();
      if (k.asc && ids !== (d.id === "asc" ? k.asc : k.desc)) problems.push(`sort ${key}: server ${ids}`);
      if (k.id === "teslim") {
        const nullsAt = r.rows.map((x, i) => (x[3] === null ? i : -1)).filter((i) => i >= 0).join();
        const last = nl.id === "last" || (nl.id === "def" && d.id === "asc");
        if (nullsAt !== (last ? "5,6" : "0,1")) problems.push(`sort ${key}: NULLs at ${nullsAt}`);
      }
      if (!k.asc) {
        const vals = r.rows.map((x) => x[k.col]).filter((v) => v !== null).map((v) => (k.id === "agirlik" ? Number(v) : v));
        const ok = vals.every((v, i) => i === 0 || (d.id === "asc" ? vals[i - 1] <= v : vals[i - 1] >= v));
        if (!ok) problems.push(`sort ${key}: not monotonic`);
      }
    }
await q("RESET search_path; DROP SCHEMA sort_vis CASCADE");

// 7.6: three pages of three bestsellers, read with OFFSET or with a keyset.
// Optionally a new book is added after page 1 was read. The build checks the
// claims in the notes: OFFSET then shows book 4 twice, keyset never repeats.
const PAGE_ORDER = "ORDER BY satis DESC, kitap_id DESC";
const PAGE_MODES = [{ id: "offset", label: "OFFSET" }, { id: "keyset", label: "Keyset" }];
const PAGE_INSERTS = [{ id: "yok", label: "Liste değişmedi" }, { id: "var", label: "Araya yeni kitap girdi" }];
const PAGE_NEW = "INSERT INTO kitap VALUES (9, 'Beyaz Gemi', 'Cengiz Aytmatov', 100);";
const pagination = {};
for (const ins of PAGE_INSERTS)
  for (const m of PAGE_MODES) {
    await q(`CREATE SCHEMA page_vis;
      CREATE TABLE page_vis.kitap (kitap_id integer PRIMARY KEY, baslik text NOT NULL, yazar text NOT NULL, satis integer NOT NULL);
      INSERT INTO page_vis.kitap VALUES (1, 'Kürk Mantolu Madonna', 'Sabahattin Ali', 120), (2, 'İnce Memed', 'Yaşar Kemal', 95),
        (3, 'Tutunamayanlar', 'Oğuz Atay', 80), (4, 'Saatleri Ayarlama Enstitüsü', 'Ahmet Hamdi Tanpınar', 80), (5, 'Huzur', 'Ahmet Hamdi Tanpınar', 60),
        (6, 'Aylak Adam', 'Yusuf Atılgan', 45), (7, 'Benim Adım Kırmızı', 'Orhan Pamuk', 70), (8, 'Çalıkuşu', 'Reşat Nuri Güntekin', 30);
      SET search_path TO page_vis;`);
    const pages = [];
    let last = null;
    for (let p = 0; p < 3; p++) {
      if (p === 1 && ins.id === "var") await q(PAGE_NEW);
      const where = m.id === "keyset" && last ? `WHERE (satis, kitap_id) < (${last[2]}, ${last[0]})\n` : "";
      const tail = m.id === "offset" ? `LIMIT 3 OFFSET ${p * 3}` : "LIMIT 3";
      const sql = `SELECT kitap_id, baslik, satis FROM kitap\n${where}${PAGE_ORDER}\n${tail};`;
      const r = await db.query({ text: sql, rowMode: "array", types: raw });
      pages.push({ sql, rows: r.rows });
      last = r.rows.at(-1) ?? last;
    }
    pagination[`${ins.id}|${m.id}`] = pages;
    const ids = pages.flatMap((pg) => pg.rows.map((x) => x[0]));
    const dup = ids.filter((x, i) => ids.indexOf(x) !== i).join();
    const want = ins.id === "var" && m.id === "offset" ? "4" : "";
    if (dup !== want) problems.push(`pagination ${ins.id}|${m.id}: repeats "${dup}", notes say "${want}"`);
    await q("RESET search_path; DROP SCHEMA page_vis CASCADE");
  }

// 7.7: how VALUES picks one type per column, as UNION does. "type" is what
// the notes claim, or "err" when the list cannot be resolved.
const VALUE_CASES = [
  { id: "int", items: ["1", "2"], type: "integer" },
  { id: "int-num", items: ["1", "2.5"], type: "numeric" },
  { id: "unknown-int", items: ["'1'", "2"], type: "integer" },
  { id: "metin-int", items: ["'USD'", "42"], type: "err" },
  { id: "tarih-metin", items: ["'2026-12-01'", "'2026-12-05'"], type: "text" },
  { id: "tarih-cast", items: ["'2026-12-01'::date", "'2026-12-05'"], type: "date" },
  { id: "null", items: ["1", "NULL"], type: "integer" },
  { id: "hep-null", items: ["NULL", "NULL"], type: "text" },
  { id: "int-text", items: ["1", "'x'::text"], type: "err" },
];
const valueTypes = {};
for (const c of VALUE_CASES) {
  const sql = `SELECT column1, pg_typeof(column1)\nFROM (VALUES ${c.items.map((x) => `(${x})`).join(", ")}) AS v;`;
  const each = [];
  for (const x of c.items) each.push((await db.query({ text: `SELECT pg_typeof(${x})::text`, rowMode: "array" })).rows[0][0]);
  try {
    const r = await db.query({ text: sql, rowMode: "array", types: raw });
    valueTypes[c.id] = { sql, each, rows: r.rows };
  } catch (e) {
    valueTypes[c.id] = { sql, each, error: e.message };
  }
  const got = valueTypes[c.id].error ? "err" : valueTypes[c.id].rows[0][1];
  if (got !== c.type) problems.push(`values ${c.id}: server ${got}, notes say ${c.type}`);
}

// 7.8: a recursive query, one iteration at a time. "adim" counts the
// iteration that produced each row. The build checks how many rows each
// iteration adds, the final orders under SEARCH, and which rows CYCLE marks.
await q(`CREATE SCHEMA recur_vis;
  CREATE TABLE recur_vis.merkez (merkez_id integer PRIMARY KEY, ad text NOT NULL, ust_id integer);
  INSERT INTO recur_vis.merkez VALUES (1, 'Genel Müdürlük', NULL), (2, 'Marmara Bölge', 1), (3, 'Ege Bölge', 1), (4, 'İstanbul Aktarma', 2),
    (5, 'Bursa Şube', 2), (6, 'Kadıköy Şube', 4), (7, 'Beşiktaş Şube', 4), (8, 'İzmir Aktarma', 3), (9, 'Bornova Şube', 8);
  CREATE TABLE recur_vis.hat (kaynak text, hedef text, sure_saat integer);
  INSERT INTO recur_vis.hat VALUES ('İstanbul', 'Ankara', 6), ('İstanbul', 'Bursa', 2), ('Ankara', 'İzmir', 8), ('Ankara', 'Adana', 7),
    ('Bursa', 'İzmir', 5), ('İzmir', 'İstanbul', 7);`);
const treeSql = (how) => `WITH RECURSIVE alt AS (
    SELECT merkez_id, ad, 0 AS adim
    FROM merkez WHERE ust_id IS NULL
  UNION ALL
    SELECT m.merkez_id, m.ad, a.adim + 1
    FROM merkez m JOIN alt a ON m.ust_id = a.merkez_id
) SEARCH ${how} FIRST BY merkez_id SET sira
SELECT merkez_id, ad, adim FROM alt ORDER BY sira;`;
const RECUR_MODES = [
  { id: "genislik", label: "Ağaç · BREADTH FIRST", sql: treeSql("BREADTH"), perStep: "1,2,3,3", order: "1,2,3,4,5,8,6,7,9" },
  { id: "derinlik", label: "Ağaç · DEPTH FIRST", sql: treeSql("DEPTH"), perStep: "1,2,3,3", order: "1,2,4,6,7,5,3,8,9" },
  {
    id: "cycle", label: "Hatlar · CYCLE", perStep: "1,2,3,2", cycles: "İstanbul@14,İstanbul@21",
    sql: `WITH RECURSIVE rota AS (
    SELECT 'İstanbul' AS sehir, 0 AS toplam, 0 AS adim
  UNION ALL
    SELECT h.hedef, r.toplam + h.sure_saat, r.adim + 1
    FROM hat h JOIN rota r ON h.kaynak = r.sehir
) CYCLE sehir SET dongu USING yol
SELECT sehir, toplam, adim, dongu FROM rota ORDER BY adim, toplam;`,
  },
];
const recursion = {};
await q("SET search_path TO recur_vis");
for (const m of RECUR_MODES) {
  const r = await db.query({ text: m.sql, rowMode: "array", types: raw });
  // Normalize to [label, detail, step, cycle?]
  const rows = m.id === "cycle" ? r.rows.map((x) => [x[0], `${x[1]} saat`, Number(x[2]), x[3] === "t"]) : r.rows.map((x) => [x[1], `#${x[0]}`, Number(x[2]), false]);
  recursion[m.id] = rows;
  const steps = Math.max(...rows.map((x) => x[2])) + 1;
  const per = Array.from({ length: steps }, (_, i) => rows.filter((x) => x[2] === i).length).join();
  if (per !== m.perStep) problems.push(`recursion ${m.id}: rows per step ${per}, notes say ${m.perStep}`);
  if (m.order && r.rows.map((x) => x[0]).join() !== m.order) problems.push(`recursion ${m.id}: order ${r.rows.map((x) => x[0]).join()}`);
  if (m.cycles) {
    const got = rows.filter((x) => x[3]).map((x) => `${x[0]}@${x[1].split(" ")[0]}`).join();
    if (got !== m.cycles) problems.push(`recursion cycle: marked ${got}, notes say ${m.cycles}`);
  }
}
await q("RESET search_path; DROP SCHEMA recur_vis CASCADE");

// 8.0: "what are you storing?" -> a type. Each sample value is stored in a
// real column of that type; the size shown is pg_column_size of the stored
// value and the type name is what the catalog reports for the column.
const TYPE_PICKS = [
  { id: "adet", need: "Adet, sayaç, küçük sayı", type: "integer", value: "42", avoid: "Sayıyı text'te tutmak: sıralama ve hesap bozulur.", sec: "8.1" },
  { id: "kimlik", need: "Otomatik artan kimlik", type: "bigint", value: "9000000001", avoid: "integer: 2,1 milyarda biter. serial yerine GENERATED ... AS IDENTITY kullan (5.3).", sec: "8.1" },
  { id: "para", need: "Para tutarı", type: "numeric(12,2)", value: "14500.00", avoid: "float (yuvarlama hatası) ve money (lc_monetary ayarına bağlı).", sec: "8.1" },
  { id: "olcum", need: "Ölçüm: sıcaklık, oran", type: "double precision", value: "21.7", avoid: "Kesin eşitlik beklemek. Kuruşu kuruşuna doğru olması gereken her şey numeric'e.", sec: "8.1" },
  { id: "metin", need: "İsim, açıklama, her türlü metin", type: "text", value: "'Martı Otel'", avoid: "char(n). Gerçek bir uzunluk kuralı yoksa varchar(n) de gereksiz.", sec: "8.3" },
  { id: "bool", need: "Evet / hayır", type: "boolean", value: "true", avoid: "'E'/'H' metni ya da 0/1 sayısı: geçersiz değerlere kapı açar.", sec: "8.6" },
  { id: "gun", need: "Takvim günü: doğum günü, giriş tarihi", type: "date", value: "'2026-12-22'", avoid: "text: 30 Şubat'ı kabul eder.", sec: "8.5" },
  { id: "an", need: "Bir olayın anı: ödeme, oturum açma", type: "timestamp with time zone", value: "'2026-12-22 14:30:00+03'", avoid: "timestamp (saat dilimsiz): farklı saat dilimlerindeki sunucu ve istemciler aynı anı farklı okur.", sec: "8.5" },
  { id: "sure", need: "Süre", type: "interval", value: "'2 days 3 hours'", avoid: "Dakika sayısını integer'da tutmak: birim yalnızca kolon adında kalır.", sec: "8.5" },
  { id: "uuid", need: "Birden çok sistemin ürettiği kimlik", type: "uuid", value: "'0193b2a4-7c1e-7d3a-9f42-6a1b2c3d4e5f'", avoid: "UUID'yi text'te tutmak: iki katından fazla yer kaplar.", sec: "8.12" },
  { id: "belge", need: "Şeması değişen, esnek veri", type: "jsonb", value: `'{"oda": 214, "manzara": "deniz"}'`, avoid: "json (her okumada yeniden ayrıştırılır) ve kolon olması gereken her şeyi jsonb'ye koymak.", sec: "8.14" },
  { id: "liste", need: "Kısa bir etiket listesi", type: "text[]", value: "'{deniz,balkon}'", avoid: "Virgülle ayrılmış metin. Liste büyüyorsa ayrı bir tablo.", sec: "8.15" },
  { id: "ip", need: "IP adresi", type: "inet", value: "'192.168.1.20'", avoid: "text: geçersiz adresleri kabul eder, ağ aramaları yapamaz.", sec: "8.9" },
  { id: "durum", need: "Küçük, sabit bir değer kümesi", type: "rez_durumu", value: "'onaylandi'", avoid: "Serbest metin. Küme sık değişiyorsa enum yerine text + CHECK ya da bir başvuru tablosu.", sec: "8.7" },
  { id: "aralik", need: "Tarih aralığı: konaklama süresi", type: "daterange", value: "'[2026-12-20,2026-12-22)'", avoid: "İki ayrı tarih kolonu: çakışma kontrolü elle yazılır (5.7).", sec: "8.17" },
  { id: "dosya", need: "Küçük ikili veri: imza, küçük resim", type: "bytea", value: String.raw`'\x89504e47'`, avoid: "Büyük dosyaları veritabanında tutmak: genelde dosya deposunda tutulur, burada yolu saklanır.", sec: "8.4" },
];
await q(`CREATE SCHEMA pick_vis; SET search_path TO pick_vis;
  CREATE TYPE rez_durumu AS ENUM ('beklemede', 'onaylandi', 'iptal');
  CREATE TABLE ornek (${TYPE_PICKS.map((t) => `"${t.id}" ${t.type}`).join(", ")});
  INSERT INTO ornek VALUES (${TYPE_PICKS.map((t) => t.value).join(", ")});`);
const sizes = (await db.query({ text: `SELECT ${TYPE_PICKS.map((t) => `pg_column_size("${t.id}")`).join(", ")} FROM ornek`, rowMode: "array" })).rows[0];
const typeNames = Object.fromEntries((await db.query({ text: "SELECT attname, format_type(atttypid, atttypmod) FROM pg_attribute WHERE attrelid = 'ornek'::regclass AND attnum > 0", rowMode: "array" })).rows);
const typePicks = TYPE_PICKS.map((t, i) => {
  if (typeNames[t.id] !== t.type) problems.push(`type pick ${t.id}: catalog says ${typeNames[t.id]}, notes say ${t.type}`);
  return { ...t, size: Number(sizes[i]) };
});
await q("RESET search_path; DROP SCHEMA pick_vis CASCADE");

// 8.1: add the same amount n times as real, double precision and numeric.
// "exact" says whether the sum equals amount × n exactly. The build checks
// that numeric is always exact and that the notes' float claims hold.
const FLOAT_AMOUNTS = ["0.1", "0.01", "0.25"];
const FLOAT_COUNTS = [10, 100, 1000];
const floatSums = {};
for (const a of FLOAT_AMOUNTS)
  for (const n of FLOAT_COUNTS) {
    const sql = `SELECT sum(${a}::real)             AS "real",
       sum(${a}::double precision) AS "double precision",
       sum(${a}::numeric)          AS "numeric"
FROM generate_series(1, ${n});`;
    const r = await db.query({ text: sql, rowMode: "array", types: raw });
    // Floats print their shortest exact form, so comparing the printed
    // value as a number shows whether the sum landed exactly on a × n.
    const exact = (await db.query({ text: `SELECT (${a}::numeric * ${n})::text`, rowMode: "array" })).rows[0][0];
    const ok = r.rows[0].map((v) => Number(v) === Number(exact));
    floatSums[`${a}|${n}`] = { sql, values: r.rows[0], exact, ok };
    if (r.rows[0][2] !== exact) problems.push(`float sums ${a}|${n}: numeric ${r.rows[0][2]}, exact ${exact}`);
  }
// Notes: 0.25 is a power-of-two fraction, so every type adds it exactly.
for (const n of FLOAT_COUNTS)
  if (!floatSums[`0.25|${n}`].ok.every(Boolean)) problems.push(`float sums 0.25|${n}: not exact in every type`);
if (floatSums["0.1|10"].ok[1]) problems.push("float sums 0.1|10: double was exact, notes say it is not");

// 8.5: one payment instant, stored as timestamptz and as timestamp, read
// back under different session time zones. The build checks that the
// timestamptz instant never changes, the timestamp text never changes, and
// the summer/winter offsets the notes mention.
const TZ_ZONES = ["Europe/Istanbul", "UTC", "Europe/Berlin", "America/New_York", "Asia/Tokyo"];
const TZ_MOMENTS = [
  { id: "kis", label: "20 Aralık", input: "2026-12-20 14:00:00+03" },
  { id: "yaz", label: "15 Temmuz", input: "2026-07-15 14:00:00+03" },
];
const timeZones = {};
await q(`CREATE SCHEMA tz_vis; CREATE TABLE tz_vis.odeme (id text, an timestamptz, an_dilimsiz timestamp);
  INSERT INTO tz_vis.odeme VALUES ${TZ_MOMENTS.map((m) => `('${m.id}', '${m.input}', '${m.input}')`).join(", ")};`);
for (const z of TZ_ZONES) {
  await q(`SET TIME ZONE '${z}'`);
  const r = await db.query({ text: "SELECT id, an::text, an_dilimsiz::text, extract(epoch FROM an)::text FROM tz_vis.odeme", rowMode: "array" });
  for (const [id, tz, plain, epoch] of r.rows) timeZones[`${id}|${z}`] = { tz, plain, epoch };
}
await q("RESET TIME ZONE; DROP SCHEMA tz_vis CASCADE");
for (const m of TZ_MOMENTS) {
  const all = TZ_ZONES.map((z) => timeZones[`${m.id}|${z}`]);
  if (new Set(all.map((x) => x.epoch)).size !== 1) problems.push(`time zones ${m.id}: timestamptz instant changed with the zone`);
  if (new Set(all.map((x) => x.plain)).size !== 1) problems.push(`time zones ${m.id}: timestamp text changed with the zone`);
}
if (!timeZones["kis|Europe/Berlin"].tz.endsWith("+01") || !timeZones["yaz|Europe/Berlin"].tz.endsWith("+02"))
  problems.push("time zones: Berlin offsets are not +01 in winter and +02 in summer");
if (!timeZones["kis|Europe/Istanbul"].tz.endsWith("+03") || !timeZones["yaz|Europe/Istanbul"].tz.endsWith("+03"))
  problems.push("time zones: Istanbul is not +03 all year");

// The notes under the matrix describe these outcomes ("ok:<ids>" or "err").
const idExpect = {
  yok: ["ok:1,2", "ok:1,2", "ok:1,2"],
  default: ["ok:1,2", "ok:1,2", "ok:1,2"],
  elle: ["ok:1,10", "ok:1,10", "err"],
  system: ["ok:1,10", "ok:1,10", "ok:1,10"],
  user: ["ok:1,10", "ok:1,2", "ok:1,2"],
  null: ["err", "err", "err"],
  upd: ["ok:99", "ok:99", "err"],
  upddef: ["ok:2", "ok:2", "ok:2"],
};
for (const [action, outcomes] of Object.entries(idExpect))
  ID_KINDS.forEach((k, i) => {
    const c = identity[`${k.id}|${action}`];
    const got = c.error ? "err" : "ok:" + c.rows.map((r) => r.id).join(",");
    if (got !== outcomes[i]) problems.push(`identity ${k.id}|${action}: server ${got}, notes expect ${outcomes[i]}`);
  });

await db.end();

const out = {
  version,
  generatedAt: new Date().toISOString(),
  window: { rows: WINDOW_ROWS.map(([id, gun, tutar]) => ({ id, gun, tutar })), modes: MODES, bounds: BOUNDS, excludes: EXCLUDES, frames },
  aggregate: { values: AGG_VALUES, funcs: FUNCS, filters: FILTERS, results: aggregates },
  subscript: { values: ARRAY_VALUES, results: subscripts },
  calls: { optional: OPTIONAL.map(([p, v, d]) => ({ param: p, value: v, def: d })), results: calls },
  gate: { types: GATE_TYPES, values: GATE_VALUES, dateStyle, results: gate },
  heap,
  fill: { cols: FILL_COLS, choices: FILL_CHOICES, results: fill },
  identity: { kinds: ID_KINDS, actions: ID_ACTIONS, results: identity },
  fk: { tables: FK_TABLES, deletes: FK_DELETES, before: fkBefore, results: fkDeletes },
  hotel: { bookings, candidates: hotel },
  pageVersions,
  temporal: { rooms: tRooms, bookings: tBookings, candidates: temporal },
  alterOps,
  rls: { roles: RLS_ROLES.map((r) => ({ ...r, id: r.id.replace("vis_", "") })), rows: RLS_ROWS.map(([no, sube, kurye, alici, arsiv]) => ({ no, sube, kurye, alici, arsiv })), policies: RLS_POLICIES.map(({ id, sql }) => ({ id, sql })), results: rlsResults },
  searchPath: { schemas: SP_SCHEMAS.map(({ id, sql }) => ({ id, sql, tables: spTables[id].filter((t) => [...SP_NAMES, "duyuru"].includes(t)) })), names: SP_NAMES, results: searchPath },
  inheritance: { tables: INH_TABLES, rows: inhRows, targets: INH_TARGETS, cmds: INH_CMDS.map(({ id, label }) => ({ id, label })), results: inheritance },
  pruning: { parts: PRUNE_PARTS, conds: PRUNE_CONDS, results: pruning },
  pushdown: { queries: FDW_QUERIES, results: pushdown },
  objects: { tables: OBJ_TABLES, before: objBefore, cmds: OBJ_CMDS, results: objects },
  dependency: { nodes: DEP_NODES, edges: DEP_EDGES, targets: DEP_TARGETS, results: dependency },
  inserts: { cols: INS_COLS, forms: INS_FORMS, results: inserts },
  updates: { cols: UPD_COLS, before: updBefore, stmts: UPD_STMTS, results: updates },
  deletes: { before: delBefore, stmts: DEL_STMTS, results: deletes },
  returning: { cols: RET_COLS, cmds: RET_CMDS, results: returning },
  typePicks,
  timeZones: { zones: TZ_ZONES, moments: TZ_MOMENTS, results: timeZones },
  floatSums: { amounts: FLOAT_AMOUNTS, counts: FLOAT_COUNTS, results: floatSums },
  recursion: { modes: RECUR_MODES.map(({ id, label, sql }) => ({ id, label, sql })), results: recursion },
  valueTypes: { cases: VALUE_CASES.map(({ id, items }) => ({ id, items })), results: valueTypes },
  pagination: { modes: PAGE_MODES, inserts: PAGE_INSERTS, insertSql: PAGE_NEW, results: pagination },
  sorts: { keys: SORT_KEYS.map(({ id, label, col }) => ({ id, label, col })), dirs: SORT_DIRS, nulls: SORT_NULLS, results: sorts },
  setops: { input: setInput, names: setNames, ops: SET_OPS.map(({ id, label }) => ({ id, label })), sides: SET_SIDES, results: setops },
  distincts: { source: distSource, modes: DIST_MODES.map(({ id, label, sql }) => ({ id, label, sql })), results: distincts },
  joins: { left: joinLeft, right: joinRight, kinds: JOIN_KINDS.map(({ id, label, sql }) => ({ id, label, sql })), results: joins },
  stages: { query: STAGE_QUERY, stages: STAGES.map(({ id, label, line }) => ({ id, label, line })), results: stages },
  privileges: { roles: PRIV_ROLES.map((r) => ({ ...r, id: r.id.replace("vis_", "") })), grants: PRIV_GRANTS, ops: PRIV_OPS, results: Object.fromEntries(Object.entries(privMatrix).map(([k, v]) => [k.replace("vis_", ""), v])) },
};
mkdirSync(join(ROOT, "generated"), { recursive: true });
writeFileSync(join(ROOT, "generated", "visuals.json"), JSON.stringify(out) + "\n");

const n = Object.keys(frames).length + Object.keys(aggregates).length + Object.keys(subscripts).length + 8 * NOTATIONS.length + Object.keys(gate).length + heap.length + Object.keys(fill).length + Object.keys(identity).length + FK_DELETES.length + hotel.length + pageVersions.length + temporal.length + alterOps.length + Object.keys(privMatrix).length + Object.keys(rlsResults).length + Object.keys(searchPath).length + Object.keys(inheritance).length + Object.keys(pruning).length + Object.keys(pushdown).length + Object.keys(objects).length + Object.keys(dependency).length + Object.keys(inserts).length + Object.keys(updates).length + Object.keys(deletes).length + Object.keys(returning).length + Object.keys(stages).length + Object.keys(joins).length + Object.keys(distincts).length + Object.keys(setops).length + Object.keys(sorts).length + Object.keys(pagination).length + Object.keys(valueTypes).length + Object.keys(recursion).length + typePicks.length + Object.keys(floatSums).length + Object.keys(timeZones).length;
if (problems.length) {
  console.error(`${problems.length} problem(s):\n  ` + problems.join("\n  "));
  process.exit(1);
}
console.log(`PostgreSQL ${version}: ${n} visual states saved and checked.`);
