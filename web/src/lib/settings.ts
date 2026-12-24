import { useEffect, useState } from "react";

export type ReadingLayout = "full" | "split";

export interface Settings {
  /** How an opened message is shown:
   *  - "full": message takes over the whole window (list hidden) — default.
   *  - "split": persistent three-pane, list beside the message on wide screens. */
  readingLayout: ReadingLayout;
  /** Blend HTML emails into the app theme (strip light backgrounds, lighten
   *  dark text) instead of rendering their original styling. */
  blendEmails: boolean;
}

const KEY = "ethamail.settings";

const defaults: Settings = {
  readingLayout: "full",
  blendEmails: true,
};

function load(): Settings {
  try {
    const raw = localStorage.getItem(KEY);
    if (raw) return { ...defaults, ...JSON.parse(raw) };
  } catch {
    /* ignore */
  }
  return { ...defaults };
}

let current = load();
const listeners = new Set<(s: Settings) => void>();

export function getSettings(): Settings {
  return current;
}

export function setSetting<K extends keyof Settings>(key: K, value: Settings[K]) {
  current = { ...current, [key]: value };
  localStorage.setItem(KEY, JSON.stringify(current));
  listeners.forEach((fn) => fn(current));
}

/** Subscribe to settings; re-renders on any change. */
export function useSettings(): Settings {
  const [s, setS] = useState(current);
  useEffect(() => {
    const fn = (next: Settings) => setS(next);
    listeners.add(fn);
    return () => {
      listeners.delete(fn);
    };
  }, []);
  return s;
}
