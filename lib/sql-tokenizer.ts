// A small SQL lexer that follows the rules of PostgreSQL docs section 4.1
// (Lexical Structure). It is used for syntax highlighting and for the
// "see SQL the way the parser sees it" visual. It is a teaching tool, not
// PostgreSQL's real lexer, but it handles every form shown on the site.

export type TokenKind =
  | "keyword"
  | "identifier"
  | "quoted-identifier"
  | "string"
  | "number"
  | "bit-string"
  | "operator"
  | "special"
  | "param"
  | "comment"
  | "whitespace"
  | "unknown";

export interface Token {
  kind: TokenKind;
  text: string;
}

// The most common key words. The full list is in Appendix C of the docs.
const KEYWORDS = new Set(
  `select from where and or not insert into values update set delete create table
  drop alter add column as on join left right inner outer full cross natural using
  group by order having limit offset distinct all any some exists in between like
  ilike similar is null true false case when then else end begin commit rollback
  primary key foreign references unique check default constraint index view
  with recursive union intersect except cast collate asc desc nulls first last
  returning grant revoke to function returns language operator at time zone local
  date timestamp interval integer int bigint smallint numeric real text varchar
  boolean char character double precision uescape isnull notnull do nothing conflict
  if schema database role user over partition window filter within lateral only
  transaction isolation level read write`
    .split(/\s+/)
    .filter(Boolean),
);

const OP_CHARS = "+-*/<>=~!@#%^&|`?";
const SPECIAL_CHARS = "()[],;:.";

const isIdentStart = (c: string) => /[A-Za-z_\u0080-￿]/.test(c);
const isIdentPart = (c: string) => /[A-Za-z0-9_$\u0080-￿]/.test(c);
const isDigit = (c: string) => c >= "0" && c <= "9";

export function tokenize(src: string): Token[] {
  const out: Token[] = [];
  let i = 0;
  const n = src.length;
  const push = (kind: TokenKind, start: number) =>
    out.push({ kind, text: src.slice(start, i) });

  // Reads a '...' string body starting at the opening quote.
  // `backslash` = true for E'' strings, where \' does not end the string.
  const readQuoted = (quote: string, backslash: boolean) => {
    i++; // opening quote
    while (i < n) {
      const c = src[i];
      if (backslash && c === "\\") {
        i += 2;
        continue;
      }
      if (c === quote) {
        if (src[i + 1] === quote) {
          i += 2; // doubled quote = one literal quote
          continue;
        }
        i++;
        return;
      }
      i++;
    }
  };

  while (i < n) {
    const start = i;
    const c = src[i];
    const next = src[i + 1] ?? "";

    // whitespace
    if (/\s/.test(c)) {
      while (i < n && /\s/.test(src[i])) i++;
      push("whitespace", start);
      continue;
    }

    // -- line comment
    if (c === "-" && next === "-") {
      while (i < n && src[i] !== "\n") i++;
      push("comment", start);
      continue;
    }

    // /* block comment */ — these nest
    if (c === "/" && next === "*") {
      let depth = 0;
      while (i < n) {
        if (src[i] === "/" && src[i + 1] === "*") {
          depth++;
          i += 2;
        } else if (src[i] === "*" && src[i + 1] === "/") {
          depth--;
          i += 2;
          if (depth === 0) break;
        } else i++;
      }
      push("comment", start);
      continue;
    }

    // prefixed strings: E'..', B'..', X'..', U&'..', U&".."
    if (/[eE]/.test(c) && next === "'") {
      i++;
      readQuoted("'", true);
      push("string", start);
      continue;
    }
    if (/[bBxX]/.test(c) && next === "'") {
      i++;
      readQuoted("'", false);
      push("bit-string", start);
      continue;
    }
    if (/[uU]/.test(c) && next === "&" && (src[i + 2] === "'" || src[i + 2] === '"')) {
      const q = src[i + 2];
      i += 2;
      readQuoted(q, false);
      push(q === "'" ? "string" : "quoted-identifier", start);
      continue;
    }

    // 'standard string'
    if (c === "'") {
      readQuoted("'", false);
      push("string", start);
      continue;
    }

    // "quoted identifier"
    if (c === '"') {
      readQuoted('"', false);
      push("quoted-identifier", start);
      continue;
    }

    // $1 positional parameter, or $tag$ dollar-quoted string $tag$
    if (c === "$") {
      if (isDigit(next)) {
        i++;
        while (i < n && isDigit(src[i])) i++;
        push("param", start);
        continue;
      }
      const m = /^\$([A-Za-z_\u0080-￿][A-Za-z0-9_\u0080-￿]*)?\$/.exec(src.slice(i));
      if (m) {
        const tag = m[0];
        const end = src.indexOf(tag, i + tag.length);
        i = end === -1 ? n : end + tag.length;
        push("string", start);
        continue;
      }
    }

    // numbers: 42, 3.5, .001, 4., 5e2, 1_000, 0x1F, 0o17, 0b101
    if (isDigit(c) || (c === "." && isDigit(next))) {
      if (c === "0" && /[xXoObB]/.test(next)) {
        i += 2;
        while (i < n && /[0-9A-Fa-f_]/.test(src[i])) i++;
      } else {
        while (i < n && (isDigit(src[i]) || src[i] === "_")) i++;
        if (src[i] === "." && src[i + 1] !== ".") {
          i++;
          while (i < n && (isDigit(src[i]) || src[i] === "_")) i++;
        }
        if (/[eE]/.test(src[i] ?? "") && /[0-9+-]/.test(src[i + 1] ?? "")) {
          i += 2;
          while (i < n && isDigit(src[i])) i++;
        }
      }
      push("number", start);
      continue;
    }

    // key words and identifiers have the same shape
    if (isIdentStart(c)) {
      while (i < n && isIdentPart(src[i])) i++;
      const word = src.slice(start, i);
      push(KEYWORDS.has(word.toLowerCase()) ? "keyword" : "identifier", start);
      continue;
    }

    // :: typecast
    if (c === ":" && next === ":") {
      i += 2;
      push("operator", start);
      continue;
    }

    // * on its own is "all columns" (special); elsewhere it is an operator.
    // We keep it simple: a lone * is special, part of a longer run is an operator.
    if (OP_CHARS.includes(c)) {
      while (
        i < n &&
        OP_CHARS.includes(src[i]) &&
        !(src[i] === "-" && src[i + 1] === "-") &&
        !(src[i] === "/" && src[i + 1] === "*")
      )
        i++;
      const text = src.slice(start, i);
      out.push({ kind: text === "*" ? "special" : "operator", text });
      continue;
    }

    if (SPECIAL_CHARS.includes(c)) {
      i++;
      push("special", start);
      continue;
    }

    i++;
    push("unknown", start);
  }
  return out;
}

export const TOKEN_LABELS: Record<TokenKind, string> = {
  keyword: "Anahtar kelime",
  identifier: "Ad (identifier)",
  "quoted-identifier": "Tırnaklı ad",
  string: "Metin sabiti",
  number: "Sayı sabiti",
  "bit-string": "Bit dizisi sabiti",
  operator: "Operatör",
  special: "Özel karakter",
  param: "Parametre",
  comment: "Yorum",
  whitespace: "Boşluk",
  unknown: "Bilinmeyen",
};
