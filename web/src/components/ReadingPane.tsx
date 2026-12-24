import { useEffect, useMemo, useRef, useState } from "react";
import { api } from "../api";
import { useSettings } from "../lib/settings";
import type { MessageDetail } from "../types";

/** Parse a CSS rgb()/rgba() string into components. */
function parseRGB(s: string): { r: number; g: number; b: number; a: number } | null {
  const m = s.match(/rgba?\(([^)]+)\)/);
  if (!m) return null;
  const p = m[1].split(",").map((x) => parseFloat(x));
  if (p.length < 3) return null;
  return { r: p[0], g: p[1], b: p[2], a: p[3] === undefined ? 1 : p[3] };
}

/** Perceptual luminance 0..1. */
function lum(c: { r: number; g: number; b: number }): number {
  return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) / 255;
}

/**
 * Round the corners of images, videos and background-image blocks. Uses
 * !important inline so it beats any `border-radius:0` the email sets inline.
 * Runs regardless of the blend setting.
 */
function roundMedia(doc: Document): void {
  const win = doc.defaultView;
  if (!win) return;
  const R = "12px";
  doc.querySelectorAll<HTMLElement>("img, video, picture").forEach((el) => {
    el.style.setProperty("border-radius", R, "important");
  });
  doc.querySelectorAll<HTMLElement>("*").forEach((el) => {
    const bi = win.getComputedStyle(el).backgroundImage;
    if (bi && bi !== "none" && bi.includes("url(")) {
      // border-radius clips the background paint on its own — no overflow:hidden,
      // which could clip legitimate overflowing child content.
      el.style.setProperty("border-radius", R, "important");
    }
  });
}

/**
 * "Dark-mode for email": strip light backgrounds so the message blends into the
 * app canvas, and lighten dark text that ends up on a dark background. Colored
 * buttons/badges and their text are preserved. Runs from the parent on the
 * (same-origin, script-free) iframe document.
 */
function blendEmail(doc: Document, lightInk: string, linkColor: string): void {
  const win = doc.defaultView;
  if (!win) return;
  const all = Array.from(doc.querySelectorAll<HTMLElement>("*"));

  // Pass 1 — neutralize near-white/near-light backgrounds.
  doc.documentElement.style.background = "transparent";
  if (doc.body) doc.body.style.background = "transparent";
  for (const el of all) {
    const bg = parseRGB(win.getComputedStyle(el).backgroundColor);
    if (bg && bg.a > 0.05 && lum(bg) > 0.82) {
      el.style.setProperty("background-color", "transparent", "important");
    }
  }

  // Pass 2 — lighten dark text sitting on a (now) dark background.
  for (const el of all) {
    let hasText = false;
    for (const n of Array.from(el.childNodes)) {
      if (n.nodeType === 3 && n.textContent && n.textContent.trim()) {
        hasText = true;
        break;
      }
    }
    if (!hasText) continue;

    const col = parseRGB(win.getComputedStyle(el).color);
    if (!col || col.a === 0 || lum(col) >= 0.55) continue;

    // Find the nearest ancestor with a real background after pass 1.
    let node: HTMLElement | null = el;
    let bgLum: number | null = null;
    while (node && node !== doc.documentElement) {
      const b = parseRGB(win.getComputedStyle(node).backgroundColor);
      if (b && b.a > 0.05) {
        bgLum = lum(b);
        break;
      }
      node = node.parentElement;
    }
    if (bgLum === null || bgLum < 0.5) {
      el.style.setProperty(
        "color",
        el.tagName === "A" ? linkColor : lightInk,
        "important",
      );
    }
  }
}
import {
  addressLine,
  displayNameOf,
  formatFullDate,
  formatSize,
  hueFor,
  initials,
} from "../lib/format";
import { Icon } from "./icons";

interface Props {
  message: MessageDetail | null;
  loading: boolean;
  isSent: boolean;
  mailbox: string;
  theme: "dark" | "light";
  /** When true (full-window layout) the back button always shows and content
   *  is given a little more breathing room. */
  fullBleed?: boolean;
  onReply: (m: MessageDetail, all: boolean) => void;
  onForward: (m: MessageDetail) => void;
  onArchive: (m: MessageDetail) => void;
  onDelete: (m: MessageDetail) => void;
  onToggleStar: (m: MessageDetail) => void;
  onClose: () => void;
}

export function ReadingPane(props: Props) {
  const { message, loading } = props;

  if (loading) {
    return (
      <Wrap>
        <div className="mx-auto w-full max-w-3xl animate-pulse space-y-4 p-8">
          <div className="h-6 w-2/3 rounded bg-surface-2" />
          <div className="h-10 w-full rounded bg-surface-2" />
          <div className="mt-6 space-y-2">
            {Array.from({ length: 6 }).map((_, i) => (
              <div key={i} className="h-3 w-full rounded bg-surface-2" />
            ))}
          </div>
        </div>
      </Wrap>
    );
  }

  if (!message) {
    return (
      <Wrap>
        <div className="flex h-full flex-col items-center justify-center gap-3 text-ink-mute">
          <div className="grid h-16 w-16 place-items-center rounded-2xl bg-surface-2">
            <Icon.Inbox width={30} height={30} />
          </div>
          <p className="text-sm">Select a message to read</p>
        </div>
      </Wrap>
    );
  }

  return <MessageView key={message.uid} {...props} message={message} />;
}

function MessageView({
  message,
  isSent,
  mailbox,
  theme,
  fullBleed,
  onReply,
  onForward,
  onArchive,
  onDelete,
  onToggleStar,
  onClose,
}: Props & { message: MessageDetail }) {
  const person = isSent ? message.to[0] : message.from[0];
  const hue = hueFor(person?.address || displayNameOf(person));

  return (
    <Wrap>
      <div className="flex items-center gap-1 border-b border-border px-3 py-2">
        <button
          onClick={onClose}
          className={`eth-focus grid h-9 w-9 place-items-center rounded-lg text-ink-mute transition hover:bg-surface-2 hover:text-ink ${
            fullBleed ? "" : "xl:hidden"
          }`}
          aria-label="Back"
        >
          <Icon.ChevronLeft width={19} height={19} />
        </button>
        <ToolBtn label="Reply" onClick={() => onReply(message, false)}>
          <Icon.Reply width={18} height={18} />
        </ToolBtn>
        <ToolBtn label="Reply all" onClick={() => onReply(message, true)}>
          <Icon.ReplyAll width={18} height={18} />
        </ToolBtn>
        <ToolBtn label="Forward" onClick={() => onForward(message)}>
          <Icon.Forward width={18} height={18} />
        </ToolBtn>
        <div className="mx-1 h-5 w-px bg-border" />
        <ToolBtn label="Archive" onClick={() => onArchive(message)}>
          <Icon.Archive width={18} height={18} />
        </ToolBtn>
        <ToolBtn label="Delete" onClick={() => onDelete(message)}>
          <Icon.Trash width={18} height={18} />
        </ToolBtn>
        <ToolBtn
          label={message.flagged ? "Unstar" : "Star"}
          onClick={() => onToggleStar(message)}
          active={message.flagged}
        >
          {message.flagged ? (
            <Icon.StarFilled width={18} height={18} />
          ) : (
            <Icon.Star width={18} height={18} />
          )}
        </ToolBtn>
      </div>

      <div className="min-h-0 flex-1 overflow-y-auto">
        <div className={`mx-auto w-full px-6 py-6 ${fullBleed ? "max-w-4xl" : "max-w-3xl"}`}>
          <h1 className="text-[22px] font-semibold leading-snug tracking-tight text-ink">
            {message.subject}
          </h1>

          <div className="mt-5 flex items-start gap-3">
            <div
              className="grid h-11 w-11 shrink-0 place-items-center rounded-full text-sm font-semibold"
              style={{
                backgroundColor: `hsl(${hue} 55% 50% / 0.16)`,
                color: `hsl(${hue} 60% 62%)`,
              }}
            >
              {initials(person)}
            </div>
            <div className="min-w-0 flex-1">
              <div className="flex flex-wrap items-baseline gap-x-2">
                <span className="text-[14px] font-semibold text-ink">
                  {displayNameOf(person)}
                </span>
                <span className="text-[12.5px] text-ink-mute">
                  {person?.address}
                </span>
              </div>
              <p className="mt-0.5 text-[12.5px] text-ink-soft">
                to {addressLine(message.to) || "you"}
                {message.cc.length > 0 && `, cc ${addressLine(message.cc)}`}
              </p>
            </div>
            <span className="shrink-0 pt-0.5 text-[12px] text-ink-mute">
              {formatFullDate(message.date)}
            </span>
          </div>

          <div className="mt-6">
            <Body message={message} theme={theme} />
          </div>

          {message.attachments.length > 0 && (
            <div className="mt-8 border-t border-border pt-5">
              <p className="mb-3 flex items-center gap-1.5 text-[12.5px] font-medium text-ink-soft">
                <Icon.Paperclip width={15} height={15} />
                {message.attachments.length} attachment
                {message.attachments.length > 1 ? "s" : ""}
              </p>
              <div className="flex flex-wrap gap-2">
                {message.attachments.map((a, i) => (
                  <button
                    key={i}
                    onClick={() =>
                      api
                        .downloadAttachment(message.uid, mailbox, i, a.filename)
                        .catch(() => {})
                    }
                    title={`Download ${a.filename}`}
                    className="group flex items-center gap-2.5 rounded-xl border border-border bg-surface-2 px-3 py-2 text-left transition hover:border-aurora-400/50 hover:bg-aurora-500/[0.06]"
                  >
                    <div className="grid h-8 w-8 place-items-center rounded-lg bg-aurora-500/12 text-aurora-400">
                      <Icon.Paperclip width={16} height={16} />
                    </div>
                    <div className="min-w-0">
                      <p className="max-w-[180px] truncate text-[12.5px] font-medium text-ink">
                        {a.filename}
                      </p>
                      <p className="text-[11px] text-ink-mute">
                        {formatSize(a.size)}
                        <span className="text-aurora-400 opacity-0 transition group-hover:opacity-100">
                          {" "}· Download
                        </span>
                      </p>
                    </div>
                  </button>
                ))}
              </div>
            </div>
          )}
        </div>
      </div>
    </Wrap>
  );
}

/** Renders HTML email inside a sandboxed iframe (no scripts) sized to content. */
function Body({ message, theme }: { message: MessageDetail; theme: "dark" | "light" }) {
  const ref = useRef<HTMLIFrameElement>(null);
  const [height, setHeight] = useState(200);
  const { blendEmails } = useSettings();
  const blend = blendEmails && !!message.html;
  const lightInk = theme === "dark" ? "#d7dfdf" : "#1a2426";
  const linkColor = theme === "dark" ? "#57dcc1" : "#0a8676";

  const srcDoc = useMemo(() => {
    const ink = theme === "dark" ? "#e8f0f0" : "#121c1e";
    const link = theme === "dark" ? "#57dcc1" : "#0a8676";
    if (message.html) {
      return `<!doctype html><html><head><meta charset="utf-8"><base target="_blank">
        <style>
          :root{color-scheme:${theme};}
          html,body{margin:0;padding:0;background:transparent;color:${ink};
            font-family:Inter,-apple-system,BlinkMacSystemFont,'Segoe UI',system-ui,sans-serif;
            font-size:14px;line-height:1.6;word-break:break-word;}
          a{color:${link};}
          img{max-width:100%;height:auto;border-radius:12px;}
          table{max-width:100%;}
          *{max-width:100%;box-sizing:border-box;}
          blockquote{border-left:3px solid ${link}55;margin:0 0 0 2px;padding-left:12px;color:${ink}aa;}
        </style></head><body>${message.html}</body></html>`;
    }
    const text = (message.text || "(no content)")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;");
    return `<!doctype html><html><head><meta charset="utf-8"><base target="_blank">
      <style>:root{color-scheme:${theme};}body{margin:0;color:${ink};
        font-family:Inter,-apple-system,system-ui,sans-serif;font-size:14px;line-height:1.6;
        white-space:pre-wrap;word-break:break-word;}a{color:${link};}</style></head>
      <body>${linkify(text)}</body></html>`;
  }, [message.html, message.text, theme]);

  useEffect(() => {
    const iframe = ref.current;
    if (!iframe) return;
    let ro: ResizeObserver | undefined;
    const timers: ReturnType<typeof setTimeout>[] = [];

    // Grow the iframe to fit its full content so the email flows on the page
    // with no inner scrollbar. The page/reading-pane provides the scroll.
    const measure = () => {
      try {
        const doc = iframe.contentDocument;
        if (!doc) return;
        const h = Math.max(
          doc.documentElement?.scrollHeight || 0,
          doc.body?.scrollHeight || 0,
        );
        if (h > 0) setHeight(h + 4);
      } catch {
        /* cross-origin guard */
      }
    };

    const onLoad = () => {
      try {
        const doc = iframe.contentDocument;
        if (doc) {
          roundMedia(doc);
          if (blend) blendEmail(doc, lightInk, linkColor);
        }
      } catch {
        /* ignore */
      }
      measure();
      try {
        const doc = iframe.contentDocument;
        if (doc && "ResizeObserver" in window) {
          ro = new ResizeObserver(measure);
          ro.observe(doc.documentElement);
          if (doc.body) ro.observe(doc.body);
        }
        // Re-measure as each image finishes loading (newsletters lazy-size).
        doc?.querySelectorAll("img").forEach((img) => {
          if (!(img as HTMLImageElement).complete) {
            img.addEventListener("load", measure, { once: true });
            img.addEventListener("error", measure, { once: true });
          }
        });
      } catch {
        /* ignore */
      }
      // Catch late layout shifts (web fonts, slow images).
      for (const d of [150, 500, 1200]) timers.push(setTimeout(measure, d));
    };

    iframe.addEventListener("load", onLoad);
    timers.push(setTimeout(onLoad, 60));
    return () => {
      iframe.removeEventListener("load", onLoad);
      timers.forEach(clearTimeout);
      ro?.disconnect();
    };
  }, [srcDoc, blend, lightInk, linkColor]);

  return (
    <iframe
      ref={ref}
      // Remount when blend toggles so the original srcDoc is restored fresh.
      key={blend ? "blend" : "orig"}
      title="Message body"
      // allow-same-origin lets us measure the content height, but WITHOUT
      // allow-scripts so the email's own JavaScript can never execute.
      sandbox="allow-same-origin allow-popups allow-popups-to-escape-sandbox"
      srcDoc={srcDoc}
      scrolling="no"
      className="w-full"
      style={{ height, border: "none", overflow: "hidden" }}
    />
  );
}

function linkify(text: string): string {
  return text.replace(
    /(https?:\/\/[^\s<]+)/g,
    (u) => `<a href="${u}" target="_blank" rel="noopener noreferrer">${u}</a>`,
  );
}

function Wrap({ children }: { children: React.ReactNode }) {
  return <div className="flex h-full min-w-0 flex-1 flex-col bg-canvas">{children}</div>;
}

function ToolBtn({
  children,
  label,
  onClick,
  active,
}: {
  children: React.ReactNode;
  label: string;
  onClick: () => void;
  active?: boolean;
}) {
  return (
    <button
      onClick={onClick}
      title={label}
      aria-label={label}
      className={`eth-focus grid h-9 w-9 place-items-center rounded-lg transition hover:bg-surface-2 ${
        active ? "text-ember-400" : "text-ink-soft hover:text-ink"
      }`}
    >
      {children}
    </button>
  );
}
