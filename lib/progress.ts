// Which lessons the reader has opened, kept only in this browser
// (localStorage). Lesson pages add themselves; the roadmap reads the list and
// lets the reader tick or untick a lesson by hand.
const KEY = "muninn-okunan";
const EVENT = "muninn-progress";

/** The stored list as raw text, for useSyncExternalStore. */
export function progressSnapshot(): string {
  try {
    return localStorage.getItem(KEY) ?? "[]";
  } catch {
    return "[]";
  }
}

export function parseProgress(raw: string): Set<string> {
  try {
    const v = JSON.parse(raw);
    return new Set(Array.isArray(v) ? v.filter((x) => typeof x === "string") : []);
  } catch {
    return new Set();
  }
}

export function readProgress(): Set<string> {
  return parseProgress(progressSnapshot());
}

function write(s: Set<string>) {
  try {
    localStorage.setItem(KEY, JSON.stringify([...s]));
    window.dispatchEvent(new Event(EVENT));
  } catch {}
}

export function markRead(id: string, read = true) {
  const s = readProgress();
  if (read === s.has(id)) return;
  if (read) s.add(id);
  else s.delete(id);
  write(s);
}

export function clearProgress() {
  write(new Set());
}

/** Calls `fn` when the progress changes, in this tab or another one. */
export function onProgress(fn: () => void): () => void {
  const storage = (e: StorageEvent) => e.key === KEY && fn();
  window.addEventListener(EVENT, fn);
  window.addEventListener("storage", storage);
  return () => {
    window.removeEventListener(EVENT, fn);
    window.removeEventListener("storage", storage);
  };
}
