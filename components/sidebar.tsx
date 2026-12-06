"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { PARTS, sectionHref } from "@/lib/toc";

export function Sidebar() {
  const path = usePathname();
  return (
    <nav className="space-y-8 text-sm">
      {PARTS.map((part) => (
        <div key={part.id}>
          <div className="mb-3 font-mono text-[10.5px] tracking-[0.2em] uppercase text-muted">
            Kısım {part.id} · {part.tr}
          </div>
          <ul className="space-y-0.5">
            {part.chapters.map((ch) => {
              const ready = ch.sections?.some((s) => s.ready);
              return (
                <li key={ch.no}>
                  <div
                    className={`flex gap-2 py-1 ${ready ? "text-pale" : "text-muted/60"}`}
                    title={ch.title}
                  >
                    <span className="w-6 shrink-0 text-right font-mono text-[12px] text-signal/80">{ch.no}</span>
                    <span>{ch.tr}</span>
                  </div>
                  {ready && (
                    <ul className="mb-2 ml-8 border-l border-rule">
                      {ch.sections!.map((s) => {
                        const href = sectionHref(s.id);
                        const active = path === href || path === href.slice(0, -1);
                        return (
                          <li key={s.id}>
                            {s.ready ? (
                              <Link
                                href={href}
                                className={`-ml-px block border-l py-1 pl-3 ${
                                  active ? "border-rose text-pale" : "border-transparent text-muted hover:text-pale"
                                }`}
                              >
                                <span className="font-mono text-[11px] text-muted">{s.id}</span> {s.tr}
                              </Link>
                            ) : (
                              <span className="block py-1 pl-3 text-muted/50">
                                <span className="font-mono text-[11px]">{s.id}</span> {s.tr}
                              </span>
                            )}
                          </li>
                        );
                      })}
                    </ul>
                  )}
                </li>
              );
            })}
          </ul>
        </div>
      ))}
    </nav>
  );
}
