"use client";

import { useState } from "react";

export function CopyButton({ text, label = "Kopyala" }: { text: string; label?: string }) {
  const [done, setDone] = useState(false);
  return (
    <button
      data-pagefind-ignore
      onClick={() => {
        navigator.clipboard.writeText(text);
        setDone(true);
        setTimeout(() => setDone(false), 1200);
      }}
      className="font-mono text-[10.5px] tracking-[0.18em] text-muted uppercase hover:text-pale"
    >
      {done ? "Kopyalandı" : label}
    </button>
  );
}
