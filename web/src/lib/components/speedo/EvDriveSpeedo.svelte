<script lang="ts" module>
  let evDriveUid = 0;

  // 1:1 Image 3 Sweeping L-Curve Power Ribbon geometry (starts lower-left above ⚡, curves smoothly up-left and sweeps flat right)
  const RIBBON_SAMPLES = 44;

  function ribbonPoint(t: number): { x: number; y: number; nx: number; ny: number } {
    const u = Math.max(0, Math.min(1, t));
    // Segment 1 (0..0.34): Steep slightly slanted vertical climb from (62, 144) to (72, 74)
    // Segment 2 (0.34..0.52): Smooth quarter-arc corner radius from (72, 74) -> (90, 58)
    // Segment 3 (0.52..1.0): Flat horizontal sweep from (90, 58) to (208, 58)
    if (u <= 0.34) {
      const p = u / 0.34;
      const x = 62 + p * 10;
      const y = 144 - p * 70;
      // Inward normal points right (+0.99, +0.14)
      return { x, y, nx: 0.99, ny: 0.14 };
    }
    if (u <= 0.52) {
      const p = (u - 0.34) / 0.18;
      // Arc centered at (90, 74), radius 18, angle 180° -> 270°
      const ang = Math.PI + p * (Math.PI / 2);
      const x = 90 + 18 * Math.cos(ang);
      const y = 74 + 16 * Math.sin(ang);
      // Inward normal points toward arc center
      return { x, y, nx: -Math.cos(ang), ny: -Math.sin(ang) };
    }
    const p = (u - 0.52) / 0.48;
    const x = 90 + p * 118;
    const y = 58;
    return { x, y, nx: 0, ny: 1 };
  }

  function buildDriveRibbonPath(tEnd: number, thickness = 6.2): string {
    const b = Math.max(0, Math.min(1, tEnd));
    if (b <= 0.004) return '';
    const steps = Math.max(4, Math.round(b * RIBBON_SAMPLES));
    const outerPts: string[] = [];
    const innerPts: string[] = [];
    for (let i = 0; i <= steps; i++) {
      const t = (b * i) / steps;
      const pt = ribbonPoint(t);
      outerPts.push(`${pt.x.toFixed(1)},${pt.y.toFixed(1)}`);
      innerPts.unshift(`${(pt.x + pt.nx * thickness).toFixed(1)},${(pt.y + pt.ny * thickness).toFixed(1)}`);
    }
    return `M ${outerPts[0]} L ${outerPts.slice(1).join(' L ')} L ${innerPts.join(' L ')} Z`;
  }

  const DRIVE_RIBBON_TRACK = buildDriveRibbonPath(1, 6.2);

  // Fine architectural radial/vertical hash tick marks tucked beneath the ribbon (1:1 Image 3!)
  const DRIVE_RIBBON_HASHES = Array.from({ length: 42 }, (_, i) => {
    const t = 0.04 + (i / 41) * 0.92;
    const pt = ribbonPoint(t);
    const x1 = pt.x + pt.nx * 7.6;
    const y1 = pt.y + pt.ny * 7.6;
    const x2 = pt.x + pt.nx * 16.5;
    const y2 = pt.y + pt.ny * 16.5;
    return {
      t,
      x1: Number(x1.toFixed(1)),
      y1: Number(y1.toFixed(1)),
      x2: Number(x2.toFixed(1)),
      y2: Number(y2.toFixed(1)),
    };
  });

  // Right-side 7-segment curved vertical battery arc (1:1 Image 3 exact curved trapezoid segments!)
  const BATT_SEGMENTS = Array.from({ length: 7 }, (_, idx) => {
    // idx 0 = bottom segment, idx 6 = top segment
    const frac0 = idx / 7;
    const frac1 = (idx + 0.84) / 7;
    // Slight arc curving left as it rises upward (x: 242 at bottom -> 225 at top; y: 144 -> 66)
    const y0 = 144 - frac0 * 78;
    const y1 = 144 - frac1 * 78;
    const x0 = 240 - Math.pow(frac0, 1.35) * 16;
    const x1 = 240 - Math.pow(frac1, 1.35) * 16;
    const w = 6.2;
    const poly = `${x0.toFixed(1)},${y0.toFixed(1)} ${(x0 + w).toFixed(1)},${y0.toFixed(1)} ${(x1 + w).toFixed(1)},${y1.toFixed(1)} ${x1.toFixed(1)},${y1.toFixed(1)}`;
    // Subtle tick hash line extending left from each segment
    const tickY = Number(((y0 + y1) * 0.5).toFixed(1));
    const tickX = Number(((x0 + x1) * 0.5).toFixed(1));
    return {
      idx,
      threshold: (idx + 1) / 7,
      poly,
      tickX1: Number((tickX - 2.5).toFixed(1)),
      tickX2: Number((tickX - 15.5).toFixed(1)),
      tickY,
    };
  });

  // Far-right parallel 7-segment curved geometric NOS arc matching BATT_SEGMENTS architecture
  const NOS_SEGMENTS = Array.from({ length: 7 }, (_, idx) => {
    const frac0 = idx / 7;
    const frac1 = (idx + 0.84) / 7;
    const y0 = 144 - frac0 * 78;
    const y1 = 144 - frac1 * 78;
    const x0 = 278 - Math.pow(frac0, 1.35) * 16;
    const x1 = 278 - Math.pow(frac1, 1.35) * 16;
    const w = 6.2;
    const poly = `${x0.toFixed(1)},${y0.toFixed(1)} ${(x0 + w).toFixed(1)},${y0.toFixed(1)} ${(x1 + w).toFixed(1)},${y1.toFixed(1)} ${x1.toFixed(1)},${y1.toFixed(1)}`;
    const tickY = Number(((y0 + y1) * 0.5).toFixed(1));
    const tickX = Number(((x0 + x1) * 0.5).toFixed(1));
    return {
      idx,
      poly,
      tickX1: Number((tickX - 2.5).toFixed(1)),
      tickX2: Number((tickX - 9.5).toFixed(1)),
      tickY,
    };
  });
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import { mdiCarLightDimmed, mdiCarLightHigh, mdiLightningBolt, mdiWrench } from '@mdi/js';
  import { DASH_ICONS } from '$lib/components/icons/dashIcons';
  import { DEFAULT_SETTINGS, SPEEDO_CLOCK_SCALE, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import {
    createSpeedoPhysics,
    stepSpeedoPhysics,
    syncSpeedoPhysicsTargets,
  } from '$lib/speedoPhysics';
  import {
    formatRealClock,
    harnessToneColor,
    hexValid,
    isHarnessCritical,
    isLightHex,
    splitClockParts,
    weatherIconSpec,
  } from './speedoUtils';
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
    accentColor = '#0099cc',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `evdrv-${++evDriveUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let smoothFuel = $state(68);
  let smoothNos = $state(0);
  let isRegen = $state(false);
  let blinkPhase = $state(true);
  let realClock = $state('');
  let shaking = $state(false);
  let lastCrashHandled = 0;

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

  // Smooth single-gear electric drive physics (true 0 at standstill)
  const phys = createSpeedoPhysics('cvt');
  let tFuel = 68;
  let tNos = 0;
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
      isRegen = phys.rpmDropRate < -0.05 && smoothSpeed > 2.0;

      const kSlow = 1 - Math.exp(-rawDt * 6.5);
      const kNos = 1 - Math.exp(-rawDt * 12);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      smoothNos += (tNos - smoothNos) * kNos;
      const slowDone = Math.abs(tFuel - smoothFuel) < 0.05 && Math.abs(tNos - smoothNos) < 0.08;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
        smoothNos = tNos;
        isRegen = false;
        tweenRaf = 0;
        return;
      }
      tweenRaf = requestAnimationFrame(step);
    };
    tweenRaf = requestAnimationFrame(step);
  }

  $effect(() => {
    const rawDm = (vehicle.driveMode || 'ECO').toUpperCase();
    syncSpeedoPhysicsTargets(
      phys,
      vehicle.speedMs,
      vehicle.rpm,
      vehicle.gear,
      rawDm === 'SPORT' || rawDm === 'RACE' ? 'SPORT' : 'TOWN',
      compact,
      performance.now(),
      0
    );
    tFuel = vehicle.fuel;
    tNos = clamp(vehicle.nitro ?? 0, 0, 100);
    if (compact) {
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      smoothFuel = tFuel;
      smoothNos = tNos;
      return;
    }
    ensureTweenLoop();
  });

  onMount(() => {
    return () => {
      if (tweenRaf) cancelAnimationFrame(tweenRaf);
    };
  });

  const needsBlink = $derived(!compact && vehicle.indicators !== false);
  $effect(() => {
    if (!needsBlink) {
      blinkPhase = true;
      return;
    }
    blinkPhase = true;
    const id = window.setInterval(() => {
      blinkPhase = !blinkPhase;
    }, 420);
    return () => window.clearInterval(id);
  });

  const activeUnit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(activeUnit === 'mph');
  const rawSpeedScaled = $derived(Math.max(0, smoothSpeed * (isMph ? 2.23694 : 3.6)));
  const speedInt = $derived(rawSpeedScaled < 0.05 ? 0 : Math.floor(Math.min(999, rawSpeedScaled)));
  const speedDec = $derived(rawSpeedScaled < 0.05 ? 0 : Math.floor((rawSpeedScaled % 1) * 10));
  const speedStr = $derived(String(speedInt));

  const fuelPct = $derived(Math.round(clamp(smoothFuel, 0, 100)));
  const evRangeVal = $derived(Math.round((clamp(smoothFuel, 0, 100) / 100) * (isMph ? 185 : 298)));

  const evMode = $derived.by<'ECO' | 'NORMAL' | 'SPORT'>(() => {
    const upper = (vehicle.driveMode || 'ECO').toUpperCase();
    if (upper === 'SPORT' || upper === 'RACE') return 'SPORT';
    if (upper === 'NORMAL' || upper === 'EV') return 'NORMAL';
    return 'ECO';
  });

  const gearDisplay = $derived.by(() => {
    const g = (vehicle.gear || 'N').toUpperCase();
    if (g === 'P' || g === 'R' || g === 'N' || g === 'D') return g;
    return smoothSpeed > 0.35 ? 'D' : vehicle.engineOn ? 'N' : 'P';
  });

  const isTwoWheeler = $derived(vehicle.type === 'bike' || vehicle.type === 'cycle');

  const numFontFamily = $derived(
    (speedo.numFont ?? 'default') === 'default'
      ? "'Pulse BarlowCondensed', 'Inter', 'Arial Narrow', system-ui, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'default'] ?? "Inter, system-ui, sans-serif");
  const clockSize = $derived(Number((10.5 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'default'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  // OLED / TFT Day / Night / Auto screen adaptation
  const tftTheme = $derived(speedo.tftTheme ?? 'auto');
  const resolvedDay = $derived.by(() => {
    if (tftTheme === 'day') return true;
    if (tftTheme === 'night') return false;
    if (
      speedo.finish === 'dark' ||
      speedo.finish === 'glass' ||
      speedo.finish === 'carbon' ||
      speedo.finish === 'neon' ||
      speedo.finish === 'wood'
    ) {
      return false;
    }
    return speedo.finish === 'light' || speedo.finish === 'frosted';
  });

  // Signature Image 3 vivid electric cyan (#009fd4), shifting emerald on REGEN, crimson on SPORT
  const accentHex = $derived.by(() => {
    if (customNeedle) return customNeedle;
    if (isRegen) return '#10d998';
    if (evMode === 'SPORT') return '#ef4444';
    return '#009fd4';
  });

  const modeBadgeLabel = $derived(isRegen ? 'REGEN' : evMode === 'NORMAL' ? 'NORM' : evMode);
  const topLeftLabel = $derived(isRegen ? 'REGEN' : evMode === 'SPORT' ? 'SPORT' : 'DRIVE');
  const activePipIndex = $derived(evMode === 'ECO' ? 0 : evMode === 'NORMAL' ? 1 : 2);

  const bezelFill = $derived.by(() => {
    if (speedo.finish === 'dark') return '#111419';
    if (speedo.finish === 'glass') return 'rgba(18, 22, 30, 0.90)';
    if (speedo.finish === 'light' || speedo.finish === 'frosted') return '#d4dde8';
    if (speedo.finish === 'carbon') return `url(#${uid}-carbon)`;
    if (speedo.finish === 'brushed') return `url(#${uid}-brushed)`;
    if (speedo.finish === 'wood') return `url(#${uid}-wood)`;
    return `url(#${uid}-bezel-grad)`;
  });

  const bezelStroke = $derived(
    speedo.finish === 'neon'
      ? customGlow || accentColor || accentHex
      : speedo.finish === 'light' || speedo.finish === 'frosted'
        ? 'rgba(15, 23, 42, 0.22)'
        : 'rgba(255, 255, 255, 0.14)'
  );

  const screenBg = $derived(customFace || (resolvedDay ? '#f4f7fb' : '#020305'));
  const faceIsLight = $derived(customFace ? isLightHex(customFace) : resolvedDay);
  const inkColor = $derived(customNumbers || (faceIsLight ? '#0f172a' : '#f8fafc'));
  const mutedInk = $derived(faceIsLight ? '#64748b' : '#94a3b8');
  const glowEnabled = $derived(speedo.glow !== false);

  // Strict true-zero power ribbon fill (0% at standstill!)
  const powerFrac = $derived.by(() => {
    const p = clamp(smoothRpm, 0, 1);
    return p <= 0.004 ? 0 : p;
  });
  const powerFillPath = $derived(powerFrac > 0.004 ? buildDriveRibbonPath(powerFrac, 6.2) : '');

  const battSegActiveColor = $derived(
    fuelPct <= 15 ? '#ef4444' : fuelPct <= 25 ? '#f59e0b' : faceIsLight ? '#0f172a' : '#f8fafc'
  );
  const activeSegCount = $derived(fuelPct <= 0 ? 0 : Math.ceil((fuelPct / 100) * 7));

  // Integrated Far-Right Parallel 7-Segment Geometric NOS Arc
  const showNos = $derived(!compact && vehicle.hasNitro === true);
  const nosPct = $derived(Math.round(clamp(smoothNos, 0, 100)));
  const nosLitCount = $derived(nosPct <= 0 ? 0 : Math.max(1, Math.round((nosPct / 100) * 7)));
  const nosBoost = $derived(showNos && vehicle.nitroActive === true && nosPct > 0);
  const nosLow = $derived(nosPct > 0 && nosPct <= 20);
  const nosColor = $derived(
    nosBoost ? '#c084fc' : nosLow ? '#ef4444' : faceIsLight ? '#0284c7' : '#38bdf8'
  );

  const weatherSpec = $derived(weatherIconSpec(vehicle.weather, vehicle.isNight));
  const leftTurnOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightTurnOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const lowBeamOn = $derived(vehicle.lights === 1);
  const highBeamOn = $derived(vehicle.lights === 2);
  const hasHarness = $derived(!compact && !isTwoWheeler && vehicle.harness === true);
  const harnessColor = $derived(harnessToneColor(vehicle.harnessDurability, faceIsLight));
  const harnessCrit = $derived(hasHarness && isHarnessCritical(vehicle.harnessDurability));
  const seatbeltWarn = $derived(!isTwoWheeler && !hasHarness && !vehicle.seatbelt);
  const seatbeltAlarm = $derived(seatbeltWarn && vehicle.engineOn);
  const doorWarn = $derived(!isTwoWheeler && vehicle.doorOpen);
  const doorAlarm = $derived(doorWarn && vehicle.engineOn && vehicle.speedMs > 1.4);
  const brakeWarn = $derived(!isTwoWheeler && vehicle.handbrake);
  const engWarn = $derived(vehicle.engineHealth < 650);
</script>

<div
  class="ev-drive-root relative select-none {shaking ? 'ev-drive-shake' : ''}"
  style="width: {compact ? '100%' : '268px'}; height: {compact ? '92px' : 'auto'};"
>
  <svg
    viewBox="0 0 320 220"
    class="block h-full w-full overflow-visible"
    aria-label="EV Drive Geometric TFT Speedometer"
  >
    <defs>
      <!-- Thick chamfered matte-obsidian housing (1:1 Image 3 protective TFT depth) -->
      <linearGradient id="{uid}-bezel-grad" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#313640" />
        <stop offset="45%" stop-color="#1a1d23" />
        <stop offset="100%" stop-color="#0f1116" />
      </linearGradient>

      <!-- Subtle glass sheen across top-right screen corner (1:1 Image 3) -->
      <linearGradient id="{uid}-glass-sheen" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity={faceIsLight ? '0.0' : '0.075'} />
        <stop offset="65%" stop-color="#ffffff" stop-opacity={faceIsLight ? '0.0' : '0.025'} />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>

      <!-- Left grey range tile gradient -->
      <linearGradient id="{uid}-tile-range" x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#a6aeb8" />
        <stop offset="100%" stop-color="#87909c" />
      </linearGradient>

      <!-- Mode cyan/sport/regen bottom-right tile -->
      <linearGradient id="{uid}-tile-mode" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color={accentHex} />
        <stop offset="100%" stop-color={accentHex} stop-opacity="0.86" />
      </linearGradient>

      <!-- Optional finish textures -->
      <pattern id="{uid}-carbon" width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#12151c" />
        <rect x="0" y="0" width="3" height="3" fill="#1e232e" />
        <rect x="3" y="3" width="3" height="3" fill="#1e232e" />
      </pattern>
      <linearGradient id="{uid}-brushed" x1="0%" y1="0%" x2="100%" y2="0%">
        <stop offset="0%" stop-color="#47505e" />
        <stop offset="50%" stop-color="#222832" />
        <stop offset="100%" stop-color="#47505e" />
      </linearGradient>
      <linearGradient id="{uid}-wood" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#5a3621" />
        <stop offset="100%" stop-color="#2f1a0e" />
      </linearGradient>

      <!-- Strict clip for pure OLED inner display -->
      <clipPath id="{uid}-oled-clip">
        <rect x="24" y="20" width="272" height="178" rx="4" />
      </clipPath>
    </defs>

    <!-- 1. CHAMFERED 45° PROTECTIVE TFT BEZEL (1:1 Image 3 depth casing!) -->
    <!-- Outer chamfered casing -->
    <polygon
      points="14,2 306,2 318,14 318,206 306,218 14,218 2,206 2,14"
      fill={bezelFill}
      stroke={bezelStroke}
      stroke-width="1.3"
    />
    <!-- Raised inner chamfer lip -->
    <polygon
      points="18,6 302,6 314,18 314,202 302,214 18,214 6,202 6,18"
      fill="none"
      stroke="rgba(255,255,255,0.08)"
      stroke-width="0.9"
    />
    <!-- Deep recessed well wall around OLED screen -->
    <rect
      x="20"
      y="16"
      width="280"
      height="186"
      rx="6"
      fill={faceIsLight ? '#cbd5e1' : '#080a0e'}
      stroke="rgba(0,0,0,0.65)"
      stroke-width="1.2"
    />

    <!-- Compact telltales moved cleanly INSIDE the OLED screen (bezel stays pure protective hardware) -->

    <!-- 2. PURE HIGH-CONTRAST OLED SCREEN INTERIOR -->
    <g clip-path={`url(#${uid}-oled-clip)`}>
      <rect x="24" y="20" width="272" height="178" fill={screenBg} />

      <!-- TOP STATUS BAR INSIDE SCREEN: DRIVE | ◀ + 5 Pips + Wrench + ▶ | Weather + Clock -->
      <text
        x="33"
        y="35"
        fill={accentHex}
        font-size="11.0"
        font-weight="700"
        letter-spacing="0.4"
        font-family="Inter, system-ui, sans-serif"
      >
        {topLeftLabel}
      </text>

      {#if speedo.showLamps}
        <g transform="translate(86, 26.2) scale(0.42)">
          <path d={DASH_ICONS['turn-left'].path} fill={leftTurnOn ? '#22c55e' : faceIsLight ? 'rgba(15,23,42,0.18)' : 'rgba(255,255,255,0.16)'} />
        </g>
      {/if}

      <!-- 5 Horizontal micro progress pips + Service Wrench icon -->
      {#each [0, 1, 2, 3, 4] as pIdx}
        <rect
          x={106 + pIdx * 10}
          y="30.0"
          width="8"
          height="2.6"
          rx="1.2"
          fill={pIdx === activePipIndex ? accentHex : faceIsLight ? 'rgba(15,23,42,0.22)' : 'rgba(255,255,255,0.22)'}
        />
      {/each}
      <g transform="translate(158, 26.2) scale(0.42)">
        <path
          d={mdiWrench}
          fill={engWarn ? '#f59e0b' : faceIsLight ? '#64748b' : '#cbd5e1'}
          fill-opacity={engWarn ? '1' : '0.78'}
        />
      </g>

      {#if speedo.showLamps}
        <g transform="translate(178, 26.2) scale(0.42)">
          <path d={DASH_ICONS['turn-right'].path} fill={rightTurnOn ? '#22c55e' : faceIsLight ? 'rgba(15,23,42,0.18)' : 'rgba(255,255,255,0.16)'} />
        </g>
      {/if}

      <!-- Weather micro-icon + Digital Clock flush top-right -->
      <g transform="translate(232, 25.8) scale(0.44)">
        <path d={weatherSpec.path} fill={weatherSpec.color} />
      </g>
      <text
        x="286"
        y="35"
        text-anchor="end"
        fill={inkColor}
        fill-opacity="0.92"
        font-size={clockSize}
        font-weight="500"
        font-family={clockFontFamily}
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>

      <!-- IN-SCREEN SAFETY & CRUISE TELLTALE STRIP (cleanly tucked inside OLED between header y=38 and power ribbon y=58) -->
      {#if speedo.showLamps}
        {#if hasHarness}
          <g transform="translate(87.5, 40.8) scale(0.46)" class={harnessCrit ? 'animate-pulse-warn' : ''}>
            <path d={DASH_ICONS['racing-harness'].path} fill={harnessColor} />
          </g>
        {:else if seatbeltWarn}
          <g transform="translate(88, 41.2) scale(0.42)" class={seatbeltAlarm ? 'animate-pulse-warn' : ''}>
            <path d={DASH_ICONS['seatbelt'].path} fill="#ef4444" />
          </g>
        {/if}
        {#if doorWarn}
          <g transform="translate(103, 41.2) scale(0.42)" class={doorAlarm ? 'animate-pulse-warn' : ''}>
            <path d={DASH_ICONS['door-open'].path} fill="#ef4444" />
          </g>
        {/if}
        {#if vehicle.cruise}
          <rect
            x="130"
            y="41.4"
            width="44"
            height="10.2"
            rx="3"
            fill="#22c55e"
            fill-opacity="0.18"
            stroke="#22c55e"
            stroke-opacity="0.55"
            stroke-width="0.7"
          />
          <text
            x="152"
            y="48.8"
            text-anchor="middle"
            fill="#22c55e"
            font-size="6.4"
            font-weight="700"
            letter-spacing="0.6"
            font-family="Inter, system-ui, sans-serif"
          >
            CRUISE
          </text>
        {/if}
        {#if brakeWarn}
          <g transform="translate(184, 41.2) scale(0.42)">
            <path d={DASH_ICONS['handbrake'].path} fill="#ef4444" />
          </g>
        {/if}
        {#if vehicle.absActive}
          <g transform="translate(199, 41.2) scale(0.42)">
            <path d={DASH_ICONS['abs-fault'].path} fill="#f59e0b" />
          </g>
        {/if}
      {/if}

      <!-- 3. SWEEPING TOP-LEFT CYAN POWER RIBBON + FINE HASH TICKS + ⚡ BOLT (1:1 Image 3!) -->
      {#if speedo.showRpm}
        <!-- Fine architectural inner hatch marks -->
        {#each DRIVE_RIBBON_HASHES as h}
          <line
            x1={h.x1}
            y1={h.y1}
            x2={h.x2}
            y2={h.y2}
            stroke={h.t <= powerFrac ? accentHex : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.15)'}
            stroke-opacity={h.t <= powerFrac ? '0.68' : '0.75'}
            stroke-width="1.0"
          />
        {/each}

        <!-- Unlit ribbon track -->
        <path
          d={DRIVE_RIBBON_TRACK}
          fill={faceIsLight ? 'rgba(15,23,42,0.12)' : 'rgba(255,255,255,0.14)'}
        />

        <!-- Live power fill strictly starting at 0 -->
        {#if powerFillPath}
          <path d={powerFillPath} fill={accentHex} />
        {/if}

        <!-- Crisp lower-left lightning bolt ⚡ (1:1 Image 3!) -->
        <g transform="translate(36, 121) scale(0.84)">
          <path d={mdiLightningBolt} fill={accentHex} />
        </g>
      {/if}

      <!-- 4. CENTER GIANT BOLD SPEED + KM/H + DECIMAL .1 (1:1 Image 3!) -->
      <text
        x="166"
        y="141"
        text-anchor="end"
        fill={inkColor}
        font-size={speedStr.length >= 3 ? '52' : '64'}
        font-weight="700"
        letter-spacing="-1.5"
        font-family={numFontFamily}
      >
        {speedStr}
      </text>
      <text
        x="171"
        y="108"
        fill={mutedInk}
        font-size="10.2"
        font-weight="500"
        font-family="Inter, system-ui, sans-serif"
      >
        {isMph ? 'mph' : 'km/h'}
      </text>
      <text
        x="170"
        y="141"
        fill={inkColor}
        font-size="25"
        font-weight="700"
        font-family={numFontFamily}
      >
        .{speedDec}
      </text>

      <!-- 5. RIGHT CURVED 7-SEGMENT BATTERY ARC + BATTERY ICON + % (1:1 Image 3!) -->
      {#if speedo.showFuel}
        {#each BATT_SEGMENTS as seg}
          <!-- Faint horizontal architectural hatch line left of arc -->
          <line
            x1={seg.tickX1}
            y1={seg.tickY}
            x2={seg.tickX2}
            y2={seg.tickY}
            stroke={faceIsLight ? 'rgba(15,23,42,0.12)' : 'rgba(255,255,255,0.14)'}
            stroke-width="1"
          />
          <polygon
            points={seg.poly}
            fill={seg.idx < activeSegCount ? battSegActiveColor : faceIsLight ? 'rgba(15,23,42,0.14)' : 'rgba(255,255,255,0.18)'}
          />
        {/each}

        <!-- Micro upright solid battery icon beside bottom segment -->
        <rect x="252.5" y="129.5" width="3.5" height="1.8" rx="0.5" fill={mutedInk} />
        <rect x="250.5" y="131.5" width="7.5" height="12.5" rx="1.2" fill={mutedInk} fill-opacity="0.72" />
        <rect
          x="251.5"
          y={Number((143 - (fuelPct / 100) * 10.5).toFixed(1))}
          width="5.5"
          height={Number(((fuelPct / 100) * 10.5).toFixed(1))}
          rx="0.6"
          fill={battSegActiveColor}
        />

        <!-- Battery percentage readout underneath arc -->
        <text
          x="248"
          y="156.5"
          text-anchor="middle"
          fill={mutedInk}
          font-size="10.2"
          font-weight="600"
          font-family="Inter, system-ui, sans-serif"
        >
          {fuelPct}%
        </text>
      {/if}

      <!-- 5B. FAR-RIGHT PARALLEL 7-SEGMENT CURVED GEOMETRIC NOS ARC -->
      {#if showNos}
        <g>
          {#each NOS_SEGMENTS as seg}
            <line
              x1={seg.tickX1}
              y1={seg.tickY}
              x2={seg.tickX2}
              y2={seg.tickY}
              stroke={seg.idx < nosLitCount
                ? nosColor
                : faceIsLight
                  ? 'rgba(15,23,42,0.12)'
                  : 'rgba(255,255,255,0.12)'}
              stroke-opacity={seg.idx < nosLitCount ? '0.52' : '0.8'}
              stroke-width="1"
            />
            <polygon
              points={seg.poly}
              fill={seg.idx < nosLitCount
                ? nosBoost
                  ? '#c084fc'
                  : seg.idx >= 6
                    ? '#f97316'
                    : nosColor
                : faceIsLight
                  ? 'rgba(15,23,42,0.14)'
                  : 'rgba(255,255,255,0.16)'}
              class={seg.idx < nosLitCount && nosBoost ? 'animate-pulse-warn' : ''}
            />
          {/each}
          {#if speedo.showNitroLabel}
            <text
              x="268"
              y="56"
              fill={nosBoost ? '#c084fc' : nosLow ? '#ef4444' : faceIsLight ? '#0f172a' : '#eef4fb'}
              stroke={faceIsLight ? 'rgba(248,250,252,0.88)' : 'rgba(6,9,16,0.9)'}
              stroke-width="2.4"
              stroke-linejoin="round"
              paint-order="stroke"
              font-size="7.4"
              font-weight="800"
              text-anchor="middle"
              class="tabular-nums {nosBoost ? 'animate-pulse-warn' : ''}"
            >
              {nosBoost ? 'BST' : 'NOS'} {nosPct}%
            </text>
          {/if}
        </g>
      {/if}

      <!-- 6. BOTTOM 4-TILE SLANTED GEOMETRIC FOOTER BAR (EXACT 1:1 IMAGE 3!) -->
      <!-- Tile 1 (Left, cool brushed grey): Range + km -->
      <polygon points="24,164 134,164 127,198 24,198" fill={`url(#${uid}-tile-range)`} />
      <text
        x="31"
        y="189"
        fill="#11151c"
        font-size={evRangeVal >= 100 ? '19' : '22'}
        font-weight="700"
        letter-spacing="-0.6"
        font-family={numFontFamily}
      >
        {evRangeVal}
      </text>
      <text
        x={evRangeVal >= 100 ? '77' : '71'}
        y="179"
        fill="#181d26"
        font-size="9.5"
        font-weight="600"
        font-family="Inter, system-ui, sans-serif"
      >
        Range
      </text>
      <text
        x={evRangeVal >= 100 ? '77' : '71'}
        y="190.5"
        fill="#272e3b"
        font-size="9.2"
        font-weight="500"
        font-family="Inter, system-ui, sans-serif"
      >
        {isMph ? 'mi' : 'km'}
      </text>

      <!-- Tile 2 (Mid-left, crisp bright white slanted parallelogram): Gear D/P/R/N -->
      <polygon points="136.5,164 174.5,164 167.5,198 129.5,198" fill="#f1f5f9" />
      {#if speedo.showGear}
        <text
          x="152"
          y="189.5"
          text-anchor="middle"
          fill="#0f172a"
          font-size="22"
          font-weight="700"
          font-family={numFontFamily}
        >
          {gearDisplay}
        </text>
      {/if}

      <!-- Tile 3 (Mid-right, silver slanted parallelogram): Headlight / High-Beam icon -->
      <polygon points="177,164 215,164 208,198 170,198" fill="#c8d0da" />
      <g transform="translate(182.5, 171) scale(0.84)">
        <path
          d={highBeamOn ? mdiCarLightHigh : mdiCarLightDimmed}
          fill={highBeamOn ? '#1d4ed8' : lowBeamOn ? '#047857' : '#525b68'}
          fill-opacity={highBeamOn || lowBeamOn ? '1' : '0.68'}
        />
      </g>

      <!-- Tile 4 (Right, vivid cyan/sport/regen slanted flush-right tile): ECO / NORM / SPORT / REGEN -->
      <polygon points="217.5,164 296,164 296,198 210.5,198" fill={`url(#${uid}-tile-mode)`} />
      <text
        x="255"
        y="189"
        text-anchor="middle"
        fill="#07131a"
        font-size={modeBadgeLabel.length >= 5 ? '16' : '20'}
        font-weight="800"
        letter-spacing="0.4"
        font-family="Inter, system-ui, sans-serif"
      >
        {modeBadgeLabel}
      </text>

      <!-- Subtle diagonal OLED glass sheen across upper display (1:1 Image 3) -->
      {#if glowEnabled}
        <polygon points="24,20 296,20 296,62 24,148" fill={`url(#${uid}-glass-sheen)`} />
      {/if}
    </g>
  </svg>
</div>

<style>
  .ev-drive-shake {
    animation: ev-drive-shake-kf 0.36s cubic-bezier(0.36, 0.07, 0.19, 0.97);
  }
  @keyframes ev-drive-shake-kf {
    0%, 100% { transform: translate3d(0, 0, 0); }
    20% { transform: translate3d(-4px, 2px, 0); }
    45% { transform: translate3d(4px, -2px, 0); }
    70% { transform: translate3d(-2px, 1px, 0); }
  }
</style>
