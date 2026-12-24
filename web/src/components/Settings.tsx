import { setSetting, useSettings, type ReadingLayout } from "../lib/settings";
import { Icon } from "./icons";

interface Props {
  onClose: () => void;
  theme: "dark" | "light";
  onToggleTheme: () => void;
  onLogout: () => void;
}

export function Settings({ onClose, theme, onToggleTheme, onLogout }: Props) {
  const settings = useSettings();

  return (
    <div
      className="absolute inset-0 z-50 grid place-items-center bg-black/40 p-4 backdrop-blur-sm"
      onClick={onClose}
    >
      <div
        className="w-full max-w-lg animate-rise overflow-hidden rounded-xl2 border border-border bg-surface shadow-float"
        onClick={(e) => e.stopPropagation()}
      >
        <header className="flex items-center justify-between border-b border-border px-5 py-4">
          <h2 className="text-[15px] font-semibold text-ink">Settings</h2>
          <button
            onClick={onClose}
            className="eth-focus grid h-8 w-8 place-items-center rounded-lg text-ink-mute transition hover:bg-surface-2 hover:text-ink"
            aria-label="Close settings"
          >
            <Icon.Close width={18} height={18} />
          </button>
        </header>

        <div className="space-y-6 px-5 py-5">
          <section>
            <h3 className="text-[13px] font-semibold text-ink">Reading layout</h3>
            <p className="mt-0.5 text-[12.5px] text-ink-mute">
              How a message opens.
            </p>
            <div className="mt-3 grid grid-cols-2 gap-3">
              <LayoutOption
                value="full"
                current={settings.readingLayout}
                title="Full window"
                desc="Message fills the screen"
              />
              <LayoutOption
                value="split"
                current={settings.readingLayout}
                title="Split view"
                desc="List beside the message"
              />
            </div>
          </section>

          <section className="flex items-center justify-between">
            <div>
              <h3 className="text-[13px] font-semibold text-ink">Appearance</h3>
              <p className="mt-0.5 text-[12.5px] text-ink-mute">
                {theme === "dark" ? "Dark" : "Light"} theme
              </p>
            </div>
            <button
              onClick={onToggleTheme}
              className="eth-focus flex items-center gap-2 rounded-lg border border-border bg-surface-2 px-3 py-2 text-[13px] font-medium text-ink-soft transition hover:text-ink"
            >
              {theme === "dark" ? <Icon.Sun width={16} height={16} /> : <Icon.Moon width={16} height={16} />}
              Switch to {theme === "dark" ? "light" : "dark"}
            </button>
          </section>

          <section className="flex items-center justify-between">
            <div className="pr-6">
              <h3 className="text-[13px] font-semibold text-ink">Blend emails into theme</h3>
              <p className="mt-0.5 text-[12.5px] text-ink-mute">
                Strip light backgrounds so HTML mail matches the app. Turn off to
                see each email's original design.
              </p>
            </div>
            <button
              onClick={() => setSetting("blendEmails", !settings.blendEmails)}
              role="switch"
              aria-checked={settings.blendEmails}
              aria-label="Blend emails into theme"
              className={`relative h-6 w-11 shrink-0 rounded-full transition ${
                settings.blendEmails ? "bg-aurora-500" : "bg-border-strong"
              }`}
            >
              <span
                className={`absolute top-0.5 h-5 w-5 rounded-full bg-white transition-all ${
                  settings.blendEmails ? "left-[22px]" : "left-0.5"
                }`}
              />
            </button>
          </section>

          <section className="flex items-center justify-between border-t border-border pt-5">
            <div>
              <h3 className="text-[13px] font-semibold text-ink">Account</h3>
              <p className="mt-0.5 text-[12.5px] text-ink-mute">
                Sign out and clear this session
              </p>
            </div>
            <button
              onClick={onLogout}
              className="eth-focus flex items-center gap-2 rounded-lg border border-red-500/30 bg-red-500/10 px-3 py-2 text-[13px] font-medium text-red-300 transition hover:bg-red-500/20"
            >
              <Icon.Logout width={16} height={16} />
              Sign out
            </button>
          </section>
        </div>
      </div>
    </div>
  );
}

function LayoutOption({
  value,
  current,
  title,
  desc,
}: {
  value: ReadingLayout;
  current: ReadingLayout;
  title: string;
  desc: string;
}) {
  const active = current === value;
  return (
    <button
      onClick={() => setSetting("readingLayout", value)}
      className={`rounded-xl border p-3 text-left transition ${
        active
          ? "border-aurora-400 bg-aurora-500/[0.08] ring-1 ring-aurora-400/40"
          : "border-border bg-surface-2 hover:border-border-strong"
      }`}
    >
      <LayoutPreview variant={value} active={active} />
      <p className="mt-2.5 text-[13px] font-medium text-ink">{title}</p>
      <p className="text-[11.5px] text-ink-mute">{desc}</p>
    </button>
  );
}

/** Tiny wireframe illustrating each layout. */
function LayoutPreview({ variant, active }: { variant: ReadingLayout; active: boolean }) {
  const accent = active ? "bg-aurora-400" : "bg-border-strong";
  const soft = active ? "bg-aurora-400/30" : "bg-border";
  return (
    <div className="flex h-14 gap-1 overflow-hidden rounded-lg border border-border bg-surface p-1">
      <div className={`w-1/5 rounded ${soft}`} />
      {variant === "split" ? (
        <>
          <div className="flex w-1/3 flex-col gap-1 py-0.5">
            <div className={`h-1.5 rounded ${accent}`} />
            <div className={`h-1.5 w-2/3 rounded ${soft}`} />
            <div className={`h-1.5 rounded ${soft}`} />
          </div>
          <div className="flex-1 rounded bg-canvas" />
        </>
      ) : (
        <div className="flex flex-1 flex-col gap-1 rounded bg-canvas p-1">
          <div className={`h-1.5 w-2/3 rounded ${accent}`} />
          <div className={`h-1.5 rounded ${soft}`} />
          <div className={`h-1.5 w-5/6 rounded ${soft}`} />
        </div>
      )}
    </div>
  );
}
