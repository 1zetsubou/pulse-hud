import {
  mdiFlagCheckered,
  mdiGasStation,
  mdiLeaf,
  mdiLightningBolt,
  mdiWeatherCloudy,
  mdiWeatherFog,
  mdiWeatherLightningRainy,
  mdiWeatherNight,
  mdiWeatherNightPartlyCloudy,
  mdiWeatherPartlyCloudy,
  mdiWeatherPouring,
  mdiWeatherRainy,
  mdiWeatherSnowy,
  mdiWeatherSnowyHeavy,
  mdiWeatherSunny,
  mdiWeatherWindy,
} from '@mdi/js';
import type { WeatherKind } from '$lib/types';

export function isLightHex(hex: string): boolean {
  const m = /^#?([0-9a-f]{6})$/i.exec(hex);
  if (!m) return false;
  const n = parseInt(m[1], 16);
  const lum = (0.299 * ((n >> 16) & 255) + 0.587 * ((n >> 8) & 255) + 0.114 * (n & 255)) / 255;
  return lum > 0.56;
}

export function hexValid(hex?: string): string {
  return typeof hex === 'string' && /^#[0-9a-f]{6}$/i.test(hex) ? hex : '';
}

export function formatRealClock(): string {
  const now = new Date();
  return `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
}

export function splitClockParts(rawClock: string): { hh: string; mm: string } {
  const parts = (rawClock || '22:25').split(':');
  return {
    hh: (parts[0] ?? '22').padStart(2, '0'),
    mm: (parts[1] ?? '25').padStart(2, '0'),
  };
}

export function weatherIconSpec(
  weather?: WeatherKind,
  isNight?: boolean
): { path: string; color: string } {
  const w = weather ?? 'clear';
  const night = Boolean(isNight);
  switch (w) {
    case 'clear':
      return night
        ? { path: mdiWeatherNight, color: '#93c5fd' }
        : { path: mdiWeatherSunny, color: '#fbbf24' };
    case 'partly_cloudy':
      return night
        ? { path: mdiWeatherNightPartlyCloudy, color: '#93c5fd' }
        : { path: mdiWeatherPartlyCloudy, color: '#fcd34d' };
    case 'cloudy':
      return { path: mdiWeatherCloudy, color: '#cbd5e1' };
    case 'fog':
      return { path: mdiWeatherFog, color: '#94a3b8' };
    case 'rain':
      return { path: mdiWeatherRainy, color: '#60a5fa' };
    case 'pouring':
      return { path: mdiWeatherPouring, color: '#3b82f6' };
    case 'thunder':
      return { path: mdiWeatherLightningRainy, color: '#facc15' };
    case 'snow':
      return { path: mdiWeatherSnowy, color: '#e0f2fe' };
    case 'blizzard':
      return { path: mdiWeatherSnowyHeavy, color: '#bae6fd' };
    case 'windy':
      return { path: mdiWeatherWindy, color: '#94a3b8' };
    default:
      return { path: mdiWeatherSunny, color: '#fbbf24' };
  }
}

export function driveModeBadge(mode: string): { path: string; color: string; label: string } {
  switch (mode.toUpperCase()) {
    case 'RACE':
      return { path: mdiFlagCheckered, color: '#ff4d2e', label: 'RACE' };
    case 'SPORT':
      return { path: mdiLightningBolt, color: '#f59e0b', label: 'SPORT' };
    case 'ECO':
      return { path: mdiLeaf, color: '#22c55e', label: 'ECO' };
    case 'TOWN':
      return { path: mdiLeaf, color: '#38bdf8', label: 'TOWN' };
    case 'EV':
      return { path: mdiLightningBolt, color: '#38bdf8', label: 'EV' };
    default:
      return { path: mdiGasStation, color: '#94a3b8', label: 'NORM' };
  }
}

// Sharp automotive 7-segment geometry (digit viewBox: 32 x 54)
export const SEG7_MAP: Record<string, string> = {
  '0': 'abcdef',
  '1': 'bc',
  '2': 'abdeg',
  '3': 'abcdg',
  '4': 'bcfg',
  '5': 'acdfg',
  '6': 'acdefg',
  '7': 'abc',
  '8': 'abcdefg',
  '9': 'abcdfg',
  N: 'abcef',
  n: 'ceg',
  P: 'abefg',
  R: 'eg',
  r: 'eg',
  E: 'adefg',
  F: 'aefg',
  '-': 'g',
  ' ': '',
};

export const SEG7_PATHS: { id: string; d: string }[] = [
  { id: 'a', d: 'M 5.4 2 L 26.6 2 L 23.2 7.0 L 8.8 7.0 Z' },
  { id: 'b', d: 'M 28.6 3.6 L 28.6 25.2 L 23.6 22.4 L 23.6 8.2 Z' },
  { id: 'c', d: 'M 28.6 28.8 L 28.6 50.4 L 23.6 45.8 L 23.6 31.6 Z' },
  { id: 'd', d: 'M 5.4 52 L 26.6 52 L 23.2 47.0 L 8.8 47.0 Z' },
  { id: 'e', d: 'M 3.4 28.8 L 3.4 50.4 L 8.4 45.8 L 8.4 31.6 Z' },
  { id: 'f', d: 'M 3.4 3.6 L 3.4 25.2 L 8.4 22.4 L 8.4 8.2 Z' },
  { id: 'g', d: 'M 5.6 27 L 9.0 24.2 L 23.0 24.2 L 26.4 27 L 23.0 29.8 L 9.0 29.8 Z' },
];

// 5x7 crisp dot-matrix LED glyph bitmaps (for Honda Monkey / Neo-Retro Dot speedo)
export const DOT5X7_MAP: Record<string, string[]> = {
  '0': ['01110', '10001', '10011', '10101', '11001', '10001', '01110'],
  '1': ['00100', '01100', '00100', '00100', '00100', '00100', '01110'],
  '2': ['01110', '10001', '00001', '00110', '01000', '10000', '11111'],
  '3': ['11110', '00001', '00001', '01110', '00001', '00001', '11110'],
  '4': ['00010', '00110', '01010', '10010', '11111', '00010', '00010'],
  '5': ['11111', '10000', '11110', '00001', '00001', '10001', '01110'],
  '6': ['01110', '10000', '11110', '10001', '10001', '10001', '01110'],
  '7': ['11111', '00001', '00010', '00100', '01000', '01000', '01000'],
  '8': ['01110', '10001', '10001', '01110', '10001', '10001', '01110'],
  '9': ['01110', '10001', '10001', '01111', '00001', '00010', '01100'],
  N: ['10001', '11001', '10101', '10011', '10001', '10001', '10001'],
  P: ['11110', '10001', '10001', '11110', '10000', '10000', '10000'],
  R: ['11110', '10001', '10001', '11110', '10100', '10010', '10001'],
  ' ': ['00000', '00000', '00000', '00000', '00000', '00000', '00000'],
};

export function polarPoint(cx: number, cy: number, r: number, deg: number): [number, number] {
  const rad = (deg * Math.PI) / 180;
  return [cx + r * Math.cos(rad), cy + r * Math.sin(rad)];
}

export function svgArcPath(
  cx: number,
  cy: number,
  r: number,
  startDeg: number,
  endDeg: number,
  sweep = 1
): string {
  const [x1, y1] = polarPoint(cx, cy, r, startDeg);
  const [x2, y2] = polarPoint(cx, cy, r, endDeg);
  const span = sweep === 1 ? endDeg - startDeg : startDeg - endDeg;
  const large = Math.abs(span) > 180 ? 1 : 0;
  return `M ${x1.toFixed(2)} ${y1.toFixed(2)} A ${r} ${r} 0 ${large} ${sweep} ${x2.toFixed(2)} ${y2.toFixed(2)}`;
}

/** Semantic 4-point racing harness icon color by durability (amber -> orange -> critical red). */
export function harnessToneColor(durability?: number, lightSurface = false): string {
  const dur = Math.max(0, Math.min(100, Math.round(durability ?? 100)));
  if (dur <= 25) return lightSurface ? '#dc2626' : '#ff4d5e';
  if (dur <= 50) return lightSurface ? '#ea580c' : '#fb923c';
  return lightSurface ? '#d97706' : '#fbbf24';
}

export function isHarnessCritical(durability?: number): boolean {
  return Math.max(0, Math.min(100, Math.round(durability ?? 100))) <= 25;
}
