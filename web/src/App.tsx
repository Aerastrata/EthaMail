import { useCallback, useEffect, useRef, useState } from "react";
import { api, getRemembered, getToken, setRemembered, setToken } from "./api";
import type { MailboxSummary, MessageDetail, MessageSummary, SessionInfo } from "./types";
import { useTheme } from "./lib/theme";
import { useSettings } from "./lib/settings";
import { addressLine, formatFullDate, fullAddress } from "./lib/format";
import { ConnectScreen } from "./components/ConnectScreen";
import { Sidebar } from "./components/Sidebar";
import { MessageList } from "./components/MessageList";
import { ReadingPane } from "./components/ReadingPane";
import { Compose, emptyDraft, type Draft } from "./components/Compose";
import { Settings } from "./components/Settings";
import { Icon } from "./components/icons";

const SENT_ROLES = new Set(["sent", "drafts"]);

/**
 * Full-viewport, edge-to-edge frame: the app owns the whole screen (100dvh, no
 * page scroll). Panes and overlays manage their own bounds inside it.
 */
function Shell({ children }: { children: React.ReactNode }) {
  return (
    <div className="h-[100dvh] w-screen overflow-hidden bg-canvas">{children}</div>
  );
}

export default function App() {
  const { theme, toggle } = useTheme();
  const settings = useSettings();
  const [session, setSession] = useState<SessionInfo | null>(null);
  const [ready, setReady] = useState(false);

  const [mailboxes, setMailboxes] = useState<MailboxSummary[]>([]);
  const [active, setActive] = useState<string>("INBOX");
  const [messages, setMessages] = useState<MessageSummary[]>([]);
  const [listLoading, setListLoading] = useState(false);

  const [selected, setSelected] = useState<MessageDetail | null>(null);
  const [selectedUid, setSelectedUid] = useState<number | null>(null);
  const [msgLoading, setMsgLoading] = useState(false);
  // Latest message open request; older responses are ignored so a slow fetch
  // can't overwrite the message the user clicked after it.
  const openSeq = useRef(0);

  const [draft, setDraft] = useState<Draft | null>(null);
  const [sidebarCollapsed, setSidebarCollapsed] = useState(false);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [searchActive, setSearchActive] = useState(false);
  const [banner, setBanner] = useState<string | null>(null);

  const activeMailbox = mailboxes.find((m) => m.path === active);
  const isSentView = SENT_ROLES.has(activeMailbox?.role || "");
  const trashPath = mailboxes.find((m) => m.role === "trash")?.path;
  const archivePath = mailboxes.find((m) => m.role === "archive")?.path;

  // Restore the session on load. Prefer remembered credentials so we stay
  // signed in across reloads AND server restarts (which drop in-memory sessions).
  useEffect(() => {
    let cancelled = false;
    async function boot() {
      const remembered = getRemembered();
      if (remembered) {
        try {
          const s = await api.connect(remembered);
          if (cancelled) return;
          setToken(s.token);
          setSession(s);
          setReady(true);
          return;
        } catch {
          // Credentials no longer work — fall through to the sign-in screen.
          setRemembered(null);
          setToken(null);
        }
      }
      const token = getToken();
      if (token) {
        try {
          await api.mailboxes();
          let email = "your mailbox";
          try {
            email = (await api.me()).email;
          } catch {
            /* keep placeholder */
          }
          if (!cancelled) setSession({ token, account: { email } });
        } catch {
          setToken(null);
        }
      }
      if (!cancelled) setReady(true);
    }
    boot();
    return () => {
      cancelled = true;
    };
  }, []);

  const loadMailboxes = useCallback(async () => {
    const r = await api.mailboxes();
    setMailboxes(r.mailboxes);
    const inbox = r.mailboxes.find((m) => m.role === "inbox");
    if (inbox) setActive(inbox.path);
  }, []);

  const loadMessages = useCallback(
    async (mailbox: string) => {
      setListLoading(true);
      try {
        const r = await api.messages(mailbox, 0);
        setMessages(r.messages);
      } catch (e) {
        setBanner((e as Error).message);
      } finally {
        setListLoading(false);
      }
    },
    [],
  );

  // When session established, load folders once.
  useEffect(() => {
    if (session) loadMailboxes().catch((e) => setBanner((e as Error).message));
  }, [session, loadMailboxes]);

  // When the active folder changes, load its messages and clear reading/search.
  useEffect(() => {
    if (session) {
      openSeq.current++;
      setSelected(null);
      setSelectedUid(null);
      setSearchActive(false);
      loadMessages(active);
    }
  }, [active, session, loadMessages]);

  async function runSearch(query: string) {
    setSearchActive(true);
    setSelected(null);
    setSelectedUid(null);
    setListLoading(true);
    try {
      const r = await api.search(active, query);
      setMessages(r.messages);
    } catch (e) {
      setBanner((e as Error).message);
    } finally {
      setListLoading(false);
    }
  }

  function clearSearch() {
    setSearchActive(false);
    loadMessages(active);
  }

  async function openMessage(m: MessageSummary) {
    const seq = ++openSeq.current;
    setSelectedUid(m.uid);
    setMsgLoading(true);
    try {
      const detail = await api.message(m.uid, active);
      if (seq !== openSeq.current) return;
      setSelected(detail);
      if (!m.seen && !isSentView) {
        // Optimistically mark read.
        setMessages((list) =>
          list.map((x) => (x.uid === m.uid ? { ...x, seen: true } : x)),
        );
        api.flag(m.uid, active, "\\Seen", true).catch(() => {});
      }
    } catch (e) {
      if (seq === openSeq.current) setBanner((e as Error).message);
    } finally {
      if (seq === openSeq.current) setMsgLoading(false);
    }
  }

  function toggleStar(m: MessageSummary | MessageDetail) {
    const next = !m.flagged;
    setMessages((list) =>
      list.map((x) => (x.uid === m.uid ? { ...x, flagged: next } : x)),
    );
    if (selected?.uid === m.uid) setSelected({ ...selected, flagged: next });
    api.flag(m.uid, active, "\\Flagged", next).catch(() => {});
  }

  async function moveOut(m: MessageDetail, target?: string, verb = "moved") {
    if (!target) {
      setBanner("No destination folder available for that action.");
      return;
    }
    setMessages((list) => list.filter((x) => x.uid !== m.uid));
    if (selected?.uid === m.uid) {
      setSelected(null);
      setSelectedUid(null);
    }
    try {
      await api.move(m.uid, active, target);
      setBanner(`Message ${verb}.`);
    } catch (e) {
      setBanner((e as Error).message);
      loadMessages(active);
    }
  }

  function startCompose() {
    setDraft({ ...emptyDraft });
  }

  function startReply(m: MessageDetail, all: boolean) {
    const from = m.from[0];
    const to = fullAddress(from);
    const others = all
      ? [...m.to, ...m.cc]
          .map((a) => a.address)
          .filter((a): a is string => !!a && a !== from?.address)
          .join(", ")
      : "";
    setDraft({
      ...emptyDraft,
      to,
      cc: others,
      subject: m.subject.replace(/^(re:\s*)+/i, "").length
        ? /^re:/i.test(m.subject)
          ? m.subject
          : `Re: ${m.subject}`
        : `Re: ${m.subject}`,
      body: quote(m),
      inReplyTo: m.messageId,
      references: m.messageId,
    });
  }

  function startForward(m: MessageDetail) {
    setDraft({
      ...emptyDraft,
      subject: /^fwd:/i.test(m.subject) ? m.subject : `Fwd: ${m.subject}`,
      body: forwardBody(m),
    });
  }

  function logout() {
    api.logout();
    setToken(null);
    setRemembered(null); // forget the saved credentials; keep server settings
    setSession(null);
    setMailboxes([]);
    setMessages([]);
    setSelected(null);
  }

  useEffect(() => {
    if (!banner) return;
    const t = setTimeout(() => setBanner(null), 3500);
    return () => clearTimeout(t);
  }, [banner]);

  if (!ready) {
    return (
      <Shell>
        <div className="grid h-full place-items-center bg-canvas">
          <span className="h-6 w-6 animate-spin rounded-full border-2 border-aurora-400/40 border-t-aurora-400" />
        </div>
      </Shell>
    );
  }

  if (!session) {
    return (
      <Shell>
        <ConnectScreen
          theme={theme}
          onToggleTheme={toggle}
          onConnected={(s) => setSession(s)}
        />
      </Shell>
    );
  }

  const title = activeMailbox
    ? activeMailbox.role
      ? activeMailbox.role.charAt(0).toUpperCase() + activeMailbox.role.slice(1)
      : activeMailbox.name
    : "Inbox";

  const reading = selected || msgLoading;
  const split = settings.readingLayout === "split";
  // In "full" mode an opened message takes over the whole area (list hidden) at
  // every width. In "split" mode the list stays pinned beside it on xl+.
  const listClass = split
    ? reading
      ? "hidden xl:flex xl:w-[380px] xl:shrink-0"
      : "flex flex-1 xl:flex-none xl:w-[380px] xl:shrink-0"
    : reading
      ? "hidden"
      : "flex flex-1";
  const readingClass = split
    ? reading
      ? "flex"
      : "hidden xl:flex"
    : reading
      ? "flex"
      : "hidden";

  return (
    <Shell>
    <div className="relative flex h-full overflow-hidden bg-canvas text-ink">
      <Sidebar
        mailboxes={mailboxes}
        active={active}
        onSelect={setActive}
        onCompose={startCompose}
        collapsed={sidebarCollapsed}
      />

      <div className="flex min-w-0 flex-1">
        <div className={`min-w-0 flex-col ${listClass}`}>
          <MessageList
            title={title}
            messages={messages}
            selectedUid={selectedUid}
            loading={listLoading}
            searchActive={searchActive}
            onOpen={openMessage}
            onToggleStar={toggleStar}
            onRefresh={() => (searchActive ? undefined : loadMessages(active))}
            onSearch={runSearch}
            onClearSearch={clearSearch}
            onToggleSidebar={() => setSidebarCollapsed((c) => !c)}
            isSent={isSentView}
          />
        </div>

        <div className={`min-w-0 flex-1 ${readingClass}`}>
          <ReadingPane
            message={selected}
            loading={msgLoading}
            isSent={isSentView}
            mailbox={active}
            theme={theme}
            fullBleed={!split}
            onReply={startReply}
            onForward={startForward}
            onArchive={(m) => moveOut(m, archivePath, "archived")}
            onDelete={(m) => moveOut(m, trashPath, "moved to Trash")}
            onToggleStar={toggleStar}
            onClose={() => {
              openSeq.current++;
              setMsgLoading(false);
              setSelected(null);
              setSelectedUid(null);
            }}
          />
        </div>
      </div>

      {/* Persistent account controls, top-right, above the panes. */}
      <div className="absolute right-3 top-2.5 z-30 flex items-center gap-1.5">
        <button
          onClick={() => setSettingsOpen(true)}
          aria-label="Settings"
          title="Settings"
          className="eth-focus grid h-9 w-9 place-items-center rounded-full border border-border bg-surface/80 text-ink-soft backdrop-blur transition hover:text-ink"
        >
          <Icon.Gear width={18} height={18} />
        </button>
        <button
          onClick={() => setSettingsOpen(true)}
          title={session.account.email}
          aria-label="Account"
          className="eth-focus grid h-9 w-9 place-items-center rounded-full bg-aurora-500/20 text-[12.5px] font-semibold text-aurora-300 ring-1 ring-inset ring-aurora-400/30 transition hover:bg-aurora-500/30"
        >
          {session.account.email.slice(0, 2).toUpperCase()}
        </button>
      </div>

      {settingsOpen && (
        <Settings
          onClose={() => setSettingsOpen(false)}
          theme={theme}
          onToggleTheme={toggle}
          onLogout={logout}
        />
      )}

      {banner && (
        <div className="absolute bottom-5 left-1/2 z-50 -translate-x-1/2 animate-rise rounded-full border border-border bg-raised px-4 py-2 text-[13px] text-ink shadow-float">
          {banner}
        </div>
      )}

      {draft && (
        <Compose
          draft={draft}
          fromLabel={session.account.email}
          onClose={() => setDraft(null)}
          onSent={() => {
            setDraft(null);
            setBanner("Message sent.");
          }}
        />
      )}
    </div>
    </Shell>
  );
}

function quote(m: MessageDetail): string {
  const when = formatFullDate(m.date);
  const who = addressLine(m.from) || "someone";
  const text = m.text || "";
  const quoted = text
    .split("\n")
    .map((l) => `> ${l}`)
    .join("\n");
  return `\n\nOn ${when}, ${who} wrote:\n${quoted}\n`;
}

function forwardBody(m: MessageDetail): string {
  return [
    "\n\n---------- Forwarded message ----------",
    `From: ${addressLine(m.from)}`,
    `Date: ${formatFullDate(m.date)}`,
    `Subject: ${m.subject}`,
    `To: ${addressLine(m.to)}`,
    "",
    m.text || "",
  ].join("\n");
}
