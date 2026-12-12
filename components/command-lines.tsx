"use client";

import { useEffect, useState } from "react";
import { NOTE } from "@/lib/shell-commands";

interface Item {
  text: string; // the command as copied, without note lines
  note?: string;
  comment: boolean; // a plain "# ..." line: shown dimmed, not a command
}

// "#?" lines alone in a group explain the next command; inside a group (a
// loop, say) they explain that group.
function toItems(commands: string[]): Item[] {
  const items: Item[] = [];
  let pending: string[] = [];
  for (const cmd of commands) {
    const lines = cmd.split("\n");
    const notes = lines.filter((l) => NOTE.test(l)).map((l) => NOTE.exec(l)![1]);
    const rest = lines.filter((l) => !NOTE.test(l));
    if (rest.length === 0) {
      pending.push(...notes);
      continue;
    }
    const all = [...pending, ...notes];
    pending = [];
    items.push({
      text: rest.join("\n"),
      note: all.length ? all.join(" ") : undefined,
      comment: rest.every((l) => /^\s*#/.test(l)),
    });
  }
  return items;
}

interface Open {
  i: number;
  pinned: boolean;
  x: number;
  y: number;
  up: boolean;
}

/**
 * The commands of a command-line box, one row each, as written: long lines
 * scroll sideways. "$" copies just that command; "?" (when the command has an
 * explanation) shows what it does on hover and stays open on click.
 */
export function CommandLines({ commands }: { commands: string[] }) {
  const items = toItems(commands);
  // The "?" column is kept only in boxes that have at least one explanation.
  const notes = items.some((it) => it.note);
  const [open, setOpen] = useState<Open | null>(null);

  // An open explanation closes on a click elsewhere, Esc, or scrolling.
  useEffect(() => {
    if (!open) return;
    const close = () => setOpen(null);
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") close();
    };
    const onDown = (e: MouseEvent) => {
      if (!(e.target as HTMLElement).closest("[data-note]")) close();
    };
    window.addEventListener("keydown", onKey);
    window.addEventListener("scroll", close, true);
    document.addEventListener("mousedown", onDown);
    return () => {
      window.removeEventListener("keydown", onKey);
      window.removeEventListener("scroll", close, true);
      document.removeEventListener("mousedown", onDown);
    };
  }, [open]);

  // The balloon is position: fixed so the box's sideways scrolling cannot clip it.
  const place = (i: number, el: HTMLElement, pinned: boolean) => {
    const r = el.getBoundingClientRect();
    const up = r.bottom + 180 > window.innerHeight;
    setOpen({ i, pinned, x: r.left, y: up ? r.top - 6 : r.bottom + 6, up });
  };

  return (
    <div className="overflow-x-auto px-4 pt-2 pb-4 font-mono text-[13px] leading-relaxed text-pale">
      <div className="w-max min-w-full">
        {items.map((it, i) =>
          it.comment ? (
            <div key={i} className="flex">
              <span className={`${notes ? "w-[4ch]" : "w-[2ch]"} shrink-0`} />
              <span className="whitespace-pre text-tk-comment">{it.text}</span>
            </div>
          ) : (
            <Command
              key={i}
              item={it}
              notes={notes}
              noteOpen={open?.i === i}
              onHover={(el) => {
                if (!open?.pinned) place(i, el, false);
              }}
              onLeave={() => {
                if (!open?.pinned) setOpen(null);
              }}
              onPin={(el) => {
                if (open?.i === i && open.pinned) setOpen(null);
                else place(i, el, true);
              }}
            />
          ),
        )}
      </div>
      {open && items[open.i]?.note && (
        <div
          data-note
          role="tooltip"
          style={{ left: open.x, top: open.y, transform: open.up ? "translateY(-100%)" : undefined }}
          className="fixed z-50 max-w-sm rounded-md border border-rule bg-raised-2 px-3 py-2 font-sans text-[13.5px] leading-relaxed whitespace-normal text-pale shadow-xl"
        >
          {items[open.i].note}
        </div>
      )}
    </div>
  );
}

function Command({
  item,
  notes,
  noteOpen,
  onHover,
  onLeave,
  onPin,
}: {
  item: Item;
  notes: boolean;
  noteOpen: boolean;
  onHover: (el: HTMLElement) => void;
  onLeave: () => void;
  onPin: (el: HTMLElement) => void;
}) {
  const [done, setDone] = useState(false);
  const lines = item.text.split("\n");
  return (
    <div className="-mx-2 rounded px-2 has-[button[data-copy]:hover]:bg-raised-2">
      {lines.map((line, i) => (
        <div key={i} className="flex">
          {notes && (
            <span className="w-[2ch] shrink-0 select-none">
              {i === 0 && item.note && (
                <button
                  type="button"
                  data-note
                  data-pagefind-ignore
                  onMouseEnter={(e) => onHover(e.currentTarget)}
                  onMouseLeave={onLeave}
                  onClick={(e) => onPin(e.currentTarget)}
                  aria-label="Bu komut ne yapar?"
                  aria-expanded={noteOpen}
                  className={`cursor-help ${noteOpen ? "text-signal" : "text-muted hover:text-signal"}`}
                >
                  ?
                </button>
              )}
            </span>
          )}
          <span className="w-[2ch] shrink-0 select-none">
            {i === 0 && (
              <button
                type="button"
                data-copy
                data-pagefind-ignore
                onClick={() => {
                  navigator.clipboard.writeText(item.text);
                  setDone(true);
                  setTimeout(() => setDone(false), 1200);
                }}
                title={done ? "Kopyalandı" : "Bu komutu kopyala"}
                aria-label="Bu komutu kopyala"
                className={`cursor-copy ${done ? "text-tk-string" : "text-muted hover:text-signal"}`}
              >
                {done ? "✓" : "$"}
              </button>
            )}
          </span>
          <span className="whitespace-pre">{line || " "}</span>
        </div>
      ))}
    </div>
  );
}
