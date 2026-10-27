import type { Config } from "tailwindcss";

export default {
  content: [
    "./src/pages/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/components/**/*.{js,ts,jsx,tsx,mdx}",
    "./src/app/**/*.{js,ts,jsx,tsx,mdx}",
  ],
  theme: {
    extend: {
      fontFamily: {
        sans: ["var(--font-sans)", "Segoe UI", "sans-serif"],
        serif: ["var(--font-serif)", "Georgia", "serif"],
      },
      colors: {
        background: "var(--background)",
        foreground: "var(--foreground)",
        slate: {
          50: "#f7f3ec",
          100: "#f3eee4",
          200: "#e4dccf",
          300: "#d5cbb8",
          400: "#b7ad9c",
          500: "#8f8678",
          600: "#6e675c",
          700: "#3c463f",
          800: "#2a332e",
          900: "#1a221e",
          950: "#101614",
        },
        teal: {
          200: "#f6e3bf",
          300: "#f0d7a4",
          400: "#e7b15a",
          500: "#d4a04a",
          600: "#c4893a",
          700: "#8d6230",
          800: "#5c4124",
          900: "#3a2a18",
          950: "#24180e",
        },
      },
    },
  },
  plugins: [],
} satisfies Config;
