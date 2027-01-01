/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{svelte,ts,js}'],
  theme: {
    extend: {
      colors: {
        canvas: '#0d1016',
        panel: '#131720',
        card: '#171d29',
        hover: '#232c3d',
        ink: '#f7f8fa',
        secondary: '#cbd0dc',
        muted: '#9aa2b3',
        cyan: 'rgb(var(--pulse-accent-rgb) / <alpha-value>)',
        accent: 'rgb(var(--pulse-accent-rgb) / <alpha-value>)',
        ok: '#62f5a0',
        warn: '#ffb830',
        bad: '#ff4d5e',
      },
      fontFamily: {
        sans: ['Inter', 'Segoe UI', 'system-ui', '-apple-system', 'sans-serif'],
      },
    },
  },
  corePlugins: {
    blur: false,
    backdropBlur: false,
    backdropFilter: false,
  },
  plugins: [],
};
