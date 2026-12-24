import { useEffect, useState } from "react";
import type { MessageSummary } from "../types";
import { addressLine, displayNameOf, formatDate, hueFor, initials } from "../lib/format";
import { Icon } from "./icons";

interface Props {
  title: string;
  messages: MessageSummary[];
  selectedUid: number | null;
  loading: boolean;
  searchActive: boolean;
  onOpen: (m: MessageSummary) => void;
  onToggleStar: (m: MessageSummary) => void;
  onRefresh: () => void;
  onSearch: (query: string) => void;
  onClearSearch: () => void;
  onToggleSidebar: () => void;
  isSent: boolean;
}

export function MessageList({
  title,
  messages,
  selectedUid,
  loading,
  searchActive,
  onOpen,
  onToggleStar,
  onRefresh,
  onSearch,
  onClearSearch,
  onToggleSidebar,
  isSent,
}: Props) {
  const [query, setQuery] = useState("");

  // If the parent clears search (e.g. folder change), clear the input too.
  useEffect(() => {
    if (!searchActive && query) setQuery("");
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [searchActive]);

  function submit(e: React.FormEvent) {
    e.preventDefault();
    const q = query.trim();
    if (q) onSearch(q);
  }

  function clear() {
    setQuery("");
    onClearSearch();
  }

  return (
    <div className="flex h-full min-w-0 flex-col border-r border-border bg-surface">
      <header className="flex flex-col gap-2.5 border-b border-border px-3 pb-2.5 pt-3">
        {/* pr reserves room for the top-right account controls floating above. */}
        <div className="flex items-center gap-2 px-1 pr-[92px]">
          <button
            onClick={onToggleSidebar}
            className="eth-focus grid h-9 w-9 place-items-center rounded-lg text-ink-mute transition hover:bg-surface-2 hover:text-ink lg:hidden"
            aria-label="Toggle folders"
          >
            <Icon.Menu width={18} height={18} />
          </button>
          <h1 className="flex-1 truncate text-[15px] font-semibold tracking-tight text-ink">
            {searchActive ? "Search results" : title}
          </h1>
          <span className="text-xs text-ink-mute">{messages.length}</span>
          <button
            onClick={onRefresh}
            className="eth-focus grid h-9 w-9 place-items-center rounded-lg text-ink-mute transition hover:bg-surface-2 hover:text-ink"
            aria-label="Refresh"
          >
            <Icon.Refresh width={17} height={17} className={loading ? "animate-spin" : ""} />
          </button>
        </div>
        <form onSubmit={submit} className="relative">
          <Icon.Search
            width={16}
            height={16}
            className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-ink-mute"
          />
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search mail"
            className="w-full rounded-lg border border-border bg-surface-2 py-2 pl-9 pr-9 text-[13px] text-ink outline-none transition placeholder:text-ink-mute focus:border-aurora-400 focus:ring-2 focus:ring-aurora-400/30"
          />
          {(query || searchActive) && (
            <button
              type="button"
              onClick={clear}
              className="absolute right-2 top-1/2 grid h-6 w-6 -translate-y-1/2 place-items-center rounded text-ink-mute transition hover:bg-surface hover:text-ink"
              aria-label="Clear search"
            >
              <Icon.Close width={15} height={15} />
            </button>
          )}
        </form>
      </header>

      <div className="min-h-0 flex-1 overflow-y-auto">
        {loading && messages.length === 0 && <ListSkeleton />}

        {!loading && messages.length === 0 && (
          <div className="flex h-full flex-col items-center justify-center gap-2 px-6 text-center text-ink-mute">
            {searchActive ? <Icon.Search width={32} height={32} /> : <Icon.Inbox width={34} height={34} />}
            <p className="text-sm">{searchActive ? "No matching messages." : "Nothing here yet."}</p>
          </div>
        )}

        {messages.map((m) => (
          <Row
            key={m.uid}
            m={m}
            selected={selectedUid === m.uid}
            onOpen={onOpen}
            onToggleStar={onToggleStar}
            isSent={isSent}
          />
        ))}
      </div>
    </div>
  );
}

function Row({
  m,
  selected,
  onOpen,
  onToggleStar,
  isSent,
}: {
  m: MessageSummary;
  selected: boolean;
  onOpen: (m: MessageSummary) => void;
  onToggleStar: (m: MessageSummary) => void;
  isSent: boolean;
}) {
  const person = isSent ? m.to[0] : m.from[0];
  const label = isSent ? `To: ${addressLine(m.to) || "—"}` : displayNameOf(person);
  const hue = hueFor(person?.address || label);
  const unread = !m.seen && !isSent;

  return (
    <button
      onClick={() => onOpen(m)}
      className={`group relative flex w-full gap-3 border-b border-border/60 px-4 py-3 text-left transition ${
        selected ? "bg-aurora-500/[0.08]" : "hover:bg-surface-2"
      }`}
    >
      {selected && <span className="absolute inset-y-0 left-0 w-[3px] bg-aurora-400" />}
      {unread && (
        <span className="absolute left-1.5 top-1/2 h-1.5 w-1.5 -translate-y-1/2 rounded-full bg-aurora-400" />
      )}

      <div
        className="mt-0.5 grid h-9 w-9 shrink-0 place-items-center rounded-full text-[12.5px] font-semibold"
        style={{
          backgroundColor: `hsl(${hue} 55% 50% / 0.16)`,
          color: `hsl(${hue} 60% 62%)`,
        }}
      >
        {initials(person)}
      </div>

      <div className="min-w-0 flex-1">
        <div className="flex items-baseline gap-2">
          <span
            className={`min-w-0 flex-1 truncate text-[13.5px] ${
              unread ? "font-semibold text-ink" : "font-medium text-ink-soft"
            }`}
          >
            {label}
          </span>
          <span className="shrink-0 text-[11.5px] text-ink-mute">{formatDate(m.date)}</span>
        </div>
        <div className="mt-0.5 flex items-center gap-1.5">
          <span
            className={`min-w-0 flex-1 truncate text-[13px] ${
              unread ? "font-medium text-ink" : "text-ink-soft"
            }`}
          >
            {m.subject}
          </span>
          {m.hasAttachments && (
            <Icon.Paperclip width={14} height={14} className="shrink-0 text-ink-mute" />
          )}
          <span
            onClick={(e) => {
              e.stopPropagation();
              onToggleStar(m);
            }}
            className={`shrink-0 rounded p-0.5 transition ${
              m.flagged
                ? "text-ember-400"
                : "text-transparent group-hover:text-ink-mute hover:!text-ember-400"
            }`}
            role="button"
            aria-label={m.flagged ? "Unstar" : "Star"}
          >
            {m.flagged ? (
              <Icon.StarFilled width={15} height={15} />
            ) : (
              <Icon.Star width={15} height={15} />
            )}
          </span>
        </div>
        {m.preview && (
          <p className="mt-0.5 truncate text-[12px] text-ink-mute">{m.preview}</p>
        )}
      </div>
    </button>
  );
}

function ListSkeleton() {
  return (
    <div className="space-y-px">
      {Array.from({ length: 8 }).map((_, i) => (
        <div key={i} className="flex gap-3 px-4 py-3.5">
          <div className="h-9 w-9 shrink-0 animate-pulse rounded-full bg-surface-2" />
          <div className="flex-1 space-y-2 py-0.5">
            <div className="h-3 w-1/3 animate-pulse rounded bg-surface-2" />
            <div className="h-3 w-2/3 animate-pulse rounded bg-surface-2" />
          </div>
        </div>
      ))}
    </div>
  );
}
