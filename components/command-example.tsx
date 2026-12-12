import data from "@/generated/examples.json";
import { CopyButton } from "./copy-button";
import { CommandLines } from "./command-lines";
import { splitCommands, withoutNotes } from "@/lib/shell-commands";
import { PG_VERSION } from "./sql-example";

// A command-line example from examples/<section>.sh, run for real inside the
// PostgreSQL 19 container by `npm run examples`.
interface ShellExample {
  kind: "shell";
  command: string;
  output: string;
  exitCode: number;
}

const examples = (data as unknown as { examples: Record<string, ShellExample> }).examples;

// Colour the lines a reader must not miss: errors red, warnings and hints amber.
function lineClass(line: string) {
  if (/(^|: |\s)(error|ERROR|FATAL|PANIC)[: ]/.test(line)) return "text-danger";
  if (/(^|: |\s)(warning|WARNING|hint|HINT)[: ]/.test(line)) return "text-tk-qident";
  return "text-pale";
}

export function Komut({ id, title, caption }: { id: string; title?: string; caption?: string }) {
  const ex = examples[id];
  if (!ex || ex.kind !== "shell") {
    return (
      <div className="not-prose my-6 rounded border border-danger p-4 font-mono text-sm text-danger">
        Komut örneği bulunamadı: {id} — `npm run examples` çalıştır.
      </div>
    );
  }
  const failed = ex.exitCode !== 0;

  return (
    <figure className="not-prose my-7 overflow-hidden rounded-lg border border-rule bg-raised">
      <div className="relative border-b border-rule">
        <div className="flex items-center justify-between px-4 pt-3 font-mono text-[10.5px] tracking-[0.18em] text-muted uppercase">
          <span>
            <span className="text-signal">●</span> Komut
            {title && <span className="ml-2 tracking-normal normal-case text-[12px] text-pale">{title}</span>}
          </span>
          <CopyButton text={withoutNotes(ex.command)} label="Tümünü kopyala" />
        </div>
        <CommandLines commands={splitCommands(ex.command)} />
      </div>

      <div className="bg-code px-4 py-3">
        <div data-pagefind-ignore className="mb-2 flex items-center gap-2 font-mono text-[10.5px] tracking-[0.18em] text-muted uppercase">
          <span className={failed ? "text-danger" : "text-tk-string"}>{failed ? "✕" : "✓"}</span>
          PostgreSQL {PG_VERSION} · çıkış kodu {ex.exitCode}
        </div>
        {ex.output ? (
          <pre className="font-mono text-[12.5px] leading-relaxed break-words whitespace-pre-wrap">
            {ex.output.split("\n").map((line, i) => (
              <span key={i} className={lineClass(line)}>
                {line}
                {"\n"}
              </span>
            ))}
          </pre>
        ) : (
          <div className="font-mono text-[12px] text-muted">(çıktı yok)</div>
        )}
      </div>

      {caption && <figcaption className="border-t border-rule px-4 py-2.5 text-[0.92rem] leading-relaxed text-muted">{caption}</figcaption>}
    </figure>
  );
}
