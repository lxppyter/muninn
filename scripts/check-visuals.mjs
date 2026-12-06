// Compares what the interactive visuals compute in the browser with what a
// real PostgreSQL 19 server says, for many inputs. If a visual would show
// something the server does not do, this script fails.
//
// Usage: npm run check:visuals   (after npm run examples has started the container)

import pg from "pg";
import { fold, classify, byteCells } from "../lib/lexical-logic.ts";

const client = new pg.Client({ host: "127.0.0.1", port: 55419, user: "postgres", database: "postgres" });
await client.connect();
await client.query("DROP DATABASE IF EXISTS check_visuals WITH (FORCE)");
await client.query("CREATE DATABASE check_visuals TEMPLATE template0 ENCODING 'UTF8' LOCALE 'C.UTF-8'");
await client.end();
const db = new pg.Client({ host: "127.0.0.1", port: 55419, user: "postgres", database: "check_visuals" });
await db.connect();
db.on("notice", () => {});

const failures = [];
let checked = 0;

// What name does the server store for this identifier?
async function serverName(ident) {
  await db.query("BEGIN");
  try {
    await db.query(`CREATE TABLE ${ident} (x int)`);
    const r = await db.query("SELECT relname FROM pg_class WHERE relkind = 'r' AND relnamespace = 'public'::regnamespace");
    return r.rows[0].relname;
  } finally {
    await db.query("ROLLBACK");
  }
}

// 1. Case folding
const names = [
  "MUSTERI", "Musteri", '"Musteri"', "ŞEHİR", "Şehir", '"Sipariş Tarihi"', "my_TabLE",
  "ÇİÇEK", "Ürün_Adı", "IĞDIR", "ıiIİ", '"ŞEHİR"', '"a""b"', "ABC_ÖĞÜ_123", "x$Y",
];
for (const n of names) {
  checked++;
  const expected = await serverName(n);
  const got = fold(n).stored;
  if (got !== expected) failures.push(`fold(${n}): visual says ${got}, server says ${expected}`);
}

// 2. 63-byte cut (prefix kept, cut at a character boundary)
const longNames = [
  "müşteri_sipariş_geçmişi_çok_uzun_bir_tablo_adı_ğüşiöç_ğüşiöç",
  "a".repeat(62) + "çb",
  "a".repeat(61) + "çbbb",
  "ş".repeat(40),
  "a".repeat(63),
  "a".repeat(64),
  "abc",
];
for (const n of longNames) {
  checked++;
  const expected = await serverName(n);
  const got = byteCells(n).stored;
  if (got !== expected) failures.push(`byteCells(${n}): visual keeps ${got}, server keeps ${expected}`);
}

// 3. Type of a number constant
const numbers = [
  "42", "0", "2147483647", "2147483648", "9223372036854775807", "9223372036854775808",
  "3.5", "4.", ".001", "5e2", "1.925e-3", "1e10", "1_500_000", "0x42f", "0X42F", "0o755",
  "0b100101", "0x7FFFFFFF", "0x80000000", "0x7FFFFFFFFFFFFFFF", "0x8000000000000000",
  "0x_42f", "1_000.5", "1__500", "1_", "_1", "0b102", "0x", "1.2.3", "1e", "1_000e1_0",
];
for (const n of numbers) {
  checked++;
  let expected;
  try {
    expected = (await db.query(`SELECT pg_typeof(${n})::text AS t`)).rows[0].t;
  } catch {
    expected = "hata";
  }
  const got = classify(n).type;
  if (got !== expected) failures.push(`classify(${n}): visual says ${got}, server says ${expected}`);
}

await db.end();
if (failures.length) {
  console.error(`${failures.length} of ${checked} checks failed:\n  ` + failures.join("\n  "));
  process.exit(1);
}
console.log(`All ${checked} visual checks match PostgreSQL 19.`);
