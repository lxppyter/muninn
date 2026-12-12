import { useSyncExternalStore } from "react";

function subscribe(cb: () => void) {
  const o = new MutationObserver(cb);
  o.observe(document.documentElement, { attributes: true });
  return () => o.disconnect();
}

/** A data-* attribute of <html>, kept in sync; undefined on the server. */
export function useHtmlData(key: string): string | undefined {
  return useSyncExternalStore(
    subscribe,
    () => document.documentElement.dataset[key],
    () => undefined,
  );
}
