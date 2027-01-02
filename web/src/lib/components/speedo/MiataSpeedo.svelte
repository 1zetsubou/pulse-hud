<script lang="ts" module>
  let miataUid = 0;

  function hexValid(c?: string): string {
    return typeof c === 'string' && /^#[0-9a-fA-F]{6}$/.test(c.trim()) ? c.trim() : '';
  }

  function isLightHex(hex: string): boolean {
    const h = hex.replace('#', '');
    if (h.length !== 6) return false;
    const r = Number.parseInt(h.slice(0, 2), 16);
    const g = Number.parseInt(h.slice(2, 4), 16);
    const b = Number.parseInt(h.slice(4, 6), 16);
    return (0.299 * r + 0.587 * g + 0.114 * b) / 255 > 0.62;
  }
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import { DASH_ICONS, DASH_TONE_HEX } from '$lib/components/icons/dashIcons';
  import { DEFAULT_SETTINGS, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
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

  // NOTE: Twin 5-Pod Chrome Analog is pure mechanical analog — intentionally ignores glow needle, needle trail, shift trail & digital bottom bar.
  let {
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `miata-${++miataUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let smoothFuel = $state(68);
  let smoothCoolant = $state(82);
  let smoothOilPress = $state(3.4);
  let blinkPhase = $state(true);
  let shaking = $state(false);
  let lastCrashHandled = 0;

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

      const kSlow = 1 - Math.exp(-rawDt * 7);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      smoothCoolant += (tCool - smoothCoolant) * kSlow;
      smoothOilPress += (tOilP - smoothOilPress) * kSlow;

      const slowDone =
        Math.abs(tFuel - smoothFuel) < 0.05 &&
        Math.abs(tCool - smoothCoolant) < 0.05 &&
        Math.abs(tOilP - smoothOilPress) < 0.02;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
        smoothCoolant = tCool;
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
    tOilP = clamp(vehicle.oilPressure, 0, 8);

    if (compact) {
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      smoothFuel = tFuel;
      smoothCoolant = tCool;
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

  const needsBlink = $derived(
    !compact &&
      (vehicle.indicators !== false ||
        (!vehicle.seatbelt && vehicle.type !== 'bike' && vehicle.speedMs > 4.5))
  );

  $effect(() => {
    if (!needsBlink) {
      blinkPhase = true;
      return;
    }
    const id = window.setInterval(() => {
      blinkPhase = !blinkPhase;
    }, 380);
    return () => window.clearInterval(id);
  });

  // Geometry helpers
  function polarAt(cx: number, cy: number, r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [cx + r * Math.cos(rad), cy + r * Math.sin(rad)];
  }

  function arcAt(cx: number, cy: number, r: number, startDeg: number, endDeg: number): string {
    const [x0, y0] = polarAt(cx, cy, r, startDeg);
    const [x1, y1] = polarAt(cx, cy, r, endDeg);
    const delta = endDeg - startDeg;
    const large = Math.abs(delta) > 180 ? 1 : 0;
    const sweep = delta >= 0 ? 1 : 0;
    return `M ${x0.toFixed(2)} ${y0.toFixed(2)} A ${r} ${r} 0 ${large} ${sweep} ${x1.toFixed(2)} ${y1.toFixed(2)}`;
  }

  // Pod centers (symmetrical Revlimiter / Miata NA 5-pod cluster in 560 x 226 viewBox)
  const RPM_CX = 168;
  const RPM_CY = 124;
  const SPD_CX = 392;
  const SPD_CY = 124;
  const OIL_CX = 280;
  const OIL_CY = 64;
  const FUEL_CX = 52;
  const FUEL_CY = 160;
  const TEMP_CX = 508;
  const TEMP_CY = 160;

  // RPM scale: authentic motorsport sweep — 0 at ~5 o'clock (52°), 7k straight up at 12 o'clock (269°), redline 7..9k
  const RPM_START = 52;
  const RPM_STEP = 31; // 0..9 -> 52..331 (279° sweep)
  const RPM_SWEEP = 9 * RPM_STEP;
  const RPM_RED_START = RPM_START + 7 * RPM_STEP; // 269°
  const RPM_RED_END = RPM_START + 9 * RPM_STEP;   // 331°

  const rpmRedlineArc = arcAt(RPM_CX, RPM_CY, 56.5, RPM_RED_START, RPM_RED_END);

  const rpmTicks = Array.from({ length: 37 }, (_, i) => {
    const val = i * 0.25;
    const deg = RPM_START + val * RPM_STEP;
    const isMajor = i % 4 === 0;
    const isHalf = !isMajor && i % 2 === 0;
    const isRed = val >= 7;
    const rOut = 60.5;
    const rIn = isMajor ? 49.5 : isHalf ? 53.0 : 56.2;
    const [x1, y1] = polarAt(RPM_CX, RPM_CY, rIn, deg);
    const [x2, y2] = polarAt(RPM_CX, RPM_CY, rOut, deg);
    return { x1, y1, x2, y2, isMajor, isHalf, isRed };
  });

  const rpmMajorLabels = Array.from({ length: 9 }, (_, i) => {
    const deg = RPM_START + i * RPM_STEP;
    const [x, y] = polarAt(RPM_CX, RPM_CY, i === 0 ? 41.5 : 39.2, deg);
    return { label: String(i), x, y, isZero: i === 0, isRed: i >= 7 };
  });

  const rpmHalfLabels = [1.5, 2.5, 3.5, 4.5, 5.5, 6.5].map((val) => {
    const deg = RPM_START + val * RPM_STEP;
    const [x, y] = polarAt(RPM_CX, RPM_CY, 46.2, deg);
    return { label: val.toFixed(1), x, y };
  });

  // Speedometer scale: 132° (bottom-left) -> 408° (bottom-right) = 276° clockwise sweep
  const SPD_START = 132;
  const SPD_SWEEP = 276;

  const activeUnit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(activeUnit === 'mph');
  const unitLabel = $derived(isMph ? 'MPH' : 'KM/H');
  const distUnit = $derived(isMph ? 'mi' : 'km');
  const maxSpeedScale = $derived(isMph ? 160 : 280);
  const speedMajorStep = $derived(isMph ? 20 : 40);
  const speedMajorCount = $derived(isMph ? 8 : 7); // 0..160 (9 labels) or 0..280 (8 labels)

  const liveSpeed = $derived(smoothSpeed * (isMph ? 2.236936 : 3.6));
  const speedFrac = $derived(clamp(liveSpeed / maxSpeedScale, 0, 1));
  const speedNeedleDeg = $derived(SPD_START + speedFrac * SPD_SWEEP);

  const speedTicks = $derived.by(() => {
    const total = speedMajorCount * 4;
    return Array.from({ length: total + 1 }, (_, i) => {
      const frac = i / total;
      const deg = SPD_START + frac * SPD_SWEEP;
      const isMajor = i % 4 === 0;
      const isHalf = !isMajor && i % 2 === 0;
      const rOut = 60.5;
      const rIn = isMajor ? 49.5 : isHalf ? 53.2 : 56.2;
      const [x1, y1] = polarAt(SPD_CX, SPD_CY, rIn, deg);
      const [x2, y2] = polarAt(SPD_CX, SPD_CY, rOut, deg);
      return { x1, y1, x2, y2, isMajor, isHalf };
    });
  });

  const speedMajorLabels = $derived(
    Array.from({ length: speedMajorCount + 1 }, (_, i) => {
      const val = i * speedMajorStep;
      const deg = SPD_START + (i / speedMajorCount) * SPD_SWEEP;
      const [x, y] = polarAt(SPD_CX, SPD_CY, 41.4, deg);
      return { label: String(val), x, y, small: val >= 100 };
    })
  );

  const speedHalfLabels = $derived(
    Array.from({ length: speedMajorCount }, (_, i) => {
      const val = i * speedMajorStep + speedMajorStep / 2;
      const deg = SPD_START + ((i + 0.5) / speedMajorCount) * SPD_SWEEP;
      const [x, y] = polarAt(SPD_CX, SPD_CY, 47.4, deg);
      return { label: String(val), x, y };
    })
  );

  // Mini pod scales (upper arch 210° -> 330° = 120° sweep)
  const MINI_START = 210;
  const MINI_SWEEP = 120;

  function buildMiniTicks(cx: number, cy: number, steps: number, redStartIdx = -1, redEndIdx = -1) {
    return Array.from({ length: steps + 1 }, (_, i) => {
      const deg = MINI_START + (i / steps) * MINI_SWEEP;
      const isMajor = i % 2 === 0;
      const [x1, y1] = polarAt(cx, cy, isMajor ? 22.8 : 25.5, deg);
      const [x2, y2] = polarAt(cx, cy, 30.2, deg);
      const isRed = redStartIdx >= 0 && i >= redStartIdx && i <= redEndIdx;
      return { x1, y1, x2, y2, isMajor, isRed };
    });
  }

  const oilTicks = buildMiniTicks(OIL_CX, OIL_CY, 6);
  const fuelTicks = buildMiniTicks(FUEL_CX, FUEL_CY, 8, 0, 1);
  const tempTicks = buildMiniTicks(TEMP_CX, TEMP_CY, 6, 5, 6);

  const oilLabels = [
    { label: '0', deg: 210 },
    { label: '30', deg: 250 },
    { label: '60', deg: 290 },
    { label: '90', deg: 330 },
  ].map((item) => {
    const [x, y] = polarAt(OIL_CX, OIL_CY, 18.4, item.deg);
    return { label: item.label, x, y };
  });

  const fuelLabels = [
    { label: 'R', deg: 212, red: true },
    { label: '2/4', deg: 270, red: false },
    { label: '4/4', deg: 328, red: false },
  ].map((item) => {
    const [x, y] = polarAt(FUEL_CX, FUEL_CY, 18.4, item.deg);
    return { label: item.label, x, y, red: item.red };
  });

  const tempLabels = [
    { label: '120', deg: 212, red: false },
    { label: '190', deg: 270, red: false },
    { label: '260', deg: 328, red: true },
  ].map((item) => {
    const [x, y] = polarAt(TEMP_CX, TEMP_CY, 18.4, item.deg);
    return { label: item.label, x, y, red: item.red };
  });

  // Live needle angles
  const rpmFrac = $derived(clamp(smoothRpm, 0, 1));
  const rpmNeedleDeg = $derived(RPM_START + rpmFrac * RPM_SWEEP);
  const oilPsi = $derived(clamp(smoothOilPress * 11.25, 0, 90));
  const oilNeedleDeg = $derived(MINI_START + (oilPsi / 90) * MINI_SWEEP);
  const fuelFrac = $derived(clamp(smoothFuel / 100, 0, 1));
  const fuelNeedleDeg = $derived(MINI_START + fuelFrac * MINI_SWEEP);
  const coolFrac = $derived(clamp((smoothCoolant - 45) / 85, 0, 1));
  const tempNeedleDeg = $derived(MINI_START + coolFrac * MINI_SWEEP);

  // Colors & finishes (pure mechanical analog — zero glow or neon trail)
  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));

  const finishPalette = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return {
          plateFill: '#12151b',
          plateStroke: 'rgba(255,255,255,0.10)',
          bezelGrad: `url(#${uid}-chrome-dark)`,
          dialFill: '#07090d',
          lightDial: false,
        };
      case 'glass':
        return {
          plateFill: 'rgba(18, 24, 34, 0.72)',
          plateStroke: 'rgba(196,214,236,0.28)',
          bezelGrad: `url(#${uid}-chrome)`,
          dialFill: 'rgba(7, 10, 16, 0.84)',
          lightDial: false,
        };
      case 'light':
        return {
          plateFill: '#cfd7e2',
          plateStroke: 'rgba(17,23,34,0.20)',
          bezelGrad: `url(#${uid}-chrome)`,
          dialFill: '#eef2f7',
          lightDial: true,
        };
      case 'carbon':
        return {
          plateFill: `url(#${uid}-pat-carbon)`,
          plateStroke: 'rgba(255,255,255,0.14)',
          bezelGrad: `url(#${uid}-chrome-dark)`,
          dialFill: '#090b10',
          lightDial: false,
        };
      case 'brushed':
        return {
          plateFill: `url(#${uid}-pat-brushed)`,
          plateStroke: 'rgba(220,230,242,0.24)',
          bezelGrad: `url(#${uid}-chrome)`,
          dialFill: '#0a0d12',
          lightDial: false,
        };
      case 'frosted':
        return {
          plateFill: 'rgba(210, 220, 234, 0.78)',
          plateStroke: 'rgba(255,255,255,0.45)',
          bezelGrad: `url(#${uid}-chrome)`,
          dialFill: '#e6ecf4',
          lightDial: true,
        };
      case 'neon':
        return {
          plateFill: '#11141c',
          plateStroke: 'rgba(255,255,255,0.18)',
          bezelGrad: `url(#${uid}-chrome)`,
          dialFill: '#07090e',
          lightDial: false,
        };
      case 'wood':
        return {
          plateFill: `url(#${uid}-pat-wood)`,
          plateStroke: 'rgba(214,166,112,0.34)',
          bezelGrad: `url(#${uid}-chrome)`,
          dialFill: '#0c0a08',
          lightDial: false,
        };
      default:
        return {
          plateFill: `url(#${uid}-plate-default)`,
          plateStroke: 'rgba(255,255,255,0.14)',
          bezelGrad: `url(#${uid}-chrome)`,
          dialFill: '#080a0e',
          lightDial: false,
        };
    }
  });

  const resolvedDialFill = $derived(customFace || finishPalette.dialFill);
  const dialIsLight = $derived(customFace ? isLightHex(customFace) : finishPalette.lightDial);
  const numeralColor = $derived(customNumbers || (dialIsLight ? '#121720' : '#eef3f9'));
  const subNumColor = $derived(dialIsLight ? '#4b5563' : '#94a3b8');
  const tickColor = $derived(dialIsLight ? '#1f2937' : '#e4eaf2');

  // Needle dimensions — strictly mechanical ('glow' maps to 'default', zero trail/glow layer)
  const needleHalfBase = $derived(
    speedo.needle === 'slim' ? 1.5 : speedo.needle === 'bold' ? 3.2 : 2.3
  );
  const needleHalfTip = $derived(
    speedo.needle === 'slim' ? 0.6 : speedo.needle === 'bold' ? 1.3 : 0.9
  );
  const rpmNeedleColor = $derived(customNeedle || (dialIsLight ? '#e11d48' : '#f4f7fb'));
  const subNeedleColor = $derived(customNeedle || (dialIsLight ? '#1f2937' : '#f2f5f9'));

  // Fonts
  const numFontFamily = $derived(
    speedo.numFont === 'default'
      ? "'Pulse BarlowCondensed', 'Inter', system-ui, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );

  // Cylindrical mechanical rolling drum math (Gear 1-wheel, Odometer 6-wheel, Trip A 4-wheel with ivory tenth drum)
  const GEAR_REEL = ['P', 'R', 'N', '1', '2', '3', '4', '5', '6', '7', '8'];
  const GEAR_CELL = 16;
  const DIGIT_REEL = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];
  const DRUM_CELL = 10.8;

  const gearReelIdx = $derived.by(() => {
    const idx = GEAR_REEL.indexOf((vehicle.gear || 'N').toUpperCase());
    return idx >= 0 ? idx : 2;
  });

  function computeMechanicalDrums(rawVal: number, wheelCount: number, continuousLowest: boolean): number[] {
    const safe = Math.max(0, rawVal);
    const out = new Array<number>(wheelCount);
    let carry = 0;
    for (let i = wheelCount - 1; i >= 0; i--) {
      const place = Math.pow(10, wheelCount - 1 - i);
      const scaled = safe / place;
      const digit = Math.floor(scaled) % 10;
      const frac = scaled - Math.floor(scaled);
      if (i === wheelCount - 1) {
        out[i] = continuousLowest ? digit + frac : digit + (frac > 0.88 ? (frac - 0.88) / 0.12 : 0);
        carry = digit === 9 && frac > 0.85 ? (frac - 0.85) / 0.15 : 0;
      } else {
        out[i] = digit + carry;
        carry = digit === 9 && carry > 0 ? carry : 0;
      }
    }
    return out;
  }

  const odoDrumPositions = $derived(
    computeMechanicalDrums(vehicle.odoKm * (isMph ? 0.621371 : 1), 6, false)
  );

  const tripDrumPositions = $derived(
    computeMechanicalDrums(vehicle.tripKm * (isMph ? 0.621371 : 1) * 10, 4, true)
  );

  // States & jewel pilot lamps
  const fuelCrit = $derived(smoothFuel <= 19);
  const fuelWarn = $derived(smoothFuel > 19 && smoothFuel <= 40);

  const engineFault = $derived(vehicle.engineHealth < 650 || smoothOilPress < 1.2);
  const overheatAlert = $derived(smoothCoolant >= 108);
  const hasHarness = $derived(vehicle.type !== 'bike' && vehicle.harness === true);
  const harnessColor = $derived(harnessToneColor(vehicle.harnessDurability));
  const harnessCrit = $derived(hasHarness && isHarnessCritical(vehicle.harnessDurability));
  const beltAlert = $derived(
    vehicle.type !== 'bike' && !hasHarness && !vehicle.seatbelt && (vehicle.speedMs <= 4.5 || blinkPhase)
  );
  const doorAlarm = $derived(
    vehicle.type !== 'bike' && vehicle.doorOpen && vehicle.engineOn && vehicle.speedMs > 1.4
  );
  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const absOrDoorOn = $derived(vehicle.absActive || vehicle.doorOpen);
</script>

<div class="relative inline-flex flex-col items-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <!-- Frameless 5-Pod Twin Chrome Analog Motorsport Cluster (compact preview shows all 5; live detaches Fuel & Temp as draggable pods) -->
  <svg
    viewBox={compact ? '8 20 544 190' : '92 20 376 188'}
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[164px] w-[328px] overflow-visible'}
    aria-label="Twin 5-Pod Chrome Analog Speedometer"
  >
    <defs>
      <!-- Satin gunmetal binnacle plate -->
      <linearGradient id={`${uid}-plate-default`} x1="50%" y1="0%" x2="50%" y2="100%">
        <stop offset="0%" stop-color="#2c323b" />
        <stop offset="45%" stop-color="#1d2229" />
        <stop offset="100%" stop-color="#14181e" />
      </linearGradient>

      <!-- Machined Chrome Gauge Bezel Ring -->
      <linearGradient id={`${uid}-chrome`} x1="15%" y1="6%" x2="85%" y2="94%">
        <stop offset="0%" stop-color="#f7f9fc" />
        <stop offset="22%" stop-color="#adb5c0" />
        <stop offset="48%" stop-color="#eef3f8" />
        <stop offset="74%" stop-color="#6b737f" />
        <stop offset="100%" stop-color="#d5dce5" />
      </linearGradient>

      <linearGradient id={`${uid}-chrome-dark`} x1="15%" y1="6%" x2="85%" y2="94%">
        <stop offset="0%" stop-color="#5a6370" />
        <stop offset="45%" stop-color="#252a33" />
        <stop offset="100%" stop-color="#48505d" />
      </linearGradient>

      <!-- Inner reverse bevel ring for deep-dish chrome illusion -->
      <linearGradient id={`${uid}-chrome-inner`} x1="85%" y1="90%" x2="15%" y2="10%">
        <stop offset="0%" stop-color="#dbe2eb" />
        <stop offset="50%" stop-color="#5c6470" />
        <stop offset="100%" stop-color="#a2abb7" />
      </linearGradient>

      <!-- Center hub matte cap -->
      <radialGradient id={`${uid}-hub`} cx="38%" cy="32%" r="65%">
        <stop offset="0%" stop-color="#48505b" />
        <stop offset="58%" stop-color="#22262e" />
        <stop offset="100%" stop-color="#0f1217" />
      </radialGradient>

      <!-- Jewel lens radial gradients -->
      <radialGradient id={`${uid}-jewel-green-on`} cx="38%" cy="34%" r="64%">
        <stop offset="0%" stop-color="#dcfce7" />
        <stop offset="38%" stop-color="#22c55e" />
        <stop offset="100%" stop-color="#14532d" />
      </radialGradient>
      <radialGradient id={`${uid}-jewel-green-off`} cx="38%" cy="34%" r="64%">
        <stop offset="0%" stop-color="#2c4434" />
        <stop offset="100%" stop-color="#0c1710" />
      </radialGradient>

      <radialGradient id={`${uid}-jewel-blue-on`} cx="38%" cy="34%" r="64%">
        <stop offset="0%" stop-color="#e0f2fe" />
        <stop offset="38%" stop-color="#38bdf8" />
        <stop offset="100%" stop-color="#1e3a8a" />
      </radialGradient>
      <radialGradient id={`${uid}-jewel-blue-off`} cx="38%" cy="34%" r="64%">
        <stop offset="0%" stop-color="#2a3548" />
        <stop offset="100%" stop-color="#0b1019" />
      </radialGradient>

      <radialGradient id={`${uid}-jewel-red-on`} cx="38%" cy="34%" r="64%">
        <stop offset="0%" stop-color="#fee2e2" />
        <stop offset="38%" stop-color="#ef4444" />
        <stop offset="100%" stop-color="#7f1d1d" />
      </radialGradient>
      <radialGradient id={`${uid}-jewel-red-off`} cx="38%" cy="34%" r="64%">
        <stop offset="0%" stop-color="#452325" />
        <stop offset="100%" stop-color="#160a0b" />
      </radialGradient>

      <radialGradient id={`${uid}-jewel-amber-on`} cx="38%" cy="34%" r="64%">
        <stop offset="0%" stop-color="#fef3c7" />
        <stop offset="38%" stop-color="#f59e0b" />
        <stop offset="100%" stop-color="#78350f" />
      </radialGradient>
      <radialGradient id={`${uid}-jewel-amber-off`} cx="38%" cy="34%" r="64%">
        <stop offset="0%" stop-color="#44331d" />
        <stop offset="100%" stop-color="#171109" />
      </radialGradient>

      <!-- Finish patterns -->
      <pattern id={`${uid}-pat-carbon`} width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#11141a" />
        <path d="M0 0h3v3H0zM3 3h3v3H3z" fill="#1c212b" />
      </pattern>
      <pattern id={`${uid}-pat-brushed`} width="8" height="4" patternUnits="userSpaceOnUse">
        <rect width="8" height="4" fill="#2c333e" />
        <line x1="0" y1="1" x2="8" y2="1" stroke="rgba(255,255,255,0.08)" stroke-width="0.7" />
        <line x1="0" y1="3" x2="8" y2="3" stroke="rgba(0,0,0,0.16)" stroke-width="0.7" />
      </pattern>
      <pattern id={`${uid}-pat-wood`} width="24" height="10" patternUnits="userSpaceOnUse">
        <rect width="24" height="10" fill="#3a2417" />
        <path d="M0 3 Q12 1 24 3 M0 7 Q12 9 24 7" stroke="#573521" stroke-width="1.2" fill="none" />
      </pattern>

      <!-- Cylindrical 3D Mechanical Drum Wheel Shading (Reference Odometer Style) -->
      <linearGradient id={`${uid}-drum-dark`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#05070a" />
        <stop offset="26%" stop-color="#272c35" />
        <stop offset="50%" stop-color="#39404c" />
        <stop offset="74%" stop-color="#222730" />
        <stop offset="100%" stop-color="#05070a" />
      </linearGradient>

      <linearGradient id={`${uid}-drum-ivory`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#8b8275" />
        <stop offset="26%" stop-color="#ece5d9" />
        <stop offset="50%" stop-color="#fcf8f1" />
        <stop offset="74%" stop-color="#e3dacd" />
        <stop offset="100%" stop-color="#847b6e" />
      </linearGradient>

      <!-- Cylindrical top/bottom curvature veil overlaid on rolling glyphs -->
      <linearGradient id={`${uid}-drum-shade`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#000000" stop-opacity="0.72" />
        <stop offset="24%" stop-color="#000000" stop-opacity="0.14" />
        <stop offset="50%" stop-color="#000000" stop-opacity="0" />
        <stop offset="76%" stop-color="#000000" stop-opacity="0.16" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0.76" />
      </linearGradient>

      <clipPath id={`${uid}-gear-drum-clip`}>
        <rect x={RPM_CX + 29.5} y={RPM_CY + 7.5} width="17" height="17" rx="3.2" />
      </clipPath>
      <clipPath id={`${uid}-odo-drum-clip`}>
        <rect x={SPD_CX - 21} y={SPD_CY - 28.2} width="42" height="11.2" rx="2.4" />
      </clipPath>
      <clipPath id={`${uid}-trip-drum-clip`}>
        <rect x={SPD_CX - 14.4} y={SPD_CY + 20.4} width="28.8" height="11.2" rx="2.4" />
      </clipPath>
    </defs>

    <!-- ==================== 1. FAR-LEFT FUEL MINI POD (Settings compact preview only; live uses draggable MiataMiniPod) ==================== -->
    {#if compact && speedo.showFuel}
      <g>
        <circle cx={FUEL_CX} cy={FUEL_CY} r="39" fill={finishPalette.bezelGrad} stroke="#07090d" stroke-width="1" />
        <circle cx={FUEL_CX} cy={FUEL_CY} r="35.2" fill={`url(#${uid}-chrome-inner)`} />
        <circle cx={FUEL_CX} cy={FUEL_CY} r="33" fill={resolvedDialFill} />

        {#if speedo.ticks !== 'none'}
          {#each fuelTicks as t}
            {#if speedo.ticks === 'all' || t.isMajor}
              <line
                x1={t.x1}
                y1={t.y1}
                x2={t.x2}
                y2={t.y2}
                stroke={t.isRed ? (fuelCrit ? '#ff2d20' : '#ef4444') : tickColor}
                stroke-width={t.isMajor ? '1.6' : '0.95'}
                stroke-linecap="round"
              />
            {/if}
          {/each}
        {/if}

        {#each fuelLabels as lbl}
          <text
            x={lbl.x}
            y={lbl.y}
            fill={lbl.red ? (fuelCrit ? '#ff3b30' : fuelWarn ? '#facc15' : numeralColor) : numeralColor}
            font-size="7.2"
            font-weight="700"
            text-anchor="middle"
            dominant-baseline="central"
            style="font-family: {numFontFamily};"
          >
            {lbl.label}
          </text>
        {/each}

        <text
          x={FUEL_CX}
          y={FUEL_CY + 22.5}
          fill={fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : subNumColor}
          font-size="7.4"
          font-weight="700"
          text-anchor="middle"
          letter-spacing="0.08em"
        >
          FUEL
        </text>

        <!-- Fuel pointer needle with machined billet hub & center pivot bolt -->
        <g transform={`rotate(${fuelNeedleDeg} ${FUEL_CX} ${FUEL_CY})`}>
          <polygon
            points={`${FUEL_CX - 7.5},${FUEL_CY} ${FUEL_CX - 5.5},${FUEL_CY - 1.6} ${FUEL_CX + 26.5},${FUEL_CY - 0.65} ${FUEL_CX + 27.5},${FUEL_CY} ${FUEL_CX + 26.5},${FUEL_CY + 0.65} ${FUEL_CX - 5.5},${FUEL_CY + 1.6}`}
            fill={subNeedleColor}
          />
          <polygon
            points={`${FUEL_CX - 7.5},${FUEL_CY} ${FUEL_CX + 27.5},${FUEL_CY} ${FUEL_CX + 26.5},${FUEL_CY + 0.65} ${FUEL_CX - 5.5},${FUEL_CY + 1.6}`}
            fill="#07090d"
            opacity="0.22"
          />
          <circle cx={FUEL_CX} cy={FUEL_CY} r="9.4" fill="#07090d" />
          <circle cx={FUEL_CX} cy={FUEL_CY} r="8.8" fill={`url(#${uid}-chrome)`} />
          <circle cx={FUEL_CX} cy={FUEL_CY} r="7.5" fill={`url(#${uid}-hub)`} />
          <circle cx={FUEL_CX} cy={FUEL_CY} r="3.6" fill={`url(#${uid}-chrome)`} stroke="#0b0e13" stroke-width="0.55" />
          <polygon
            points={`${FUEL_CX + 1.6},${FUEL_CY} ${FUEL_CX + 0.8},${FUEL_CY + 1.38} ${FUEL_CX - 0.8},${FUEL_CY + 1.38} ${FUEL_CX - 1.6},${FUEL_CY} ${FUEL_CX - 0.8},${FUEL_CY - 1.38} ${FUEL_CX + 0.8},${FUEL_CY - 1.38}`}
            fill="#141820"
          />
        </g>
      </g>
    {/if}

    <!-- Sleek Upper-Left Outer-Rim Nitro Arc hugging the primary left tachometer (or speedo) pod -->
    <NitroRimArc
      cx={speedo.showRpm ? RPM_CX : SPD_CX}
      cy={speedo.showRpm ? RPM_CY : SPD_CY}
      r={76.5}
      startDeg={165}
      endDeg={235}
      nitro={vehicle.nitro}
      active={!compact && vehicle.hasNitro === true}
      boosting={vehicle.nitroActive === true}
      glow={false}
      showLabel={speedo.showNitroLabel === true}
      strokeWidth={2.9}
      labelDeg={200}
      labelOffset={8.5}
      labelFontSize={7.8}
    />

    <!-- ==================== 2. MAIN LEFT RPM POD (7K AT 12 O'CLOCK) ==================== -->
    {#if speedo.showRpm}
      <g>
        <!-- Outer chrome dish (pure mechanical analog, no glow/trail) -->
        <circle cx={RPM_CX} cy={RPM_CY} r="72" fill={finishPalette.bezelGrad} stroke="#07090d" stroke-width="1.1" />
        <circle cx={RPM_CX} cy={RPM_CY} r="66.2" fill={`url(#${uid}-chrome-inner)`} />
        <circle cx={RPM_CX} cy={RPM_CY} r="63.5" fill={resolvedDialFill} />

        <!-- Iconic Redline Outer Band (7..9k) -->
        <path d={rpmRedlineArc} fill="none" stroke="#d93829" stroke-width="6.5" opacity="0.88" />

        <!-- Radial Ticks -->
        {#if speedo.ticks !== 'none'}
          {#each rpmTicks as t}
            {#if speedo.ticks === 'all' || t.isMajor}
              <line
                x1={t.x1}
                y1={t.y1}
                x2={t.x2}
                y2={t.y2}
                stroke={t.isRed ? '#f8fafc' : tickColor}
                stroke-width={t.isMajor ? '1.9' : t.isHalf ? '1.15' : '0.75'}
                stroke-linecap="round"
              />
            {/if}
          {/each}
        {/if}

        <!-- Half-step micro numerals (1.5 .. 6.5) like Revlimiter reference -->
        {#if speedo.ticks === 'all'}
          {#each rpmHalfLabels as h}
            <text
              x={h.x}
              y={h.y}
              fill={subNumColor}
              font-size="6.4"
              font-weight="600"
              text-anchor="middle"
              dominant-baseline="central"
              style="font-family: {numFontFamily};"
            >
              {h.label}
            </text>
          {/each}
        {/if}

        <!-- Major RPM Numerals (0..8) -->
        {#each rpmMajorLabels as m}
          <text
            x={m.x}
            y={m.y}
            fill={m.isRed && smoothRpm >= 0.78 ? '#ff4d2e' : numeralColor}
            font-size={m.isZero ? '9.5' : '15.5'}
            font-weight="700"
            text-anchor="middle"
            dominant-baseline="central"
            style="font-family: {numFontFamily};"
          >
            {m.label}
          </text>
        {/each}

        <!-- Raised RPM THOUSANDS legend + 1-Wheel Mechanical Rolling Gear Drum -->
        <text
          x={RPM_CX + 38}
          y={RPM_CY - 7.5}
          fill={numeralColor}
          font-size="9.5"
          font-weight="700"
          text-anchor="middle"
          letter-spacing="0.06em"
        >
          RPM
        </text>
        <text
          x={RPM_CX + 38}
          y={RPM_CY + 0.8}
          fill={subNumColor}
          font-size="5.4"
          font-weight="700"
          text-anchor="middle"
          letter-spacing="0.08em"
        >
          THOUSANDS
        </text>

        {#if speedo.showGear}
          <g>
            <!-- Thick rounded matte-black mechanical drum housing -->
            <rect
              x={RPM_CX + 27.5}
              y={RPM_CY + 5.5}
              width="21"
              height="21"
              rx="4.6"
              fill="#05070a"
              stroke="rgba(255,255,255,0.16)"
              stroke-width="0.75"
            />
            <!-- Clipped cylindrical single-wheel rolling gear reel -->
            <g clip-path={`url(#${uid}-gear-drum-clip)`}>
              <rect
                x={RPM_CX + 29.5}
                y={RPM_CY + 7.5}
                width="17"
                height="17"
                fill={`url(#${uid}-drum-dark)`}
              />
              <g
                style="transform: translateY({-gearReelIdx * GEAR_CELL}px); transition: transform 240ms cubic-bezier(0.22, 1, 0.36, 1);"
              >
                {#each GEAR_REEL as g, gIdx}
                  <text
                    x={RPM_CX + 38}
                    y={RPM_CY + 16.2 + gIdx * GEAR_CELL}
                    fill={smoothRpm >= 0.88 && gIdx === gearReelIdx ? '#ff4d2e' : '#f4eee4'}
                    font-size="11.5"
                    font-weight="800"
                    text-anchor="middle"
                    dominant-baseline="central"
                    style="font-family: {numFontFamily};"
                  >
                    {g}
                  </text>
                {/each}
              </g>
              <!-- Cylindrical top/bottom curvature shading over rolling glyph -->
              <rect
                x={RPM_CX + 29.5}
                y={RPM_CY + 7.5}
                width="17"
                height="17"
                fill={`url(#${uid}-drum-shade)`}
              />
            </g>
          </g>
        {/if}

        <!-- Pure Mechanical RPM Pointer Needle with Dual-Facet Blade, Billet Hub & Rotating Hex Pivot Bolt -->
        <g transform={`rotate(${rpmNeedleDeg} ${RPM_CX} ${RPM_CY})`}>
          <!-- Full tapered blade + pointed counterweight tail -->
          <polygon
            points={`${RPM_CX - 20.5},${RPM_CY} ${RPM_CX - 16.5},${RPM_CY - needleHalfBase - 0.3} ${RPM_CX + 56.5},${RPM_CY - needleHalfTip} ${RPM_CX + 58.2},${RPM_CY} ${RPM_CX + 56.5},${RPM_CY + needleHalfTip} ${RPM_CX - 16.5},${RPM_CY + needleHalfBase + 0.3}`}
            fill={rpmNeedleColor}
          />
          <!-- Lower 3D knife-edge facet shading (preserves any custom needle color) -->
          <polygon
            points={`${RPM_CX - 20.5},${RPM_CY} ${RPM_CX + 58.2},${RPM_CY} ${RPM_CX + 56.5},${RPM_CY + needleHalfTip} ${RPM_CX - 16.5},${RPM_CY + needleHalfBase + 0.3}`}
            fill="#07090d"
            opacity="0.24"
          />
          <!-- Crisp specular spine edge -->
          <line x1={RPM_CX - 16} y1={RPM_CY} x2={RPM_CX + 55.5} y2={RPM_CY} stroke="#ffffff" stroke-width="0.55" opacity="0.45" />
          <!-- Steel blade mounting clamp collar -->
          <rect
            x={RPM_CX + 11.2}
            y={RPM_CY - needleHalfBase - 0.7}
            width="4.2"
            height={(needleHalfBase + 0.7) * 2}
            rx="0.8"
            fill="#151920"
            stroke="rgba(255,255,255,0.22)"
            stroke-width="0.45"
          />
          <!-- 4-Layer Billet Hub + Brushed Chrome Ring + Rotating Center Hex Socket Bolt -->
          <circle cx={RPM_CX} cy={RPM_CY} r="13.6" fill="#06080c" />
          <circle cx={RPM_CX} cy={RPM_CY} r="12.8" fill={`url(#${uid}-chrome)`} />
          <circle cx={RPM_CX} cy={RPM_CY} r="11.2" fill={`url(#${uid}-hub)`} stroke="#0a0c10" stroke-width="0.6" />
          <circle cx={RPM_CX} cy={RPM_CY} r="5.9" fill={`url(#${uid}-chrome)`} stroke="#0d1016" stroke-width="0.55" />
          <circle cx={RPM_CX} cy={RPM_CY} r="4.8" fill="#10141b" />
          <circle cx={RPM_CX} cy={RPM_CY} r="4.2" fill={`url(#${uid}-chrome)`} />
          <polygon
            points={`${RPM_CX + 2.15},${RPM_CY} ${RPM_CX + 1.08},${RPM_CY + 1.86} ${RPM_CX - 1.08},${RPM_CY + 1.86} ${RPM_CX - 2.15},${RPM_CY} ${RPM_CX - 1.08},${RPM_CY - 1.86} ${RPM_CX + 1.08},${RPM_CY - 1.86}`}
            fill="#141820"
            stroke="rgba(255,255,255,0.25)"
            stroke-width="0.35"
          />
        </g>
      </g>
    {/if}

    <!-- ==================== 3. TOP-CENTER OIL PSI MINI POD ==================== -->
    <g>
      <circle cx={OIL_CX} cy={OIL_CY} r="39" fill={finishPalette.bezelGrad} stroke="#07090d" stroke-width="1" />
      <circle cx={OIL_CX} cy={OIL_CY} r="35.2" fill={`url(#${uid}-chrome-inner)`} />
      <circle cx={OIL_CX} cy={OIL_CY} r="33" fill={resolvedDialFill} />

      {#if speedo.ticks !== 'none'}
        {#each oilTicks as t}
          {#if speedo.ticks === 'all' || t.isMajor}
            <line
              x1={t.x1}
              y1={t.y1}
              x2={t.x2}
              y2={t.y2}
              stroke={tickColor}
              stroke-width={t.isMajor ? '1.6' : '0.95'}
              stroke-linecap="round"
            />
          {/if}
        {/each}
      {/if}

      {#each oilLabels as lbl}
        <text
          x={lbl.x}
          y={lbl.y}
          fill={numeralColor}
          font-size="6.4"
          font-weight="700"
          text-anchor="middle"
          dominant-baseline="central"
          style="font-family: {numFontFamily};"
        >
          {lbl.label}
        </text>
      {/each}

      <text x={OIL_CX} y={OIL_CY + 14.8} fill={subNumColor} font-size="5.2" font-weight="700" text-anchor="middle" letter-spacing="0.06em">
        PSI
      </text>
      <text
        x={OIL_CX}
        y={OIL_CY + 23.2}
        fill={smoothOilPress < 1.2 ? DASH_TONE_HEX.red : numeralColor}
        font-size="7.4"
        font-weight="700"
        text-anchor="middle"
        letter-spacing="0.08em"
      >
        OIL
      </text>

      <!-- Oil PSI pointer with billet hub & rotating center pivot bolt -->
      <g transform={`rotate(${oilNeedleDeg} ${OIL_CX} ${OIL_CY})`}>
        <polygon
          points={`${OIL_CX - 7.5},${OIL_CY} ${OIL_CX - 5.5},${OIL_CY - 1.6} ${OIL_CX + 26.5},${OIL_CY - 0.65} ${OIL_CX + 27.5},${OIL_CY} ${OIL_CX + 26.5},${OIL_CY + 0.65} ${OIL_CX - 5.5},${OIL_CY + 1.6}`}
          fill={subNeedleColor}
        />
        <polygon
          points={`${OIL_CX - 7.5},${OIL_CY} ${OIL_CX + 27.5},${OIL_CY} ${OIL_CX + 26.5},${OIL_CY + 0.65} ${OIL_CX - 5.5},${OIL_CY + 1.6}`}
          fill="#07090d"
          opacity="0.22"
        />
        <circle cx={OIL_CX} cy={OIL_CY} r="9.4" fill="#07090d" />
        <circle cx={OIL_CX} cy={OIL_CY} r="8.8" fill={`url(#${uid}-chrome)`} />
        <circle cx={OIL_CX} cy={OIL_CY} r="7.5" fill={`url(#${uid}-hub)`} />
        <circle cx={OIL_CX} cy={OIL_CY} r="3.6" fill={`url(#${uid}-chrome)`} stroke="#0b0e13" stroke-width="0.55" />
        <polygon
          points={`${OIL_CX + 1.6},${OIL_CY} ${OIL_CX + 0.8},${OIL_CY + 1.38} ${OIL_CX - 0.8},${OIL_CY + 1.38} ${OIL_CX - 1.6},${OIL_CY} ${OIL_CX - 0.8},${OIL_CY - 1.38} ${OIL_CX + 0.8},${OIL_CY - 1.38}`}
          fill="#141820"
        />
      </g>
    </g>

    <!-- ==================== 4. MAIN RIGHT SPEEDOMETER POD ==================== -->
    <g>
      <circle cx={SPD_CX} cy={SPD_CY} r="72" fill={finishPalette.bezelGrad} stroke="#07090d" stroke-width="1.1" />
      <circle cx={SPD_CX} cy={SPD_CY} r="66.2" fill={`url(#${uid}-chrome-inner)`} />
      <circle cx={SPD_CX} cy={SPD_CY} r="63.5" fill={resolvedDialFill} />

      {#if speedo.ticks !== 'none'}
        {#each speedTicks as t}
          {#if speedo.ticks === 'all' || t.isMajor}
            <line
              x1={t.x1}
              y1={t.y1}
              x2={t.x2}
              y2={t.y2}
              stroke={tickColor}
              stroke-width={t.isMajor ? '1.85' : t.isHalf ? '1.15' : '0.75'}
              stroke-linecap="round"
            />
          {/if}
        {/each}
      {/if}

      {#if speedo.ticks === 'all'}
        {#each speedHalfLabels as h}
          <text
            x={h.x}
            y={h.y}
            fill={subNumColor}
            font-size="6.1"
            font-weight="600"
            text-anchor="middle"
            dominant-baseline="central"
            style="font-family: {numFontFamily};"
          >
            {h.label}
          </text>
        {/each}
      {/if}

      {#each speedMajorLabels as m}
        <text
          x={m.x}
          y={m.y}
          fill={numeralColor}
          font-size={m.small ? '10.0' : '11.6'}
          font-weight="700"
          text-anchor="middle"
          dominant-baseline="central"
          style="font-family: {numFontFamily};"
        >
          {m.label}
        </text>
      {/each}

      <!-- Dual Cylindrical Rolling Mechanical Drum Odometer (top) & Trip A with ivory tenth wheel (bottom) -->
      {#if speedo.odometer}
        <!-- 6-Wheel Rolling Cylindrical Odometer (sized cleanly with generous clearance from 80/120/160/200 & center hub) -->
        <g>
          <rect
            x={SPD_CX - 22.5}
            y={SPD_CY - 29.7}
            width="45"
            height="14.2"
            rx="3.4"
            fill="#05070a"
            stroke="rgba(255,255,255,0.16)"
            stroke-width="0.65"
          />
          <g clip-path={`url(#${uid}-odo-drum-clip)`}>
            {#each odoDrumPositions as pos, idx}
              <rect
                x={SPD_CX - 21 + idx * 7}
                y={SPD_CY - 28.2}
                width="7"
                height="11.2"
                fill={`url(#${uid}-drum-dark)`}
              />
              <g transform={`translate(0 ${(-pos * DRUM_CELL).toFixed(2)})`}>
                {#each DIGIT_REEL as d, dIdx}
                  <text
                    x={SPD_CX - 17.5 + idx * 7}
                    y={SPD_CY - 22.5 + dIdx * DRUM_CELL}
                    fill="#f4eee4"
                    font-size="7.6"
                    font-weight="700"
                    text-anchor="middle"
                    dominant-baseline="central"
                    class="tabular-nums"
                    style="font-family: 'Pulse ShareTechMono', ui-monospace, monospace;"
                  >
                    {d}
                  </text>
                {/each}
              </g>
              {#if idx > 0}
                <line
                  x1={SPD_CX - 21 + idx * 7}
                  y1={SPD_CY - 28.2}
                  x2={SPD_CX - 21 + idx * 7}
                  y2={SPD_CY - 17}
                  stroke="#040507"
                  stroke-width="0.75"
                />
              {/if}
            {/each}
            <rect
              x={SPD_CX - 21}
              y={SPD_CY - 28.2}
              width="42"
              height="11.2"
              fill={`url(#${uid}-drum-shade)`}
            />
          </g>
        </g>

        <!-- 4-Wheel Rolling Cylindrical Trip A (3 dark drums + rightmost ivory tenth drum like reference) -->
        <g>
          <rect
            x={SPD_CX - 15.9}
            y={SPD_CY + 18.9}
            width="31.8"
            height="14.2"
            rx="3.4"
            fill="#05070a"
            stroke="rgba(255,255,255,0.16)"
            stroke-width="0.65"
          />
          <g clip-path={`url(#${uid}-trip-drum-clip)`}>
            {#each tripDrumPositions as pos, idx}
              <rect
                x={SPD_CX - 14.4 + idx * 7.2}
                y={SPD_CY + 20.4}
                width="7.2"
                height="11.2"
                fill={idx === 3 ? `url(#${uid}-drum-ivory)` : `url(#${uid}-drum-dark)`}
              />
              <g transform={`translate(0 ${(-pos * DRUM_CELL).toFixed(2)})`}>
                {#each DIGIT_REEL as d, dIdx}
                  <text
                    x={SPD_CX - 10.8 + idx * 7.2}
                    y={SPD_CY + 26.1 + dIdx * DRUM_CELL}
                    fill={idx === 3 ? '#111318' : '#f4eee4'}
                    font-size="7.6"
                    font-weight="700"
                    text-anchor="middle"
                    dominant-baseline="central"
                    class="tabular-nums"
                    style="font-family: 'Pulse ShareTechMono', ui-monospace, monospace;"
                  >
                    {d}
                  </text>
                {/each}
              </g>
              {#if idx > 0}
                <line
                  x1={SPD_CX - 14.4 + idx * 7.2}
                  y1={SPD_CY + 20.4}
                  x2={SPD_CX - 14.4 + idx * 7.2}
                  y2={SPD_CY + 31.6}
                  stroke="#040507"
                  stroke-width="0.75"
                />
              {/if}
            {/each}
            <rect
              x={SPD_CX - 14.4}
              y={SPD_CY + 20.4}
              width="28.8"
              height="11.2"
              fill={`url(#${uid}-drum-shade)`}
            />
          </g>
        </g>
      {/if}

      <!-- Speed Unit Label (KM/H or MPH) -->
      <text
        x={SPD_CX}
        y={SPD_CY + 48.5}
        fill={numeralColor}
        font-size="10.2"
        font-weight="700"
        text-anchor="middle"
        letter-spacing="0.08em"
      >
        {unitLabel}
      </text>

      <!-- Pure Mechanical Speed Pointer Needle with Dual-Facet Blade, Billet Hub & Rotating Hex Pivot Bolt -->
      <g transform={`rotate(${speedNeedleDeg} ${SPD_CX} ${SPD_CY})`}>
        <polygon
          points={`${SPD_CX - 20.5},${SPD_CY} ${SPD_CX - 16.5},${SPD_CY - needleHalfBase - 0.3} ${SPD_CX + 55.5},${SPD_CY - needleHalfTip} ${SPD_CX + 57.2},${SPD_CY} ${SPD_CX + 55.5},${SPD_CY + needleHalfTip} ${SPD_CX - 16.5},${SPD_CY + needleHalfBase + 0.3}`}
          fill={subNeedleColor}
        />
        <polygon
          points={`${SPD_CX - 20.5},${SPD_CY} ${SPD_CX + 57.2},${SPD_CY} ${SPD_CX + 55.5},${SPD_CY + needleHalfTip} ${SPD_CX - 16.5},${SPD_CY + needleHalfBase + 0.3}`}
          fill="#07090d"
          opacity="0.24"
        />
        <line x1={SPD_CX - 16} y1={SPD_CY} x2={SPD_CX + 54.5} y2={SPD_CY} stroke="#ffffff" stroke-width="0.55" opacity="0.45" />
        <rect
          x={SPD_CX + 11.2}
          y={SPD_CY - needleHalfBase - 0.7}
          width="4.2"
          height={(needleHalfBase + 0.7) * 2}
          rx="0.8"
          fill="#151920"
          stroke="rgba(255,255,255,0.22)"
          stroke-width="0.45"
        />
        <circle cx={SPD_CX} cy={SPD_CY} r="13.6" fill="#06080c" />
        <circle cx={SPD_CX} cy={SPD_CY} r="12.8" fill={`url(#${uid}-chrome)`} />
        <circle cx={SPD_CX} cy={SPD_CY} r="11.2" fill={`url(#${uid}-hub)`} stroke="#0a0c10" stroke-width="0.6" />
        <circle cx={SPD_CX} cy={SPD_CY} r="5.9" fill={`url(#${uid}-chrome)`} stroke="#0d1016" stroke-width="0.55" />
        <circle cx={SPD_CX} cy={SPD_CY} r="4.8" fill="#10141b" />
        <circle cx={SPD_CX} cy={SPD_CY} r="4.2" fill={`url(#${uid}-chrome)`} />
        <polygon
          points={`${SPD_CX + 2.15},${SPD_CY} ${SPD_CX + 1.08},${SPD_CY + 1.86} ${SPD_CX - 1.08},${SPD_CY + 1.86} ${SPD_CX - 2.15},${SPD_CY} ${SPD_CX - 1.08},${SPD_CY - 1.86} ${SPD_CX + 1.08},${SPD_CY - 1.86}`}
          fill="#141820"
          stroke="rgba(255,255,255,0.25)"
          stroke-width="0.35"
        />
      </g>
    </g>

    <!-- ==================== 5. FAR-RIGHT COOLANT TEMP MINI POD (Settings compact preview only; live uses draggable MiataMiniPod) ==================== -->
    {#if compact}
      <g>
        <circle cx={TEMP_CX} cy={TEMP_CY} r="39" fill={finishPalette.bezelGrad} stroke="#07090d" stroke-width="1" />
        <circle cx={TEMP_CX} cy={TEMP_CY} r="35.2" fill={`url(#${uid}-chrome-inner)`} />
        <circle cx={TEMP_CX} cy={TEMP_CY} r="33" fill={resolvedDialFill} />

        {#if speedo.ticks !== 'none'}
          {#each tempTicks as t}
            {#if speedo.ticks === 'all' || t.isMajor}
              <line
                x1={t.x1}
                y1={t.y1}
                x2={t.x2}
                y2={t.y2}
                stroke={t.isRed ? '#ef4444' : tickColor}
                stroke-width={t.isMajor ? '1.6' : '0.95'}
                stroke-linecap="round"
              />
            {/if}
          {/each}
        {/if}

        {#each tempLabels as lbl}
          <text
            x={lbl.x}
            y={lbl.y}
            fill={lbl.red && smoothCoolant >= 105 ? '#ef4444' : numeralColor}
            font-size="6.8"
            font-weight="700"
            text-anchor="middle"
            dominant-baseline="central"
            style="font-family: {numFontFamily};"
          >
            {lbl.label}
          </text>
        {/each}

        <text
          x={TEMP_CX}
          y={TEMP_CY + 22.5}
          fill={smoothCoolant >= 108 ? DASH_TONE_HEX.red : smoothCoolant >= 102 ? '#facc15' : subNumColor}
          font-size="7.4"
          font-weight="700"
          text-anchor="middle"
          letter-spacing="0.08em"
        >
          TEMP
        </text>

        <!-- Coolant Temp pointer with billet hub & rotating center pivot bolt -->
        <g transform={`rotate(${tempNeedleDeg} ${TEMP_CX} ${TEMP_CY})`}>
          <polygon
            points={`${TEMP_CX - 7.5},${TEMP_CY} ${TEMP_CX - 5.5},${TEMP_CY - 1.6} ${TEMP_CX + 26.5},${TEMP_CY - 0.65} ${TEMP_CX + 27.5},${TEMP_CY} ${TEMP_CX + 26.5},${TEMP_CY + 0.65} ${TEMP_CX - 5.5},${TEMP_CY + 1.6}`}
            fill={subNeedleColor}
          />
          <polygon
            points={`${TEMP_CX - 7.5},${TEMP_CY} ${TEMP_CX + 27.5},${TEMP_CY} ${TEMP_CX + 26.5},${TEMP_CY + 0.65} ${TEMP_CX - 5.5},${TEMP_CY + 1.6}`}
            fill="#07090d"
            opacity="0.22"
          />
          <circle cx={TEMP_CX} cy={TEMP_CY} r="9.4" fill="#07090d" />
          <circle cx={TEMP_CX} cy={TEMP_CY} r="8.8" fill={`url(#${uid}-chrome)`} />
          <circle cx={TEMP_CX} cy={TEMP_CY} r="7.5" fill={`url(#${uid}-hub)`} />
          <circle cx={TEMP_CX} cy={TEMP_CY} r="3.6" fill={`url(#${uid}-chrome)`} stroke="#0b0e13" stroke-width="0.55" />
          <polygon
            points={`${TEMP_CX + 1.6},${TEMP_CY} ${TEMP_CX + 0.8},${TEMP_CY + 1.38} ${TEMP_CX - 0.8},${TEMP_CY + 1.38} ${TEMP_CX - 1.6},${TEMP_CY} ${TEMP_CX - 0.8},${TEMP_CY - 1.38} ${TEMP_CX + 0.8},${TEMP_CY - 1.38}`}
            fill="#141820"
          />
        </g>
      </g>
    {/if}

    <!-- ==================== CENTER CHROME-BEZELED JEWEL PILOT LAMPS ==================== -->
    {#if speedo.showLamps}
      <!-- Top Turn-Signal Jewels flanking OIL pod -->
      <g>
        <!-- Left Turn Arrow + Emerald Jewel -->
        <polygon points="203,40 209,36.2 209,38.4 214,38.4 214,41.6 209,41.6 209,43.8" fill={leftIndOn ? '#22c55e' : '#d5dde8'} />
        <circle cx="226" cy="40" r="8.2" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.9" />
        <circle cx="226" cy="40" r="5.5" fill={leftIndOn ? `url(#${uid}-jewel-green-on)` : `url(#${uid}-jewel-green-off)`} />
        <ellipse cx="224.2" cy="38.2" rx="1.6" ry="1" fill="#ffffff" opacity="0.45" />

        <!-- Right Turn Emerald Jewel + Arrow -->
        <circle cx="334" cy="40" r="8.2" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.9" />
        <circle cx="334" cy="40" r="5.5" fill={rightIndOn ? `url(#${uid}-jewel-green-on)` : `url(#${uid}-jewel-green-off)`} />
        <ellipse cx="332.2" cy="38.2" rx="1.6" ry="1" fill="#ffffff" opacity="0.45" />
        <polygon points="357,40 351,36.2 351,38.4 346,38.4 346,41.6 351,41.6 351,43.8" fill={rightIndOn ? '#22c55e' : '#d5dde8'} />
      </g>

      <!-- Upper-Center LIGHT Jewel (Blue High Beam / Green Low Beam) -->
      <g>
        <circle cx="280" cy="120" r="8.5" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.9" />
        <circle
          cx="280"
          cy="120"
          r="5.6"
          fill={vehicle.lights === 2
            ? `url(#${uid}-jewel-blue-on)`
            : vehicle.lights === 1
              ? `url(#${uid}-jewel-green-on)`
              : `url(#${uid}-jewel-blue-off)`}
        />
        <ellipse cx="278.2" cy="118.2" rx="1.6" ry="1" fill="#ffffff" opacity="0.48" />
        <text x="280" y="135" fill="#e5edf7" stroke="#06080d" stroke-width="2.2" paint-order="stroke" font-size="6.4" font-weight="700" text-anchor="middle" letter-spacing="0.06em">
          LIGHT
        </text>
      </g>

      <!-- Middle Pair: CHARGE (Engine/Oil) & BRAKE (Handbrake) -->
      <g>
        <circle cx="266" cy="153" r="6.8" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.8" />
        <circle cx="266" cy="153" r="4.5" fill={engineFault ? `url(#${uid}-jewel-red-on)` : `url(#${uid}-jewel-red-off)`} />
        <ellipse cx="264.6" cy="151.6" rx="1.3" ry="0.8" fill="#ffffff" opacity="0.42" />
        <text x="266" y="166.5" fill="#e5edf7" stroke="#06080d" stroke-width="2.1" paint-order="stroke" font-size="5.5" font-weight="700" text-anchor="middle" letter-spacing="0.04em">
          CHARGE
        </text>

        <circle cx="294" cy="153" r="6.8" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.8" />
        <circle cx="294" cy="153" r="4.5" fill={vehicle.handbrake ? `url(#${uid}-jewel-red-on)` : `url(#${uid}-jewel-red-off)`} />
        <ellipse cx="292.6" cy="151.6" rx="1.3" ry="0.8" fill="#ffffff" opacity="0.42" />
        <text x="294" y="166.5" fill="#e5edf7" stroke="#06080d" stroke-width="2.1" paint-order="stroke" font-size="5.5" font-weight="700" text-anchor="middle" letter-spacing="0.04em">
          BRAKE
        </text>
      </g>

      <!-- Bottom 4-Jewel Row: CRUISE | EX-HEAT | BELTS | ABS/DOOR -->
      <g>
        <!-- Outer Left: CRUISE -->
        <circle cx="236.5" cy="186" r="6.8" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.8" />
        <circle cx="236.5" cy="186" r="4.5" fill={vehicle.cruise ? `url(#${uid}-jewel-green-on)` : `url(#${uid}-jewel-green-off)`} />
        <ellipse cx="235.1" cy="184.6" rx="1.3" ry="0.8" fill="#ffffff" opacity="0.4" />
        <text x="236.5" y="199.8" fill={vehicle.cruise ? '#4ade80' : '#e5edf7'} stroke="#06080d" stroke-width="2.0" paint-order="stroke" font-size="5.3" font-weight="700" text-anchor="middle" letter-spacing="0.03em">
          CRUISE
        </text>

        <!-- Inner Left: EX-HEAT -->
        <circle cx="265.5" cy="186" r="6.8" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.8" />
        <circle cx="265.5" cy="186" r="4.5" fill={overheatAlert ? `url(#${uid}-jewel-red-on)` : `url(#${uid}-jewel-red-off)`} />
        <ellipse cx="264.1" cy="184.6" rx="1.3" ry="0.8" fill="#ffffff" opacity="0.4" />
        <text x="265.5" y="199.8" fill="#e5edf7" stroke="#06080d" stroke-width="2.0" paint-order="stroke" font-size="5.3" font-weight="700" text-anchor="middle" letter-spacing="0.03em">
          EX-HEAT
        </text>

        <!-- Inner Right: BELTS / Chrome-Bezeled 4-Point Racing Harness Indicator -->
        {#if hasHarness}
          <circle cx="294.5" cy="186" r="7.4" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.8" />
          <circle cx="294.5" cy="186" r="5.6" fill="#0d1118" />
          <g
            transform="translate(289.2, 180.7) scale(0.44)"
            class={harnessCrit ? 'animate-pulse-warn' : ''}
          >
            <path d={DASH_ICONS['racing-harness'].path} fill={harnessColor} />
          </g>
        {:else}
          <circle cx="294.5" cy="186" r="6.8" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.8" />
          <circle cx="294.5" cy="186" r="4.5" fill={beltAlert ? `url(#${uid}-jewel-red-on)` : `url(#${uid}-jewel-red-off)`} />
          <ellipse cx="293.1" cy="184.6" rx="1.3" ry="0.8" fill="#ffffff" opacity="0.4" />
          <text x="294.5" y="199.8" fill="#e5edf7" stroke="#06080d" stroke-width="2.0" paint-order="stroke" font-size="5.3" font-weight="700" text-anchor="middle" letter-spacing="0.03em">
            BELTS
          </text>
        {/if}

        <!-- Outer Right: ABS / DOOR (flashes crimson red jewel when driving with an open door) -->
        <circle cx="323.5" cy="186" r="6.8" fill={`url(#${uid}-chrome)`} stroke="#0a0d12" stroke-width="0.8" />
        <circle
          cx="323.5"
          cy="186"
          r="4.5"
          fill={doorAlarm
            ? blinkPhase
              ? `url(#${uid}-jewel-red-on)`
              : `url(#${uid}-jewel-red-off)`
            : absOrDoorOn
              ? `url(#${uid}-jewel-amber-on)`
              : `url(#${uid}-jewel-amber-off)`}
        />
        <ellipse cx="322.1" cy="184.6" rx="1.3" ry="0.8" fill="#ffffff" opacity="0.4" />
        <text
          x="323.5"
          y="199.8"
          fill={doorAlarm ? '#ff4d5e' : absOrDoorOn ? '#fbbf24' : '#e5edf7'}
          stroke="#06080d"
          stroke-width="2.0"
          paint-order="stroke"
          font-size="5.3"
          font-weight="700"
          text-anchor="middle"
          letter-spacing="0.03em"
          class={doorAlarm ? 'animate-pulse-warn' : ''}
        >
          {doorAlarm ? 'DOOR' : vehicle.absActive ? 'ABS' : 'DOOR'}
        </text>
      </g>
    {/if}
  </svg>
</div>
