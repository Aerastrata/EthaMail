export function Mark({ size = 28 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 32 32" fill="none" aria-hidden>
      <defs>
        <linearGradient id="eth-mark" x1="0" y1="0" x2="32" y2="32" gradientUnits="userSpaceOnUse">
          <stop stopColor="#22c3a6" />
          <stop offset="1" stopColor="#0a8676" />
        </linearGradient>
      </defs>
      <rect width="32" height="32" rx="9" fill="url(#eth-mark)" />
      <path
        d="M7 11.5 16 18l9-6.5"
        stroke="#fff"
        strokeWidth="2.2"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
      <path
        d="M7 11.5V21A1.5 1.5 0 0 0 8.5 22.5h15A1.5 1.5 0 0 0 25 21v-9.5"
        stroke="#fff"
        strokeOpacity="0.55"
        strokeWidth="2.2"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}

export function Wordmark({ size = 28 }: { size?: number }) {
  return (
    <div className="flex items-center gap-2.5 select-none">
      <Mark size={size} />
      <span className="text-[1.35rem] font-semibold tracking-tight text-ink">
        Etha<span className="text-aurora-400">Mail</span>
      </span>
    </div>
  );
}
