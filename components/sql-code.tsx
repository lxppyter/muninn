import { tokenize, type TokenKind } from "@/lib/sql-tokenizer";

export const TOKEN_CLASS: Record<TokenKind, string> = {
  keyword: "text-tk-keyword font-medium",
  identifier: "text-tk-ident",
  "quoted-identifier": "text-tk-qident",
  string: "text-tk-string",
  number: "text-tk-number",
  "bit-string": "text-tk-bits",
  operator: "text-tk-operator",
  special: "text-tk-special",
  param: "text-tk-param",
  comment: "text-tk-comment italic",
  whitespace: "",
  unknown: "text-pale",
};

// Syntax-highlighted SQL, using the same lexer as the token visual.
export function SqlCode({ sql, className = "" }: { sql: string; className?: string }) {
  return (
    <pre className={`font-mono text-[13.5px] leading-relaxed break-words whitespace-pre-wrap ${className}`}>
      <code>
        {tokenize(sql).map((t, i) => (
          <span key={i} className={TOKEN_CLASS[t.kind]}>
            {t.text}
          </span>
        ))}
      </code>
    </pre>
  );
}
