<script lang="ts" module>
  let lfaUid = 0;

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

  const RPM_COLOR_STOPS: [number, [number, number, number]][] = [
    [0.0, [37, 108, 255]],   // Electric Blue
    [0.36, [66, 138, 255]],  // Bright Electric Blue
    [0.5, [148, 152, 248]],  // Luminous Cool-Warm Bridge (zero green cast)
    [0.62, [252, 211, 52]],  // Vivid Racing Yellow
    [0.78, [251, 126, 26]],  // Hot Racing Orange
    [0.9, [242, 56, 44]],    // Crimson Red
    [1.0, [255, 36, 32]],    // Blazing Redline
  ];

  function rpmRampColor(rpm01: number): string {
    const t = Math.max(0, Math.min(1, rpm01));
    for (let i = 0; i < RPM_COLOR_STOPS.length - 1; i++) {
      const [t0, c0] = RPM_COLOR_STOPS[i];
      const [t1, c1] = RPM_COLOR_STOPS[i + 1];
      if (t <= t1) {
        const f = t1 > t0 ? (t - t0) / (t1 - t0) : 0;
        const r = Math.round(c0[0] + (c1[0] - c0[0]) * f);
        const g = Math.round(c0[1] + (c1[1] - c0[1]) * f);
        const b = Math.round(c0[2] + (c1[2] - c0[2]) * f);
        return `rgb(${r}, ${g}, ${b})`;
      }
    }
    return 'rgb(255, 45, 32)';
  }
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import {
    mdiFlagCheckered,
    mdiLeaf,
    mdiLightningBolt,
    mdiOilTemperature,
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
    accentColor = '#2f80ff',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `lfa-${++lfaUid}`;

  // Smooth 60fps needle, lagging comet-trail & telemetry tweening
  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let lagRpm = $state(0);
  let smoothFuel = $state(68);
  let smoothCoolant = $state(82);
  let smoothOilTemp = $state(94);
  let smoothOilPress = $state(3.4);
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

  const phys = createSpeedoPhysics('lfa');
  let tFuel = 68;
  let tCool = 82;
  let tOilT = 94;
  let tOilP = 3.4;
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
      smoothOilTemp += (tOilT - smoothOilTemp) * kSlow;
      smoothOilPress += (tOilP - smoothOilPress) * kSlow;

      const slowDone =
        Math.abs(tFuel - smoothFuel) < 0.05 &&
        Math.abs(tCool - smoothCoolant) < 0.05 &&
        Math.abs(tOilT - smoothOilTemp) < 0.05 &&
        Math.abs(tOilP - smoothOilPress) < 0.02;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
        smoothCoolant = tCool;
        smoothOilTemp = tOilT;
        smoothOilPress = tOilP;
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
    tOilT = clamp(vehicle.oilTemp, 40, 160);
    tOilP = clamp(vehicle.oilPressure, 0, 8);

    if (compact) {
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      lagRpm = phys.lagRpm;
      smoothFuel = tFuel;
      smoothCoolant = tCool;
      smoothOilTemp = tOilT;
      smoothOilPress = tOilP;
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

  // Blinker / redline flash timer (runs ONLY while needed)
  const needsBlink = $derived(
    !compact &&
      (vehicle.indicators !== false ||
        (!vehicle.seatbelt && vehicle.type !== 'bike' && vehicle.speedMs > 4.5) ||
        (speedo.shiftLight && smoothRpm >= 0.94))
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

  // Geometry constants (480×306 viewBox, exact symmetric Lexus LFA layout)
  const CX = 240;
  const CY = 152;
  const R_BEZEL_OUT = 126;
  const R_BEZEL_IN = 113;
  const R_DIAL = 111.5;
  const R_RED_IN = 99;
  const R_CORE_EDGE = 70;
  const R_WING_RIM = 177;
  const R_WING_BAR = 170;
  const WING_SWEEP = 42;

  function polar(r: number, deg: number): [number, number] {
    const a = (deg * Math.PI) / 180;
    return [CX + r * Math.cos(a), CY + r * Math.sin(a)];
  }

  function arcPath(r: number, startDeg: number, endDeg: number, sweep: 0 | 1 = 1): string {
    const [x0, y0] = polar(r, startDeg);
    const [x1, y1] = polar(r, endDeg);
    const delta = Math.abs(endDeg - startDeg);
    const large = delta > 180 ? 1 : 0;
    return `M ${x0.toFixed(2)} ${y0.toFixed(2)} A ${r} ${r} 0 ${large} ${sweep} ${x1.toFixed(2)} ${y1.toFixed(2)}`;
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

  /** Authentic non-linear LFA tachometer scale: 0..4 compressed (15 deg/k), 4..10 expanded (30 deg/k). */
  function rpmKToAngle(k: number): number {
    const clamped = clamp(k, 0, 10);
    return clamped <= 4 ? 90 + clamped * 15 : 150 + (clamped - 4) * 30;
  }

  const majorMarks = [0, 2, 4, 5, 6, 7, 8, 9, 10].map((v) => {
    const deg = rpmKToAngle(v);
    const deep = v === 5 || v === 10;
    const [x0, y0] = polar(deep ? 96 : 100, deg);
    const [x1, y1] = polar(R_DIAL, deg);
    const [lx, ly] = polar(86, deg);
    return { v, deg, x0, y0, x1, y1, lx, ly, deep };
  });

  const minorMarks = [1, 3, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5].map((v) => {
    const deg = rpmKToAngle(v);
    const [x0, y0] = polar(104.5, deg);
    const [x1, y1] = polar(R_DIAL, deg);
    return { v, x0, y0, x1, y1 };
  });

  const fineRedMarks = [7.75, 8.25, 8.75, 9.25, 9.75].map((v) => {
    const deg = rpmKToAngle(v);
    const [x0, y0] = polar(106.5, deg);
    const [x1, y1] = polar(R_DIAL, deg);
    return { v, x0, y0, x1, y1 };
  });

  const bezelNotches = Array.from({ length: 12 }, (_, i) => {
    const deg = i * 30;
    const [x0, y0] = polar(R_BEZEL_IN + 3.5, deg);
    const [x1, y1] = polar(R_BEZEL_OUT - 1.5, deg);
    return { deg, x0, y0, x1, y1, isRedline: deg === 330 };
  });

  const redlineRibbon = sectorPath(R_RED_IN, R_DIAL, rpmKToAngle(7.5), rpmKToAngle(10));
  const redlineWedge = sectorPath(R_CORE_EDGE - 2, R_DIAL, rpmKToAngle(9), rpmKToAngle(10));

  // Symmetric 4 wing gauges
  const coolRimNormal = arcPath(R_WING_RIM, 189, 221, 1);
  const coolRimHot = arcPath(R_WING_RIM, 221, 231, 1);
  const coolTrack = arcPath(R_WING_BAR, 189, 231, 1);

  const fuelRim = arcPath(R_WING_RIM, 129, 171, 1);
  const fuelTrack = arcPath(R_WING_BAR, 129, 171, 1);
  const fuelLowWedge = arcPath(R_WING_BAR, 129, 135.5, 1);

  const oilTRimNormal = arcPath(R_WING_RIM, 351, 319, 0);
  const oilTRimHot = arcPath(R_WING_RIM, 319, 309, 0);
  const oilTTrack = arcPath(R_WING_BAR, 351, 309, 0);

  const oilPRim = arcPath(R_WING_RIM, 51, 9, 0);
  const oilPTrack = arcPath(R_WING_BAR, 51, 9, 0);

  function wingTick(deg: number, r0 = R_WING_RIM - 7.5, r1 = R_WING_RIM): { x0: number; y0: number; x1: number; y1: number } {
    const [x0, y0] = polar(r0, deg);
    const [x1, y1] = polar(r1, deg);
    return { x0, y0, x1, y1 };
  }

  const coolantTicks = [189, 198, 215, 231].map((d) => wingTick(d));
  const fuelTicks = [129, 139.5, 150, 160.5, 171].map((d) => wingTick(d));
  const oilTempTicks = [351, 330, 319, 309].map((d) => wingTick(d));
  const oilPressTicks = [51, 30, 9].map((d) => wingTick(d));

  // Speedo finish + custom color resolution
  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  const finishPalette = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return {
          bezelFill: `url(#${uid}-bezel-dark)`,
          bezelStroke: '#252c38',
          dialFill: `url(#${uid}-dial-dark)`,
          lightDial: false,
          notchColor: '#9fb0c7',
          coreTint: '#05070c',
        };
      case 'glass':
        return {
          bezelFill: 'rgba(18, 25, 38, 0.72)',
          bezelStroke: 'rgba(180, 208, 240, 0.28)',
          dialFill: 'rgba(210, 228, 248, 0.16)',
          lightDial: false,
          notchColor: '#d4e4f7',
          coreTint: '#060a12',
        };
      case 'light':
        return {
          bezelFill: `url(#${uid}-bezel-light)`,
          bezelStroke: '#e2e9f2',
          dialFill: `url(#${uid}-dial-default)`,
          lightDial: true,
          notchColor: '#1f2937',
          coreTint: '#0a0e16',
        };
      case 'carbon':
        return {
          bezelFill: `url(#${uid}-pat-carbon)`,
          bezelStroke: '#2d333f',
          dialFill: `url(#${uid}-dial-dark)`,
          lightDial: false,
          notchColor: '#cbd5e1',
          coreTint: '#05070c',
        };
      case 'brushed':
        return {
          bezelFill: `url(#${uid}-pat-brushed)`,
          bezelStroke: '#525b6a',
          dialFill: `url(#${uid}-dial-brushed)`,
          lightDial: false,
          notchColor: '#e2e8f0',
          coreTint: '#070a10',
        };
      case 'frosted':
        return {
          bezelFill: 'rgba(196, 210, 228, 0.24)',
          bezelStroke: 'rgba(230, 240, 252, 0.34)',
          dialFill: `url(#${uid}-dial-frosted)`,
          lightDial: true,
          notchColor: '#eef4fb',
          coreTint: '#080c14',
        };
      case 'neon':
        return {
          bezelFill: '#0b0f17',
          bezelStroke: customGlow || accentColor || '#38bdf8',
          dialFill: `url(#${uid}-dial-dark)`,
          lightDial: false,
          notchColor: customGlow || accentColor || '#38bdf8',
          coreTint: '#05070c',
        };
      case 'wood':
        return {
          bezelFill: `url(#${uid}-pat-wood)`,
          bezelStroke: '#6d492d',
          dialFill: `url(#${uid}-dial-wood)`,
          lightDial: true,
          notchColor: '#f0dfc4',
          coreTint: '#0b0907',
        };
      default:
        return {
          bezelFill: `url(#${uid}-bezel-default)`,
          bezelStroke: '#313744',
          dialFill: `url(#${uid}-dial-default)`,
          lightDial: true,
          notchColor: '#e6ebf2',
          coreTint: '#05070c',
        };
    }
  });

  const resolvedDialFill = $derived(customFace || finishPalette.dialFill);
  const dialIsLight = $derived(customFace ? isLightHex(customFace) : finishPalette.lightDial);
  const tickColor = $derived(dialIsLight ? '#11151d' : '#dde6f2');
  const minorTickColor = $derived(dialIsLight ? '#1a1f28' : '#a7b4c7');
  const fineTickColor = $derived(dialIsLight ? '#231618' : '#f8d4cc');
  const dialNumberColor = $derived(customNumbers || (dialIsLight ? '#11151d' : '#eef4fb'));
  const speedNumberColor = $derived(customNumbers || '#ffffff');
  const captionColor = $derived(dialIsLight ? '#505866' : '#8b98ac');
  const resolvedGlowColor = $derived(customGlow || (speedo.finish === 'neon' ? accentColor || '#38bdf8' : '#2f80ff'));
  const showOuterGlow = $derived(speedo.glow && (speedo.finish === 'neon' || Boolean(customGlow)));

  // Font family & optical scale for speed/tach numerals and independent clock font
  const numFontFamily = $derived(SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default);
  const speedFontSize = $derived(
    Number((33 * Math.min(1.16, SPEEDO_CLOCK_SCALE[speedo.numFont ?? 'default'] ?? 1)).toFixed(1))
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'digital'] ?? SPEEDO_FONT_CSS.digital);
  const clockFontSize = $derived(
    Number((14.5 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'digital'] ?? 1)).toFixed(1))
  );
  const speedLetterSpacing = $derived(
    speedo.numFont === 'wide' || speedo.numFont === 'extended'
      ? '0.04em'
      : speedo.numFont === 'condensed' || speedo.numFont === 'sport'
        ? '-0.02em'
        : '-0.01em'
  );

  // Needle geometry based on needle style
  const needleDims = $derived.by(() => {
    switch (speedo.needle) {
      case 'slim':
        return { outer: 2.2, main: 1.25, spine: 0.45, outerAlpha: 0.28 };
      case 'bold':
        return { outer: 5.2, main: 3.2, spine: 1.15, outerAlpha: 0.44 };
      case 'glow':
        return { outer: 9.2, main: 2.5, spine: 1.0, outerAlpha: 0.72 };
      default:
        return { outer: 3.6, main: 2.1, spine: 0.75, outerAlpha: 0.42 };
    }
  });

  // Dynamic values (driven by settings.speedo.unit)
  const activeUnit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(activeUnit === 'mph');
  const displaySpeed = $derived(Math.round(smoothSpeed * (isMph ? 2.236936 : 3.6)));
  const unitLabel = $derived(isMph ? 'mph' : 'km/h');
  const distUnit = $derived(isMph ? 'mi' : 'km');
  const tripDisplay = $derived((vehicle.tripKm * (isMph ? 0.621371 : 1)).toFixed(1));
  const odoDisplay = $derived(Math.round(vehicle.odoKm * (isMph ? 0.621371 : 1)));
  const fuelRangeVal = $derived(
    Math.round(smoothFuel * (vehicle.isElectric ? 4.4 : 5.2) * (isMph ? 0.621371 : 1))
  );
  const fuelReadout = $derived(
    speedo.fuelDisplay === 'range' ? `${fuelRangeVal} ${distUnit}` : `${Math.round(smoothFuel)}%`
  );

  const needleDeg = $derived(rpmKToAngle(smoothRpm * 10));
  const lagNeedleDeg = $derived(rpmKToAngle(lagRpm * 10));
  const isRedline = $derived(smoothRpm >= 0.9);
  const dynamicRpmColor = $derived(rpmRampColor(smoothRpm));
  const needlePrimary = $derived(
    customNeedle || (speedo.needle === 'glow' ? dynamicRpmColor : isRedline ? '#ff4632' : '#2f80ff')
  );

  // Pixel-continuous GPU conic-gradient trail (zero pie-slice banding, smooth Blue -> Yellow -> Red).
  // Active ONLY when needle === 'glow' AND glow === true.
  // When needle === 'glow' and glow === false, ONLY the needle itself glows (no dial trail).
  const showNeedleTrail = $derived(speedo.showRpm && speedo.needle === 'glow' && speedo.glow);

  // Continuous Blue -> Yellow -> Red conic spectrum aligned to LFA 0..10k (0deg = 6:00, 240deg = 2:00)
  const trailColorGradient = $derived(
    customNeedle
      ? `conic-gradient(from 180deg at 50% 50%, ${customNeedle} 0deg, ${customNeedle} 245deg, transparent 250deg)`
      : `conic-gradient(from 180deg at 50% 50%, #1d6bff 0deg, #3b82f6 52deg, #8b96f8 82deg, #facc15 124deg, #fb923c 168deg, #ef4444 206deg, #ff2420 240deg, #ff2420 246deg, transparent 252deg)`
  );

  // Dynamic smooth opacity mask sweeping continuously with the needle + inertia wake
  const trailMaskGradient = $derived.by(() => {
    if (!showNeedleTrail) return 'none';
    const sweep = clamp(needleDeg - 90, 0, 240);
    const lagSweep = clamp(lagNeedleDeg - 90, 0, 240);
    if (sweep < 0.8 && lagSweep < 0.8) return 'none';

    const baseAlpha = dialIsLight ? 0.16 : 0.2;
    const midAlpha = dialIsLight ? 0.44 : 0.52;
    const peakAlpha = dialIsLight ? 0.78 : 0.88;

    if (sweep >= lagSweep - 0.5) {
      const wakeLen = Math.min(82, Math.max(34, (sweep - lagSweep) * 2.1));
      const wakeStart = Math.max(0, sweep - wakeLen);
      const hotStart = Math.max(wakeStart, sweep - Math.min(12, sweep * 0.28));
      const cut = Math.min(244, sweep + 0.7);
      return `conic-gradient(from 180deg at 50% 50%, rgba(0,0,0,${baseAlpha}) 0deg, rgba(0,0,0,${midAlpha}) ${wakeStart.toFixed(2)}deg, rgba(0,0,0,${(peakAlpha * 0.92).toFixed(2)}) ${hotStart.toFixed(2)}deg, rgba(0,0,0,${peakAlpha}) ${sweep.toFixed(2)}deg, rgba(0,0,0,0) ${cut.toFixed(2)}deg, rgba(0,0,0,0) 360deg)`;
    }

    // Decelerating smoothly: soft ghost afterglow fades cleanly ahead of the dropping needle
    const hotBack = Math.max(0, sweep - Math.min(14, sweep * 0.35));
    const ghostEnd = Math.min(244, lagSweep + 1.5);
    const ghostMid = (sweep + ghostEnd) * 0.5;
    return `conic-gradient(from 180deg at 50% 50%, rgba(0,0,0,${baseAlpha}) 0deg, rgba(0,0,0,${midAlpha}) ${hotBack.toFixed(2)}deg, rgba(0,0,0,${peakAlpha}) ${sweep.toFixed(2)}deg, rgba(0,0,0,${(peakAlpha * 0.46).toFixed(2)}) ${ghostMid.toFixed(2)}deg, rgba(0,0,0,0) ${ghostEnd.toFixed(2)}deg, rgba(0,0,0,0) 360deg)`;
  });

  const trailHasVisual = $derived(showNeedleTrail && trailMaskGradient !== 'none');

  // Vector-sharp outer luminous accent arc along the dial rim (90° -> needleDeg)
  const trailOuterRimPath = $derived(
    showNeedleTrail && needleDeg > 91 ? arcPath(R_DIAL - 1.4, 90, needleDeg, 1) : ''
  );

  // Curved Shift Light Trail hugging upper tachometer bezel (6k..10k RPM = 210°..330°, continuous gradient)
  const R_SHIFT_TRAIL = R_BEZEL_OUT + 4.5;
  const shiftTrackPath = arcPath(R_SHIFT_TRAIL, 210, 330, 1);
  const shiftFlash = $derived(smoothRpm >= 0.94);
  const shiftActiveDeg = $derived(210 + clamp((smoothRpm - 0.6) / 0.4, 0, 1) * 120);
  const shiftActivePath = $derived.by(() => {
    if (!speedo.shiftLight || compact) return '';
    if (shiftFlash) return blinkPhase ? shiftTrackPath : '';
    return shiftActiveDeg > 210.8 ? arcPath(R_SHIFT_TRAIL, 210, shiftActiveDeg, 1) : '';
  });

  // Dynamic wing fills (0..1)
  const coolPct = $derived(clamp((smoothCoolant - 40) / 90, 0.04, 1));
  const fuelPct = $derived(clamp(smoothFuel / 100, 0.03, 1));
  const oilTPct = $derived(clamp((smoothOilTemp - 40) / 120, 0.04, 1));
  const oilPPct = $derived(clamp(smoothOilPress / 8, 0.03, 1));

  const coolFillPath = $derived(arcPath(R_WING_BAR, 189, 189 + coolPct * WING_SWEEP, 1));
  const fuelFillPath = $derived(arcPath(R_WING_BAR, 129, 129 + fuelPct * WING_SWEEP, 1));
  const oilTFillPath = $derived(arcPath(R_WING_BAR, 351, 351 - oilTPct * WING_SWEEP, 0));
  const oilPFillPath = $derived(arcPath(R_WING_BAR, 51, 51 - oilPPct * WING_SWEEP, 0));

  const coolHot = $derived(smoothCoolant >= 115);
  const coolWarm = $derived(smoothCoolant >= 105 && smoothCoolant < 115);
  const coolCold = $derived(smoothCoolant <= 52);
  const fuelCrit = $derived(smoothFuel <= 19);
  const fuelWarn = $derived(smoothFuel > 19 && smoothFuel <= 40);
  const oilHot = $derived(smoothOilTemp >= 135);
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const engineCrit = $derived(vehicle.engineOn && vehicle.engineHealth < 300);

  const coolBarColor = $derived(
    coolHot ? DASH_TONE_HEX.red : coolWarm ? '#facc15' : coolCold ? DASH_TONE_HEX.blue : '#dce6f2'
  );
  const fuelBarColor = $derived(
    fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : '#dce6f2'
  );
  const oilTBarColor = $derived(oilHot ? DASH_TONE_HEX.red : '#dce6f2');
  const oilPBarColor = $derived(engineCrit ? DASH_TONE_HEX.red : engineWarn ? DASH_TONE_HEX.amber : '#dce6f2');

  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const hasHarness = $derived(vehicle.type !== 'bike' && vehicle.harness === true);
  const harnessColor = $derived(harnessToneColor(vehicle.harnessDurability));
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

  // Embedded @mdi/js paths for the 4 curved wing symbols
  const coolantIconPath = DASH_ICONS['coolant-hot'].path;
  const fuelPumpPath = DASH_ICONS['fuel-low'].path;
  const oilTempIconPath = mdiOilTemperature;
  const oilPressIconPath = DASH_ICONS['oil-low'].path;

  // Drive mode visual state for bottom-left energy/fuel wing icon
  const driveKey = $derived(resolveDriveMode(vehicle.driveMode, vehicle.isElectric));
  const modeLabelColor = $derived(
    vehicle.cruise
      ? DASH_TONE_HEX.green
      : driveKey === 'EV'
        ? '#38bdf8'
        : driveKey === 'ECO'
          ? DASH_TONE_HEX.green
          : driveKey === 'RACE'
            ? '#ff4d2e'
            : '#f4f8fd'
  );

  // Server weather icon mapping (supports all native GTA V / FiveM weather types + day/night)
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

</script>

<div class="relative inline-flex flex-col items-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <!-- Main Lexus LFA SVG Cluster -->
  <svg
    viewBox="0 0 480 306"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[240px] w-[376px] overflow-visible'}
    aria-label="LFA Digital Speedometer"
  >
    <defs>
      <!-- Bezel finishes -->
      <linearGradient id={`${uid}-bezel-default`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#2a2f3a" />
        <stop offset="48%" stop-color="#13161d" />
        <stop offset="100%" stop-color="#212630" />
      </linearGradient>
      <linearGradient id={`${uid}-bezel-dark`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#161b24" />
        <stop offset="50%" stop-color="#0a0d13" />
        <stop offset="100%" stop-color="#151922" />
      </linearGradient>
      <linearGradient id={`${uid}-bezel-light`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#dce4ef" />
        <stop offset="48%" stop-color="#9ca7b8" />
        <stop offset="100%" stop-color="#cfd8e4" />
      </linearGradient>

      <!-- Custom vector surface patterns: Carbon, Brushed Metal, Walnut Wood -->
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

      <!-- Dial ring faces -->
      <radialGradient id={`${uid}-dial-default`} cx="50%" cy="50%" r="50%">
        <stop offset="60%" stop-color="#edf2f8" />
        <stop offset="86%" stop-color="#ffffff" />
        <stop offset="100%" stop-color="#dfe6f0" />
      </radialGradient>
      <radialGradient id={`${uid}-dial-dark`} cx="50%" cy="50%" r="50%">
        <stop offset="60%" stop-color="#171d28" />
        <stop offset="86%" stop-color="#111620" />
        <stop offset="100%" stop-color="#1b2230" />
      </radialGradient>
      <radialGradient id={`${uid}-dial-brushed`} cx="50%" cy="50%" r="50%">
        <stop offset="60%" stop-color="#2a313c" />
        <stop offset="86%" stop-color="#1f252f" />
        <stop offset="100%" stop-color="#313946" />
      </radialGradient>
      <radialGradient id={`${uid}-dial-frosted`} cx="50%" cy="50%" r="50%">
        <stop offset="60%" stop-color="#d8e2ee" />
        <stop offset="86%" stop-color="#e7eff7" />
        <stop offset="100%" stop-color="#c9d6e6" />
      </radialGradient>
      <radialGradient id={`${uid}-dial-wood`} cx="50%" cy="50%" r="50%">
        <stop offset="60%" stop-color="#f2ecdf" />
        <stop offset="86%" stop-color="#fbf7ee" />
        <stop offset="100%" stop-color="#e4dac7" />
      </radialGradient>

      <radialGradient id={`${uid}-core-well`} cx="50%" cy="50%" r="50%">
        <stop offset="0%" stop-color={finishPalette.coreTint} stop-opacity="1" />
        <stop offset="84%" stop-color="#060910" stop-opacity="1" />
        <stop offset="91%" stop-color="#0c121e" stop-opacity="0.86" />
        <stop offset="96%" stop-color="#162030" stop-opacity="0.28" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </radialGradient>

      <!-- Needle fades smoothly inside the center core so LCD text stays 100% unobstructed -->
      <linearGradient id={`${uid}-needle-outer`} x1={CX + 46} y1={CY} x2={CX + R_DIAL} y2={CY} gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color={needlePrimary} stop-opacity="0" />
        <stop offset="28%" stop-color={needlePrimary} stop-opacity={needleDims.outerAlpha * 0.42} />
        <stop offset="44%" stop-color={needlePrimary} stop-opacity={needleDims.outerAlpha * 0.9} />
        <stop offset="100%" stop-color={needlePrimary} stop-opacity={needleDims.outerAlpha} />
      </linearGradient>
      <linearGradient id={`${uid}-needle-main`} x1={CX + 50} y1={CY} x2={CX + R_DIAL} y2={CY} gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color={needlePrimary} stop-opacity="0" />
        <stop offset="24%" stop-color={needlePrimary} stop-opacity="0.28" />
        <stop offset="39%" stop-color={needlePrimary} stop-opacity="1" />
        <stop offset="100%" stop-color={needlePrimary} stop-opacity="1" />
      </linearGradient>
      <linearGradient id={`${uid}-needle-spine`} x1={CX + 62} y1={CY} x2={CX + R_DIAL} y2={CY} gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color="#f3f8ff" stop-opacity="0" />
        <stop offset="25%" stop-color="#f3f8ff" stop-opacity="0.92" />
        <stop offset="100%" stop-color="#f3f8ff" stop-opacity="0.98" />
      </linearGradient>

      <radialGradient id={`${uid}-red-wedge`} cx={CX} cy={CY} r={R_DIAL} gradientUnits="userSpaceOnUse">
        <stop offset="62%" stop-color="#f05028" stop-opacity="0.36" />
        <stop offset="86%" stop-color="#f05028" stop-opacity="0.92" />
        <stop offset="100%" stop-color="#ff4c24" stop-opacity="1" />
      </radialGradient>

      <!-- Smooth continuous Blue -> Yellow -> Red gradients for curved Shift Trail & outer rim -->
      <linearGradient id={`${uid}-shift-grad`} x1="128" y1="78" x2="356" y2="86" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color="#256cff" />
        <stop offset="30%" stop-color="#8b96f8" />
        <stop offset="56%" stop-color="#facc15" />
        <stop offset="78%" stop-color="#fb923c" />
        <stop offset="100%" stop-color="#ff2420" />
      </linearGradient>

      <linearGradient id={`${uid}-rim-grad`} x1="150" y1="255" x2="335" y2="62" gradientUnits="userSpaceOnUse">
        <stop offset="0%" stop-color={customNeedle || '#1d6bff'} />
        <stop offset="36%" stop-color={customNeedle || '#8b96f8'} />
        <stop offset="60%" stop-color={customNeedle || '#facc15'} />
        <stop offset="82%" stop-color={customNeedle || '#fb923c'} />
        <stop offset="100%" stop-color={customNeedle || '#ff2420'} />
      </linearGradient>

      <clipPath id={`${uid}-dial-clip`}>
        <circle cx={CX} cy={CY} r={R_DIAL} />
      </clipPath>
    </defs>

    <!-- Sleek Left Outer-Rim Nitro Arc hugging the LFA wing curvature -->
    <NitroRimArc
      cx={CX}
      cy={CY}
      r={184.5}
      startDeg={148}
      endDeg={212}
      nitro={vehicle.nitro}
      active={!compact && vehicle.hasNitro === true}
      boosting={vehicle.nitroActive === true}
      glow={speedo.glow}
      showLabel={speedo.showNitroLabel === true}
      strokeWidth={3.2}
      labelDeg={180}
      labelOffset={10}
    />

    <!-- ==================== 4 SATELLITE CURVED WING GAUGES (FRAMELESS — ZERO BACKING PANEL) ==================== -->
    <!-- Top-Left: Coolant Temperature (40..130 C) -->
    <g>
      <path d={coolTrack} fill="none" stroke="rgba(8, 12, 20, 0.48)" stroke-width="7" stroke-linecap="butt" />
      <path d={coolFillPath} fill="none" stroke={coolBarColor} stroke-width="7" stroke-linecap="butt" />
      <path d={coolRimNormal} fill="none" stroke="rgba(226, 236, 248, 0.68)" stroke-width="1.35" />
      <path d={coolRimHot} fill="none" stroke="#ef4444" stroke-width="1.8" />
      {#each coolantTicks as tk}
        <line x1={tk.x0} y1={tk.y0} x2={tk.x1} y2={tk.y1} stroke="rgba(232, 240, 250, 0.78)" stroke-width="1.15" />
      {/each}
      <text x="136" y="18" fill="#eef4fb" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="11" font-weight="600" text-anchor="start">130°C</text>
      <text x="108" y="61" fill="#e2ebf6" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="10.5" font-weight="600" text-anchor="start">100</text>
      <text x="85" y="106" fill="#e2ebf6" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="10.5" font-weight="600" text-anchor="start">70</text>
      <text x="80" y="129" fill="#e2ebf6" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="10.5" font-weight="600" text-anchor="start">40</text>
      <g
        transform="translate(105, 72) scale(0.84)"
        fill={coolHot ? DASH_TONE_HEX.red : coolWarm ? '#facc15' : coolCold ? DASH_TONE_HEX.blue : '#dce6f2'}
        stroke="rgba(6, 9, 16, 0.76)"
        stroke-width="1.6"
        stroke-linejoin="round"
        paint-order="stroke"
      >
        <path d={coolantIconPath} />
      </g>
    </g>

    <!-- Mid-Left: Live Server Weather Icon -->
    <g
      transform="translate(72, 140) scale(1)"
      fill={weatherVisual.color}
      stroke="rgba(6, 9, 16, 0.76)"
      stroke-width="1.5"
      stroke-linejoin="round"
      paint-order="stroke"
    >
      <title>{weatherVisual.label}</title>
      <path d={weatherVisual.path} />
    </g>

    <!-- Bottom-Left: Fuel Level (0..1/1) + Drive Mode Icon + Readout (Putih -> Kuning -> Merah) -->
    {#if speedo.showFuel}
      <g>
        <path d={fuelTrack} fill="none" stroke="rgba(8, 12, 20, 0.48)" stroke-width="7" stroke-linecap="butt" />
        <path d={fuelLowWedge} fill="none" stroke="#ef4444" stroke-width="7" stroke-linecap="butt" opacity={fuelCrit ? 1 : 0.42} />
        <path d={fuelFillPath} fill="none" stroke={fuelBarColor} stroke-width="7" stroke-linecap="butt" />
        <path d={fuelRim} fill="none" stroke="rgba(226, 236, 248, 0.68)" stroke-width="1.35" />
        {#each fuelTicks as tk}
          <line x1={tk.x0} y1={tk.y0} x2={tk.x1} y2={tk.y1} stroke="rgba(232, 240, 250, 0.78)" stroke-width="1.15" />
        {/each}
        <text x="80" y="180" fill="#e2ebf6" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="10.5" font-weight="600" text-anchor="start">1/1</text>
        <text x="136" y="290" fill={fuelCrit ? DASH_TONE_HEX.red : '#eef4fb'} stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="11" font-weight="700" text-anchor="start">0</text>
        <circle
          cx="150"
          cy="286.5"
          r="3.4"
          fill={fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : 'rgba(239,68,68,0.42)'}
          stroke="rgba(6, 9, 16, 0.75)"
          stroke-width="1"
        />

        {#if driveKey === 'RACE'}
          <!-- Race: checkered racing flag in vivid red-orange -->
          <g transform="translate(97, 200) scale(0.86)" fill="#ff4d2e" stroke="rgba(6, 9, 16, 0.76)" stroke-width="1.6" stroke-linejoin="round" paint-order="stroke">
            <path d={mdiFlagCheckered} />
          </g>
        {:else if driveKey === 'SPORT'}
          <!-- Sport: twin performance lightning bolts in racing red -->
          <g transform="translate(97, 200) scale(0.86)" fill="#ef4444" stroke="rgba(6, 9, 16, 0.76)" stroke-width="1.6" stroke-linejoin="round" paint-order="stroke">
            <path d={mdiLightningBolt} transform="translate(-2.8, 0.5) scale(0.84)" />
            <path d={mdiLightningBolt} transform="translate(6.6, -0.5) scale(0.84)" />
          </g>
        {:else if driveKey === 'ECO'}
          <!-- Eco: solid filled green leaf -->
          <g transform="translate(97, 200) scale(0.86)" fill="#22c55e" stroke="rgba(6, 9, 16, 0.76)" stroke-width="1.6" stroke-linejoin="round" paint-order="stroke">
            <path d={mdiLeaf} />
          </g>
        {:else if driveKey === 'EV'}
          <!-- EV: solid filled electric-blue lightning bolt -->
          <g transform="translate(97, 200) scale(0.86)" fill="#38bdf8" stroke="rgba(6, 9, 16, 0.76)" stroke-width="1.6" stroke-linejoin="round" paint-order="stroke">
            <path d={mdiLightningBolt} />
          </g>
        {:else}
          <!-- Normal: solid filled fuel pump -->
          <g
            transform="translate(97, 200) scale(0.86)"
            fill={fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : '#eef4fb'}
            stroke="rgba(6, 9, 16, 0.76)"
            stroke-width="1.6"
            stroke-linejoin="round"
            paint-order="stroke"
          >
            <path d={fuelPumpPath} />
          </g>
        {/if}

        <!-- Fuel Readout (Percent or Range Left) -->
        <text
          x="126"
          y="246"
          fill={fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : '#e6eef8'}
          stroke="rgba(6, 9, 16, 0.85)"
          stroke-width="2.4"
          stroke-linejoin="round"
          paint-order="stroke"
          font-size="9.5"
          font-weight="700"
          text-anchor="middle"
          class="tabular-nums"
        >
          {fuelReadout}
        </text>
      </g>
    {/if}

    <!-- Top-Right: Oil Temperature (40..160 C) -->
    <g>
      <path d={oilTTrack} fill="none" stroke="rgba(8, 12, 20, 0.48)" stroke-width="7" stroke-linecap="butt" />
      <path d={oilTFillPath} fill="none" stroke={oilTBarColor} stroke-width="7" stroke-linecap="butt" />
      <path d={oilTRimNormal} fill="none" stroke="rgba(226, 236, 248, 0.68)" stroke-width="1.35" />
      <path d={oilTRimHot} fill="none" stroke="#ef4444" stroke-width="1.8" />
      {#each oilTempTicks as tk}
        <line x1={tk.x0} y1={tk.y0} x2={tk.x1} y2={tk.y1} stroke="rgba(232, 240, 250, 0.78)" stroke-width="1.15" />
      {/each}
      <text x="344" y="18" fill="#eef4fb" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="11" font-weight="600" text-anchor="end">160°C</text>
      <text x="380" y="74" fill="#e2ebf6" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="10.5" font-weight="600" text-anchor="end">100</text>
      <text x="400" y="129" fill="#e2ebf6" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="10.5" font-weight="600" text-anchor="end">40</text>
      <g
        transform="translate(361, 83) scale(0.86)"
        fill={oilHot ? DASH_TONE_HEX.red : '#dce6f2'}
        stroke="rgba(6, 9, 16, 0.76)"
        stroke-width="1.6"
        stroke-linejoin="round"
        paint-order="stroke"
      >
        <path d={oilTempIconPath} />
      </g>
    </g>

    <!-- Mid-Right: Clock (Game World Time or Real World Time, independent clockFont) -->
    <g>
      <text
        x="396"
        y={CY}
        fill="#f4f8ff"
        stroke="rgba(6, 9, 16, 0.88)"
        stroke-width="2.8"
        stroke-linejoin="round"
        paint-order="stroke"
        font-size={clockFontSize}
        font-weight="700"
        text-anchor="middle"
        dominant-baseline="central"
        class="tabular-nums"
        style="font-family: {clockFontFamily};"
      >
        {clockParts.h}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.m}
      </text>
    </g>

    <!-- Bottom-Right: Oil Pressure (0..8 x100kPa) -->
    <g>
      <path d={oilPTrack} fill="none" stroke="rgba(8, 12, 20, 0.48)" stroke-width="7" stroke-linecap="butt" />
      <path d={oilPFillPath} fill="none" stroke={oilPBarColor} stroke-width="7" stroke-linecap="butt" />
      <path d={oilPRim} fill="none" stroke="rgba(226, 236, 248, 0.68)" stroke-width="1.35" />
      {#each oilPressTicks as tk}
        <line x1={tk.x0} y1={tk.y0} x2={tk.x1} y2={tk.y1} stroke="rgba(232, 240, 250, 0.78)" stroke-width="1.15" />
      {/each}
      <text x="400" y="180" fill="#e2ebf6" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="10.5" font-weight="600" text-anchor="end">8</text>
      <text x="380" y="237" fill="#e2ebf6" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="10.5" font-weight="600" text-anchor="end">4</text>
      <text x="344" y="290" fill="#eef4fb" stroke="rgba(6, 9, 16, 0.85)" stroke-width="2.4" stroke-linejoin="round" paint-order="stroke" font-size="11" font-weight="700" text-anchor="end">
        <tspan fill="#cbd5e4" font-size="9" font-weight="600">×100kPa </tspan>0
      </text>
      <g
        transform="translate(361, 203) scale(0.88)"
        fill={engineCrit ? DASH_TONE_HEX.red : engineWarn ? DASH_TONE_HEX.amber : '#dce6f2'}
        stroke="rgba(6, 9, 16, 0.76)"
        stroke-width="1.6"
        stroke-linejoin="round"
        paint-order="stroke"
      >
        <path d={oilPressIconPath} />
      </g>
    </g>

    <!-- ==================== MAIN LFA TACHOMETER RING ==================== -->
    <!-- Optional SVG outer luminous glow halo (pure translucent SVG rings, zero CSS shadow) -->
    {#if showOuterGlow}
      <circle cx={CX} cy={CY} r={R_BEZEL_OUT + 5.5} fill="none" stroke={resolvedGlowColor} stroke-width="4" stroke-opacity="0.14" />
      <circle cx={CX} cy={CY} r={R_BEZEL_OUT + 2.5} fill="none" stroke={resolvedGlowColor} stroke-width="2" stroke-opacity="0.34" />
    {/if}

    <!-- Curved Shift Light Arc Trail hugging the top tachometer bezel (continuous Blue -> Yellow -> Red) -->
    {#if !compact && speedo.shiftLight}
      <path d={shiftTrackPath} fill="none" stroke="rgba(8, 12, 20, 0.42)" stroke-width="3.2" stroke-linecap="round" />
      {#if shiftActivePath}
        {#if speedo.glow}
          <path
            d={shiftActivePath}
            fill="none"
            stroke={shiftFlash ? '#ff2420' : `url(#${uid}-shift-grad)`}
            stroke-width="7.4"
            stroke-opacity="0.28"
            stroke-linecap="round"
          />
        {/if}
        <path
          d={shiftActivePath}
          fill="none"
          stroke={shiftFlash ? '#ff2420' : `url(#${uid}-shift-grad)`}
          stroke-width="3.3"
          stroke-linecap="round"
        />
      {/if}
    {/if}

    <circle cx={CX} cy={CY} r={R_BEZEL_OUT} fill={finishPalette.bezelFill} stroke={finishPalette.bezelStroke} stroke-width="1.6" />
    {#each bezelNotches as n}
      <line
        x1={n.x0}
        y1={n.y0}
        x2={n.x1}
        y2={n.y1}
        stroke={n.isRedline ? '#ef3b2d' : finishPalette.notchColor}
        stroke-width={n.isRedline ? 2.4 : 1.8}
        stroke-linecap="round"
      />
    {/each}
    <circle cx={CX} cy={CY} r={R_BEZEL_IN} fill="#0a0d13" stroke="#2c3340" stroke-width="1.4" />

    <!-- Tach dial face (respects finish & custom Face color) -->
    <circle cx={CX} cy={CY} r={R_DIAL} fill={resolvedDialFill} />

    {#if speedo.showRpm}
      <!-- Redline outer ribbon (7.5..10) + radial full wedge (9..10) -->
      <path d={redlineRibbon} fill="#f05028" />
      <path d={redlineWedge} fill={`url(#${uid}-red-wedge)`} />

      <!-- Pixel-continuous GPU conic-gradient Blue -> Yellow -> Red trail (zero pie-slice banding) -->
      {#if trailHasVisual}
        <g clip-path={`url(#${uid}-dial-clip)`}>
          <foreignObject
            x={CX - R_DIAL}
            y={CY - R_DIAL}
            width={R_DIAL * 2}
            height={R_DIAL * 2}
          >
            <div
              class="h-full w-full rounded-full"
              style="
                -webkit-mask-image: radial-gradient(circle at 50% 50%, transparent 56%, rgba(0,0,0,0.62) 68%, rgba(0,0,0,0.94) 85%, rgba(0,0,0,1) 100%);
                mask-image: radial-gradient(circle at 50% 50%, transparent 56%, rgba(0,0,0,0.62) 68%, rgba(0,0,0,0.94) 85%, rgba(0,0,0,1) 100%);
              "
            >
              <div
                class="h-full w-full rounded-full"
                style="
                  background: {trailColorGradient};
                  -webkit-mask-image: {trailMaskGradient};
                  mask-image: {trailMaskGradient};
                "
              ></div>
            </div>
          </foreignObject>
        </g>
        {#if trailOuterRimPath}
          <path
            d={trailOuterRimPath}
            fill="none"
            stroke={`url(#${uid}-rim-grad)`}
            stroke-width="3.2"
            stroke-opacity="0.92"
            stroke-linecap="round"
          />
        {/if}
      {/if}

      <!-- Tachometer ticks (All / Major / None) -->
      {#if speedo.ticks === 'all'}
        {#each fineRedMarks as m}
          <line x1={m.x0} y1={m.y0} x2={m.x1} y2={m.y1} stroke={fineTickColor} stroke-width="1" />
        {/each}
        {#each minorMarks as m}
          <line x1={m.x0} y1={m.y0} x2={m.x1} y2={m.y1} stroke={minorTickColor} stroke-width="1.4" />
        {/each}
      {/if}

      {#each majorMarks as m}
        {#if speedo.ticks !== 'none'}
          <line
            x1={m.x0}
            y1={m.y0}
            x2={m.x1}
            y2={m.y1}
            stroke={tickColor}
            stroke-width={m.deep ? 2.5 : 2.1}
            stroke-linecap="butt"
          />
        {/if}
        <text
          x={m.lx}
          y={m.ly}
          fill={dialNumberColor}
          font-size="16"
          font-weight="700"
          text-anchor="middle"
          dominant-baseline="central"
          style="font-family: {numFontFamily};"
        >
          {m.v}
        </text>
      {/each}

      <!-- ×1000 r/min caption beside 0 -->
      <text x={CX + 27} y={CY + 82} fill={captionColor} font-size="8.5" font-weight="600" text-anchor="middle">×1000</text>
      <text x={CX + 27} y={CY + 91.5} fill={captionColor} font-size="8.5" font-weight="600" text-anchor="middle">r/min</text>
    {/if}

    <!-- Soft obsidian center well -->
    <circle cx={CX} cy={CY} r={R_CORE_EDGE + 8} fill={`url(#${uid}-core-well)`} />
    <circle
      cx={CX}
      cy={CY}
      r={R_CORE_EDGE - 2.5}
      fill="none"
      stroke={showNeedleTrail ? needlePrimary : isRedline ? 'rgba(240, 80, 40, 0.55)' : customGlow || (speedo.glow ? resolvedGlowColor : 'rgba(255,255,255,0.12)')}
      stroke-opacity={showNeedleTrail ? 0.65 : isRedline ? 1 : speedo.glow ? 0.28 : 0.14}
      stroke-width={showNeedleTrail ? 1.6 : 1.1}
    />

    <!-- LFA Needle (hidden when showRpm === false; respects needle style & glow toggle) -->
    {#if speedo.showRpm}
      <g transform={`rotate(${needleDeg.toFixed(2)} ${CX} ${CY})`}>
        {#if speedo.glow || speedo.needle === 'glow'}
          <polygon
            points={`${CX + 46},${CY - needleDims.outer} ${CX + R_DIAL - 2},${CY - needleDims.outer * 0.25} ${CX + R_DIAL - 2},${CY + needleDims.outer * 0.25} ${CX + 46},${CY + needleDims.outer}`}
            fill={`url(#${uid}-needle-outer)`}
          />
        {/if}
        <polygon
          points={`${CX + 50},${CY - needleDims.main} ${CX + R_DIAL - 1},${CY - needleDims.main * 0.26} ${CX + R_DIAL - 1},${CY + needleDims.main * 0.26} ${CX + 50},${CY + needleDims.main}`}
          fill={`url(#${uid}-needle-main)`}
        />
        <polygon
          points={`${CX + 62},${CY - needleDims.spine} ${CX + R_DIAL - 2},${CY - needleDims.spine * 0.33} ${CX + R_DIAL - 2},${CY + needleDims.spine * 0.33} ${CX + 62},${CY + needleDims.spine}`}
          fill={`url(#${uid}-needle-spine)`}
        />
      </g>
    {/if}

    <!-- ==================== CENTER DIGITAL LCD READOUT ==================== -->
    <text
      x={CX}
      y={CY - 39}
      fill={speedNumberColor}
      font-size={speedFontSize}
      font-weight="700"
      text-anchor="middle"
      dominant-baseline="central"
      class="tabular-nums"
      style="font-family: {numFontFamily}; letter-spacing: {speedLetterSpacing};"
    >
      {displaySpeed}
    </text>
    <text
      x={CX}
      y={CY - 16}
      fill="#dbe4f0"
      font-size="10.5"
      font-weight="600"
      text-anchor="middle"
      letter-spacing="0.05em"
    >
      {unitLabel}
    </text>

    <line x1={CX - 44} y1={CY - 9.5} x2={CX + 44} y2={CY - 9.5} stroke="rgba(255,255,255,0.72)" stroke-width="1.1" />

    {#if speedo.showGear}
      <text
        x={CX}
        y={CY + 9}
        fill={isRedline ? '#ff583d' : speedNumberColor}
        font-size="31"
        font-weight="700"
        text-anchor="middle"
        dominant-baseline="central"
        style="font-family: {numFontFamily};"
      >
        {vehicle.gear || 'N'}
      </text>
    {/if}

    <text
      x={CX}
      y={speedo.showGear ? CY + 31.5 : CY + 14}
      fill={modeLabelColor}
      font-size="10"
      font-weight="700"
      text-anchor="middle"
      letter-spacing="0.08em"
    >
      {vehicle.cruise ? 'CRUISE' : vehicle.driveMode || 'NORMAL'}
    </text>

    {#if speedo.odometer}
      <text x={CX - 9} y={CY + 44} fill="#c2cee0" font-size="9.5" font-weight="600" text-anchor="end">TRIP A</text>
      <text x={CX - 3} y={CY + 44} fill="#ffffff" font-size="10" font-weight="700" text-anchor="start" class="tabular-nums">
        {tripDisplay} <tspan font-size="8.5" font-weight="600" fill="#bac7db">{distUnit}</tspan>
      </text>
      <text x={CX - 3} y={CY + 54.5} fill="#e6eef8" font-size="9.8" font-weight="600" text-anchor="start" class="tabular-nums">
        {odoDisplay} <tspan font-size="8.5" font-weight="600" fill="#bac7db">{distUnit}</tspan>
      </text>
    {/if}

    <!-- LFA Mini Top-Down Car Silhouette with Red Open-Door Alert -->
    {#if vehicle.doorOpen}
      <g transform={`translate(${CX + 37}, ${CY - 2}) scale(0.84)`}>
        <path
          d="M5 3.5 C5 1.2 8 0 11 0 C14 0 17 1.2 17 3.5 L18 11 L17.6 29 C17.6 31.2 15.5 32.5 11 32.5 C6.5 32.5 4.4 31.2 4.4 29 L4 11 Z"
          fill="#c4d0e0"
          stroke="#4d5768"
          stroke-width="0.7"
        />
        <path d="M6.4 9.5 H15.6 L14.8 14 H7.2 Z" fill="#111622" />
        <path d="M7.4 23.5 H14.6 L15.2 27.2 H6.8 Z" fill="#111622" />
        <rect x="7.5" y="14.6" width="7" height="8.2" rx="1.2" fill="#8b97aa" />
        <path
          d="M4.2 11.5 L-4.5 18.8 L-3.1 20.1 L4.4 14.5 Z"
          fill="#ef4444"
          class={doorAlarm ? 'animate-pulse-warn' : ''}
        />
      </g>
    {/if}
  </svg>

  <!-- Frameless Automotive Telltale Bar (zero pill background / zero border, crisp outlined @mdi/js DashIcon) -->
  {#if !compact && speedo.showLamps}
    <div class="-mt-0.5 inline-flex items-center gap-2 px-1 py-0.5">
      <DashIcon name="turn-left" size={14} active={leftIndOn} dimColor="rgba(226, 234, 246, 0.36)" outline title="Left Signal" />
      <DashIcon
        name={vehicle.lights === 2 ? 'high-beam' : 'low-beam'}
        size={14}
        active={vehicle.lights > 0}
        dimColor="rgba(226, 234, 246, 0.36)"
        outline
        title="Headlights"
      />
      {#if hasHarness}
        <DashIcon
          name="racing-harness"
          size={14}
          active={true}
          color={harnessColor}
          outline
          class={harnessCrit ? 'animate-pulse-warn' : ''}
          title="Racing Harness"
        />
      {:else}
        <DashIcon
          name="seatbelt"
          size={14}
          active={beltAlert}
          dimColor="rgba(226, 234, 246, 0.36)"
          outline
          class={seatbeltAlarm ? 'animate-pulse-warn' : ''}
          title="Seatbelt"
        />
      {/if}
      <DashIcon name="park-brake" size={14} active={vehicle.handbrake} dimColor="rgba(226, 234, 246, 0.36)" outline title="Parking Brake" />
      <DashIcon
        name="check-engine"
        size={14}
        active={engineWarn}
        tone={engineCrit ? 'red' : 'amber'}
        dimColor="rgba(226, 234, 246, 0.36)"
        outline
        title="Check Engine"
      />
      <DashIcon name="abs-fault" size={14} active={vehicle.absActive} dimColor="rgba(226, 234, 246, 0.36)" outline title="ABS" />
      <DashIcon name="cruise-on" size={14} active={vehicle.cruise} dimColor="rgba(226, 234, 246, 0.36)" outline title="Cruise Control" />
      <DashIcon
        name="door-open"
        size={14}
        active={vehicle.doorOpen}
        dimColor="rgba(226, 234, 246, 0.36)"
        outline
        class={doorAlarm ? 'animate-pulse-warn' : ''}
        title="Door Open"
      />
      <DashIcon name="turn-right" size={14} active={rightIndOn} dimColor="rgba(226, 234, 246, 0.36)" outline title="Right Signal" />
    </div>
  {/if}
</div>
