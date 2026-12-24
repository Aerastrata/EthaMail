import { useRef, useState } from "react";
import { api, ApiError } from "../api";
import { formatSize } from "../lib/format";
import { Icon } from "./icons";

interface PendingAttachment {
  filename: string;
  contentType: string;
  size: number;
  content: string; // base64
}

/** ~20 MB ceiling to keep base64 payloads sane. */
const MAX_ATTACH_BYTES = 20 * 1024 * 1024;

function fileToBase64(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => {
      const result = reader.result as string;
      resolve(result.split(",")[1] || "");
    };
    reader.onerror = () => reject(reader.error);
    reader.readAsDataURL(file);
  });
}

export interface Draft {
  to: string;
  cc: string;
  bcc: string;
  subject: string;
  body: string;
  inReplyTo?: string;
  references?: string;
}

export const emptyDraft: Draft = {
  to: "",
  cc: "",
  bcc: "",
  subject: "",
  body: "",
};

interface Props {
  draft: Draft;
  fromLabel: string;
  onClose: () => void;
  onSent: () => void;
}

export function Compose({ draft, fromLabel, onClose, onSent }: Props) {
  const [d, setD] = useState<Draft>(draft);
  const [showCc, setShowCc] = useState(!!draft.cc || !!draft.bcc);
  const [minimized, setMinimized] = useState(false);
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [attachments, setAttachments] = useState<PendingAttachment[]>([]);
  const fileInput = useRef<HTMLInputElement>(null);

  const set = <K extends keyof Draft>(k: K, v: Draft[K]) => setD((p) => ({ ...p, [k]: v }));

  async function addFiles(files: FileList | null) {
    if (!files) return;
    const next: PendingAttachment[] = [];
    for (const file of Array.from(files)) {
      if (file.size > MAX_ATTACH_BYTES) {
        setError(`"${file.name}" is larger than 20 MB.`);
        continue;
      }
      next.push({
        filename: file.name,
        contentType: file.type || "application/octet-stream",
        size: file.size,
        content: await fileToBase64(file),
      });
    }
    if (next.length) setAttachments((prev) => [...prev, ...next]);
    if (fileInput.current) fileInput.current.value = "";
  }

  async function send() {
    if (!d.to.trim()) {
      setError("Add at least one recipient.");
      return;
    }
    setError(null);
    setSending(true);
    try {
      await api.send({
        to: d.to.trim(),
        cc: d.cc.trim() || undefined,
        bcc: d.bcc.trim() || undefined,
        subject: d.subject.trim() || "(no subject)",
        text: d.body,
        html: bodyToHtml(d.body),
        inReplyTo: d.inReplyTo,
        references: d.references,
        attachments: attachments.map((a) => ({
          filename: a.filename,
          contentType: a.contentType,
          content: a.content,
        })),
      });
      onSent();
    } catch (err) {
      setError((err as ApiError).message);
      setSending(false);
    }
  }

  return (
    <div
      className={`absolute z-40 flex flex-col overflow-hidden rounded-t-xl2 border border-border bg-raised shadow-float transition-all ${
        minimized
          ? "bottom-0 right-4 h-12 w-80"
          : "bottom-0 right-4 h-[560px] max-h-[calc(100%-1rem)] w-[min(94%,600px)]"
      }`}
    >
      <header className="flex items-center gap-2 bg-surface-2 px-4 py-2.5">
        <span className="flex-1 truncate text-[13px] font-semibold text-ink">
          {d.subject.trim() || "New message"}
        </span>
        <button
          onClick={() => setMinimized((m) => !m)}
          className="grid h-7 w-7 place-items-center rounded text-ink-mute transition hover:bg-surface hover:text-ink"
          aria-label="Minimize"
        >
          <Icon.Minus width={16} height={16} />
        </button>
        <button
          onClick={onClose}
          className="grid h-7 w-7 place-items-center rounded text-ink-mute transition hover:bg-surface hover:text-ink"
          aria-label="Discard"
        >
          <Icon.Close width={16} height={16} />
        </button>
      </header>

      {!minimized && (
        <>
          <div className="flex flex-col divide-y divide-border px-4">
            <div className="flex items-center py-2 text-[13px]">
              <span className="w-12 shrink-0 text-ink-mute">From</span>
              <span className="truncate text-ink-soft">{fromLabel}</span>
            </div>
            <RecipientRow
              label="To"
              value={d.to}
              onChange={(v) => set("to", v)}
              trailing={
                !showCc && (
                  <button
                    onClick={() => setShowCc(true)}
                    className="text-[12px] font-medium text-ink-mute hover:text-ink-soft"
                  >
                    Cc/Bcc
                  </button>
                )
              }
            />
            {showCc && (
              <>
                <RecipientRow label="Cc" value={d.cc} onChange={(v) => set("cc", v)} />
                <RecipientRow label="Bcc" value={d.bcc} onChange={(v) => set("bcc", v)} />
              </>
            )}
            <div className="flex items-center py-2 text-[13px]">
              <span className="w-12 shrink-0 text-ink-mute">Subject</span>
              <input
                value={d.subject}
                onChange={(e) => set("subject", e.target.value)}
                placeholder="Subject"
                className="flex-1 bg-transparent text-ink outline-none placeholder:text-ink-mute"
              />
            </div>
          </div>

          <textarea
            value={d.body}
            onChange={(e) => set("body", e.target.value)}
            placeholder="Write your message…"
            className="min-h-0 flex-1 resize-none bg-transparent px-4 py-3 text-[14px] leading-relaxed text-ink outline-none placeholder:text-ink-mute"
          />

          {attachments.length > 0 && (
            <div className="flex flex-wrap gap-2 px-4 pb-1 pt-1">
              {attachments.map((a, i) => (
                <span
                  key={i}
                  className="flex items-center gap-2 rounded-lg border border-border bg-surface-2 py-1 pl-2.5 pr-1.5 text-[12px]"
                >
                  <Icon.Paperclip width={13} height={13} className="text-aurora-400" />
                  <span className="max-w-[140px] truncate text-ink">{a.filename}</span>
                  <span className="text-ink-mute">{formatSize(a.size)}</span>
                  <button
                    onClick={() => setAttachments((prev) => prev.filter((_, j) => j !== i))}
                    className="grid h-5 w-5 place-items-center rounded text-ink-mute transition hover:bg-surface hover:text-ink"
                    aria-label={`Remove ${a.filename}`}
                  >
                    <Icon.Close width={13} height={13} />
                  </button>
                </span>
              ))}
            </div>
          )}

          {error && (
            <p className="mx-4 mb-2 rounded-lg bg-red-500/10 px-3 py-2 text-[12.5px] text-red-300">
              {error}
            </p>
          )}

          <footer className="flex items-center gap-2 border-t border-border px-4 py-3">
            <button
              onClick={send}
              disabled={sending}
              className="eth-focus flex items-center gap-2 rounded-lg bg-aurora-500 px-4 py-2 text-[13px] font-semibold text-white transition hover:bg-aurora-400 disabled:opacity-60"
            >
              {sending ? (
                <>
                  <span className="h-3.5 w-3.5 animate-spin rounded-full border-2 border-white/40 border-t-white" />
                  Sending…
                </>
              ) : (
                <>
                  <Icon.Send width={16} height={16} /> Send
                </>
              )}
            </button>
            <input
              ref={fileInput}
              type="file"
              multiple
              hidden
              onChange={(e) => addFiles(e.target.files)}
            />
            <button
              onClick={() => fileInput.current?.click()}
              className="grid h-9 w-9 place-items-center rounded-lg text-ink-mute transition hover:bg-surface-2 hover:text-ink"
              aria-label="Attach files"
              title="Attach files"
            >
              <Icon.Paperclip width={18} height={18} />
            </button>
            <div className="flex-1" />
            <button
              onClick={onClose}
              className="grid h-9 w-9 place-items-center rounded-lg text-ink-mute transition hover:bg-surface-2 hover:text-ink"
              aria-label="Discard"
            >
              <Icon.Trash width={17} height={17} />
            </button>
          </footer>
        </>
      )}
    </div>
  );
}

function RecipientRow({
  label,
  value,
  onChange,
  trailing,
}: {
  label: string;
  value: string;
  onChange: (v: string) => void;
  trailing?: React.ReactNode;
}) {
  return (
    <div className="flex items-center py-2 text-[13px]">
      <span className="w-12 shrink-0 text-ink-mute">{label}</span>
      <input
        value={value}
        onChange={(e) => onChange(e.target.value)}
        placeholder="name@example.com"
        className="flex-1 bg-transparent text-ink outline-none placeholder:text-ink-mute"
      />
      {trailing}
    </div>
  );
}

function bodyToHtml(body: string): string {
  const escaped = body
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
  const withLinks = escaped.replace(
    /(https?:\/\/[^\s<]+)/g,
    (u) => `<a href="${u}">${u}</a>`,
  );
  return `<div style="font-family:Inter,-apple-system,system-ui,sans-serif;font-size:14px;line-height:1.6;white-space:pre-wrap">${withLinks}</div>`;
}
