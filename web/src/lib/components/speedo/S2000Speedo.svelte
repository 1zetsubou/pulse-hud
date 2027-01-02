<script lang="ts" module>
  let s2kUid = 0;

  function isLightHex(hex: string): boolean {
    const m = /^#?([0-9a-f]{6})$/i.exec(hex);
    if (!m) return false;
    const n = parseInt(m[1], 16);
    const lum = (0.299 * ((n >> 16) & 255) + 0.587 * ((n >> 8) & 255) + 0.114 * (n & 255)) / 255;
    return lum > 0.56;
  }

  function hexValid(hex?: string): string {
    return typeof hex === 'string' && /^#[0-9a-f]{6}$/i.test(hex) ? hex : '';
  }

  // Classic crisp S2000 slanted 7-segment geometry (digit box: 32×54)
  const SEG_MAP: Record<string, string> = {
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
    ' ': '',
  };

  const SEG_PATHS: { id: string; d: string }[] = [
    { id: 'a', d: 'M 5.5 2 L 26.5 2 L 23.2 6.8 L 8.8 6.8 Z' },
    { id: 'b', d: 'M 28.5 3.6 L 28.5 25.2 L 23.8 22.5 L 23.8 8.0 Z' },
    { id: 'c', d: 'M 28.5 28.8 L 28.5 50.4 L 23.8 46.0 L 23.8 31.5 Z' },
    { id: 'd', d: 'M 5.5 52 L 26.5 52 L 23.2 47.2 L 8.8 47.2 Z' },
    { id: 'e', d: 'M 3.5 28.8 L 3.5 50.4 L 8.2 46.0 L 8.2 31.5 Z' },
    { id: 'f', d: 'M 3.5 3.6 L 3.5 25.2 L 8.2 22.5 L 8.2 8.0 Z' },
    { id: 'g', d: 'M 5.6 27 L 9.0 24.3 L 23.0 24.3 L 26.4 27 L 23.0 29.7 L 9.0 29.7 Z' },
  ];

  // Iconic Honda S2000 multi-color arch spectrum: Green -> Yellow -> Orange -> Red
  const S2K_SPECTRUM: [number, [number, number, number]][] = [
    [0.0, [34, 197, 94]],    // Emerald Green
    [0.52, [74, 222, 128]],  // Bright JDM Green
    [0.64, [250, 204, 21]],  // Racing Yellow
    [0.78, [249, 115, 22]],  // Hot Orange
    [0.88, [239, 68, 68]],   // Crimson Red
    [1.0, [255, 36, 32]],    // Redline Blaze
  ];

  function s2kSpectrumColor(pct: number): string {
    const t = Math.max(0, Math.min(1, pct));
    for (let i = 0; i < S2K_SPECTRUM.length - 1; i++) {
      const [t0, c0] = S2K_SPECTRUM[i];
      const [t1, c1] = S2K_SPECTRUM[i + 1];
      if (t <= t1) {
        const f = t1 > t0 ? (t - t0) / (t1 - t0) : 0;
        const r = Math.round(c0[0] + (c1[0] - c0[0]) * f);
        const g = Math.round(c0[1] + (c1[1] - c0[1]) * f);
        const b = Math.round(c0[2] + (c1[2] - c0[2]) * f);
        return `rgb(${r}, ${g}, ${b})`;
      }
    }
    return 'rgb(255, 36, 32)';
  }
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import {
    mdiFlagCheckered,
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
  import DashIcon from '$lib/components/icons/DashIcon.svelte';
  import { DASH_ICONS, DASH_TONE_HEX } from '$lib/components/icons/dashIcons';
  import { DEFAULT_SETTINGS, SPEEDO_CLOCK_SCALE, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import {
    createSpeedoPhysics,
    resolveDriveMode,
    stepSpeedoPhysics,
    syncSpeedoPhysicsTargets,
  } from '$lib/speedoPhysics';
  import NitroRimArc from './NitroRimArc.svelte';
  import { harnessToneColor, isHarnessCritical } from './speedoUtils';
  import type { ClockMode, SpeedoConfig, VehicleState } from '$lib/types';

  interface Props {
    vehicle: VehicleState;
    speedo?: SpeedoConfig;
    clockMode?: ClockMode;
    accentColor?: string;
    crashSeq?: number;
    compact?: boolean;
  }

  let {
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    clockMode = 'game',
    accentColor = '#38bdf8',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `s2k-${++s2kUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let lagRpm = $state(0);
  let smoothFuel = $state(68);
  let smoothCoolant = $state(82);
  let blinkPhase = $state(true);
  let realClock = $state('');
  let shaking = $state(false);
  let lastCrashHandled = 0;

  function formatRealClock(): string {
    const now = new Date();
    return `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
  }

  $effect(() => {
    if (compact || clockMode !== 'real') return;
    realClock = formatRealClock();
    const id = window.setInterval(() => {
      realClock = formatRealClock();
    }, 5000);
    return () => window.clearInterval(id);
  });

  $effect(() => {
    if (crashSeq <= 0 || crashSeq === lastCrashHandled) return;
    lastCrashHandled = crashSeq;
    shaking = false;
    const raf = requestAnimationFrame(() => {
      shaking = true;
    });
    const timer = window.setTimeout(() => {
      shaking = false;
    }, 400);
    return () => {
      cancelAnimationFrame(raf);
      window.clearTimeout(timer);
    };
  });

  const phys = createSpeedoPhysics('s2000');
  let tFuel = 68;
  let tCool = 82;
  let tweenRaf = 0;
  let tweenLast = 0;

  function ensureTweenLoop() {
    if (tweenRaf) return;
    tweenLast = performance.now();

    const step = (now: number) => {
      const rawDt = Math.min(0.064, Math.max(0.001, (now - tweenLast) / 1000));
      tweenLast = now;

      const physMoving = stepSpeedoPhysics(phys, rawDt, now);
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      lagRpm = phys.lagRpm;

      const kSlow = 1 - Math.exp(-rawDt * 7);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      smoothCoolant += (tCool - smoothCoolant) * kSlow;

      const slowDone =
        Math.abs(tFuel - smoothFuel) < 0.05 &&
        Math.abs(tCool - smoothCoolant) < 0.05;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
        smoothCoolant = tCool;
        tweenRaf = 0;
        return;
      }
      tweenRaf = requestAnimationFrame(step);
    };

    tweenRaf = requestAnimationFrame(step);
  }

  $effect(() => {
    const modeKey = resolveDriveMode(vehicle.driveMode, vehicle.isElectric);
    syncSpeedoPhysicsTargets(phys, vehicle.speedMs, vehicle.rpm, vehicle.gear, modeKey, compact);
    tFuel = clamp(vehicle.fuel, 0, 100);
    tCool = clamp(vehicle.coolantTemp, 40, 130);

    if (compact) {
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      lagRpm = phys.lagRpm;
      smoothFuel = tFuel;
      smoothCoolant = tCool;
      return;
    }

    ensureTweenLoop();
  });

  onMount(() => {
    return () => {
      if (tweenRaf) {
        cancelAnimationFrame(tweenRaf);
        tweenRaf = 0;
      }
    };
  });

  const needsBlink = $derived(
    !compact &&
      (vehicle.indicators !== false ||
        (!vehicle.seatbelt && vehicle.type !== 'bike' && vehicle.speedMs > 4.5) ||
        (speedo.shiftLight && smoothRpm >= 0.92))
  );

  $effect(() => {
    if (!needsBlink) {
      blinkPhase = true;
      return;
    }
    blinkPhase = true;
    const id = window.setInterval(() => {
      blinkPhase = !blinkPhase;
    }, 340);
    return () => window.clearInterval(id);
  });

  // Honda S2000 Cockpit Dome Arch Geometry (viewBox="0 0 460 220")
  const CX = 230;
  const CY = 312;
  const R_HOOD = 300;
  const R_ARCH_OUT = 285;
  const START_DEG = 224.5;
  const END_DEG = 315.5;
  const SPAN_DEG = END_DEG - START_DEG; // 91°
  const SEG_COUNT = 60;
  const REDLINE_START_IDX = 52; // 8.2k..9.5k redline zone

  function polar(r: number, deg: number): [number, number] {
    const a = (deg * Math.PI) / 180;
    return [CX + r * Math.cos(a), CY + r * Math.sin(a)];
  }

  function arcPath(r: number, startDeg: number, endDeg: number, sweep: 0 | 1 = 1): string {
    const [x0, y0] = polar(r, startDeg);
    const [x1, y1] = polar(r, endDeg);
    const large = Math.abs(endDeg - startDeg) > 180 ? 1 : 0;
    return `M ${x0.toFixed(2)} ${y0.toFixed(2)} A ${r} ${r} 0 ${large} ${sweep} ${x1.toFixed(2)} ${y1.toFixed(2)}`;
  }

  function segQuad(rIn: number, rOut: number, a0: number, a1: number): string {
    const [ox0, oy0] = polar(rOut, a0);
    const [ox1, oy1] = polar(rOut, a1);
    const [ix1, iy1] = polar(rIn, a1);
    const [ix0, iy0] = polar(rIn, a0);
    return `M ${ox0.toFixed(2)} ${oy0.toFixed(2)} L ${ox1.toFixed(2)} ${oy1.toFixed(2)} L ${ix1.toFixed(2)} ${iy1.toFixed(2)} L ${ix0.toFixed(2)} ${iy0.toFixed(2)} Z`;
  }

  function sectorPath(rIn: number, rOut: number, startDeg: number, endDeg: number): string {
    const [ox0, oy0] = polar(rOut, startDeg);
    const [ox1, oy1] = polar(rOut, endDeg);
    const [ix1, iy1] = polar(rIn, endDeg);
    const [ix0, iy0] = polar(rIn, startDeg);
    const large = Math.abs(endDeg - startDeg) > 180 ? 1 : 0;
    return [
      `M ${ox0.toFixed(2)} ${oy0.toFixed(2)}`,
      `A ${rOut} ${rOut} 0 ${large} 1 ${ox1.toFixed(2)} ${oy1.toFixed(2)}`,
      `L ${ix1.toFixed(2)} ${iy1.toFixed(2)}`,
      `A ${rIn} ${rIn} 0 ${large} 0 ${ix0.toFixed(2)} ${iy0.toFixed(2)}`,
      'Z',
    ].join(' ');
  }

  // Outer curved dome hood path & inner recessed LCD panel path
  const hoodPath = (() => {
    const [lx, ly] = polar(R_HOOD, 222);
    const [rx, ry] = polar(R_HOOD, 318);
    return `M ${lx.toFixed(2)} ${ly.toFixed(2)} A ${R_HOOD} ${R_HOOD} 0 0 1 ${rx.toFixed(2)} ${ry.toFixed(2)} Q 456 158 446 202 Q 443 212 431 212 L 29 212 Q 17 212 14 202 Q 4 158 ${lx.toFixed(2)} ${ly.toFixed(2)} Z`;
  })();

  const innerFacePath = (() => {
    const r = R_HOOD - 7;
    const [lx, ly] = polar(r, 223);
    const [rx, ry] = polar(r, 317);
    return `M ${lx.toFixed(2)} ${ly.toFixed(2)} A ${r} ${r} 0 0 1 ${rx.toFixed(2)} ${ry.toFixed(2)} Q 446 155 438 197 Q 435 205 426 205 L 34 205 Q 25 205 22 197 Q 14 155 ${lx.toFixed(2)} ${ly.toFixed(2)} Z`;
  })();

  // Tapered radial inner radius: slightly slimmer on left (0k), thicker bold band into redline (9.5k)
  function archInnerR(t: number): number {
    return 271.5 - t * 8.5;
  }

  // Build 60 individual radial S2000 tachometer segments (adapts width to needle style)
  const archSegments = $derived.by(() => {
    const widthFactor =
      speedo.needle === 'slim' ? 0.56 : speedo.needle === 'bold' ? 0.84 : 0.72;
    const step = SPAN_DEG / SEG_COUNT;
    const out: {
      idx: number;
      t: number;
      d: string;
      isRedline: boolean;
      spectrumColor: string;
      deg: number;
    }[] = [];

    for (let i = 0; i < SEG_COUNT; i++) {
      const t = i / (SEG_COUNT - 1);
      const baseDeg = START_DEG + i * step;
      const segW = step * widthFactor;
      const rIn = archInnerR(t);
      out.push({
        idx: i,
        t,
        d: segQuad(rIn, R_ARCH_OUT, baseDeg, baseDeg + segW),
        isRedline: i >= REDLINE_START_IDX,
        spectrumColor: i >= REDLINE_START_IDX ? '#ff2d20' : s2kSpectrumColor(t),
        deg: baseDeg + segW * 0.5,
      });
    }
    return out;
  });

  // Major 0..9 numerals & ticks along inner arch
  const majorNumbers = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map((v) => {
    const t = v / 9.5;
    const deg = START_DEG + t * SPAN_DEG;
    const rIn = archInnerR(t);
    const [tx0, ty0] = polar(rIn - 2.8, deg);
    const [tx1, ty1] = polar(rIn - 7.8, deg);
    const [lx, ly] = polar(rIn - 16, deg);
    return { v, deg, tx0, ty0, tx1, ty1, lx, ly };
  });

  const minorTicks = [0.5, 1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5].map((v) => {
    const t = v / 9.5;
    const deg = START_DEG + t * SPAN_DEG;
    const rIn = archInnerR(t);
    const [tx0, ty0] = polar(rIn - 2.8, deg);
    const [tx1, ty1] = polar(rIn - 5.6, deg);
    return { tx0, ty0, tx1, ty1 };
  });

  // Finish & custom colors resolution
  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  const finishPalette = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return {
          hoodFill: `url(#${uid}-hood-dark)`,
          hoodStroke: '#1d222c',
          faceFill: '#04060a',
          lightFace: false,
        };
      case 'glass':
        return {
          hoodFill: 'rgba(14, 20, 32, 0.78)',
          hoodStroke: 'rgba(180, 210, 245, 0.28)',
          faceFill: 'rgba(8, 12, 20, 0.72)',
          lightFace: false,
        };
      case 'light':
        return {
          hoodFill: `url(#${uid}-hood-light)`,
          hoodStroke: '#e2e9f2',
          faceFill: '#e9eff7',
          lightFace: true,
        };
      case 'carbon':
        return {
          hoodFill: `url(#${uid}-pat-carbon)`,
          hoodStroke: '#2d333f',
          faceFill: '#080b10',
          lightFace: false,
        };
      case 'brushed':
        return {
          hoodFill: `url(#${uid}-pat-brushed)`,
          hoodStroke: '#525b6a',
          faceFill: '#0b0e14',
          lightFace: false,
        };
      case 'frosted':
        return {
          hoodFill: 'rgba(195, 210, 228, 0.26)',
          hoodStroke: 'rgba(232, 240, 252, 0.34)',
          faceFill: '#d8e1ec',
          lightFace: true,
        };
      case 'neon':
        return {
          hoodFill: '#070a10',
          hoodStroke: customGlow || accentColor || '#38bdf8',
          faceFill: '#05070c',
          lightFace: false,
        };
      case 'wood':
        return {
          hoodFill: `url(#${uid}-pat-wood)`,
          hoodStroke: '#6d492d',
          faceFill: '#120d09',
          lightFace: false,
        };
      default:
        return {
          hoodFill: `url(#${uid}-hood-default)`,
          hoodStroke: '#2a303c',
          faceFill: `url(#${uid}-face-default)`,
          lightFace: false,
        };
    }
  });

  const resolvedFaceFill = $derived(customFace || finishPalette.faceFill);
  const faceIsLight = $derived(customFace ? isLightHex(customFace) : finishPalette.lightFace);
  const scaleTextColor = $derived(faceIsLight ? '#141a24' : '#e6edf7');
  const mutedTextColor = $derived(faceIsLight ? '#526074' : '#8b98ac');
  const unlitSegColor = $derived(faceIsLight ? 'rgba(17, 23, 34, 0.14)' : 'rgba(255, 255, 255, 0.085)');
  const unlitDigitColor = $derived(faceIsLight ? 'rgba(17, 23, 34, 0.08)' : 'rgba(255, 255, 255, 0.055)');
  const resolvedGlowColor = $derived(
    customGlow || (speedo.finish === 'neon' ? accentColor || '#38bdf8' : customNeedle || '#22c55e')
  );
  const showOuterGlow = $derived(speedo.glow && (speedo.finish === 'neon' || Boolean(customGlow)));

  // Active readout colors (follows S2000 reference: custom Needle tints full monochrome LCD cluster!)
  const digitColor = $derived(
    customNumbers || (customNeedle ? customNeedle : faceIsLight ? '#0f141d' : '#f8fbff')
  );
  const barTintColor = $derived(customNeedle || (faceIsLight ? '#162030' : '#eef4fb'));

  const numFontFamily = $derived(SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default);
  const speedFontSize = $derived(
    Number((48 * (SPEEDO_CLOCK_SCALE[speedo.numFont ?? 'default'] ?? 1)).toFixed(1))
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'digital'] ?? SPEEDO_FONT_CSS.digital);
  const clockFontSize = $derived(
    Number((10.8 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'digital'] ?? 1)).toFixed(1))
  );
  const useSeg7 = $derived((speedo.numFont ?? 'default') === 'default');

  // Dynamic values
  const activeUnit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(activeUnit === 'mph');
  const displaySpeed = $derived(Math.min(999, Math.round(smoothSpeed * (isMph ? 2.236936 : 3.6))));
  const unitLabel = $derived(isMph ? 'mph' : 'km/h');
  const distUnit = $derived(isMph ? 'mi' : 'km');
  const tripDisplay = $derived((vehicle.tripKm * (isMph ? 0.621371 : 1)).toFixed(1));
  const odoPadded = $derived(String(Math.round(vehicle.odoKm * (isMph ? 0.621371 : 1))).padStart(6, '0'));
  const fuelRangeVal = $derived(
    Math.round(smoothFuel * (vehicle.isElectric ? 4.4 : 5.2) * (isMph ? 0.621371 : 1))
  );
  const fuelReadout = $derived(
    speedo.fuelDisplay === 'range' ? `${fuelRangeVal} ${distUnit}` : `${Math.round(smoothFuel)}%`
  );

  // Speed 3-digit 7-segment characters
  const speedChars = $derived.by(() => {
    const str = String(displaySpeed).padStart(3, ' ');
    return [str[0], str[1], str[2]];
  });

  // Active RPM segment count + inertia ghost trail count (strictly 0 lit at standstill)
  const activeSegCount = $derived(smoothRpm <= 0.004 ? 0 : Math.round(clamp(smoothRpm, 0, 1) * SEG_COUNT));
  const lagSegCount = $derived(lagRpm <= 0.004 ? 0 : Math.round(clamp(lagRpm, 0, 1) * SEG_COUNT));
  const isRedline = $derived(smoothRpm >= 0.87);

  // Feathered backlit arch glow (radial-masked SVG sectors — zero blunt round endcaps, zero CSS shadow).
  // Active ONLY when needle === 'glow' AND glow === true; if glow === false, only the leading bar highlights.
  const showArchTrail = $derived(speedo.showRpm && speedo.needle === 'glow' && speedo.glow);
  const activeRpmDeg = $derived(START_DEG + clamp(smoothRpm, 0, 1) * SPAN_DEG);
  const lagRpmDeg = $derived(START_DEG + clamp(lagRpm, 0, 1) * SPAN_DEG);
  const trailSweepSector = $derived.by(() => {
    if (!showArchTrail) return '';
    const hi = Math.max(activeRpmDeg, lagRpmDeg);
    if (hi <= START_DEG + 0.8) return '';
    return sectorPath(249, R_ARCH_OUT + 13, START_DEG, hi);
  });

  // Curved Shift Trail hugging the top outer hood brow (6k..9.5k = 281.5°..315.5°, smooth gradient)
  const R_SHIFT = R_HOOD + 4.5;
  const shiftStartDeg = START_DEG + (5.5 / 9.5) * SPAN_DEG;
  const shiftEndDeg = END_DEG;
  const shiftTrackPath = arcPath(R_SHIFT, shiftStartDeg, shiftEndDeg, 1);
  const shiftFlash = $derived(smoothRpm >= 0.92);
  const shiftActiveDeg = $derived(
    shiftStartDeg + clamp((smoothRpm - 0.58) / 0.42, 0, 1) * (shiftEndDeg - shiftStartDeg)
  );
  const shiftActivePath = $derived.by(() => {
    if (!speedo.shiftLight || compact) return '';
    if (shiftFlash) return blinkPhase ? shiftTrackPath : '';
    return shiftActiveDeg > shiftStartDeg + 0.8 ? arcPath(R_SHIFT, shiftStartDeg, shiftActiveDeg, 1) : '';
  });

  // Coolant & Fuel 14-segment horizontal bar gauges (Putih -> Kuning -> Merah)
  const BAR_SEGS = 14;
  const coolLit = $derived(Math.round(clamp((smoothCoolant - 40) / 90, 0.06, 1) * BAR_SEGS));
  const fuelLit = $derived(Math.round(clamp(smoothFuel / 100, 0, 1) * BAR_SEGS));
  const coolHot = $derived(smoothCoolant >= 115);
  const coolWarm = $derived(smoothCoolant >= 105 && smoothCoolant < 115);
  const coolCold = $derived(smoothCoolant <= 52);
  const fuelCrit = $derived(smoothFuel <= 19);
  const fuelWarn = $derived(smoothFuel > 19 && smoothFuel <= 40);
  const fuelStateColor = $derived(
    fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : barTintColor
  );
  const coolStateColor = $derived(
    coolHot ? DASH_TONE_HEX.red : coolWarm ? '#facc15' : coolCold ? DASH_TONE_HEX.blue : barTintColor
  );
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const engineCrit = $derived(vehicle.engineOn && vehicle.engineHealth < 300);

  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const hasHarness = $derived(vehicle.type !== 'bike' && vehicle.harness === true);
  const harnessColor = $derived(harnessToneColor(vehicle.harnessDurability, faceIsLight));
  const harnessCrit = $derived(hasHarness && isHarnessCritical(vehicle.harnessDurability));
  const beltAlert = $derived(
    vehicle.type !== 'bike' && !hasHarness && !vehicle.seatbelt && (vehicle.speedMs <= 4.5 || blinkPhase)
  );
  const seatbeltAlarm = $derived(
    vehicle.type !== 'bike' && !hasHarness && !vehicle.seatbelt && vehicle.engineOn
  );
  const doorAlarm = $derived(
    vehicle.type !== 'bike' && vehicle.doorOpen && vehicle.engineOn && vehicle.speedMs > 1.4
  );

  // Icons
  const coolantIconPath = DASH_ICONS['coolant-hot'].path;
  const fuelPumpPath = DASH_ICONS['fuel-low'].path;

  const driveKey = $derived(resolveDriveMode(vehicle.driveMode, vehicle.isElectric));

  const weatherVisual = $derived.by(() => {
    const w = vehicle.weather ?? 'clear';
    const night = vehicle.isNight === true;
    switch (w) {
      case 'clear':
        return night
          ? { path: mdiWeatherNight, color: '#cbd5e1', label: 'Clear Night' }
          : { path: mdiWeatherSunny, color: '#fbbf24', label: 'Clear / Sunny' };
      case 'partly_cloudy':
        return night
          ? { path: mdiWeatherNightPartlyCloudy, color: '#cbd5e1', label: 'Partly Cloudy Night' }
          : { path: mdiWeatherPartlyCloudy, color: '#e2e8f0', label: 'Partly Cloudy' };
      case 'cloudy':
        return { path: mdiWeatherCloudy, color: '#cbd5e1', label: 'Overcast' };
      case 'fog':
        return { path: mdiWeatherFog, color: '#94a3b8', label: 'Foggy / Smog' };
      case 'rain':
        return { path: mdiWeatherRainy, color: '#60a5fa', label: 'Light Rain' };
      case 'pouring':
        return { path: mdiWeatherPouring, color: '#38bdf8', label: 'Heavy Rain' };
      case 'thunder':
        return { path: mdiWeatherLightningRainy, color: '#facc15', label: 'Thunderstorm' };
      case 'snow':
        return { path: mdiWeatherSnowy, color: '#bae6fd', label: 'Snow' };
      case 'blizzard':
        return { path: mdiWeatherSnowyHeavy, color: '#e0f2fe', label: 'Blizzard' };
      case 'windy':
        return { path: mdiWeatherWindy, color: '#a5b4fc', label: 'Windy' };
      default:
        return night
          ? { path: mdiWeatherNight, color: '#cbd5e1', label: 'Clear Night' }
          : { path: mdiWeatherSunny, color: '#fbbf24', label: 'Clear / Sunny' };
    }
  });

  const displayClock = $derived(
    clockMode === 'real' ? realClock || formatRealClock() : (vehicle.clock || '22:25').replace(' ', ':')
  );
  const clockParts = $derived.by(() => {
    const [h = '22', m = '25'] = displayClock.split(':');
    return { h, m };
  });

  // Precomputed segment render state (avoids {@const} in Svelte 5 runes mode)
  const renderedArchSegs = $derived(
    archSegments.map((seg) => {
      const lit = seg.idx < activeSegCount;
      const isLead = lit && seg.idx >= activeSegCount - 2;
      const inLagWake = !lit && showArchTrail && seg.idx < lagSegCount;
      const lagFade = inLagWake
        ? Math.max(0.14, 0.52 * (1 - (seg.idx - activeSegCount) / Math.max(1, lagSegCount - activeSegCount)))
        : 0;
      const baseColor = seg.isRedline ? '#ff2d20' : customNeedle || seg.spectrumColor;
      const fill = lit
        ? baseColor
        : inLagWake
          ? baseColor
          : seg.isRedline
            ? 'rgba(239, 59, 45, 0.24)'
            : unlitSegColor;
      const opacity = lit
        ? 1
        : inLagWake
          ? lagFade
          : 1;
      const leadGlow = lit && isLead && speedo.needle === 'glow';
      return { d: seg.d, fill, opacity, leadGlow, baseColor };
    })
  );

  const coolantBars = $derived(
    Array.from({ length: BAR_SEGS }, (_, i) => {
      const lit = i < coolLit;
      const isHotZone = i >= BAR_SEGS - 2;
      const fill = lit
        ? coolStateColor
        : isHotZone
          ? 'rgba(239, 68, 68, 0.24)'
          : unlitSegColor;
      return { x: 46 + i * 6, fill };
    })
  );

  const fuelBars = $derived(
    Array.from({ length: BAR_SEGS }, (_, i) => {
      const lit = i < fuelLit;
      const isLowZone = i < 2;
      const fill = lit
        ? fuelStateColor
        : isLowZone
          ? 'rgba(239, 68, 68, 0.22)'
          : unlitSegColor;
      return { x: 334 + i * 6, fill };
    })
  );
</script>

<div class="relative inline-flex flex-col items-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <!-- Honda S2000 Cockpit Arch SVG -->
  <div class="relative {compact ? 'h-full w-full' : 'h-[188px] w-[392px]'}">
    <svg
      viewBox="0 0 460 220"
      class="block h-full w-full overflow-visible"
      aria-label="S2000 Arch Digital Speedometer"
    >
      <defs>
        <linearGradient id={`${uid}-hood-default`} x1="0%" y1="0%" x2="0%" y2="100%">
          <stop offset="0%" stop-color="#222731" />
          <stop offset="50%" stop-color="#10131a" />
          <stop offset="100%" stop-color="#161a23" />
        </linearGradient>
        <linearGradient id={`${uid}-hood-dark`} x1="0%" y1="0%" x2="0%" y2="100%">
          <stop offset="0%" stop-color="#141820" />
          <stop offset="100%" stop-color="#090c11" />
        </linearGradient>
        <linearGradient id={`${uid}-hood-light`} x1="0%" y1="0%" x2="0%" y2="100%">
          <stop offset="0%" stop-color="#dce4ef" />
          <stop offset="52%" stop-color="#a2adbe" />
          <stop offset="100%" stop-color="#cfd8e4" />
        </linearGradient>
        <radialGradient id={`${uid}-face-default`} cx="50%" cy="35%" r="65%">
          <stop offset="0%" stop-color="#0e121b" />
          <stop offset="70%" stop-color="#07090f" />
          <stop offset="100%" stop-color="#04060a" />
        </radialGradient>

        <!-- Surface finish patterns: Carbon, Brushed, Wood -->
        <pattern id={`${uid}-pat-carbon`} width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
          <rect width="8" height="8" fill="#13161c" />
          <rect width="4" height="8" fill="#20252f" />
          <rect y="4" width="8" height="1" fill="rgba(255,255,255,0.06)" />
        </pattern>
        <linearGradient id={`${uid}-brushed-g`} x1="0%" y1="0%" x2="0%" y2="100%">
          <stop offset="0%" stop-color="#4e5563" />
          <stop offset="100%" stop-color="#252931" />
        </linearGradient>
        <pattern id={`${uid}-pat-brushed`} width="120" height="3" patternUnits="userSpaceOnUse">
          <rect width="120" height="3" fill={`url(#${uid}-brushed-g)`} />
          <rect width="120" height="1" fill="rgba(255,255,255,0.07)" />
        </pattern>
        <linearGradient id={`${uid}-wood-g`} x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stop-color="#694327" />
          <stop offset="55%" stop-color="#422816" />
          <stop offset="100%" stop-color="#2c1a0e" />
        </linearGradient>
        <pattern id={`${uid}-pat-wood`} width="10" height="180" patternUnits="userSpaceOnUse" patternTransform="rotate(14)">
          <rect width="10" height="180" fill={`url(#${uid}-wood-g)`} />
          <rect width="2" height="180" fill="rgba(0,0,0,0.18)" />
        </pattern>

        <!-- Continuous spectrum gradient for glowing trail wash & curved shift trail -->
        <linearGradient id={`${uid}-arch-glow-grad`} x1="34" y1="112" x2="428" y2="112" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color={customNeedle || '#22c55e'} />
          <stop offset="52%" stop-color={customNeedle || '#4ade80'} />
          <stop offset="68%" stop-color={customNeedle || '#facc15'} />
          <stop offset="84%" stop-color={customNeedle || '#f97316'} />
          <stop offset="100%" stop-color="#ff2420" />
        </linearGradient>
        <linearGradient id={`${uid}-shift-grad`} x1="250" y1="12" x2="438" y2="110" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="#256cff" />
          <stop offset="48%" stop-color="#facc15" />
          <stop offset="78%" stop-color="#fb923c" />
          <stop offset="100%" stop-color="#ff2420" />
        </linearGradient>

        <!-- Silky radial feather mask for S2000 VFD backlit glow (zero blunt endcaps) -->
        <radialGradient
          id={`${uid}-arch-rad-fade`}
          cx={CX}
          cy={CY}
          r={R_ARCH_OUT + 13}
          gradientUnits="userSpaceOnUse"
        >
          <stop offset="83.6%" stop-color="#000000" />
          <stop offset="87.8%" stop-color="#5a5a5a" />
          <stop offset="91.8%" stop-color="#dcdcdc" />
          <stop offset="95.4%" stop-color="#909090" />
          <stop offset="98.4%" stop-color="#1e1e1e" />
          <stop offset="100%" stop-color="#000000" />
        </radialGradient>
        <mask id={`${uid}-arch-glow-mask`}>
          <rect x="0" y="0" width="460" height="220" fill={`url(#${uid}-arch-rad-fade)`} />
        </mask>
        <clipPath id={`${uid}-face-clip`}>
          <path d={innerFacePath} />
        </clipPath>
      </defs>

      <!-- Optional Outer Neon / Custom Glow Halo (pure SVG strokes, zero CSS shadow) -->
      {#if showOuterGlow}
        <path d={hoodPath} fill="none" stroke={resolvedGlowColor} stroke-width="6" stroke-opacity="0.16" />
        <path d={hoodPath} fill="none" stroke={resolvedGlowColor} stroke-width="2.8" stroke-opacity="0.42" />
      {/if}

      <!-- Sleek Left-Brow Nitro Arc (exact mirror of Shift Trail on Image 3 position) -->
      <NitroRimArc
        cx={CX}
        cy={CY}
        r={R_SHIFT}
        startDeg={START_DEG}
        endDeg={START_DEG + (4.0 / 9.5) * SPAN_DEG}
        nitro={vehicle.nitro}
        active={!compact && vehicle.hasNitro === true}
        boosting={vehicle.nitroActive === true}
        glow={speedo.glow}
        showLabel={speedo.showNitroLabel === true}
        lightSurface={faceIsLight}
        strokeWidth={3.1}
        labelDeg={START_DEG + (2.0 / 9.5) * SPAN_DEG}
        labelOffset={10}
      />

      <!-- Curved Shift Trail hugging the upper dome brow -->
      {#if !compact && speedo.shiftLight}
        <path d={shiftTrackPath} fill="none" stroke="rgba(255,255,255,0.10)" stroke-width="3" stroke-linecap="round" />
        {#if shiftActivePath}
          {#if speedo.glow}
            <path
              d={shiftActivePath}
              fill="none"
              stroke={shiftFlash ? '#ff2420' : `url(#${uid}-shift-grad)`}
              stroke-width="6.8"
              stroke-opacity="0.28"
              stroke-linecap="round"
            />
          {/if}
          <path
            d={shiftActivePath}
            fill="none"
            stroke={shiftFlash ? '#ff2420' : `url(#${uid}-shift-grad)`}
            stroke-width="3.1"
            stroke-linecap="round"
          />
        {/if}
      {/if}

      <!-- Cockpit Arch Housing & Recessed LCD Face -->
      <path d={hoodPath} fill={finishPalette.hoodFill} stroke={finishPalette.hoodStroke} stroke-width="1.6" />
      <path
        d={innerFacePath}
        fill={resolvedFaceFill}
        stroke={faceIsLight ? 'rgba(17,23,34,0.14)' : 'rgba(255,255,255,0.08)'}
        stroke-width="1"
      />

      <!-- ==================== SWEEPING SEGMENTED RPM ARCH ==================== -->
      {#if speedo.showRpm}
        <!-- Feathered VFD backlit glow clipped inside face & exact active sweep angle (seamless, zero seam) -->
        {#if trailSweepSector}
          <g clip-path={`url(#${uid}-face-clip)`} mask={`url(#${uid}-arch-glow-mask)`}>
            <path
              d={trailSweepSector}
              fill={`url(#${uid}-arch-glow-grad)`}
              fill-opacity={faceIsLight ? 0.48 : 0.68}
            />
          </g>
        {/if}

        <!-- 60 Tapered Radial Segments -->
        <g>
          {#each renderedArchSegs as seg}
            {#if seg.leadGlow}
              <path d={seg.d} fill={seg.baseColor} stroke={seg.baseColor} stroke-width="1.35" stroke-opacity="0.62" />
            {/if}
            <path d={seg.d} fill={seg.fill} fill-opacity={seg.opacity} />
            {#if seg.leadGlow}
              <path d={seg.d} fill="#ffffff" fill-opacity="0.24" />
            {/if}
          {/each}
        </g>

        <!-- Ticks (All / Major / None) -->
        {#if speedo.ticks === 'all'}
          {#each minorTicks as tk}
            <line
              x1={tk.tx0}
              y1={tk.ty0}
              x2={tk.tx1}
              y2={tk.ty1}
              stroke={mutedTextColor}
              stroke-width="1.1"
              stroke-linecap="round"
            />
          {/each}
        {/if}

        {#each majorNumbers as m}
          {#if speedo.ticks !== 'none'}
            <line
              x1={m.tx0}
              y1={m.ty0}
              x2={m.tx1}
              y2={m.ty1}
              stroke={scaleTextColor}
              stroke-width="1.6"
              stroke-linecap="round"
            />
          {/if}
          <text
            x={m.lx}
            y={m.ly}
            fill={scaleTextColor}
            font-size="11.5"
            font-weight="700"
            font-style="italic"
            text-anchor="middle"
            dominant-baseline="central"
          >
            {m.v}
          </text>
        {/each}

        <text
          x="76"
          y="133.5"
          fill={mutedTextColor}
          font-size="6.4"
          font-weight="600"
          text-anchor="start"
          letter-spacing="0.02em"
        >
          ×1000r/min
        </text>
      {/if}

      <!-- ==================== CENTER DIGITAL 7-SEGMENT SPEED ==================== -->
      {#if useSeg7}
        <g transform="translate(174, 71) skewX(-7)">
          {#each speedChars as ch, idx}
            <g transform={`translate(${idx * 38}, 0)`}>
              {#each SEG_PATHS as sp}
                <path
                  d={sp.d}
                  fill={(SEG_MAP[ch] ?? '').includes(sp.id) ? digitColor : unlitDigitColor}
                />
              {/each}
            </g>
          {/each}
        </g>
      {:else}
        <text
          x={CX}
          y="101"
          fill={digitColor}
          font-size={speedFontSize}
          font-weight="800"
          text-anchor="middle"
          dominant-baseline="central"
          class="tabular-nums"
          style="font-family: {numFontFamily};"
        >
          {displaySpeed}
        </text>
      {/if}

      <!-- Gear indicator + Unit positioned cleanly below tach numeral 7 -->
      {#if speedo.showGear}
        <g>
          <rect
            x="294"
            y="92"
            width="22"
            height="22"
            rx="4"
            fill={isRedline ? 'rgba(239, 68, 68, 0.22)' : faceIsLight ? 'rgba(17,23,34,0.08)' : 'rgba(255,255,255,0.08)'}
            stroke={isRedline ? '#ef4444' : faceIsLight ? 'rgba(17,23,34,0.18)' : 'rgba(255,255,255,0.16)'}
            stroke-width="1"
          />
          <text
            x="305"
            y="103.5"
            fill={isRedline ? '#ff3b30' : digitColor}
            font-size="13"
            font-weight="800"
            text-anchor="middle"
            dominant-baseline="central"
            style="font-family: {numFontFamily};"
          >
            {vehicle.gear || 'N'}
          </text>
        </g>
      {/if}

      <text
        x="294"
        y="128"
        fill={mutedTextColor}
        font-size="10"
        font-weight="700"
        text-anchor="start"
        letter-spacing="0.04em"
      >
        {unitLabel}
      </text>

      <!-- Odometer & Trip A beneath big speed (exact S2000 LCD layout) -->
      {#if speedo.odometer}
        <text
          x="174"
          y="152"
          fill={digitColor}
          fill-opacity="0.88"
          font-size="12"
          font-weight="700"
          text-anchor="start"
          class="tabular-nums"
          style="font-family: ui-monospace, 'Cascadia Mono', Consolas, monospace; letter-spacing: 0.04em;"
        >
          {odoPadded}
        </text>
        <text
          x="284"
          y="138.5"
          fill={mutedTextColor}
          font-size="6.8"
          font-weight="700"
          text-anchor="end"
          letter-spacing="0.08em"
        >
          TRIP A
        </text>
        <text
          x="284"
          y="152"
          fill={digitColor}
          fill-opacity="0.92"
          font-size="12"
          font-weight="700"
          text-anchor="end"
          class="tabular-nums"
          style="font-family: ui-monospace, 'Cascadia Mono', Consolas, monospace; letter-spacing: 0.03em;"
        >
          {tripDisplay}
        </text>
      {/if}

      <!-- ==================== LEFT HORIZONTAL COOLANT BAR (C..H) ==================== -->
      <g>
        <g
          transform="translate(26, 129) scale(0.62)"
          fill={coolHot ? DASH_TONE_HEX.red : coolWarm ? '#facc15' : coolCold ? DASH_TONE_HEX.blue : scaleTextColor}
        >
          <path d={coolantIconPath} />
        </g>
        <text x="40" y="156" fill={scaleTextColor} font-size="9.5" font-weight="700" text-anchor="end">C</text>
        {#each coolantBars as bar}
          <rect x={bar.x} y="148" width="4.2" height="9" rx="0.8" fill={bar.fill} />
        {/each}
        <text x="134" y="156" fill={coolHot ? '#ef4444' : coolWarm ? '#facc15' : scaleTextColor} font-size="9.5" font-weight="700" text-anchor="start">H</text>
      </g>

      <!-- ==================== RIGHT HORIZONTAL FUEL BAR (E..F) ==================== -->
      {#if speedo.showFuel}
        <g>
          {#if driveKey === 'RACE'}
            <g transform="translate(412, 128) scale(0.66)" fill="#ff4d2e">
              <path d={mdiFlagCheckered} />
            </g>
          {:else if driveKey === 'SPORT'}
            <g transform="translate(412, 128) scale(0.66)" fill="#ef4444">
              <path d={mdiLightningBolt} transform="translate(-2.8, 0.5) scale(0.84)" />
              <path d={mdiLightningBolt} transform="translate(6.6, -0.5) scale(0.84)" />
            </g>
          {:else if driveKey === 'ECO'}
            <g transform="translate(412, 128) scale(0.66)" fill="#22c55e">
              <path d={mdiLeaf} />
            </g>
          {:else if driveKey === 'EV'}
            <g transform="translate(412, 128) scale(0.66)" fill="#38bdf8">
              <path d={mdiLightningBolt} />
            </g>
          {:else}
            <g
              transform="translate(412, 128) scale(0.66)"
              fill={fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : scaleTextColor}
            >
              <path d={fuelPumpPath} />
            </g>
          {/if}

          <text
            x="375"
            y="143"
            fill={fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : mutedTextColor}
            font-size="8.5"
            font-weight="700"
            text-anchor="middle"
            class="tabular-nums"
          >
            {fuelReadout}
          </text>

          <text x="328" y="156" fill={fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : scaleTextColor} font-size="9.5" font-weight="700" text-anchor="end">E</text>
          {#each fuelBars as bar}
            <rect x={bar.x} y="148" width="4.2" height="9" rx="0.8" fill={bar.fill} />
          {/each}
          <text x="422" y="156" fill={scaleTextColor} font-size="9.5" font-weight="700" text-anchor="start">F</text>
        </g>
      {/if}

      <!-- ==================== BOTTOM S2000 CONSOLE BAR ==================== -->
      <line
        x1="28"
        y1="167"
        x2="432"
        y2="167"
        stroke={faceIsLight ? 'rgba(17,23,34,0.12)' : 'rgba(255,255,255,0.08)'}
        stroke-width="1"
      />

      <!-- Left console readout: Live Server Weather + Mode (clean, no pill badge) -->
      <g transform="translate(34, 177.5) scale(0.64)" fill={weatherVisual.color}>
        <title>{weatherVisual.label}</title>
        <path d={weatherVisual.path} />
      </g>
      <text
        x="54"
        y="185.5"
        fill={vehicle.cruise
          ? DASH_TONE_HEX.green
          : driveKey === 'EV'
            ? '#38bdf8'
            : driveKey === 'ECO'
              ? '#22c55e'
              : driveKey === 'RACE'
                ? '#ff4d2e'
                : scaleTextColor}
        font-size="8.8"
        font-weight="700"
        text-anchor="start"
        dominant-baseline="central"
        letter-spacing="0.06em"
      >
        {vehicle.cruise ? 'CRUISE' : vehicle.driveMode || 'NORMAL'}
      </text>

      <!-- Right console readout: Live Clock with smooth blinking colon (clean, no pill badge) -->
      <text
        x="426"
        y="185.5"
        fill={scaleTextColor}
        font-size={clockFontSize}
        font-weight="700"
        text-anchor="end"
        dominant-baseline="central"
        class="tabular-nums"
        style="font-family: {clockFontFamily}; letter-spacing: 0.05em;"
      >
        {clockParts.h}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.m}
      </text>
    </svg>

    <!-- Recessed center warning telltales overlaid cleanly in bottom console strip -->
    {#if !compact && speedo.showLamps}
      <div class="pointer-events-none absolute bottom-[23px] left-1/2 flex -translate-x-1/2 items-center gap-1.5">
        <DashIcon name="turn-left" size={13} active={leftIndOn} title="Left Signal" />
        <DashIcon
          name={vehicle.lights === 2 ? 'high-beam' : 'low-beam'}
          size={13}
          active={vehicle.lights > 0}
          title="Headlights"
        />
        {#if hasHarness}
          <DashIcon
            name="racing-harness"
            size={13}
            active={true}
            color={harnessColor}
            class={harnessCrit ? 'animate-pulse-warn' : ''}
            title="Racing Harness"
          />
        {:else}
          <DashIcon name="seatbelt" size={13} active={beltAlert} class={seatbeltAlarm ? 'animate-pulse-warn' : ''} title="Seatbelt" />
        {/if}
        <DashIcon name="park-brake" size={13} active={vehicle.handbrake} title="Parking Brake" />
        <DashIcon
          name="check-engine"
          size={13}
          active={engineWarn}
          tone={engineCrit ? 'red' : 'amber'}
          title="Check Engine"
        />
        <DashIcon name="oil-low" size={13} active={engineCrit} title="Oil Pressure" />
        <DashIcon name="abs-fault" size={13} active={vehicle.absActive} title="ABS" />
        <DashIcon name="cruise-on" size={13} active={vehicle.cruise} title="Cruise Control" />
        <DashIcon name="door-open" size={13} active={vehicle.doorOpen} class={doorAlarm ? 'animate-pulse-warn' : ''} title="Door Open" />
        <DashIcon name="turn-right" size={13} active={rightIndOn} title="Right Signal" />
      </div>
    {/if}
  </div>
</div>
