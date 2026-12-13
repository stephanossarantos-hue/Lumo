
/** @type {import('tailwindcss').Config} */
export default {
  content: [
    './index.html',
    './src/**/*.{js,ts,jsx,tsx}',
  ],
  theme: {
    extend: {
      colors: {
        lumen: '#FFB62E',
        'lumen-soft': '#FFD078',
        ink: '#0B0A10',
        raised: '#211D2C',
        surface: '#15121D',
        line: '#302B3C',
        mute: '#8B8798',
      },
    },
  },
  plugins: [],
};
