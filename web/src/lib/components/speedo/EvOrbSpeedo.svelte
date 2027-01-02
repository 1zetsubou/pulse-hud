<script lang="ts" module>
  let evOrbUid = 0;

  // Real circular automotive EV speedometer pod geometry (viewBox 300 x 300, center 150,150)
  const DIAL_CX = 150;
  const DIAL_CY = 150;
  const SCREEN_R = 131;
  const POWER_ARC_R = 122;
  const POWER_START_DEG = 142;
  const POWER_SWEEP_DEG = 256;

  // Inner luminous liquid-wave orb chamber centered cleanly below the lowered status text
  const ORB_CX = 150;
  const ORB_CY = 138;
  const ORB_INNER_R = 47;
  const ORB_OUTER_RING_R = 54.5;

  // Concentric circular left-crescent NOS arc hugging the central EV Orb (154° bottom -> 218° top)
  const NOS_ARC_R = 74.5;
  const NOS_RAIL_R = 79.0;
  const NOS_START_DEG = 154;
  const NOS_SWEEP_DEG = 64;
  const NOS_PEAK_DEG = NOS_START_DEG + NOS_SWEEP_DEG * 0.78;
  const NOS_TICKS = [0, 0.5, 1].map((t) => {
    const deg = NOS_START_DEG + t * NOS_SWEEP_DEG;
    const rad = (deg * Math.PI) / 180;
    return {
      isPeak: t >= 0.99,
      x1: Number((ORB_CX + NOS_RAIL_R * Math.cos(rad)).toFixed(1)),
      y1: Number((ORB_CY + NOS_RAIL_R * Math.sin(rad)).toFixed(1)),
      x2: Number((ORB_CX + (NOS_ARC_R - 0.2) * Math.cos(rad)).toFixed(1)),
      y2: Number((ORB_CY + (NOS_ARC_R - 0.2) * Math.sin(rad)).toFixed(1)),
    };
  });

  // Perimeter speedometer tick marks along the outer circular dial (strictly 0 -> 100%)
  const DIAL_TICKS = Array.from({ length: 33 }, (_, i) => {
    const t = i / 32;
    const isMajor = i % 4 === 0;
    const deg = POWER_START_DEG + t * POWER_SWEEP_DEG;
    const rad = (deg * Math.PI) / 180;
    const rOut = 127.5;
    const rIn = isMajor ? 120.0 : 123.5;
    return {
      t,
      isMajor,
      x1: Number((DIAL_CX + rIn * Math.cos(rad)).toFixed(1)),
      y1: Number((DIAL_CY + rIn * Math.sin(rad)).toFixed(1)),
      x2: Number((DIAL_CX + rOut * Math.cos(rad)).toFixed(1)),
      y2: Number((DIAL_CY + rOut * Math.sin(rad)).toFixed(1)),
    };
  });

  // Circular annular spotlight wedge radiating downward beneath the inner orb (1:1 Image 1)
  function annularWedgePath(
    cx: number,
    cy: number,
    rIn: number,
    rOut: number,
    centerDeg: number,
    halfSpanDeg: number
  ): string {
    const a1 = ((centerDeg - halfSpanDeg) * Math.PI) / 180;
    const a2 = ((centerDeg + halfSpanDeg) * Math.PI) / 180;
    const ix1 = cx + rIn * Math.cos(a1);
    const iy1 = cy + rIn * Math.sin(a1);
    const ox1 = cx + rOut * Math.cos(a1);
    const oy1 = cy + rOut * Math.sin(a1);
    const ox2 = cx + rOut * Math.cos(a2);
    const oy2 = cy + rOut * Math.sin(a2);
    const ix2 = cx + rIn * Math.cos(a2);
    const iy2 = cy + rIn * Math.sin(a2);
    return `M ${ix1.toFixed(2)} ${iy1.toFixed(2)} L ${ox1.toFixed(2)} ${oy1.toFixed(2)} A ${rOut} ${rOut} 0 0 1 ${ox2.toFixed(2)} ${oy2.toFixed(2)} L ${ix2.toFixed(2)} ${iy2.toFixed(2)} A ${rIn} ${rIn} 0 0 0 ${ix1.toFixed(2)} ${iy1.toFixed(2)} Z`;
  }

  // Smooth dual-sine liquid wave path calibrated so 18% sits low (1:1 Image 3) and 100% rises cleanly under digits without any badge
  function buildLiquidWavePath(
    cx: number,
    cy: number,
    r: number,
    levelPct: number,
    phase: number,
    amp: number,
    cycles: number
  ): string {
    const frac = Math.max(0, Math.min(1, levelPct / 100));
    if (frac <= 0.005) return '';
    // Clean 10%..34% lower-bowl travel: clearly reflects 0% -> 18% -> 100% while leaving center speed digits crystal clear
    const visualFrac = 0.09 + frac * 0.25;
    const yBase = cy + r - visualFrac * (2 * r);
    const xStart = cx - r - 4;
    const xEnd = cx + r + 4;
    const steps = 28;
    const pts: string[] = [];
    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      const x = xStart + (xEnd - xStart) * t;
      const y = yBase + Math.sin(t * Math.PI * 2 * cycles + phase) * amp;
      pts.push(`${x.toFixed(1)},${y.toFixed(1)}`);
    }
    const yBot = (cy + r + 6).toFixed(1);
    return `M ${pts[0]} L ${pts.slice(1).join(' L ')} L ${xEnd.toFixed(1)},${yBot} L ${xStart.toFixed(1)},${yBot} Z`;
  }
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import {
    mdiBatteryChargingOutline,
    mdiLightningBolt,
    mdiRocketLaunchOutline,
    mdiSnowflake,
  } from '@mdi/js';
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
    polarPoint,
    splitClockParts,
    svgArcPath,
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
    accentColor = '#ff4800',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `evorb-${++evOrbUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let smoothFuel = $state(68);
  let smoothNos = $state(0);
  let isRegen = $state(false);
  let wavePhase = $state(0.6);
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

  // Smooth single-gear electric drive physics (strict true 0 at standstill)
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

      if (smoothSpeed > 0.2 || smoothRpm > 0.01) {
        wavePhase = (wavePhase + rawDt * (1.25 + smoothRpm * 2.4)) % (Math.PI * 2);
      }

      if (!physMoving && slowDone && smoothSpeed <= 0.2 && smoothRpm <= 0.004) {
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
    const rawDm = (vehicle.driveMode || 'NORMAL').toUpperCase();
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
  const speedDisplay = $derived(Math.max(0, Math.round(smoothSpeed * (isMph ? 2.23694 : 3.6))));
  const speedStr = $derived(String(Math.min(999, speedDisplay)));
  const fuelPct = $derived(Math.round(clamp(smoothFuel, 0, 100)));
  const fuelLow = $derived(fuelPct <= 20);
  const evRangeVal = $derived(Math.round((clamp(smoothFuel, 0, 100) / 100) * (isMph ? 265 : 426)));

  const evMode = $derived.by<'ECO' | 'NORMAL' | 'SPORT'>(() => {
    const upper = (vehicle.driveMode || 'NORMAL').toUpperCase();
    if (upper === 'ECO') return 'ECO';
    if (upper === 'SPORT' || upper === 'RACE') return 'SPORT';
    return 'NORMAL';
  });

  const gearDisplay = $derived.by(() => {
    const g = (vehicle.gear || 'N').toUpperCase();
    if (g === 'P' || g === 'R' || g === 'N' || g === 'D') return g;
    return smoothSpeed > 0.35 ? 'D' : vehicle.engineOn ? 'N' : 'P';
  });

  const isTwoWheeler = $derived(vehicle.type === 'bike' || vehicle.type === 'cycle');

  const numFontFamily = $derived(
    (speedo.numFont ?? 'default') === 'default'
      ? "Inter, 'Segoe UI', system-ui, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'default'] ?? "Inter, system-ui, sans-serif");
  const clockSize = $derived(Number((11.5 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'default'] ?? 1)).toFixed(1)));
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
    return speedo.finish === 'light' || speedo.finish === 'frosted';
  });

  // Live EV battery capacity remaining timing (scales dynamically with charge % & drive mode efficiency)
  const estCapacityTime = $derived.by(() => {
    const modeFactor = evMode === 'ECO' ? 1.22 : evMode === 'SPORT' ? 0.78 : 1.0;
    const totalMins = Math.max(0, Math.round((clamp(smoothFuel, 0, 100) / 100) * 255 * modeFactor));
    const hrs = Math.floor(totalMins / 60);
    const mins = totalMins % 60;
    if (hrs <= 0) return `${mins}m`;
    return `${hrs}h ${String(mins).padStart(2, '0')}m`;
  });

  // Dynamic orb color synced directly to live EV battery capacity (0-20% fiery red-orange Image 3 -> 21-45% amber -> 46-75% cyan -> 76-100% emerald)
  const theme = $derived.by(() => {
    if (customGlow) {
      return {
        primary: customGlow,
        bright: customGlow,
        deep: customGlow,
        bolt: '#39ff6a',
      };
    }
    if (isRegen) {
      return {
        primary: '#10e898',
        bright: '#5eead4',
        deep: '#047857',
        bolt: '#5eff9c',
      };
    }
    if (fuelPct <= 20) {
      // Exact Image 3 fiery ember orange-red at low capacity (<=20%)
      return {
        primary: '#ff3d00',
        bright: '#ff6624',
        deep: '#9e2100',
        bolt: '#39ff6a',
      };
    }
    if (fuelPct <= 45) {
      // Warm solar amber at mid-low capacity (21-45%)
      return {
        primary: '#f97316',
        bright: '#fbbf24',
        deep: '#b45309',
        bolt: '#4ade80',
      };
    }
    if (fuelPct <= 75) {
      // Electric ice-cyan at healthy capacity (46-75%)
      return {
        primary: '#0ea5e9',
        bright: '#38bdf8',
        deep: '#0369a1',
        bolt: '#4ade80',
      };
    }
    // Lush emerald green at high / full capacity (76-100%)
    return {
      primary: '#10d98c',
      bright: '#34d399',
      deep: '#047857',
      bolt: '#5eff9c',
    };
  });

  const casingFill = $derived.by(() => {
    if (speedo.finish === 'dark') return '#0f1217';
    if (speedo.finish === 'glass') return 'rgba(24, 30, 42, 0.90)';
    if (speedo.finish === 'light' || speedo.finish === 'frosted') return '#d4dde8';
    if (speedo.finish === 'carbon') return `url(#${uid}-carbon)`;
    if (speedo.finish === 'brushed') return `url(#${uid}-brushed)`;
    if (speedo.finish === 'wood') return `url(#${uid}-wood)`;
    return `url(#${uid}-housing-grad)`;
  });
  const casingStroke = $derived(
    speedo.finish === 'neon'
      ? customGlow || accentColor || theme.primary
      : speedo.finish === 'light' || speedo.finish === 'frosted'
        ? 'rgba(15, 23, 42, 0.24)'
        : 'rgba(255, 255, 255, 0.16)'
  );

  const faceIsLight = $derived(customFace ? isLightHex(customFace) : resolvedDay);
  const inkColor = $derived(customNumbers || (faceIsLight ? '#0f172a' : '#f8fafc'));
  const subInkColor = $derived(faceIsLight ? '#475569' : '#9aa3b2');
  const powerStrokeColor = $derived(customNeedle || theme.bright);
  const glowEnabled = $derived(speedo.glow !== false);

  // Strict true-zero outer perimeter speedometer power/speed sweep (0.000 at standstill -> 256 deg)
  const powerFrac = $derived.by(() => {
    const spdFrac = clamp(smoothSpeed / (isMph ? 67.0 : 66.7), 0, 1);
    const p = Math.max(clamp(smoothRpm, 0, 1), spdFrac);
    return p <= 0.004 ? 0 : p;
  });
  const powerTrackPath = svgArcPath(DIAL_CX, DIAL_CY, POWER_ARC_R, POWER_START_DEG, POWER_START_DEG + POWER_SWEEP_DEG, 1);
  const powerActivePath = $derived(
    powerFrac > 0.004
      ? svgArcPath(DIAL_CX, DIAL_CY, POWER_ARC_R, POWER_START_DEG, POWER_START_DEG + powerFrac * POWER_SWEEP_DEG, 1)
      : ''
  );

  // Integrated Concentric Left-Crescent Circular NOS Gauge hugging central EV Orb
  const showNos = $derived(!compact && vehicle.hasNitro === true);
  const nosPct = $derived(Math.round(clamp(smoothNos, 0, 100)));
  const nosFrac = $derived(nosPct <= 0 ? 0 : clamp(smoothNos / 100, 0, 1));
  const nosBoost = $derived(showNos && vehicle.nitroActive === true && nosPct > 0);
  const nosLow = $derived(nosPct > 0 && nosPct <= 20);
  const nosColor = $derived(
    nosBoost ? '#c084fc' : nosLow ? '#ef4444' : faceIsLight ? '#0284c7' : '#38bdf8'
  );
  const nosRailBasePath = svgArcPath(ORB_CX, ORB_CY, NOS_RAIL_R, NOS_START_DEG, NOS_PEAK_DEG, 1);
  const nosRailPeakPath = svgArcPath(ORB_CX, ORB_CY, NOS_RAIL_R, NOS_PEAK_DEG, NOS_START_DEG + NOS_SWEEP_DEG, 1);
  const nosTrackPath = svgArcPath(ORB_CX, ORB_CY, NOS_ARC_R, NOS_START_DEG, NOS_START_DEG + NOS_SWEEP_DEG, 1);
  const nosActivePath = $derived(
    nosFrac > 0.004
      ? svgArcPath(ORB_CX, ORB_CY, NOS_ARC_R, NOS_START_DEG, NOS_START_DEG + nosFrac * NOS_SWEEP_DEG, 1)
      : ''
  );
  const nosTipPos = $derived(
    nosFrac > 0.004 ? polarPoint(ORB_CX, ORB_CY, NOS_ARC_R, NOS_START_DEG + nosFrac * NOS_SWEEP_DEG) : null
  );

  // Liquid wave paths strictly driven by battery % inside the central orb
  const waveBackPath = $derived(buildLiquidWavePath(ORB_CX, ORB_CY, ORB_INNER_R, fuelPct, wavePhase * 0.72 + 1.9, 4.0, 1.35));
  const waveFrontPath = $derived(buildLiquidWavePath(ORB_CX, ORB_CY, ORB_INNER_R, fuelPct, wavePhase, 4.6, 1.55));

  // Bottom 3-slot radial spotlight wedge inside the round glass (124° ECO | 90° NORMAL | 56° SPORT)
  const spotlightDeg = $derived(evMode === 'ECO' ? 124 : evMode === 'SPORT' ? 56 : 90);
  const spotlightPath = $derived(annularWedgePath(ORB_CX, ORB_CY, 56, 84, spotlightDeg, 16.5));
  const ecoIconPos = polarPoint(ORB_CX, ORB_CY, 70, 124);
  const battIconPos = polarPoint(ORB_CX, ORB_CY, 70, 90);
  const sportIconPos = polarPoint(ORB_CX, ORB_CY, 70, 56);

  const topStatusText = $derived.by(() => {
    if (vehicle.cruise) return `Cruise ${speedDisplay} ${isMph ? 'mph' : 'km/h'}`;
    if (isRegen) return `Regen · ${estCapacityTime}`;
    if (fuelLow) return `Low · ${estCapacityTime}`;
    if (fuelPct >= 95) return `Full · ${estCapacityTime}`;
    return `${estCapacityTime} Left`;
  });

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
  const odoStr = $derived(Math.max(0, Math.round(vehicle.odoKm)).toLocaleString('en-US'));
</script>

<div
  class="ev-orb-root relative select-none {shaking ? 'ev-orb-shake' : ''}"
  style="width: {compact ? '100%' : '236px'}; height: {compact ? '92px' : 'auto'};"
>
  <svg
    viewBox="0 0 300 300"
    class="block h-full w-full overflow-visible"
    aria-label="EV Wave Orb Round Speedometer"
  >
    <defs>
      <!-- Authentic 3D raised round automotive speedometer housing bezel -->
      <linearGradient id="{uid}-housing-grad" x1="15%" y1="0%" x2="85%" y2="100%">
        <stop offset="0%" stop-color="#3c4350" />
        <stop offset="28%" stop-color="#1e222b" />
        <stop offset="72%" stop-color="#0f1218" />
        <stop offset="100%" stop-color="#2b313c" />
      </linearGradient>

      <!-- Recessed inner barrel shadow wall (pure SVG depth, zero CSS shadows) -->
      <radialGradient id="{uid}-recess-wall" cx="50%" cy="50%" r="50%">
        <stop offset="82%" stop-color="#000000" stop-opacity="0" />
        <stop offset="94%" stop-color="#000000" stop-opacity="0.52" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0.88" />
      </radialGradient>

      <!-- Round OLED screen interior backdrop -->
      <radialGradient id="{uid}-screen-bg" cx="50%" cy="46%" r="54%">
        <stop offset="0%" stop-color={customFace || (faceIsLight ? '#f8fafc' : '#1b1414')} />
        <stop offset="58%" stop-color={customFace || (faceIsLight ? '#edf2f7' : '#110e10')} />
        <stop offset="100%" stop-color={customFace || (faceIsLight ? '#dce5ef' : '#08090c')} />
      </radialGradient>

      <!-- Inner orb concentric metal ring -->
      <linearGradient id="{uid}-orb-bezel" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color={resolvedDay ? '#d8e0ea' : '#2f3644'} />
        <stop offset="50%" stop-color={resolvedDay ? '#bcc7d6' : '#12151c'} />
        <stop offset="100%" stop-color={resolvedDay ? '#eef2f6' : '#242a36'} />
      </linearGradient>

      <!-- Inner orb chamber dark core -->
      <radialGradient id="{uid}-chamber-grad" cx="50%" cy="48%" r="54%">
        <stop offset="0%" stop-color={customFace || (faceIsLight ? '#ffffff' : '#090707')} />
        <stop offset="56%" stop-color={customFace || (faceIsLight ? '#f1f5f9' : '#120c0b')} />
        <stop offset="100%" stop-color={customFace || (faceIsLight ? '#e2e8f0' : '#1a0e0c')} />
      </radialGradient>

      <!-- 360° luminous colored inner-rim aura radiating inward from the glowing circle (1:1 Image 3!) -->
      <radialGradient id="{uid}-inner-rim-glow" cx="50%" cy="50%" r="50%">
        <stop offset="0%" stop-color={theme.primary} stop-opacity="0" />
        <stop offset="44%" stop-color={theme.primary} stop-opacity={faceIsLight ? '0.03' : '0.06'} />
        <stop offset="76%" stop-color={theme.primary} stop-opacity={glowEnabled ? (faceIsLight ? '0.16' : '0.32') : '0.14'} />
        <stop offset="93%" stop-color={theme.primary} stop-opacity={glowEnabled ? (faceIsLight ? '0.28' : '0.56') : '0.24'} />
        <stop offset="100%" stop-color={theme.bright} stop-opacity={glowEnabled ? (faceIsLight ? '0.38' : '0.72') : '0.32'} />
      </radialGradient>

      <!-- Soft upward bloom radiating from bottom liquid wave -->
      <radialGradient id="{uid}-inner-glow" cx="50%" cy="96%" r="64%">
        <stop offset="0%" stop-color={theme.primary} stop-opacity={glowEnabled ? '0.42' : '0.16'} />
        <stop offset="100%" stop-color={theme.primary} stop-opacity="0" />
      </radialGradient>

      <!-- Neon green bolt ambient glow -->
      <radialGradient id="{uid}-bolt-glow" cx="50%" cy="50%" r="50%">
        <stop offset="0%" stop-color={theme.bolt} stop-opacity="0.58" />
        <stop offset="100%" stop-color={theme.bolt} stop-opacity="0" />
      </radialGradient>

      <!-- Front liquid wave gradient -->
      <linearGradient id="{uid}-wave-front" x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color={theme.bright} stop-opacity="0.92" />
        <stop offset="55%" stop-color={theme.primary} stop-opacity="0.96" />
        <stop offset="100%" stop-color={theme.deep} stop-opacity="1" />
      </linearGradient>

      <!-- Bottom radial spotlight cone gradient (1:1 Image 1) -->
      <linearGradient id="{uid}-spotlight" x1="50%" y1="0%" x2="50%" y2="100%">
        <stop offset="0%" stop-color={theme.primary} stop-opacity="0.95" />
        <stop offset="55%" stop-color={theme.deep} stop-opacity="0.52" />
        <stop offset="100%" stop-color={theme.deep} stop-opacity="0.04" />
      </linearGradient>

      <!-- Subtle glass dome top highlight -->
      <linearGradient id="{uid}-glass-dome" x1="50%" y1="0%" x2="50%" y2="100%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity={faceIsLight ? '0.24' : '0.09'} />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>

      <!-- Optional finish textures -->
      <pattern id="{uid}-carbon" width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#101318" />
        <rect x="0" y="0" width="3" height="3" fill="#1a1f28" />
        <rect x="3" y="3" width="3" height="3" fill="#1a1f28" />
      </pattern>
      <linearGradient id="{uid}-brushed" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#525b6a" />
        <stop offset="50%" stop-color="#222731" />
        <stop offset="100%" stop-color="#48505e" />
      </linearGradient>
      <linearGradient id="{uid}-wood" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#5e3a23" />
        <stop offset="50%" stop-color="#351e10" />
        <stop offset="100%" stop-color="#51301c" />
      </linearGradient>

      <clipPath id="{uid}-screen-clip">
        <circle cx={DIAL_CX} cy={DIAL_CY} r={SCREEN_R} />
      </clipPath>
      <clipPath id="{uid}-orb-clip">
        <circle cx={ORB_CX} cy={ORB_CY} r={ORB_INNER_R - 0.6} />
      </clipPath>
    </defs>

    <!-- 1. REAL 3D CIRCULAR AUTOMOTIVE SPEEDOMETER HOUSING (Protective raised outer ring + recessed rim) -->
    <circle cx={DIAL_CX} cy={DIAL_CY} r="147" fill={casingFill} stroke={casingStroke} stroke-width="1.5" />
    <circle cx={DIAL_CX} cy={DIAL_CY} r="141.5" fill="none" stroke="rgba(255,255,255,0.11)" stroke-width="1.0" />
    <circle cx={DIAL_CX} cy={DIAL_CY} r="136.5" fill="#090b0f" stroke="rgba(0,0,0,0.72)" stroke-width="2.2" />
    {#if glowEnabled}
      <circle cx={DIAL_CX} cy={DIAL_CY} r="133.5" fill="none" stroke={theme.primary} stroke-opacity="0.22" stroke-width="1.6" />
    {/if}

    <!-- 2. FULL CIRCULAR OLED SCREEN INTERIOR (ALL UI, TELLTALES, ORB, SPOTLIGHT & TELEMETRY INSIDE GLASS!) -->
    <g clip-path={`url(#${uid}-screen-clip)`}>
      <!-- Round OLED backdrop -->
      <circle cx={DIAL_CX} cy={DIAL_CY} r={SCREEN_R} fill={`url(#${uid}-screen-bg)`} />

      <!-- Outer perimeter speedometer ticks & live 0->100% power/speed sweep arc -->
      {#if speedo.showRpm}
        {#if speedo.ticks !== 'none'}
          {#each DIAL_TICKS as tk}
            {#if speedo.ticks === 'all' || tk.isMajor}
              <line
                x1={tk.x1}
                y1={tk.y1}
                x2={tk.x2}
                y2={tk.y2}
                stroke={tk.t <= powerFrac && powerFrac > 0.004
                  ? powerStrokeColor
                  : faceIsLight
                    ? 'rgba(15,23,42,0.22)'
                    : 'rgba(255,255,255,0.18)'}
                stroke-width={tk.isMajor ? '1.6' : '0.9'}
                stroke-linecap="round"
              />
            {/if}
          {/each}
        {/if}

        <path
          d={powerTrackPath}
          fill="none"
          stroke={faceIsLight ? 'rgba(15,23,42,0.10)' : 'rgba(255,255,255,0.08)'}
          stroke-width="3.2"
          stroke-linecap="round"
        />
        {#if powerActivePath}
          {#if glowEnabled}
            <path
              d={powerActivePath}
              fill="none"
              stroke={powerStrokeColor}
              stroke-opacity="0.32"
              stroke-width="7.2"
              stroke-linecap="round"
            />
          {/if}
          <path
            d={powerActivePath}
            fill="none"
            stroke={powerStrokeColor}
            stroke-width="3.2"
            stroke-linecap="round"
          />
        {/if}
      {/if}

      <!-- Top in-dial EV capacity timing readout (NO pill box! Lowered cleanly below top arc) -->
      <g>
        <circle cx="115" cy="60.5" r="7.5" fill={`url(#${uid}-bolt-glow)`} />
        <g transform="translate(109.2, 54.4) scale(0.49)">
          <path d={mdiLightningBolt} fill={theme.bolt} />
        </g>
        <text
          x="124"
          y="63.8"
          fill={inkColor}
          fill-opacity="0.94"
          font-size="9.0"
          font-weight="600"
          letter-spacing="0.2"
          font-family="Inter, system-ui, sans-serif"
        >
          {topStatusText}
        </text>
      </g>

      <!-- IN-DIAL TELLTALES (cleanly curved along left & right inner walls — ZERO floating outside!) -->
      {#if speedo.showLamps}
        <!-- Upper flanking turn signals aligned with lowered top status -->
        <g transform="translate(76, 54.5) scale(0.46)">
          <path d={DASH_ICONS['turn-left'].path} fill={leftTurnOn ? '#22c55e' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.16)'} />
        </g>
        <g transform="translate(212, 54.5) scale(0.46)">
          <path d={DASH_ICONS['turn-right'].path} fill={rightTurnOn ? '#22c55e' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.16)'} />
        </g>

        <!-- Left inner crescent telltales: Headlights, Cruise, ABS -->
        <g transform="translate(46, 114) scale(0.46)">
          <path
            d={highBeamOn ? DASH_ICONS['high-beam'].path : DASH_ICONS['low-beam'].path}
            fill={highBeamOn ? '#3b82f6' : lowBeamOn ? '#22c55e' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'}
          />
        </g>
        <g transform="translate(44, 134) scale(0.46)">
          <path d={DASH_ICONS['cruise-on'].path} fill={vehicle.cruise ? '#22c55e' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'} />
        </g>
        <g transform="translate(47, 154) scale(0.46)">
          <path d={DASH_ICONS['abs-fault'].path} fill={vehicle.absActive ? '#f59e0b' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'} />
        </g>

        <!-- Right inner crescent telltales: Seatbelt / Racing Harness, Door, Handbrake, Battery/Eng (car-only hidden on bikes) -->
        {#if !isTwoWheeler}
          {#if hasHarness}
            <g transform="translate(241.5, 107.5) scale(0.48)" class={harnessCrit ? 'animate-pulse-warn' : ''}>
              <path d={DASH_ICONS['racing-harness'].path} fill={harnessColor} />
            </g>
          {:else}
            <g transform="translate(242, 108) scale(0.44)" class={seatbeltAlarm ? 'animate-pulse-warn' : ''}>
              <path d={DASH_ICONS['seatbelt'].path} fill={seatbeltWarn ? '#ef4444' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'} />
            </g>
          {/if}
          <g transform="translate(245, 126) scale(0.44)" class={doorAlarm ? 'animate-pulse-warn' : ''}>
            <path d={DASH_ICONS['door-open'].path} fill={doorWarn ? '#ef4444' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'} />
          </g>
          <g transform="translate(245, 144) scale(0.44)">
            <path d={DASH_ICONS['handbrake'].path} fill={brakeWarn ? '#ef4444' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'} />
          </g>
        {/if}
        <g transform="translate(242, 162) scale(0.44)">
          <path d={DASH_ICONS['battery-low'].path} fill={engWarn ? '#f59e0b' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'} />
        </g>
      {/if}

      <!-- 3. BOTTOM RADIAL 3-ICON SPOTLIGHT DOCK INSIDE ROUND DIAL (❄️ ECO | 🔋 NORMAL | 🚀 SPORT) -->
      <path d={spotlightPath} fill={`url(#${uid}-spotlight)`} />

      <g transform={`translate(${(ecoIconPos[0] - 8).toFixed(1)}, ${(ecoIconPos[1] - 8).toFixed(1)}) scale(0.66)`}>
        <path d={mdiSnowflake} fill={evMode === 'ECO' ? '#ffffff' : theme.primary} fill-opacity={evMode === 'ECO' ? '0.98' : '0.66'} />
      </g>
      <g transform={`translate(${(battIconPos[0] - 8.5).toFixed(1)}, ${(battIconPos[1] - 8.5).toFixed(1)}) scale(0.70)`}>
        <path d={mdiBatteryChargingOutline} fill={evMode === 'NORMAL' ? '#ffffff' : theme.primary} fill-opacity={evMode === 'NORMAL' ? '0.98' : '0.68'} />
      </g>
      <g transform={`translate(${(sportIconPos[0] - 8).toFixed(1)}, ${(sportIconPos[1] - 8).toFixed(1)}) scale(0.66)`}>
        <path d={mdiRocketLaunchOutline} fill={evMode === 'SPORT' ? '#ffffff' : theme.primary} fill-opacity={evMode === 'SPORT' ? '0.98' : '0.66'} />
      </g>

      <!-- 3B. INTEGRATED CONCENTRIC LEFT-CRESCENT NOS ARC HUGGING THE CENTRAL EV ORB -->
      {#if showNos}
        <g>
          <path
            d={nosRailBasePath}
            fill="none"
            stroke={faceIsLight ? 'rgba(15,23,42,0.32)' : 'rgba(203,213,225,0.40)'}
            stroke-width="1.0"
            stroke-linecap="round"
          />
          <path
            d={nosRailPeakPath}
            fill="none"
            stroke={nosBoost ? '#c084fc' : '#ff4d5e'}
            stroke-width="1.2"
            stroke-linecap="round"
          />
          {#each NOS_TICKS as tk}
            <line
              x1={tk.x1}
              y1={tk.y1}
              x2={tk.x2}
              y2={tk.y2}
              stroke={tk.isPeak ? (nosBoost ? '#c084fc' : '#ff4d5e') : faceIsLight ? 'rgba(15,23,42,0.44)' : 'rgba(226,232,240,0.62)'}
              stroke-width="0.95"
              stroke-linecap="round"
            />
          {/each}

          <path
            d={nosTrackPath}
            fill="none"
            stroke={faceIsLight ? 'rgba(15,23,42,0.12)' : 'rgba(255,255,255,0.11)'}
            stroke-width="3.6"
            stroke-linecap="round"
          />
          {#if nosActivePath}
            {#if glowEnabled}
              <path
                d={nosActivePath}
                fill="none"
                stroke={nosColor}
                stroke-opacity={nosBoost ? '0.45' : '0.28'}
                stroke-width="7.2"
                stroke-linecap="round"
                class={nosBoost ? 'animate-pulse-warn' : ''}
              />
            {/if}
            <path
              d={nosActivePath}
              fill="none"
              stroke={nosColor}
              stroke-width="3.6"
              stroke-linecap="round"
              class={nosBoost ? 'animate-pulse-warn' : ''}
            />
            {#if nosTipPos}
              <circle cx={nosTipPos[0]} cy={nosTipPos[1]} r="1.6" fill="#ffffff" />
            {/if}
          {/if}
          {#if speedo.showNitroLabel}
            <text
              x="64"
              y="148"
              fill={nosBoost ? '#c084fc' : nosLow ? '#ef4444' : faceIsLight ? '#0f172a' : '#eef4fb'}
              stroke={faceIsLight ? 'rgba(248,250,252,0.88)' : 'rgba(6,9,16,0.9)'}
              stroke-width="2.4"
              stroke-linejoin="round"
              paint-order="stroke"
              font-size="7.8"
              font-weight="800"
              text-anchor="end"
              dominant-baseline="central"
              class="tabular-nums {nosBoost ? 'animate-pulse-warn' : ''}"
            >
              {nosBoost ? 'BST' : 'NOS'} {nosPct}%
            </text>
          {/if}
        </g>
      {/if}

      <!-- 4. CENTRAL LIQUID-WAVE EV ORB CORE (1:1 Image 1 double concentric glowing ring + liquid wave!) -->
      <circle cx={ORB_CX} cy={ORB_CY} r="60" fill={`url(#${uid}-orb-bezel)`} stroke="rgba(255,255,255,0.08)" stroke-width="0.9" />
      <circle cx={ORB_CX} cy={ORB_CY} r="56.5" fill={resolvedDay ? '#dfe6ef' : '#0b0d12'} />
      <circle
        cx={ORB_CX}
        cy={ORB_CY}
        r={ORB_OUTER_RING_R}
        fill="none"
        stroke={theme.primary}
        stroke-opacity={glowEnabled ? '0.42' : '0.22'}
        stroke-width="1.8"
      />
      <circle cx={ORB_CX} cy={ORB_CY} r="51" fill={resolvedDay ? '#e6edf5' : '#090a0d'} />

      <!-- Inner chamber + 360° luminous rim color aura (1:1 Image 3!) + dual-sine liquid battery wave (NO oval badge!) -->
      <circle cx={ORB_CX} cy={ORB_CY} r={ORB_INNER_R} fill={`url(#${uid}-chamber-grad)`} />
      <circle cx={ORB_CX} cy={ORB_CY} r={ORB_INNER_R} fill={`url(#${uid}-inner-rim-glow)`} />
      <circle cx={ORB_CX} cy={ORB_CY} r={ORB_INNER_R} fill={`url(#${uid}-inner-glow)`} />

      {#if speedo.showFuel}
        <g clip-path={`url(#${uid}-orb-clip)`}>
          {#if waveBackPath}
            <path d={waveBackPath} fill={theme.deep} fill-opacity="0.68" />
          {/if}
          {#if waveFrontPath}
            <path d={waveFrontPath} fill={`url(#${uid}-wave-front)`} fill-opacity="0.95" />
          {/if}
        </g>
      {/if}

      <!-- Razor-sharp glowing inner ring -->
      {#if glowEnabled}
        <circle cx={ORB_CX} cy={ORB_CY} r={ORB_INNER_R} fill="none" stroke={theme.primary} stroke-opacity="0.34" stroke-width="4.6" />
      {/if}
      <circle cx={ORB_CX} cy={ORB_CY} r={ORB_INNER_R} fill="none" stroke={theme.bright} stroke-width="2.0" />

      <!-- Neon green lightning bolt inside top of orb -->
      <circle cx={ORB_CX} cy="109" r="9.5" fill={`url(#${uid}-bolt-glow)`} />
      <g transform="translate(143.2, 102.2) scale(0.56)">
        <path d={mdiLightningBolt} fill={theme.bolt} />
      </g>

      <!-- Giant crisp centered Speed + unit · % (clean over dark core, zero badge behind numbers!) -->
      <text
        x={ORB_CX}
        y="145"
        text-anchor="middle"
        fill={inkColor}
        font-size={speedStr.length >= 3 ? '28' : '33'}
        font-weight="800"
        letter-spacing="-0.6"
        font-family={numFontFamily}
      >
        {speedStr}
      </text>
      <text
        x={ORB_CX}
        y="159.5"
        text-anchor="middle"
        fill={faceIsLight ? '#1e293b' : '#f1f5f9'}
        fill-opacity="0.92"
        font-size="8.6"
        font-weight="700"
        letter-spacing="0.35"
        font-family="Inter, system-ui, sans-serif"
      >
        {isMph ? 'MPH' : 'KM/H'}{#if speedo.showFuel} · {fuelPct}%{/if}
      </text>

      <!-- 5. INTEGRATED LOWER SPLIT TELEMETRY CHORD INSIDE ROUND GLASS (Clock/Gear | Range/Battery) -->
      <line
        x1="82"
        y1="224"
        x2="218"
        y2="224"
        stroke={faceIsLight ? 'rgba(15,23,42,0.12)' : 'rgba(255,255,255,0.10)'}
        stroke-width="0.9"
      />
      <!-- Vertical center hairline divider (1:1 Image 1) -->
      <line
        x1={DIAL_CX}
        y1="230"
        x2={DIAL_CX}
        y2="262"
        stroke={faceIsLight ? 'rgba(15,23,42,0.22)' : 'rgba(255,255,255,0.24)'}
        stroke-width="1"
      />

      <!-- Left half: Weather + Clock & Gear · Odo -->
      <g transform="translate(82, 232) scale(0.45)">
        <path d={weatherSpec.path} fill={weatherSpec.color} />
      </g>
      <text
        x="118"
        y="243"
        text-anchor="middle"
        fill={inkColor}
        font-size={clockSize}
        font-weight="700"
        font-family={clockFontFamily}
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>
      <text
        x="114"
        y="257"
        text-anchor="middle"
        fill={subInkColor}
        font-size="7.6"
        font-weight="600"
        font-family="Inter, system-ui, sans-serif"
      >
        {#if speedo.showGear}{gearDisplay}{/if}{#if speedo.showGear && speedo.odometer} · {/if}{#if speedo.odometer}{odoStr}{:else}{evMode}{/if}
      </text>

      <!-- Right half: Range / Battery % & Subtitle -->
      <text
        x="186"
        y="243"
        text-anchor="middle"
        fill={inkColor}
        font-size="11.8"
        font-weight="700"
        font-family={numFontFamily}
      >
        {#if speedo.fuelDisplay === 'percent'}
          {fuelPct}<tspan font-size="8.0" font-weight="600" fill={subInkColor}>%</tspan>
        {:else}
          {evRangeVal}<tspan font-size="7.8" font-weight="600" fill={subInkColor}> {isMph ? 'mi' : 'km'}</tspan>
        {/if}
      </text>
      <text
        x="186"
        y="257"
        text-anchor="middle"
        fill={isRegen ? '#10e898' : fuelLow ? '#ff5e4d' : subInkColor}
        font-size="7.4"
        font-weight="600"
        font-family="Inter, system-ui, sans-serif"
      >
        {#if isRegen}Regen{:else if fuelLow}Low Batt{:else if speedo.fuelDisplay === 'percent'}{evRangeVal} {isMph ? 'mi' : 'km'}{:else}{fuelPct}% Batt{/if}
      </text>

      <!-- Recessed barrel vignette + subtle curved top dome reflection -->
      <circle cx={DIAL_CX} cy={DIAL_CY} r={SCREEN_R} fill={`url(#${uid}-recess-wall)`} />
      {#if glowEnabled}
        <ellipse cx={DIAL_CX} cy="56" rx="92" ry="40" fill={`url(#${uid}-glass-dome)`} />
      {/if}
    </g>
  </svg>
</div>

<style>
  .ev-orb-shake {
    animation: ev-orb-shake-kf 0.36s cubic-bezier(0.36, 0.07, 0.19, 0.97);
  }
  @keyframes ev-orb-shake-kf {
    0%, 100% { transform: translate3d(0, 0, 0); }
    20% { transform: translate3d(-4px, 2px, 0); }
    45% { transform: translate3d(4px, -2px, 0); }
    70% { transform: translate3d(-2px, 1px, 0); }
  }
</style>
