import type { MailboxSummary } from "../types";
import { Icon } from "./icons";
import { Mark } from "./Logo";

interface Props {
  mailboxes: MailboxSummary[];
  active: string;
  onSelect: (path: string) => void;
  onCompose: () => void;
  collapsed: boolean;
}

const ROLE_ORDER = ["inbox", "drafts", "sent", "archive", "junk", "trash"];

function iconFor(role?: string) {
  switch (role) {
    case "inbox":
      return Icon.Inbox;
    case "sent":
      return Icon.Send;
    case "drafts":
      return Icon.Draft;
    case "trash":
      return Icon.Trash;
    case "archive":
      return Icon.Archive;
    case "junk":
      return Icon.Junk;
    default:
      return Icon.Folder;
  }
}

function niceName(m: MailboxSummary) {
  if (m.role) return m.role.charAt(0).toUpperCase() + m.role.slice(1);
  return m.name;
}

export function Sidebar({ mailboxes, active, onSelect, onCompose, collapsed }: Props) {
  const primary = mailboxes
    .filter((m) => m.role && ROLE_ORDER.includes(m.role))
    .sort((a, b) => ROLE_ORDER.indexOf(a.role!) - ROLE_ORDER.indexOf(b.role!));
  const others = mailboxes
    .filter((m) => !m.role || !ROLE_ORDER.includes(m.role))
    .sort((a, b) => a.name.localeCompare(b.name));

  return (
    <aside
      className={`flex h-full shrink-0 flex-col border-r border-border bg-surface transition-all ${
        collapsed ? "w-0 overflow-hidden opacity-0" : "w-64 opacity-100"
      }`}
    >
      <div className="flex items-center gap-2.5 px-5 pb-3 pt-5">
        <Mark size={26} />
        <span className="text-[1.15rem] font-semibold tracking-tight">
          Etha<span className="text-aurora-400">Mail</span>
        </span>
      </div>

      <div className="px-3 pb-2 pt-1">
        <button
          onClick={onCompose}
          className="eth-focus flex w-full items-center justify-center gap-2 rounded-xl bg-aurora-500 py-2.5 text-sm font-semibold text-white shadow-sm transition hover:bg-aurora-400"
        >
          <Icon.Pencil width={18} height={18} /> Compose
        </button>
      </div>

      <nav className="flex-1 overflow-y-auto px-2 py-2">
        {primary.map((m) => (
          <FolderRow key={m.path} m={m} active={active} onSelect={onSelect} />
        ))}
        {others.length > 0 && (
          <>
            <p className="px-3 pb-1 pt-4 text-[11px] font-semibold uppercase tracking-wider text-ink-mute">
              Folders
            </p>
            {others.map((m) => (
              <FolderRow key={m.path} m={m} active={active} onSelect={onSelect} />
            ))}
          </>
        )}
      </nav>
    </aside>
  );
}

function FolderRow({
  m,
  active,
  onSelect,
}: {
  m: MailboxSummary;
  active: string;
  onSelect: (p: string) => void;
}) {
  const I = iconFor(m.role);
  const isActive = active === m.path;
  return (
    <button
      onClick={() => onSelect(m.path)}
      className={`group flex w-full items-center gap-3 rounded-lg px-3 py-2 text-[13.5px] font-medium transition ${
        isActive
          ? "bg-aurora-500/12 text-aurora-300"
          : "text-ink-soft hover:bg-surface-2 hover:text-ink"
      }`}
    >
      <I
        width={18}
        height={18}
        className={isActive ? "text-aurora-400" : "text-ink-mute group-hover:text-ink-soft"}
      />
      <span className="truncate">{niceName(m)}</span>
    </button>
  );
}
