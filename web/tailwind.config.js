/** @type {import('tailwindcss').Config} */
export default {
  darkMode: "class",
  content: ["./index.html", "./src/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        // Semantic tokens — resolved from CSS variables in index.css so the
        // same class names work in light and dark themes.
        canvas: "rgb(var(--eth-canvas) / <alpha-value>)",
        shell: "rgb(var(--eth-shell) / <alpha-value>)",
        surface: "rgb(var(--eth-surface) / <alpha-value>)",
        "surface-2": "rgb(var(--eth-surface-2) / <alpha-value>)",
        raised: "rgb(var(--eth-raised) / <alpha-value>)",
        border: "rgb(var(--eth-border) / <alpha-value>)",
        "border-strong": "rgb(var(--eth-border-strong) / <alpha-value>)",
        ink: "rgb(var(--eth-ink) / <alpha-value>)",
        "ink-soft": "rgb(var(--eth-ink-soft) / <alpha-value>)",
        "ink-mute": "rgb(var(--eth-ink-mute) / <alpha-value>)",
        // Signature "aurora" accent — teal/emerald.
        aurora: {
          50: "#e7fbf6",
          100: "#c6f5ea",
          200: "#93ebd8",
          300: "#57dcc1",
          400: "#22c3a6",
          500: "#0ea88f",
          600: "#0a8676",
          700: "#0c6a5f",
          800: "#0e544d",
          900: "#0f4640",
        },
        // Warm secondary — for unread dots, stars, subtle highlights.
        ember: {
          400: "#ffb066",
          500: "#ff8f3f",
        },
      },
      fontFamily: {
        sans: [
          "Inter",
          "-apple-system",
          "BlinkMacSystemFont",
          "Segoe UI",
          "system-ui",
          "sans-serif",
        ],
      },
      boxShadow: {
        pane: "0 1px 2px rgb(0 0 0 / 0.06), 0 8px 24px -12px rgb(0 0 0 / 0.18)",
        float: "0 12px 40px -8px rgb(0 0 0 / 0.35)",
      },
      borderRadius: {
        xl2: "1.125rem",
      },
    },
  },
  plugins: [],
};
