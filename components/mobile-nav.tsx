"use client";

import { useEffect, useState } from "react";
import { createPortal } from "react-dom";
import { usePathname } from "next/navigation";
import { Sidebar } from "./sidebar";

const WIDE = "(min-width: 1024px)"; // Tailwind lg: the sidebar is shown from here up
const KEY = "sidebar";

/**
 * The menu button in the header.
 * Wide screens: shows or hides the sidebar (remembered between visits).
 * Narrow screens: opens the chapter menu as a drawer.
 */
export function MobileNav() {
  const [open, setOpen] = useState(false);
  const [sidebarClosed, setSidebarClosed] = useState(false);
  const path = usePathname();

  useEffect(() => {
    setSidebarClosed(document.documentElement.dataset.sidebar === "closed");
  }, []);

  // Close after moving to another page.
  useEffect(() => setOpen(false), [path]);

  // Do not scroll the page behind the open menu.
  useEffect(() => {
    document.body.style.overflow = open ? "hidden" : "";
    return () => {
      document.body.style.overflow = "";
    };
  }, [open]);

  function toggle() {
    if (!window.matchMedia(WIDE).matches) return setOpen(true);
    const closed = !sidebarClosed;
    setSidebarClosed(closed);
    if (closed) document.documentElement.dataset.sidebar = "closed";
    else delete document.documentElement.dataset.sidebar;
    try {
      localStorage.setItem(KEY, closed ? "closed" : "open");
    } catch {}
  }

  return (
    <div>
      <button
        onClick={toggle}
        aria-label="Bölüm menüsünü aç veya kapat"
        title={sidebarClosed ? "Menüyü göster" : "Menüyü gizle"}
        className="flex h-9 w-9 items-center justify-center rounded border border-rule text-pale hover:border-signal"
      >
        <span className="flex flex-col gap-[5px]">
          <span className="block h-px w-4 bg-current" />
          <span className="block h-px w-4 bg-current" />
          <span className="block h-px w-3 bg-rose" />
        </span>
      </button>
      {/* Rendered into <body>: the header's backdrop blur would otherwise trap a fixed element inside it. */}
      {open && createPortal(
        <div className="fixed inset-0 z-50 lg:hidden">
          <button aria-label="Kapat" onClick={() => setOpen(false)} className="absolute inset-0 bg-[#050608cc] backdrop-blur-sm" />
          <div className="absolute inset-y-0 left-0 w-[85%] max-w-sm overflow-y-auto border-r border-rule bg-ground px-5 pb-6 shadow-2xl">
            <div className="mb-4 flex items-center justify-between pt-6">
              <span className="font-mono text-[11px] tracking-[0.18em] text-muted uppercase">Bölümler</span>
              <button
                onClick={() => setOpen(false)}
                className="rounded border border-rule px-2.5 py-1 font-mono text-[11px] tracking-[0.14em] text-muted uppercase hover:text-pale"
              >
                Kapat ✕
              </button>
            </div>
            <Sidebar />
          </div>
        </div>,
        document.body,
      )}
    </div>
  );
}
