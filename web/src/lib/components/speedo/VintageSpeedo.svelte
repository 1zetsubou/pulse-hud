<script lang="ts" module>
  let vdoUid = 0;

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
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import {
    mdiFlagCheckered,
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

  // NOTE: Classic VDO 1961 is pure mechanical analog — intentionally ignores glow needle & glow effects.
  let {
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    clockMode = 'game',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `vdo-${++vdoUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let smoothFuel = $state(68);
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

  const phys = createSpeedoPhysics('vintage');
  let tFuel = 68;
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

      if (!physMoving && Math.abs(tFuel - smoothFuel) < 0.05) {
        smoothFuel = tFuel;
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

    if (compact) {
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      smoothFuel = tFuel;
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
    blinkPhase = true;
    const id = window.setInterval(() => {
      blinkPhase = !blinkPhase;
    }, 360);
    return () => window.clearInterval(id);
  });

  // Geometry constants (320×320 viewBox, exact 1961 VDO circular chrome dial)
  const CX = 160;
  const CY = 160;
  const R_BEZEL_OUT = 152;
  const R_BEZEL_IN = 143;
  const R_MID_OUT = 92;
  const R_CENTER_RING = 73;
  const R_CENTER_DISC = 69.5;
  const START_DEG = 135;
  const SWEEP_DEG = 270; // 135° (7:30) -> 405° (4:30)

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

  // Concentric fine machined vinyl-like grooves behind the scale numbers
  const grooves = [100.5, 104, 107.5, 111, 114.5, 118, 121.5];

  // Dynamic unit & speed scale (10 major VDO stops: 0..180 MPH or 0..270 KM/H)
  const activeUnit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(activeUnit === 'mph');
  const maxScale = $derived(isMph ? 180 : 270);
  const stepVal = $derived(isMph ? 20 : 30);
  const liveSpeed = $derived(smoothSpeed * (isMph ? 2.236936 : 3.6));
  const unitLabel = $derived(isMph ? 'MPH' : 'KM/H');
  const distUnit = $derived(isMph ? 'mi' : 'km');

  const speedNeedleDeg = $derived(
    START_DEG + clamp(liveSpeed / maxScale, 0, 1) * SWEEP_DEG
  );

  // Major 10 scale stops (0..9) + 9 half-step stops
  const majorMarks = $derived(
    Array.from({ length: 10 }, (_, i) => {
      const deg = START_DEG + i * 30;
      const val = i * stepVal;
      const [lx, ly] = polar(114.5, deg);
      const [tx, ty] = polar(83, deg);
      return {
        val,
        deg,
        lx,
        ly,
        tx,
        ty,
        rot: deg + 90,
        isThreeDigit: val >= 100,
      };
    })
  );

  const minorMarks = Array.from({ length: 9 }, (_, i) => {
    const deg = START_DEG + 15 + i * 30;
    const [tx, ty] = polar(83, deg);
    return { deg, tx, ty, rot: deg + 90 };
  });

  // Custom colors & finishes (never enables glow even on 'neon' finish)
  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));

  const finishPalette = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return {
          bezelFill: `url(#${uid}-bezel-dark)`,
          outerDial: '#0b0d11',
          midRing: `url(#${uid}-mid-dark)`,
          centerDisc: `url(#${uid}-center-dark)`,
          lightOuter: false,
        };
      case 'glass':
        return {
          bezelFill: 'rgba(190, 206, 226, 0.34)',
          outerDial: 'rgba(10, 14, 22, 0.78)',
          midRing: 'rgba(65, 78, 96, 0.62)',
          centerDisc: 'rgba(116, 138, 144, 0.72)',
          lightOuter: false,
        };
      case 'light':
        return {
          bezelFill: `url(#${uid}-bezel-chrome)`,
          outerDial: '#e9eef4',
          midRing: `url(#${uid}-mid-light)`,
          centerDisc: `url(#${uid}-center-classic)`,
          lightOuter: true,
        };
      case 'carbon':
        return {
          bezelFill: `url(#${uid}-pat-carbon)`,
          outerDial: '#101318',
          midRing: `url(#${uid}-mid-dark)`,
          centerDisc: `url(#${uid}-center-dark)`,
          lightOuter: false,
        };
      case 'brushed':
        return {
          bezelFill: `url(#${uid}-pat-brushed)`,
          outerDial: '#14171c',
          midRing: `url(#${uid}-mid-classic)`,
          centerDisc: `url(#${uid}-center-classic)`,
          lightOuter: false,
        };
      case 'frosted':
        return {
          bezelFill: 'rgba(216, 226, 238, 0.55)',
          outerDial: '#dce3ec',
          midRing: `url(#${uid}-mid-light)`,
          centerDisc: `url(#${uid}-center-classic)`,
          lightOuter: true,
        };
      case 'wood':
        return {
          bezelFill: `url(#${uid}-pat-wood)`,
          outerDial: '#16110d',
          midRing: `url(#${uid}-mid-wood)`,
          centerDisc: `url(#${uid}-center-cream)`,
          lightOuter: false,
        };
      default:
        return {
          bezelFill: `url(#${uid}-bezel-chrome)`,
          outerDial: '#121417',
          midRing: `url(#${uid}-mid-classic)`,
          centerDisc: `url(#${uid}-center-classic)`,
          lightOuter: false,
        };
    }
  });

  const resolvedOuterDial = $derived(customFace || finishPalette.outerDial);
  const outerIsLight = $derived(customFace ? isLightHex(customFace) : finishPalette.lightOuter);
  const numeralColor = $derived(customNumbers || (outerIsLight ? '#141820' : '#f1f3f5'));
  const grooveColor = $derived(outerIsLight ? 'rgba(17,23,34,0.12)' : 'rgba(255,255,255,0.17)');
  const tickColor = $derived(outerIsLight ? '#1f2937' : '#e5e9ee');

  // Needle dimensions — strictly mechanical ('glow' maps to 'default', zero glow layer!)
  const needleDims = $derived.by(() => {
    switch (speedo.needle) {
      case 'slim':
        return { baseHalf: 2.3, tipHalf: 1.0, tailHalf: 3.1 };
      case 'bold':
        return { baseHalf: 4.5, tipHalf: 2.2, tailHalf: 5.4 };
      default:
        return { baseHalf: 3.4, tipHalf: 1.6, tailHalf: 4.3 };
    }
  });

  const needleTopColor = $derived(customNeedle || '#f4ecd0');
  const needleBotColor = $derived(customNeedle || '#d6c896');

  // Fonts (number font + independent clock font)
  const numFontFamily = $derived(
    speedo.numFont === 'default'
      ? "'Pulse BarlowCondensed', 'Arial Narrow', Impact, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'digital'] ?? SPEEDO_FONT_CSS.digital);
  const clockFontSize = $derived(
    Number((11.5 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'digital'] ?? 1)).toFixed(1))
  );

  // 5-wheel rolling cylindrical mechanical drum odometer (4 dark km/mi wheels + rightmost ivory tenth wheel) + 1-wheel rolling gear drum
  const GEAR_REEL = ['P', 'R', 'N', '1', '2', '3', '4', '5', '6', '7', '8'];
  const GEAR_CELL = 12.5;
  const DIGIT_REEL = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9', '0'];
  const ODO_CELL = 16.5;

  const gearReelIdx = $derived.by(() => {
    const idx = GEAR_REEL.indexOf((vehicle.gear || 'N').toUpperCase());
    return idx >= 0 ? idx : 2;
  });

  function computeMechanicalDrums(rawVal: number, wheelCount: number): number[] {
    const safe = Math.max(0, rawVal);
    const out = new Array<number>(wheelCount);
    let carry = 0;
    for (let i = wheelCount - 1; i >= 0; i--) {
      const place = Math.pow(10, wheelCount - 1 - i);
      const scaled = safe / place;
      const digit = Math.floor(scaled) % 10;
      const frac = scaled - Math.floor(scaled);
      if (i === wheelCount - 1) {
        out[i] = digit + frac;
        carry = digit === 9 && frac > 0.85 ? (frac - 0.85) / 0.15 : 0;
      } else {
        out[i] = digit + carry;
        carry = digit === 9 && carry > 0 ? carry : 0;
      }
    }
    return out;
  }

  const odoDrumPositions = $derived(
    computeMechanicalDrums(vehicle.odoKm * (isMph ? 0.621371 : 1) * 10, 5)
  );

  // Fuel (Putih -> Kuning -> Merah) + Range readout
  const fuelPct = $derived(clamp(smoothFuel / 100, 0, 1));
  const fuelCrit = $derived(smoothFuel <= 19);
  const fuelWarn = $derived(smoothFuel > 19 && smoothFuel <= 40);
  const fuelColor = $derived(
    fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : '#e8eef5'
  );
  const fuelRangeVal = $derived(
    Math.round(smoothFuel * (vehicle.isElectric ? 4.4 : 5.2) * (isMph ? 0.621371 : 1))
  );
  const fuelReadout = $derived(
    speedo.fuelDisplay === 'range' ? `${fuelRangeVal} ${distUnit}` : `${Math.round(smoothFuel)}%`
  );
  // Bottom inner fuel micro-arc on stepped ring (120° -> 60° counter-clockwise left-to-right E -> F)
  const fuelTrackArc = arcPath(83, 120, 60, 0);
  const fuelFillArc = $derived(
    fuelPct > 0.01 ? arcPath(83, 120, 120 - fuelPct * 60, 0) : ''
  );

  // Subtle mechanical outer RPM strip (no glow)
  const rpmArcPath = $derived(
    speedo.showRpm && smoothRpm > 0.01
      ? arcPath(137.5, START_DEG, START_DEG + clamp(smoothRpm, 0, 1) * SWEEP_DEG, 1)
      : ''
  );
  const rpmColor = $derived(
    smoothRpm >= 0.88 ? '#ef4444' : smoothRpm >= 0.68 ? '#f59e0b' : outerIsLight ? '#475569' : '#aeb8c6'
  );

  // Pilot jewels & indicator logic
  const isRedline = $derived(smoothRpm >= 0.88);
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const engineCrit = $derived(vehicle.engineOn && vehicle.engineHealth < 300);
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
  const topRubyLit = $derived(beltAlert);
  const leftRubyLit = $derived(engineWarn || engineCrit);
  const rightRubyLit = $derived(vehicle.handbrake || fuelCrit || (doorAlarm && blinkPhase));

  // Server weather + clock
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

</script>

<div class="relative inline-flex flex-col items-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <!-- 1961 Classic VDO Circular Chrome Analog Dial -->
  <svg
    viewBox="0 0 320 320"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[238px] w-[238px] overflow-visible'}
    aria-label="Classic VDO Analog Speedometer"
  >
    <defs>
      <!-- Chrome & Finish Bezels -->
      <linearGradient id={`${uid}-bezel-chrome`} x1="15%" y1="5%" x2="85%" y2="95%">
        <stop offset="0%" stop-color="#f0f4f8" />
        <stop offset="28%" stop-color="#a8b0ba" />
        <stop offset="52%" stop-color="#e4e9ef" />
        <stop offset="78%" stop-color="#7c848e" />
        <stop offset="100%" stop-color="#cfd6df" />
      </linearGradient>
      <linearGradient id={`${uid}-bezel-dark`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#3c434f" />
        <stop offset="50%" stop-color="#171b22" />
        <stop offset="100%" stop-color="#2e3440" />
      </linearGradient>

      <!-- Surface Patterns: Carbon, Brushed, Wood -->
      <pattern id={`${uid}-pat-carbon`} width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
        <rect width="8" height="8" fill="#14171d" />
        <rect width="4" height="8" fill="#232833" />
        <rect y="4" width="8" height="1" fill="rgba(255,255,255,0.06)" />
      </pattern>
      <linearGradient id={`${uid}-brushed-g`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#58606f" />
        <stop offset="100%" stop-color="#2a2f38" />
      </linearGradient>
      <pattern id={`${uid}-pat-brushed`} width="120" height="3" patternUnits="userSpaceOnUse">
        <rect width="120" height="3" fill={`url(#${uid}-brushed-g)`} />
        <rect width="120" height="1" fill="rgba(255,255,255,0.08)" />
      </pattern>
      <linearGradient id={`${uid}-wood-g`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#6e4629" />
        <stop offset="55%" stop-color="#442916" />
        <stop offset="100%" stop-color="#2c1a0e" />
      </linearGradient>
      <pattern id={`${uid}-pat-wood`} width="10" height="180" patternUnits="userSpaceOnUse" patternTransform="rotate(14)">
        <rect width="10" height="180" fill={`url(#${uid}-wood-g)`} />
        <rect width="2" height="180" fill="rgba(0,0,0,0.18)" />
      </pattern>

      <!-- Mid Stepped Ring & Center Vintage Slate-Sage Plate -->
      <linearGradient id={`${uid}-mid-classic`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#666d72" />
        <stop offset="55%" stop-color="#4a5055" />
        <stop offset="100%" stop-color="#353a3e" />
      </linearGradient>
      <linearGradient id={`${uid}-mid-dark`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#2c323b" />
        <stop offset="100%" stop-color="#171b22" />
      </linearGradient>
      <linearGradient id={`${uid}-mid-light`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#c3ccd6" />
        <stop offset="100%" stop-color="#9ca6b2" />
      </linearGradient>
      <linearGradient id={`${uid}-mid-wood`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#5e4b3c" />
        <stop offset="100%" stop-color="#3b2d23" />
      </linearGradient>

      <linearGradient id={`${uid}-center-classic`} x1="20%" y1="0%" x2="80%" y2="100%">
        <stop offset="0%" stop-color="#95a6a6" />
        <stop offset="52%" stop-color="#7c8f90" />
        <stop offset="100%" stop-color="#687a7b" />
      </linearGradient>
      <linearGradient id={`${uid}-center-dark`} x1="20%" y1="0%" x2="80%" y2="100%">
        <stop offset="0%" stop-color="#363e48" />
        <stop offset="100%" stop-color="#1e242c" />
      </linearGradient>
      <linearGradient id={`${uid}-center-cream`} x1="20%" y1="0%" x2="80%" y2="100%">
        <stop offset="0%" stop-color="#e8dec6" />
        <stop offset="100%" stop-color="#cfc1a1" />
      </linearGradient>

      <!-- Machined Screw, Domed Black Hub Cap, & Glass Pilot Jewels -->
      <linearGradient id={`${uid}-screw`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#f2f5f8" />
        <stop offset="55%" stop-color="#b4bcc6" />
        <stop offset="100%" stop-color="#7a828c" />
      </linearGradient>
      <radialGradient id={`${uid}-hub-cap`} cx="38%" cy="32%" r="65%">
        <stop offset="0%" stop-color="#454a50" />
        <stop offset="48%" stop-color="#1c1f23" />
        <stop offset="100%" stop-color="#07080a" />
      </radialGradient>
      <radialGradient id={`${uid}-ruby-off`} cx="35%" cy="30%" r="68%">
        <stop offset="0%" stop-color="#801616" />
        <stop offset="55%" stop-color="#4a0909" />
        <stop offset="100%" stop-color="#1c0202" />
      </radialGradient>
      <radialGradient id={`${uid}-ruby-on`} cx="35%" cy="30%" r="68%">
        <stop offset="0%" stop-color="#ff8a80" />
        <stop offset="45%" stop-color="#ef3226" />
        <stop offset="100%" stop-color="#8a0909" />
      </radialGradient>
      <radialGradient id={`${uid}-emerald-off`} cx="40%" cy="30%" r="70%">
        <stop offset="0%" stop-color="#214424" />
        <stop offset="65%" stop-color="#122814" />
        <stop offset="100%" stop-color="#081409" />
      </radialGradient>
      <radialGradient id={`${uid}-emerald-on`} cx="40%" cy="30%" r="70%">
        <stop offset="0%" stop-color="#86efac" />
        <stop offset="48%" stop-color="#22c55e" />
        <stop offset="100%" stop-color="#15803d" />
      </radialGradient>

      <!-- 3D Cylindrical Mechanical Odometer & Gear Drum Shading -->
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
      <linearGradient id={`${uid}-drum-shade`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#000000" stop-opacity="0.72" />
        <stop offset="24%" stop-color="#000000" stop-opacity="0.14" />
        <stop offset="50%" stop-color="#000000" stop-opacity="0" />
        <stop offset="76%" stop-color="#000000" stop-opacity="0.16" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0.76" />
      </linearGradient>

      <clipPath id={`${uid}-odo-drum-clip`}>
        <rect x="119" y="190" width="82" height="17" rx="3.2" />
      </clipPath>
      <clipPath id={`${uid}-gear-drum-clip`}>
        <rect x={CX + 11.3} y="231.2" width="13.4" height="12.2" rx="2.4" />
      </clipPath>
    </defs>

    <!-- Outer Chrome Bezel & Black Outer Dial -->
    <!-- Sleek Upper-Left Outer-Rim Nitro Arc hugging the VDO chrome bezel -->
    <NitroRimArc
      cx={CX}
      cy={CY}
      r={R_BEZEL_OUT + 5.5}
      startDeg={165}
      endDeg={235}
      nitro={vehicle.nitro}
      active={!compact && vehicle.hasNitro === true}
      boosting={vehicle.nitroActive === true}
      glow={false}
      showLabel={speedo.showNitroLabel === true}
      strokeWidth={3.2}
      labelDeg={200}
      labelOffset={10}
    />

    <circle cx={CX} cy={CY} r={R_BEZEL_OUT} fill={finishPalette.bezelFill} stroke="#636b76" stroke-width="1.2" />
    <circle cx={CX} cy={CY} r={R_BEZEL_IN} fill={resolvedOuterDial} stroke="#2a2f36" stroke-width="1.2" />

    <!-- Subtle Mechanical RPM Arc on Outer Rim (zero glow) -->
    {#if rpmArcPath}
      <path d={rpmArcPath} fill="none" stroke={rpmColor} stroke-width="2.2" stroke-linecap="butt" />
    {/if}

    <!-- 7 Concentric Machined VDO Dial Grooves -->
    {#each grooves as gr}
      <circle cx={CX} cy={CY} r={gr} fill="none" stroke={grooveColor} stroke-width="0.65" />
    {/each}

    <!-- Stepped Mid-Gray Tick Ring -->
    <circle cx={CX} cy={CY} r={R_MID_OUT} fill={finishPalette.midRing} stroke="rgba(255,255,255,0.22)" stroke-width="0.9" />

    <!-- Square Major & Rectangular Minor Ticks -->
    {#if speedo.ticks !== 'none'}
      {#each majorMarks as m}
        <rect
          x={m.tx - 3.1}
          y={m.ty - 3.1}
          width="6.2"
          height="6.2"
          fill={tickColor}
          transform={`rotate(${m.rot} ${m.tx} ${m.ty})`}
        />
      {/each}
      {#if speedo.ticks === 'all'}
        {#each minorMarks as m}
          <rect
            x={m.tx - 1.3}
            y={m.ty - 2.9}
            width="2.6"
            height="5.8"
            fill={tickColor}
            fill-opacity="0.88"
            transform={`rotate(${m.rot} ${m.tx} ${m.ty})`}
          />
        {/each}
      {/if}
    {/if}

    <!-- Radially Tangent Speed Numerals (0..180 MPH or 0..270 KM/H) -->
    {#each majorMarks as m}
      <text
        x={m.lx}
        y={m.ly}
        fill={numeralColor}
        font-size={m.isThreeDigit ? 18.5 : 22.5}
        font-weight="800"
        text-anchor="middle"
        dominant-baseline="central"
        transform={`rotate(${m.rot} ${m.lx} ${m.ly})`}
        style="font-family: {numFontFamily}; letter-spacing: -0.02em;"
      >
        {m.val}
      </text>
    {/each}

    <!-- Subtle Bottom Mechanical Fuel Scale on Stepped Ring (Putih -> Kuning -> Merah) -->
    {#if speedo.showFuel}
      <path d={fuelTrackArc} fill="none" stroke="rgba(0,0,0,0.45)" stroke-width="4" stroke-linecap="butt" />
      {#if fuelFillArc}
        <path d={fuelFillArc} fill="none" stroke={fuelColor} stroke-width="3.2" stroke-linecap="butt" />
      {/if}
      <text
        x={CX}
        y="223"
        fill={fuelCrit ? DASH_TONE_HEX.red : fuelWarn ? '#facc15' : '#9ba6b4'}
        font-size="7.8"
        font-weight="700"
        text-anchor="middle"
        class="tabular-nums"
      >
        {fuelReadout}
      </text>
    {/if}

    <!-- Recessed Inner Chrome Rim + Vintage Slate-Sage Center Plate -->
    <circle cx={CX} cy={CY} r={R_CENTER_RING} fill={`url(#${uid}-bezel-chrome)`} />
    <circle cx={CX} cy={CY} r={R_CENTER_DISC} fill={finishPalette.centerDisc} stroke="rgba(0,0,0,0.35)" stroke-width="1" />

    <!-- Top Pilot Jewel (Seatbelt Ruby Alert / Recessed 4-Point Racing Harness Indicator) -->
    <circle cx={CX} cy="108" r="8.4" fill="#17191c" />
    {#if hasHarness}
      <circle cx={CX} cy="108" r="7.2" fill="#0d1118" />
      <g
        transform={`translate(${CX - 5.6}, 102.4) scale(0.47)`}
        class={harnessCrit ? 'animate-pulse-warn' : ''}
      >
        <path d={DASH_ICONS['racing-harness'].path} fill={harnessColor} />
      </g>
    {:else}
      <circle cx={CX} cy="108" r="7.2" fill={topRubyLit ? `url(#${uid}-ruby-on)` : `url(#${uid}-ruby-off)`} />
      <ellipse cx={CX - 2} cy="105.5" rx="2.1" ry="1.3" fill="rgba(255,255,255,0.38)" />
    {/if}

    <!-- Two Classic Slotted Chrome Screw Heads Flanking the Hub -->
    {#each [118, 202] as sx}
      <circle cx={sx} cy={CY} r="5.5" fill={`url(#${uid}-screw)`} stroke="rgba(0,0,0,0.35)" stroke-width="0.7" />
      <line x1={sx - 3.6} y1={CY - 2.9} x2={sx + 3.6} y2={CY + 2.9} stroke="rgba(55,62,70,0.65)" stroke-width="1.3" />
    {/each}

    <!-- Classic 5-Wheel Cylindrical Rolling Mechanical Odometer (4 dark wheels + rightmost ivory tenth wheel) -->
    {#if speedo.odometer}
      <g>
        <rect
          x="116"
          y="187.5"
          width="88"
          height="22"
          rx="4.6"
          fill="#05070a"
          stroke="rgba(255,255,255,0.16)"
          stroke-width="0.8"
        />
        <g clip-path={`url(#${uid}-odo-drum-clip)`}>
          {#each odoDrumPositions as pos, idx}
            <rect
              x={119 + idx * 16.4}
              y="190"
              width="16.4"
              height="17"
              fill={idx === 4 ? `url(#${uid}-drum-ivory)` : `url(#${uid}-drum-dark)`}
            />
            <g transform={`translate(0 ${(-pos * ODO_CELL).toFixed(2)})`}>
              {#each DIGIT_REEL as d, dIdx}
                <text
                  x={119 + idx * 16.4 + 8.2}
                  y={198.7 + dIdx * ODO_CELL}
                  fill={idx === 4 ? '#111318' : '#f4eee4'}
                  font-size="12.5"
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
                x1={119 + idx * 16.4}
                y1="190"
                x2={119 + idx * 16.4}
                y2="207"
                stroke="#040507"
                stroke-width="0.95"
              />
            {/if}
          {/each}
          <rect x="119" y="190" width="82" height="17" fill={`url(#${uid}-drum-shade)`} />
        </g>
      </g>
    {/if}

    <!-- Classic Vintage Ivory/Cream Pointer Needle with Machined Hub & Rotating Slotted Pivot Bolt -->
    <g transform={`rotate(${speedNeedleDeg.toFixed(2)} ${CX} ${CY})`}>
      <!-- Upper knife-edge bevel face -->
      <polygon
        points={`${CX - 30},${CY} ${CX - 23},${CY - needleDims.tailHalf} ${CX},${CY - needleDims.baseHalf} ${CX + 105.5},${CY - needleDims.tipHalf} ${CX + 109},${CY} ${CX - 30},${CY}`}
        fill={needleTopColor}
      />
      <!-- Lower shaded bevel face (preserves 3D bevel even with custom needle hex) -->
      <polygon
        points={`${CX - 30},${CY} ${CX + 109},${CY} ${CX + 105.5},${CY + needleDims.tipHalf} ${CX},${CY + needleDims.baseHalf} ${CX - 23},${CY + needleDims.tailHalf}`}
        fill={needleBotColor}
      />
      {#if customNeedle}
        <polygon
          points={`${CX - 30},${CY} ${CX + 109},${CY} ${CX + 105.5},${CY + needleDims.tipHalf} ${CX},${CY + needleDims.baseHalf} ${CX - 23},${CY + needleDims.tailHalf}`}
          fill="#07090d"
          opacity="0.22"
        />
      {/if}
      <!-- Crisp center spine ridge highlight -->
      <line
        x1={CX - 24}
        y1={CY}
        x2={CX + 106}
        y2={CY}
        stroke="#ffffff"
        stroke-width="0.65"
        opacity="0.45"
      />
      <!-- Steel blade clamp collar emerging from hub -->
      <rect
        x={CX + 16}
        y={CY - needleDims.baseHalf - 0.8}
        width="5.5"
        height={(needleDims.baseHalf + 0.8) * 2}
        rx="1"
        fill="#191d23"
        stroke="rgba(255,255,255,0.22)"
        stroke-width="0.55"
      />
      <rect
        x={CX - 21.5}
        y={CY - needleDims.tailHalf - 0.4}
        width="4.5"
        height={(needleDims.tailHalf + 0.4) * 2}
        rx="0.8"
        fill="#191d23"
        stroke="rgba(255,255,255,0.18)"
        stroke-width="0.5"
      />

      <!-- 4-Layer Machined VDO Hub Cap + Chrome Ring + Center Slotted Pivot Bolt (rotates with shaft) -->
      <circle cx={CX} cy={CY} r="19.2" fill="#07090c" />
      <circle cx={CX} cy={CY} r="18.2" fill={`url(#${uid}-screw)`} />
      <circle cx={CX} cy={CY} r="16.4" fill={`url(#${uid}-hub-cap)`} stroke="#0a0c0e" stroke-width="0.8" />
      <!-- Inner machined washer & recessed bolt well -->
      <circle cx={CX} cy={CY} r="8.6" fill={`url(#${uid}-screw)`} stroke="#0e1116" stroke-width="0.7" />
      <circle cx={CX} cy={CY} r="7.0" fill="#101318" />
      <!-- Center brushed-steel slotted pivot bolt -->
      <circle cx={CX} cy={CY} r="5.8" fill={`url(#${uid}-screw)`} stroke="#1d2229" stroke-width="0.6" />
      <line
        x1={CX - 4.1}
        y1={CY - 2.6}
        x2={CX + 4.1}
        y2={CY + 2.6}
        stroke="#1b2028"
        stroke-width="1.65"
        stroke-linecap="round"
      />
      <line
        x1={CX - 3.9}
        y1={CY - 1.8}
        x2={CX + 4.3}
        y2={CY + 3.4}
        stroke="#ffffff"
        stroke-width="0.6"
        opacity="0.55"
        stroke-linecap="round"
      />
    </g>

    <!-- Lower VDO Vintage Emblem, Unit, Gear & 3 Bottom Pilot Jewels -->
    <text
      x={speedo.showGear ? CX - 10 : CX}
      y="239"
      fill={numeralColor}
      font-size="8.5"
      font-weight="800"
      text-anchor="middle"
      letter-spacing="0.14em"
    >
      VDO
    </text>
    {#if speedo.showGear}
      <g>
        <rect
          x={CX + 9.5}
          y="229.5"
          width="17"
          height="15.6"
          rx="3.4"
          fill="#05070a"
          stroke={isRedline ? '#ef4444' : 'rgba(255,255,255,0.18)'}
          stroke-width="0.75"
        />
        <g clip-path={`url(#${uid}-gear-drum-clip)`}>
          <rect x={CX + 11.3} y="231.2" width="13.4" height="12.2" fill={`url(#${uid}-drum-dark)`} />
          <g style="transform: translateY({-gearReelIdx * GEAR_CELL}px); transition: transform 240ms cubic-bezier(0.22, 1, 0.36, 1);">
            {#each GEAR_REEL as g, gIdx}
              <text
                x={CX + 18}
                y={237.5 + gIdx * GEAR_CELL}
                fill={isRedline && gIdx === gearReelIdx ? '#ff4d2e' : '#f4eee4'}
                font-size="9.2"
                font-weight="800"
                text-anchor="middle"
                dominant-baseline="central"
                style="font-family: {numFontFamily};"
              >
                {g}
              </text>
            {/each}
          </g>
          <rect x={CX + 11.3} y="231.2" width="13.4" height="12.2" fill={`url(#${uid}-drum-shade)`} />
        </g>
      </g>
    {/if}
    <text
      x={CX}
      y="251.5"
      fill={numeralColor}
      font-size="9.5"
      font-weight="800"
      text-anchor="middle"
      letter-spacing="0.08em"
    >
      {unitLabel}
    </text>

    <!-- Bottom Left Ruby Jewel (Engine / Oil) -->
    <circle cx="114" cy="267" r="6.2" fill="#17191c" />
    <circle cx="114" cy="267" r="5.2" fill={leftRubyLit ? `url(#${uid}-ruby-on)` : `url(#${uid}-ruby-off)`} />
    <ellipse cx="112.5" cy="265" rx="1.6" ry="1" fill="rgba(255,255,255,0.34)" />

    <!-- Bottom Center Emerald Double-Arrow Turn Signal Jewel -->
    <polygon
      points="140,267 151,259 160,261 160,273 151,275"
      fill={leftIndOn ? `url(#${uid}-emerald-on)` : `url(#${uid}-emerald-off)`}
      stroke="#0b120c"
      stroke-width="1"
    />
    <polygon
      points="180,267 169,259 160,261 160,273 169,275"
      fill={rightIndOn ? `url(#${uid}-emerald-on)` : `url(#${uid}-emerald-off)`}
      stroke="#0b120c"
      stroke-width="1"
    />

    <!-- Bottom Right Ruby Jewel (Handbrake / Low Fuel) -->
    <circle cx="206" cy="267" r="6.2" fill="#17191c" />
    <circle cx="206" cy="267" r="5.2" fill={rightRubyLit ? `url(#${uid}-ruby-on)` : `url(#${uid}-ruby-off)`} />
    <ellipse cx="204.5" cy="265" rx="1.6" ry="1" fill="rgba(255,255,255,0.34)" />
  </svg>

  <!-- Minimal Clean Vintage Strip Underneath (Weather, Telltales, Blinking Clock — zero pills) -->
  {#if !compact}
    <div class="mt-1 flex w-[238px] items-center justify-between px-1">
      <div class="flex items-center gap-1.5">
        <svg viewBox="0 0 24 24" class="h-[14px] w-[14px] shrink-0" fill={weatherVisual.color}>
          <title>{weatherVisual.label}</title>
          <path d={weatherVisual.path} />
        </svg>
        {#if driveKey === 'RACE'}
          <svg viewBox="0 0 24 24" class="h-[12px] w-[12px] shrink-0" fill="#ff4d2e">
            <title>RACE</title>
            <path d={mdiFlagCheckered} />
          </svg>
        {/if}
        <span
          class="text-[9.5px] font-bold tracking-wider"
          style="color: {driveKey === 'EV'
            ? '#38bdf8'
            : driveKey === 'ECO'
              ? '#22c55e'
              : driveKey === 'RACE'
                ? '#ff4d2e'
                : '#d8e0ea'};"
        >
          {vehicle.driveMode || 'NORMAL'}
        </span>
      </div>

      {#if speedo.showLamps}
        <div class="flex items-center gap-1">
          <DashIcon
            name={vehicle.lights === 2 ? 'high-beam' : 'low-beam'}
            size={12}
            active={vehicle.lights > 0}
            title="Headlights"
          />
          {#if hasHarness}
            <DashIcon
              name="racing-harness"
              size={12}
              active={true}
              color={harnessColor}
              class={harnessCrit ? 'animate-pulse-warn' : ''}
              title="Racing Harness"
            />
          {:else}
            <DashIcon name="seatbelt" size={12} active={beltAlert} class={seatbeltAlarm ? 'animate-pulse-warn' : ''} title="Seatbelt" />
          {/if}
          <DashIcon name="park-brake" size={12} active={vehicle.handbrake} title="Parking Brake" />
          <DashIcon
            name="check-engine"
            size={12}
            active={engineWarn}
            tone={engineCrit ? 'red' : 'amber'}
            title="Check Engine"
          />
          <DashIcon name="abs-fault" size={12} active={vehicle.absActive} title="ABS" />
          <DashIcon name="cruise-on" size={12} active={vehicle.cruise} title="Cruise Control" />
          <DashIcon name="door-open" size={12} active={vehicle.doorOpen} class={doorAlarm ? 'animate-pulse-warn' : ''} title="Door Open" />
        </div>
      {/if}

      <span
        class="font-bold tabular-nums leading-none text-[#eef3f8]"
        style="font-family: {clockFontFamily}; font-size: {clockFontSize}px;"
      >
        {clockParts.h}<span class={compact ? '' : 'animate-clock-colon'}>:</span>{clockParts.m}
      </span>
    </div>
  {/if}
</div>
