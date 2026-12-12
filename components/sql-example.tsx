import data from "@/generated/examples.json";
import { SqlCode } from "./sql-code";
import { CopyButton } from "./copy-button";

interface Result {
  command: string;
  rowCount: number | null;
  fields: string[];
  rows: (string | null)[][];
}
interface Example {
  sql: string;
  steps?: (Part & { sql: string })[];
  results: Result[];
  notices: { severity: string; message: string }[];
  error: {
    message: string;
    code: string | null;
    position: number | null;
    detail?: string | null;
    hint?: string | null;
  } | null;
}

const examples = (data as unknown as { version: string; examples: Record<string, Example> }).examples;
export const PG_VERSION = (data as { version: string }).version.split(" ")[0];

// psql shows the error position as "LINE n:" plus a ^ under the column.
// A ^ line breaks as soon as the text wraps, so the token at the position is
// underlined instead; that stays right on any screen width.
function ErrorLine({ sql, position }: { sql: string; position: number }) {
  const chars = [...sql]; // PostgreSQL counts characters, not UTF-16 units
  const before = chars.slice(0, position - 1).join("");
  const lineNo = before.split("\n").length;
  const line = [...sql.split("\n")[lineNo - 1]];
  const col = [...before].length - [...before].lastIndexOf("\n") - 1;
  // Underline up to the end of the token: stop at a space or simple punctuation.
  let end = col + 1;
  while (end < line.length && !/[\s,;()]/.test(line[end]) && !/[\s,;()]/.test(line[col])) end++;
  return (
    <>
      {"\n"}LINE {lineNo}: {line.slice(0, col).join("")}
      <span className="rounded-sm bg-danger/25 text-pale underline decoration-danger decoration-2 underline-offset-4">
        {line.slice(col, end).join("") || " "}
      </span>
      {line.slice(end).join("")}
    </>
  );
}

// Values like {cam,incir,oya,...} have no spaces, so the browser sees one long
// word and the column cannot shrink. Allow a line break after each comma
// instead of breaking inside words.
function Value({ v }: { v: string | null }) {
  if (v === null) return <span className="text-muted italic">NULL</span>;
  // Break after commas, inside long identifiers after _ and . (index and
  // constraint names like rezervasyon_oda_kalis_excl), and before a long
  // fraction (200.0000000000000000). Short numbers like 40.00 never break.
  const parts = v.split(/(?<=[,_])|(?<=\.)(?=[A-Za-z]|\d{8})/);
  return (
    <>
      {parts.map((p, i) => (
        <span key={i}>
          {p}
          {i < parts.length - 1 && <wbr />}
        </span>
      ))}
    </>
  );
}

// Above this many columns even a wide screen cannot fit the table, so the
// result is shown as records (like psql's \x) everywhere.
const MAX_TABLE_COLUMNS = 6;

function commandTag(r: Result) {
  if (r.command === "INSERT") return `INSERT 0 ${r.rowCount}`;
  if (["UPDATE", "DELETE", "MERGE"].includes(r.command)) return `${r.command} ${r.rowCount}`;
  return r.command;
}

interface Part {
  sql: string;
  results: Result[];
  notices: { severity: string; message: string }[];
  error: Example["error"];
}

// What one message sent to the server gave back: command tags, notices,
// result tables or the error.
function Output({ sql, results, notices, error }: Part) {
  const shown = results.filter((r) => r.fields.length > 0 || results.length === 1);
  const tags = results.filter((r) => r.fields.length === 0).map(commandTag);
  return (
    <>
      {tags.length > 0 && !error && (
        <div className="mb-2 font-mono text-[12.5px] text-muted">{tags.join("   ·   ")}</div>
      )}

      {notices.map((n, i) => (
        <pre
          key={i}
          className="mb-2 break-words rounded border border-tk-qident/33 bg-tk-qident/6 px-3 py-2 font-mono text-[12.5px] whitespace-pre-wrap text-tk-qident"
        >
          {n.severity}: {n.message}
        </pre>
      ))}

      {error && (
        <pre className="rounded border border-danger/50 bg-danger/10 px-3 py-2 font-mono text-[12.5px] break-words whitespace-pre-wrap text-danger">
          ERROR: {error.message}
          {error.position ? <ErrorLine sql={sql} position={error.position} /> : null}
          {error.detail ? "\nDETAIL:  " + error.detail : ""}
          {error.hint ? "\nHINT:  " + error.hint : ""}
        </pre>
      )}

      {!error &&
        shown
          .filter((r) => r.fields.length > 0)
          .map((r, i) => (
            <div key={i} className="mb-1">
              {/* Wide results on narrow screens: one record per block, like psql's \x expanded mode. */}
              {r.fields.length > 2 && (
                <div className={`space-y-2 ${r.fields.length > MAX_TABLE_COLUMNS ? "" : "md:hidden"}`}>
                  {r.rows.length === 0 && <div className="font-mono text-[12px] text-muted">{r.fields.join(" | ")}</div>}
                  {r.rows.map((row, k) => (
                    <div key={k} className="rounded border border-rule/60 font-mono text-[12.5px]">
                      <div className="border-b border-rule/60 px-3 py-1 text-[10.5px] text-muted">-[ KAYIT {k + 1} ]-</div>
                      {row.map((v, j) => (
                        <div key={j} className="grid grid-cols-[minmax(0,2fr)_minmax(0,3fr)] gap-3 px-3 py-1">
                          <span className="break-words text-muted">{r.fields[j]}</span>
                          <span className="break-words whitespace-pre-wrap text-pale">
                            <Value v={v} />
                          </span>
                        </div>
                      ))}
                    </div>
                  ))}
                </div>
              )}
              <table
                className={`w-full table-auto border-collapse font-mono text-[13px] ${r.fields.length > MAX_TABLE_COLUMNS ? "hidden" : r.fields.length > 2 ? "hidden md:table" : ""}`}
              >
                <thead>
                  <tr>
                    {r.fields.map((f, j) => (
                      <th
                        key={j}
                        className="border-b border-rule px-3 py-1.5 text-left align-bottom font-normal whitespace-nowrap text-muted"
                      >
                        {f}
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {r.rows.map((row, k) => (
                    <tr key={k}>
                      {row.map((v, j) => (
                        <td
                          key={j}
                          className="border-b border-rule/40 px-3 py-1.5 align-top break-words whitespace-pre-wrap text-pale"
                        >
                          <Value v={v} />
                        </td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
              <div className="mt-1 font-mono text-[11px] text-muted">
                ({r.rows.length} satır)
              </div>
            </div>
          ))}
    </>
  );
}

export function Sql({
  id,
  title,
  caption,
  hideSql = false,
}: {
  id: string;
  title?: string;
  caption?: string;
  hideSql?: boolean;
}) {
  const ex = examples[id];
  if (!ex) {
    return (
      <div className="not-prose my-6 rounded border border-danger p-4 font-mono text-sm text-danger">
        Örnek bulunamadı: {id} — `npm run examples` çalıştır.
      </div>
    );
  }
  const steps = ex.steps;
  const failed = steps ? steps.filter((st) => st.error).length : ex.error ? 1 : 0;
  const total = steps ? steps.length : 1;
  const mark = failed === 0 ? "✓" : failed === total ? "✕" : "!";
  const markColor = failed === 0 ? "text-tk-string" : failed === total ? "text-danger" : "text-tk-qident";

  return (
    <figure className="not-prose my-7 overflow-hidden rounded-lg border border-rule bg-raised">
      {!hideSql && (
        <div className="relative border-b border-rule">
          <div className="flex items-center justify-between px-4 pt-3 font-mono text-[10.5px] tracking-[0.18em] text-muted uppercase">
            <span>
              <span className="text-signal">●</span> Sorgu
              {title && <span className="ml-2 tracking-normal normal-case text-[12px] text-pale">{title}</span>}
              {steps && <span data-pagefind-ignore className="ml-2 rounded border border-rule px-1.5 py-0.5 text-[9.5px] text-pale">tek tek çalıştırıldı</span>}
            </span>
            <CopyButton text={ex.sql} />
          </div>
          <SqlCode sql={ex.sql} className="px-4 pt-2 pb-4" />
        </div>
      )}

      <div className="bg-code px-4 py-3">
        <div data-pagefind-ignore className="mb-2 flex items-center gap-2 font-mono text-[10.5px] tracking-[0.18em] text-muted uppercase">
          <span className={markColor}>{mark}</span>
          PostgreSQL {PG_VERSION} çıktısı
        </div>
        {steps ? (
          steps.map((st, i) => (
            <div key={i} className={i > 0 ? "mt-3 border-t border-rule/40 pt-3" : ""}>
              <div className="mb-1.5 truncate font-mono text-[11px] text-muted">
                {i + 1}. {st.sql.split("\n")[0]}
              </div>
              <Output {...st} />
            </div>
          ))
        ) : (
          <Output sql={ex.sql} results={ex.results} notices={ex.notices} error={ex.error} />
        )}
      </div>
      {caption && (
        <figcaption className="border-t border-rule px-4 py-2.5 text-[0.92rem] leading-relaxed text-muted">
          {caption}
        </figcaption>
      )}
    </figure>
  );
}
