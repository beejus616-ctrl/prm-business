import type { Config } from "tailwindcss";

/**
 * Design tokens for PRM Business.
 * Cool neutrals + one deep-teal accent. Borders do the structural work;
 * shadows are used only for floating surfaces.
 */
const config: Config = {
  content: ["./src/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        canvas: "#F5F6F7",
        surface: "#FFFFFF",
        line: "#E2E5E9",
        "line-strong": "#CDD2D8",
        ink: "#1A1D21",
        muted: "#5B6470",
        subtle: "#8A929C",
        accent: {
          DEFAULT: "#0B6B5E",
          hover: "#08574C",
          soft: "#E4F1EE",
        },
      },
      fontFamily: {
        sans: ["var(--font-sans)", "ui-sans-serif", "system-ui", "sans-serif"],
      },
      boxShadow: {
        float: "0 8px 24px -8px rgb(26 29 33 / 0.18), 0 1px 2px rgb(26 29 33 / 0.06)",
      },
    },
  },
  plugins: [],
};

export default config;
