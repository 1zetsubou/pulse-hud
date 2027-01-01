import { defineConfig } from 'vite';
import { svelte } from '@sveltejs/vite-plugin-svelte';
import path from 'node:path';

export default defineConfig({
  plugins: [svelte()],
  base: './',
  build: {
    outDir: 'build',
    emptyOutDir: true,
    target: 'es2022',
  },
  resolve: {
    alias: {
      $lib: path.resolve('./src/lib'),
    },
  },
  server: {
    fs: {
      allow: ['..'],
    },
  },
});
