import { useMemo, useState } from "react";
import { api, ApiError, getSavedServer, rememberLogin, setToken, type ConnectPayload } from "../api";
import { PROVIDERS, presetForEmail, type ProviderPreset } from "../lib/providers";
import type { SessionInfo } from "../types";
import { Wordmark } from "./Logo";
import { Icon } from "./icons";

interface Props {
  onConnected: (s: SessionInfo) => void;
  onToggleTheme: () => void;
  theme: "dark" | "light";
}

const empty = {
  email: "",
  displayName: "",
  password: "",
  imapHost: "",
  imapPort: 993,
  imapSecure: true,
  smtpHost: "",
  smtpPort: 465,
  smtpSecure: true,
};

export function ConnectScreen({ onConnected, onToggleTheme, theme }: Props) {
  // Pre-fill saved server settings (host/port/email) — password is never kept.
  const [form, setForm] = useState(() => {
    const saved = getSavedServer();
    if (!saved) return { ...empty };
    return {
      ...empty,
      email: saved.email ?? "",
      displayName: saved.displayName ?? "",
      imapHost: saved.imapHost,
      imapPort: saved.imapPort,
      imapSecure: saved.imapSecure,
      smtpHost: saved.smtpHost,
      smtpPort: saved.smtpPort,
      smtpSecure: saved.smtpSecure,
    };
  });
  const [selected, setSelected] = useState<string | null>(() => {
    const saved = getSavedServer();
    return saved ? presetForEmail(saved.email)?.id ?? null : null;
  });
  const [advanced, setAdvanced] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<{ msg: string; detail?: string } | null>(null);

  const activePreset = useMemo(
    () => PROVIDERS.find((p) => p.id === selected),
    [selected],
  );

  function applyPreset(p: ProviderPreset) {
    setSelected(p.id);
    setForm((f) => ({
      ...f,
      imapHost: p.imapHost,
      imapPort: p.imapPort,
      imapSecure: p.imapSecure,
      smtpHost: p.smtpHost,
      smtpPort: p.smtpPort,
      smtpSecure: p.smtpSecure,
    }));
    if (p.id === "custom") setAdvanced(true);
  }

  function onEmailBlur() {
    if (selected) return;
    const p = presetForEmail(form.email);
    if (p) applyPreset(p);
  }

  const set = <K extends keyof typeof form>(k: K, v: (typeof form)[K]) =>
    setForm((f) => ({ ...f, [k]: v }));

  const canSubmit =
    form.email.trim() &&
    form.password &&
    form.imapHost.trim() &&
    form.smtpHost.trim() &&
    !busy;

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    setBusy(true);
    const payload: ConnectPayload = {
      email: form.email.trim(),
      displayName: form.displayName.trim() || undefined,
      password: form.password,
      imapHost: form.imapHost.trim(),
      imapPort: Number(form.imapPort),
      imapSecure: form.imapSecure,
      smtpHost: form.smtpHost.trim(),
      smtpPort: Number(form.smtpPort),
      smtpSecure: form.smtpSecure,
      verifySmtp: false,
    };
    try {
      const session = await api.connect(payload);
      setToken(session.token);
      rememberLogin(payload); // stay signed in; save server settings
      onConnected(session);
    } catch (err) {
      const e = err as ApiError;
      setError({ msg: e.message, detail: e.detail });
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="relative h-full w-full overflow-y-auto bg-canvas">
      {/* Ambient aurora backdrop */}
      <div
        className="pointer-events-none absolute inset-0 opacity-70"
        style={{
          background:
            "radial-gradient(60rem 40rem at 15% -10%, rgba(34,195,166,0.18), transparent 60%), radial-gradient(50rem 40rem at 110% 20%, rgba(10,134,118,0.16), transparent 55%)",
        }}
      />
      <button
        onClick={onToggleTheme}
        className="eth-focus absolute right-5 top-5 z-10 grid h-10 w-10 place-items-center rounded-full border border-border bg-surface/70 text-ink-soft backdrop-blur transition hover:text-ink"
        aria-label="Toggle theme"
      >
        {theme === "dark" ? <Icon.Sun /> : <Icon.Moon />}
      </button>

      <div className="relative z-[1] mx-auto flex min-h-full max-w-6xl flex-col items-center justify-center gap-10 px-6 py-16 lg:flex-row lg:items-stretch lg:gap-16">
        {/* Left: pitch */}
        <div className="flex max-w-md flex-col justify-center">
          <Wordmark size={34} />
          <h1 className="mt-8 text-4xl font-semibold leading-tight tracking-tight text-ink">
            Your mailbox,
            <br />
            <span className="text-aurora-400">clear as ether.</span>
          </h1>
          <p className="mt-4 text-[15px] leading-relaxed text-ink-soft">
            Connect any IMAP account and EthaMail starts receiving instantly. No
            new address, no lock-in — a calm, modern window onto the inbox you
            already have.
          </p>
          <ul className="mt-8 space-y-3 text-sm text-ink-soft">
            {[
              "Works with Gmail, Proton Bridge, Outlook, Fastmail & any IMAP host",
              "Sign in once — EthaMail stays signed in on this device",
              "One clean interface, everywhere you sign in",
            ].map((t) => (
              <li key={t} className="flex items-start gap-2.5">
                <span className="mt-0.5 grid h-5 w-5 shrink-0 place-items-center rounded-full bg-aurora-500/15 text-aurora-400">
                  <Icon.Check width={13} height={13} />
                </span>
                {t}
              </li>
            ))}
          </ul>
        </div>

        {/* Right: form card */}
        <div className="w-full max-w-md animate-rise rounded-xl2 border border-border bg-surface/80 p-6 shadow-pane backdrop-blur-xl sm:p-8">
          <h2 className="text-lg font-semibold text-ink">Connect your mailbox</h2>
          <p className="mt-1 text-sm text-ink-mute">Pick a provider or enter details.</p>

          <div className="mt-5 flex flex-wrap gap-2">
            {PROVIDERS.map((p) => (
              <button
                key={p.id}
                type="button"
                onClick={() => applyPreset(p)}
                className={`rounded-full border px-3 py-1.5 text-[13px] font-medium transition ${
                  selected === p.id
                    ? "border-aurora-400 bg-aurora-500/15 text-aurora-300"
                    : "border-border bg-surface-2 text-ink-soft hover:border-border-strong hover:text-ink"
                }`}
              >
                {p.label}
              </button>
            ))}
          </div>

          {activePreset?.hint && (
            <p className="mt-3 flex items-center gap-1.5 rounded-lg bg-ember-500/10 px-3 py-2 text-[12.5px] text-ember-400">
              <Icon.Lock width={14} height={14} /> {activePreset.hint}
            </p>
          )}

          <form onSubmit={submit} className="mt-5 space-y-4">
            <Field label="Email address">
              <input
                type="email"
                autoComplete="username"
                required
                value={form.email}
                onChange={(e) => set("email", e.target.value)}
                onBlur={onEmailBlur}
                placeholder="you@example.com"
                className={inputCls}
              />
            </Field>

            <Field label="Password" hint={activePreset?.appPassword ? "app password" : undefined}>
              <input
                type="password"
                autoComplete="current-password"
                required
                value={form.password}
                onChange={(e) => set("password", e.target.value)}
                placeholder="••••••••••••"
                className={inputCls}
              />
            </Field>

            <button
              type="button"
              onClick={() => setAdvanced((a) => !a)}
              className="text-[13px] font-medium text-aurora-400 hover:text-aurora-300"
            >
              {advanced ? "Hide" : "Show"} server settings
            </button>

            {advanced && (
              <div className="grid grid-cols-2 gap-3 rounded-xl border border-border bg-surface-2/60 p-3">
                <Field label="Display name" span2>
                  <input
                    value={form.displayName}
                    onChange={(e) => set("displayName", e.target.value)}
                    placeholder="Your name"
                    className={inputCls}
                  />
                </Field>
                <Field label="IMAP host" span2>
                  <input
                    value={form.imapHost}
                    onChange={(e) => set("imapHost", e.target.value)}
                    placeholder="imap.example.com"
                    className={inputCls}
                  />
                </Field>
                <Field label="IMAP port">
                  <input
                    type="number"
                    value={form.imapPort}
                    onChange={(e) => set("imapPort", Number(e.target.value))}
                    className={inputCls}
                  />
                </Field>
                <Toggle
                  label="IMAP TLS"
                  checked={form.imapSecure}
                  onChange={(v) => set("imapSecure", v)}
                />
                <Field label="SMTP host" span2>
                  <input
                    value={form.smtpHost}
                    onChange={(e) => set("smtpHost", e.target.value)}
                    placeholder="smtp.example.com"
                    className={inputCls}
                  />
                </Field>
                <Field label="SMTP port">
                  <input
                    type="number"
                    value={form.smtpPort}
                    onChange={(e) => set("smtpPort", Number(e.target.value))}
                    className={inputCls}
                  />
                </Field>
                <Toggle
                  label="SMTP TLS"
                  checked={form.smtpSecure}
                  onChange={(v) => set("smtpSecure", v)}
                />
              </div>
            )}

            {error && (
              <div className="rounded-lg border border-red-500/30 bg-red-500/10 px-3 py-2.5 text-[13px] text-red-300">
                <p className="font-medium">{error.msg}</p>
                {error.detail && <p className="mt-0.5 text-red-300/70">{error.detail}</p>}
              </div>
            )}

            <button
              type="submit"
              disabled={!canSubmit}
              className="eth-focus flex w-full items-center justify-center gap-2 rounded-xl bg-aurora-500 py-2.5 text-sm font-semibold text-white transition enabled:hover:bg-aurora-400 disabled:cursor-not-allowed disabled:opacity-50"
            >
              {busy ? (
                <>
                  <Spinner /> Connecting…
                </>
              ) : (
                "Connect"
              )}
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}

const inputCls =
  "w-full rounded-lg border border-border bg-surface px-3 py-2 text-sm text-ink placeholder:text-ink-mute outline-none transition focus:border-aurora-400 focus:ring-2 focus:ring-aurora-400/40";

function Field({
  label,
  hint,
  span2,
  children,
}: {
  label: string;
  hint?: string;
  span2?: boolean;
  children: React.ReactNode;
}) {
  return (
    <label className={`block ${span2 ? "col-span-2" : ""}`}>
      <span className="mb-1.5 flex items-center justify-between text-[12.5px] font-medium text-ink-soft">
        {label}
        {hint && <span className="text-ink-mute">{hint}</span>}
      </span>
      {children}
    </label>
  );
}

function Toggle({
  label,
  checked,
  onChange,
}: {
  label: string;
  checked: boolean;
  onChange: (v: boolean) => void;
}) {
  return (
    <button
      type="button"
      onClick={() => onChange(!checked)}
      className="flex items-center justify-between rounded-lg border border-border bg-surface px-3 py-2 text-[13px] text-ink-soft"
    >
      {label}
      <span
        className={`relative h-5 w-9 rounded-full transition ${checked ? "bg-aurora-500" : "bg-border-strong"}`}
      >
        <span
          className={`absolute top-0.5 h-4 w-4 rounded-full bg-white transition-all ${checked ? "left-[18px]" : "left-0.5"}`}
        />
      </span>
    </button>
  );
}

function Spinner() {
  return (
    <span className="h-4 w-4 animate-spin rounded-full border-2 border-white/40 border-t-white" />
  );
}
