import type { HudSettings } from '$lib/types';

export interface PlayerInfoPalette {
  accent: string;
  cash: string;
  bank: string;
  job: string;
  gang: string;
  dirty: string;
}

/** Derives Player Info & Weapon palette directly from the user's active Colors menu selections. */
export function derivePlayerInfoPalette(cfg: HudSettings): PlayerInfoPalette {
  return {
    accent: cfg.accentColor || '#6be6ff',
    cash: cfg.indicators.health.color || '#62f5a0',
    bank: cfg.indicators.thirst.color || '#38bdf8',
    job: cfg.indicators.hunger.color || '#ffb830',
    gang: cfg.indicators.armor.color || '#a78bfa',
    dirty: cfg.indicators.stress.color || '#f472b6',
  };
}

function parseHex(hex: string): [number, number, number] {
  const clean = (hex || '').trim().replace('#', '');
  if (/^[0-9a-fA-F]{6}$/.test(clean)) {
    return [
      parseInt(clean.slice(0, 2), 16),
      parseInt(clean.slice(2, 4), 16),
      parseInt(clean.slice(4, 6), 16),
    ];
  }
  if (/^[0-9a-fA-F]{3}$/.test(clean)) {
    return [
      parseInt(clean[0] + clean[0], 16),
      parseInt(clean[1] + clean[1], 16),
      parseInt(clean[2] + clean[2], 16),
    ];
  }
  return [226, 232, 240];
}

/** Converts any hex color from the Colors menu to an alpha-tinted fill string. */
export function hexRgba(hex: string, alpha: number): string {
  const [r, g, b] = parseHex(hex);
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}

/** Picks deep obsidian or crisp white ink automatically for maximum contrast over solid color fills. */
export function contrastInk(hex: string): string {
  const [r, g, b] = parseHex(hex);
  const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
  return lum > 0.54 ? '#090d14' : '#f8fafc';
}
