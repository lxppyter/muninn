// Pure logic behind the 4.1 visuals. Kept apart from the React code so that
// scripts/check-visuals.mjs can compare it with a real PostgreSQL 19 server.

export type Mark = "same" | "lowered" | "kept-upper";

/** How PostgreSQL stores an identifier in a UTF-8 database. */
export function fold(name: string): { stored: string; quoted: boolean; marks: Mark[] } {
  const quoted = name.length >= 2 && name.startsWith('"') && name.endsWith('"');
  if (quoted) {
    const inner = name.slice(1, -1).replace(/""/g, '"');
    return { stored: inner, quoted, marks: [...inner].map(() => "same" as Mark) };
  }
  const chars = [...name];
  const isAsciiUpper = (c: string) => c >= "A" && c <= "Z";
  // Only ASCII A-Z is lowercased; other upper-case letters stay as they are.
  const marks = chars.map((c): Mark =>
    isAsciiUpper(c) ? "lowered" : c !== c.toLocaleLowerCase("tr") ? "kept-upper" : "same",
  );
  const stored = chars.map((c) => (isAsciiUpper(c) ? c.toLowerCase() : c)).join("");
  return { stored, quoted, marks };
}

export type NumType = "integer" | "bigint" | "numeric" | "hata";

const INT_MAX = BigInt("2147483647");
const BIGINT_MAX = BigInt("9223372036854775807");

// Number literal grammar of PostgreSQL 16+ (scan.l). "_" may only sit between digits.
const DEC = String.raw`\d(?:_?\d)*`;
const RE_DECINT = new RegExp(`^${DEC}$`);
const RE_HEX = /^0[xX](?:_?[0-9A-Fa-f])+$/;
const RE_OCT = /^0[oO](?:_?[0-7])+$/;
const RE_BIN = /^0[bB](?:_?[01])+$/;
const RE_NUMERIC = new RegExp(`^(?:${DEC}\\.(?:${DEC})?|\\.${DEC})$`);
const RE_REAL = new RegExp(`^(?:${DEC}|${DEC}\\.(?:${DEC})?|\\.${DEC})[eE][+-]?${DEC}$`);

/** Which type a number constant gets, as pg_typeof() would report it. */
export function classify(raw: string): { type: NumType; why: string } {
  const s = raw.trim();
  if (!s) return { type: "hata", why: "Boş." };
  const pick = (v: bigint, why: string) => {
    if (v <= INT_MAX) return { type: "integer" as const, why };
    if (v <= BIGINT_MAX) return { type: "bigint" as const, why: why + " integer'a sığmadı." };
    return { type: "numeric" as const, why: why + " bigint'e de sığmadı." };
  };
  const clean = s.replace(/_/g, "");
  if (RE_HEX.test(s) || RE_OCT.test(s) || RE_BIN.test(s)) {
    const v = BigInt(clean.replace(/^0[xX]/, "0x").replace(/^0[oO]/, "0o").replace(/^0[bB]/, "0b"));
    return pick(v, `${s} = ${v.toString()} (onluk).`);
  }
  if (RE_DECINT.test(s)) return pick(BigInt(clean), "Nokta ve üs yok → önce tam sayı tiplerine bakılır.");
  if (RE_NUMERIC.test(s) || RE_REAL.test(s)) return { type: "numeric", why: "Ondalık nokta veya üs (e) var → her zaman numeric." };
  if (s.includes("_"))
    return { type: "hata", why: "Alt çizgi yalnızca iki rakamın arasında ve tek olabilir." };
  return { type: "hata", why: "Geçerli bir sayı sabiti değil." };
}

export const NAME_LIMIT = 63;

/** Splits a name into characters with their UTF-8 size and whether they survive the 63-byte cut. */
export function byteCells(name: string) {
  const enc = new TextEncoder();
  let total = 0;
  let full = false;
  const cells = [...name].map((c) => {
    const b = enc.encode(c).length;
    // PostgreSQL keeps a prefix: once one character does not fit, nothing after it is kept.
    if (!full && total + b <= NAME_LIMIT) {
      total += b;
      return { c, b, kept: true };
    }
    full = true;
    return { c, b, kept: false };
  });
  const stored = cells.filter((x) => x.kept).map((x) => x.c).join("");
  return { cells, stored, bytes: enc.encode(name).length, cut: enc.encode(name).length > NAME_LIMIT };
}
