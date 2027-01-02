<script lang="ts" module>
  let motoPcxUid = 0;

  // Honda PCX 160 RoadSync curved-to-flat tachometer / power ribbon geometry (x: 74..288, y: 55..110)
  const PCX_X0 = 74.0;
  const PCX_SPAN = 214.0;

  function pcxX(t: number): number {
    return PCX_X0 + t * PCX_SPAN;
  }

  function pcxYTop(t: number): number {
    return 55.0 + 45.0 * Math.pow(1 - t, 2.75);
  }

  function pcxRibbonH(t: number): number {
    return 11.6 + 3.0 * t;
  }

  function pcxYBot(t: number): number {
    return pcxYTop(t) + pcxRibbonH(t);
  }

  function buildPcxRibbonPath(tStart: number, tEnd: number, steps = 28): string {
    const a = Math.max(0, Math.min(1, tStart));
    const b = Math.max(a, Math.min(1, tEnd));
    if (b - a < 0.002) return '';
    const topPts: string[] = [];
    const botPts: string[] = [];
    for (let i = 0; i <= steps; i++) {
      const t = a + ((b - a) * i) / steps;
      topPts.push(`${pcxX(t).toFixed(1)},${pcxYTop(t).toFixed(1)}`);
      botPts.unshift(`${pcxX(t).toFixed(1)},${pcxYBot(t).toFixed(1)}`);
    }
    return `M ${topPts[0]} L ${topPts.slice(1).join(' L ')} L ${botPts.join(' L ')} Z`;
  }

  // Redline / high-power highlight strip hugging the bottom underside of the ribbon (t: 0.80..1.0)
  function buildPcxEdgeStrip(tStart: number, tEnd: number, stripH = 4.0, steps = 12): string {
    const topPts: string[] = [];
    const botPts: string[] = [];
    for (let i = 0; i <= steps; i++) {
      const t = tStart + ((tEnd - tStart) * i) / steps;
      const yb = pcxYBot(t);
      topPts.push(`${pcxX(t).toFixed(1)},${(yb - stripH).toFixed(1)}`);
      botPts.unshift(`${pcxX(t).toFixed(1)},${yb.toFixed(1)}`);
    }
    return `M ${topPts[0]} L ${topPts.slice(1).join(' L ')} L ${botPts.join(' L ')} Z`;
  }

  const PCX_TRACK_PATH = buildPcxRibbonPath(0, 1, 32);
  const PCX_REDLINE_STRIP = buildPcxEdgeStrip(0.815, 1.0, 3.9, 12);

  // 22 crisp bottom-edge scale ticks across the PCX ribbon (0..11 x1000 r/min or 0..100% PWR)
  const PCX_TICKS = Array.from({ length: 23 }, (_, i) => {
    const t = i / 22;
    const isMajor = i % 2 === 0;
    const x = pcxX(t);
    const yb = pcxYBot(t);
    const len = isMajor ? 4.4 : 2.6;
    return {
      i,
      t,
      isMajor,
      x1: Number(x.toFixed(1)),
      y1: Number((yb - len).toFixed(1)),
      x2: Number(x.toFixed(1)),
      y2: Number(yb.toFixed(1)),
    };
  });

  // Petrol labels: 0, 2, 4, 6, 8, 10 (aligned cleanly at t = 0, 0.18, 0.36, 0.54, 0.72, 0.90)
  const PCX_PETROL_LABELS = [0, 2, 4, 6, 8, 10].map((val, idx) => {
    const t = idx * 0.18;
    const x = pcxX(t);
    const y = idx === 0 ? pcxYTop(0) - 3.5 : pcxYTop(t) + 7.2;
    return { val: String(val), t, x: Number(x.toFixed(1)), y: Number(y.toFixed(1)) };
  });

  // EV labels: 0, 20, 40, 60, 80, 100 (% PWR)
  const PCX_EV_LABELS = [0, 20, 40, 60, 80, 100].map((val, idx) => {
    const t = idx * 0.18;
    const x = pcxX(t);
    const y = idx === 0 ? pcxYTop(0) - 3.5 : pcxYTop(t) + 7.2;
    return { val: String(val), t, x: Number(x.toFixed(1)), y: Number(y.toFixed(1)) };
  });

  // 6 crisp horizontal fuel / battery segments inside bottom-left vertical card
  const PCX_FUEL_BARS = [0, 1, 2, 3, 4, 5].map((idx) => {
    const fromTop = 5 - idx;
    return {
      idx,
      y: Number((128.4 + fromTop * 4.9).toFixed(1)),
    };
  });
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import { mdiLightningBolt } from '@mdi/js';
  import { DASH_ICONS } from '$lib/components/icons/dashIcons';
  import { DEFAULT_SETTINGS, SPEEDO_CLOCK_SCALE, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import {
    createSpeedoPhysics,
    stepSpeedoPhysics,
    syncSpeedoPhysicsTargets,
  } from '$lib/speedoPhysics';
  import {
    formatRealClock,
    hexValid,
    isLightHex,
    splitClockParts,
    weatherIconSpec,
  } from './speedoUtils';
  import type { ClockMode, CompassState, SpeedoConfig, VehicleState } from '$lib/types';

  interface Props {
    vehicle: VehicleState;
    speedo?: SpeedoConfig;
    clockMode?: ClockMode;
    compass?: CompassState;
    accentColor?: string;
    crashSeq?: number;
    compact?: boolean;
    forceEv?: boolean;
  }

  let {
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    clockMode = 'game',
    compass,
    accentColor = '#0284c7',
    crashSeq = 0,
    compact = false,
    forceEv = false,
  }: Props = $props();

  const uid = `mpcx-${++motoPcxUid}`;
  const isEv = $derived(Boolean(forceEv || vehicle.isElectric || vehicle.type === 'ev'));

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let smoothFuel = $state(68);
  let smoothCoolant = $state(82);
  let isRegen = $state(false);
  let regenFrac = $state(0);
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

  // Authentic continuous CVT / Electric roller physics (true zero at standstill, zero stepped-gear drops!)
  const phys = createSpeedoPhysics('cvt');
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
      const regenNow = isEv && phys.rpmDropRate < -0.06 && smoothSpeed > 2.2;
      isRegen = regenNow;
      regenFrac = regenNow ? clamp(Math.abs(phys.rpmDropRate) * 1.45, 0.25, 1) : 0;

      const kSlow = 1 - Math.exp(-rawDt * 7);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      smoothCoolant += (tCool - smoothCoolant) * kSlow;
      const slowDone = Math.abs(tFuel - smoothFuel) < 0.05 && Math.abs(tCool - smoothCoolant) < 0.05;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
        smoothCoolant = tCool;
        isRegen = false;
        regenFrac = 0;
        tweenRaf = 0;
        return;
      }
      tweenRaf = requestAnimationFrame(step);
    };
    tweenRaf = requestAnimationFrame(step);
  }

  $effect(() => {
    // Pure Honda eSP+ V-Matic CVT (no Yamaha Y-Shift — always passes yShift = 0)
    syncSpeedoPhysicsTargets(
      phys,
      vehicle.speedMs,
      vehicle.rpm,
      vehicle.gear,
      'TOWN',
      compact,
      performance.now(),
      0
    );
    tFuel = vehicle.fuel;
    tCool = vehicle.coolantTemp;
    if (compact) {
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      smoothFuel = tFuel;
      smoothCoolant = tCool;
      return;
    }
    ensureTweenLoop();
  });

  onMount(() => {
    return () => {
      if (tweenRaf) cancelAnimationFrame(tweenRaf);
    };
  });

  const activeUnit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(activeUnit === 'mph');
  const speedDisplay = $derived(Math.max(0, Math.round(smoothSpeed * (isMph ? 2.23694 : 3.6))));
  const speedStr = $derived(String(Math.min(999, speedDisplay)));

  const numFontFamily = $derived(
    (speedo.numFont ?? 'default') === 'default'
      ? "'Inter', 'Barlow Condensed', system-ui, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'default'] ?? "'Inter', system-ui, sans-serif");
  const clockSize = $derived(Number((8.8 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'default'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  // Authentic Honda PCX 160 RoadSync Day/Night TFT Screen Mode (Settings: 'auto' | 'day' | 'night')
  const tftTheme = $derived(speedo.tftTheme ?? 'auto');
  const resolvedTftLight = $derived.by(() => {
    if (tftTheme === 'day') return true;
    if (tftTheme === 'night') return false;
    // 'auto' follows ambient game time (vehicle.isNight) on default/light/brushed/frosted; dark finishes stay dark
    if (
      speedo.finish === 'dark' ||
      speedo.finish === 'glass' ||
      speedo.finish === 'carbon' ||
      speedo.finish === 'neon' ||
      speedo.finish === 'wood'
    ) {
      return false;
    }
    return !vehicle.isNight;
  });

  const finishStyle = $derived.by(() => {
    const shroud =
      speedo.finish === 'dark'
        ? `url(#${uid}-shroud-dark)`
        : speedo.finish === 'glass'
          ? 'rgba(14,18,26,0.88)'
          : speedo.finish === 'carbon'
            ? `url(#${uid}-carbon)`
            : speedo.finish === 'brushed'
              ? `url(#${uid}-brushed)`
              : speedo.finish === 'frosted'
                ? 'rgba(210,222,236,0.88)'
                : speedo.finish === 'wood'
                  ? `url(#${uid}-wood)`
                  : `url(#${uid}-shroud-matte)`;
    const border =
      speedo.finish === 'neon'
        ? customGlow || accentColor || '#38bdf8'
        : speedo.finish === 'glass'
          ? 'rgba(255,255,255,0.22)'
          : speedo.finish === 'brushed'
            ? 'rgba(226,232,240,0.34)'
            : speedo.finish === 'frosted'
              ? 'rgba(255,255,255,0.52)'
              : speedo.finish === 'wood'
                ? 'rgba(214,166,112,0.42)'
                : 'rgba(255,255,255,0.14)';
    if (resolvedTftLight) {
      return { shroud, screen: '#eff3f8', card: '#dae1eb', track: '#d2dae6', border, light: true };
    }
    return { shroud, screen: '#0b111c', card: '#162030', track: '#1d293d', border, light: false };
  });

  const screenFill = $derived(customFace || finishStyle.screen);
  const screenIsLight = $derived(customFace ? isLightHex(customFace) : finishStyle.light);
  const ink = $derived(customNumbers || (screenIsLight ? '#111827' : '#f4f7fb'));
  const mutedInk = $derived(screenIsLight ? '#526071' : '#94a3b8');
  const cardFill = $derived(customFace ? (screenIsLight ? 'rgba(15,23,42,0.08)' : 'rgba(255,255,255,0.09)') : finishStyle.card);
  const trackFill = $derived(customFace ? (screenIsLight ? 'rgba(15,23,42,0.13)' : 'rgba(255,255,255,0.12)') : finishStyle.track);

  // Authentic Honda PCX 160 RoadSync Telemetry (pure eSP+ V-Matic CVT — NO Yamaha Y-Shift / T-S Mode!)
  // Features: ISS (Idling Stop System), HSTC (Honda Selectable Torque Control), Auto Day/Night TFT, Honda RoadSync Nav
  const issStandby = $derived(!isEv && vehicle.engineOn && smoothSpeed < 0.35);
  const issArmed = $derived(!isEv && vehicle.engineOn && (issStandby || smoothRpm < 0.58));
  const isEcoActive = $derived(
    isEv
      ? vehicle.engineOn && (isRegen || smoothRpm < 0.48)
      : issArmed
  );
  const evBoostActive = $derived(isEv && vehicle.engineOn && !isRegen && smoothRpm >= 0.72);
  const hasRoadSyncNav = $derived(Boolean(compass?.waypointActive && (compass?.waypointDistance ?? 0) > 0));
  const roadSyncDistLabel = $derived.by(() => {
    if (!hasRoadSyncNav || !compass) return '';
    const d = Math.round(compass.waypointDistance);
    const u = compass.waypointUnit || (isMph ? 'mi' : 'm');
    return `${d}${u}`;
  });

  // Sweeping PCX curved ribbon active fraction (0.00 -> 1.00, strictly 0 at standstill)
  const activeFrac = $derived(smoothRpm <= 0.004 ? 0 : clamp(smoothRpm, 0, 1));
  const activeRibbonPath = $derived(activeFrac > 0.004 ? buildPcxRibbonPath(0, activeFrac, 24) : '');
  const cursorX = $derived(pcxX(activeFrac));
  const cursorYTop = $derived(pcxYTop(activeFrac));
  const cursorYBot = $derived(pcxYBot(activeFrac));

  const activeFillColor = $derived.by(() => {
    if (customNeedle) return customNeedle;
    if (isEv) {
      if (isRegen) return '#10b981';
      if (evBoostActive) return '#3b82f6';
      return '#06b6d4';
    }
    if (activeFrac >= 0.82) return '#ef4444';
    return screenIsLight ? '#334155' : '#38bdf8';
  });

  const cursorColor = $derived(
    customNeedle || (isEv ? (isRegen ? '#10b981' : '#0284c7') : '#ef4444')
  );

  // Fuel / Battery & Real Honda PCX 160 eSP+ Instant Economy (45-55 km/L cruising, dips under hard throttle)
  const fuelLit = $derived(smoothFuel <= 1 ? 0 : Math.max(1, Math.round(clamp(smoothFuel / 100, 0, 1) * 6)));
  const fuelCrit = $derived(smoothFuel <= 19);

  // Integrated RoadSync vertical 5-segment NOS card (sits cleanly beside bottom-left Fuel card, Day & Night aware)
  const showNos = $derived(!compact && vehicle.hasNitro === true);
  const nosPct = $derived(Math.round(clamp(vehicle.nitro ?? 0, 0, 100)));
  const nosLit = $derived(nosPct <= 0 ? 0 : Math.max(1, Math.round((nosPct / 100) * 5)));
  const nosBoost = $derived(showNos && vehicle.nitroActive === true && nosPct > 0);
  const nosLow = $derived(nosPct > 0 && nosPct <= 20);
  const nosColor = $derived(
    nosBoost ? '#a855f7' : nosLow ? '#ef4444' : screenIsLight ? '#0284c7' : '#38bdf8'
  );

  const needsBlink = $derived(!compact && (vehicle.indicators !== false || fuelCrit || issStandby));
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
  const evBattColor = $derived(
    fuelCrit ? (blinkPhase ? '#ef4444' : 'rgba(239,68,68,0.3)') : smoothFuel <= 34 ? '#f59e0b' : '#10b981'
  );

  const economyKml = $derived.by(() => {
    const base = 52.5;
    const loadDrop = activeFrac * 24.5;
    return clamp(base - loadDrop, 21.0, 58.0);
  });
  const econBarFrac = $derived(
    smoothSpeed <= 0.35 && activeFrac <= 0.01 ? 0 : clamp(economyKml / 80, 0.08, 1)
  );
  const evRangeVal = $derived(Math.round(smoothFuel * 2.8 * (isMph ? 0.621371 : 1)));
  const tripVal = $derived((vehicle.tripKm * (isMph ? 0.621371 : 1)).toFixed(1));
  const odoVal = $derived(Math.round(vehicle.odoKm * (isMph ? 0.621371 : 1)));
  const distUnit = $derived(isMph ? 'mi' : 'km');

  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const tempHot = $derived(smoothCoolant >= 106);
  const hstcActive = $derived(vehicle.engineOn && (vehicle.absActive || (smoothRpm >= 0.84 && smoothSpeed > 8)));
  const weatherSpec = $derived(weatherIconSpec(vehicle.weather, vehicle.isNight));
  const scaleLabels = $derived(isEv ? PCX_EV_LABELS : PCX_PETROL_LABELS);
</script>

<div class="relative inline-flex items-center justify-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <svg
    viewBox="-8 -8 376 226"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[176px] w-[294px] overflow-visible'}
    aria-label={isEv ? 'PCX EV RoadSync TFT Speedometer' : 'Honda PCX 160 RoadSync TFT Speedometer'}
  >
    <defs>
      <!-- Tall 5-Layer Protective Chamfered-Octagon PCX Bezel Housing -->
      <linearGradient id={`${uid}-skirt`} x1="12%" y1="4%" x2="88%" y2="96%">
        <stop offset="0%" stop-color="#353b45" />
        <stop offset="40%" stop-color="#141820" />
        <stop offset="80%" stop-color="#06080c" />
        <stop offset="100%" stop-color="#181d25" />
      </linearGradient>

      <linearGradient id={`${uid}-chamfer`} x1="8%" y1="0%" x2="92%" y2="100%">
        <stop offset="0%" stop-color="#606978" />
        <stop offset="28%" stop-color="#2a303a" />
        <stop offset="72%" stop-color="#0f1218" />
        <stop offset="100%" stop-color="#242933" />
      </linearGradient>

      <linearGradient id={`${uid}-shroud-matte`} x1="14%" y1="6%" x2="86%" y2="94%">
        <stop offset="0%" stop-color="#262b34" />
        <stop offset="46%" stop-color="#151921" />
        <stop offset="82%" stop-color="#0c0f15" />
        <stop offset="100%" stop-color="#1b2029" />
      </linearGradient>

      <linearGradient id={`${uid}-shroud-dark`} x1="14%" y1="6%" x2="86%" y2="94%">
        <stop offset="0%" stop-color="#181c24" />
        <stop offset="50%" stop-color="#0a0d12" />
        <stop offset="100%" stop-color="#141820" />
      </linearGradient>

      <!-- Recessed Inner Gloss-Black Glass Face Well (reversed gradient for physical depth) -->
      <linearGradient id={`${uid}-inner-well`} x1="14%" y1="4%" x2="86%" y2="96%">
        <stop offset="0%" stop-color="#040508" />
        <stop offset="50%" stop-color="#0b0e13" />
        <stop offset="100%" stop-color="#1d222c" />
      </linearGradient>

      <linearGradient id={`${uid}-overhang-top`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#000000" stop-opacity="0.22" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0" />
      </linearGradient>

      <linearGradient id={`${uid}-glass-sheen`} x1="0%" y1="0%" x2="68%" y2="80%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity="0.10" />
        <stop offset="30%" stop-color="#ffffff" stop-opacity="0.02" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>

      <linearGradient id={`${uid}-brushed`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#5a6578" />
        <stop offset="50%" stop-color="#1e293b" />
        <stop offset="100%" stop-color="#475569" />
      </linearGradient>
      <pattern id={`${uid}-carbon`} width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#0f1217" />
        <rect width="3" height="3" fill="#1a1f28" />
        <rect x="3" y="3" width="3" height="3" fill="#1a1f28" />
      </pattern>
      <linearGradient id={`${uid}-wood`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#4e3019" />
        <stop offset="50%" stop-color="#2c190c" />
        <stop offset="100%" stop-color="#5d3a1f" />
      </linearGradient>

      <clipPath id={`${uid}-tft-clip`}>
        <rect x="66" y="32" width="228" height="144" rx="2.2" />
      </clipPath>
    </defs>

    <!-- ==================== 1:1 HONDA PCX 160 ROADSYNC OCTAGONAL-CHAMFERED HOUSING ==================== -->
    <!-- Layer 1: Extruded Tall Protective Cowl Skirt -->
    <path
      d="M 28 7 L 332 7 L 356 31 L 356 181 L 332 205 L 28 205 L 4 181 L 4 31 Z"
      fill="#030406"
      transform="translate(1.5, 3.2)"
    />
    <path
      d="M 28 7 L 332 7 L 356 31 L 356 181 L 332 205 L 28 205 L 4 181 L 4 31 Z"
      fill={`url(#${uid}-skirt)`}
      stroke="#05070a"
      stroke-width="1.1"
      transform="translate(1, 2.2)"
    />

    <!-- Layer 2: Outer Beveled Chamfer Lip -->
    <path
      d="M 28 4 L 332 4 L 356 28 L 356 178 L 332 202 L 28 202 L 4 178 L 4 28 Z"
      fill={`url(#${uid}-chamfer)`}
      stroke={speedo.finish === 'neon' ? finishStyle.border : '#06080c'}
      stroke-width={speedo.finish === 'neon' ? '2.2' : '1.1'}
    />

    <!-- Layer 3: Sculpted Matte PCX Dashboard Shroud -->
    <path
      d="M 31 8.5 L 329 8.5 L 351 30.5 L 351 175.5 L 329 197.5 L 31 197.5 L 9 175.5 L 9 30.5 Z"
      fill={finishStyle.shroud}
    />

    <!-- Layer 4: Recessed Gloss-Black Instrument Glass Bay (1:1 Photo!) -->
    <path
      d="M 35 16 L 325 16 L 343 34 L 343 172 L 325 190 L 35 190 L 17 172 L 17 34 Z"
      fill={`url(#${uid}-inner-well)`}
      stroke="rgba(255,255,255,0.08)"
      stroke-width="0.9"
    />

    <!-- ===== LEFT & RIGHT GLOSS-BLACK MOTORCYCLE TELLTALE COLUMNS (1:1 PCX 160 ROADSYNC!) ===== -->
    {#if speedo.showLamps}
      <!-- LEFT COLUMN (x = 40): Turn Left, HSTC (T), Cruise, Red Temp/Alert Dot -->
      <polygon
        points="31,45 40,38.5 40,42.2 47,42.2 47,47.8 40,47.8 40,51.5"
        fill={leftIndOn ? '#22c55e' : 'rgba(255,255,255,0.14)'}
      />

      <!-- Honda HSTC Encircled (T) Traction Control -->
      <circle
        cx="40"
        cy="78"
        r="7.0"
        fill="none"
        stroke={hstcActive ? '#f59e0b' : 'rgba(255,255,255,0.15)'}
        stroke-width="1.35"
        stroke-dasharray="31 7"
      />
      <text
        x="40"
        y="81.6"
        fill={hstcActive ? '#f59e0b' : 'rgba(255,255,255,0.17)'}
        font-size="9.2"
        font-weight="900"
        text-anchor="middle"
      >
        T
      </text>

      <!-- Cruise Control (motorcycle-only) -->
      <g transform="translate(32.8, 106) scale(0.60)">
        <path d={DASH_ICONS['cruise-on'].path} fill={vehicle.cruise ? '#22c55e' : 'rgba(255,255,255,0.15)'} />
      </g>

      <!-- Bottom-Left Circular Red Alert / Temp Indicator (exact 1:1 photo red dot!) -->
      <circle
        cx="40"
        cy="151"
        r="5.6"
        fill={tempHot || engineWarn ? '#ef4444' : 'rgba(239,68,68,0.18)'}
        stroke={tempHot || engineWarn ? '#fca5a5' : 'rgba(239,68,68,0.28)'}
        stroke-width="0.8"
      />

      <!-- RIGHT COLUMN (x = 320): Turn Right, Check Engine / EV Battery, Idling Stop (A) / EV Ready, (ABS) -->
      <polygon
        points="329,45 320,38.5 320,42.2 313,42.2 313,47.8 320,47.8 320,51.5"
        fill={rightIndOn ? '#22c55e' : 'rgba(255,255,255,0.14)'}
      />

      <g transform="translate(312.6, 70) scale(0.62)">
        <path
          d={isEv ? DASH_ICONS['ev-range-low'].path : DASH_ICONS['check-engine'].path}
          fill={isEv
            ? fuelCrit || engineWarn
              ? '#f59e0b'
              : 'rgba(255,255,255,0.15)'
            : engineWarn
              ? '#f59e0b'
              : 'rgba(255,255,255,0.15)'}
        />
      </g>

      <!-- Honda Idling Stop (A) — glows steady green when armed, pulses gently at 0 km/h stop (or EV Regen Bolt) -->
      <circle
        cx="320"
        cy="113"
        r="7.4"
        fill="none"
        stroke={isEcoActive ? '#22c55e' : 'rgba(255,255,255,0.16)'}
        stroke-width="1.35"
        stroke-dasharray="36 6"
        opacity={issStandby ? (blinkPhase ? 1 : 0.45) : 1}
      />
      {#if isEv}
        <g transform="translate(314.8, 107.8) scale(0.43)">
          <path d={mdiLightningBolt} fill={isEcoActive ? '#22c55e' : 'rgba(255,255,255,0.18)'} />
        </g>
      {:else}
        <text
          x="320"
          y="116.8"
          fill={isEcoActive ? '#22c55e' : 'rgba(255,255,255,0.18)'}
          font-size="9.6"
          font-weight="800"
          text-anchor="middle"
          opacity={issStandby ? (blinkPhase ? 1 : 0.45) : 1}
        >
          A
        </text>
      {/if}

      <g transform="translate(312.4, 143) scale(0.64)">
        <path d={DASH_ICONS['abs-fault'].path} fill={vehicle.absActive ? '#f59e0b' : 'rgba(255,255,255,0.16)'} />
      </g>
    {/if}

    <!-- ==================== 5-INCH HONDA PCX 160 ROADSYNC TFT SCREEN ==================== -->
    <rect x="64" y="30" width="232" height="148" rx="3.2" fill="#05070b" stroke="rgba(255,255,255,0.12)" stroke-width="0.9" />
    <rect x="66" y="32" width="228" height="144" rx="2.2" fill={screenFill} />

    <g clip-path={`url(#${uid}-tft-clip)`}>
      <!-- 1. TOP BAR: Honda RoadSync Waypoint/Status + Blue High-Beam Badge + Weather + Clock Card (1:1 Photo!) -->
      <!-- Left: Live Honda RoadSync GPS Distance Pill (when waypoint active) or subtle RoadSync EV/ISS status -->
      {#if hasRoadSyncNav}
        <rect x="72" y="36.2" width="46" height="11.2" rx="2" fill={cardFill} />
        <polygon points="77,44.2 80.5,38.4 84,44.2 80.5,42.5" fill="#0284c7" />
        <text x="87" y="44.0" fill={ink} font-size="6.0" font-weight="700" text-anchor="start">
          {roadSyncDistLabel}
        </text>
      {/if}

      <!-- Center: Blue High-Beam / Green Low-Beam Square Badge (exact 1:1 photo position!) -->
      <rect
        x="168"
        y="36"
        width="15.5"
        height="11.5"
        rx="2"
        fill={vehicle.lights === 2 ? '#0284c7' : vehicle.lights === 1 ? '#16a34a' : cardFill}
      />
      <g transform="translate(170.4, 36.8) scale(0.42)">
        <path
          d={DASH_ICONS['high-beam'].path}
          fill={vehicle.lights > 0 ? '#ffffff' : mutedInk}
        />
      </g>

      <!-- EV Status Pill (ONLY on Electric EV: REGEN / BOOST / READY; Petrol PCX stays 100% clean like real PCX 160!) -->
      {#if isEv}
        <rect
          x="188"
          y="36.2"
          width="34"
          height="11.2"
          rx="2"
          fill={isRegen ? '#10b981' : evBoostActive ? '#0284c7' : cardFill}
        />
        <text
          x="205"
          y="44.0"
          fill={isRegen || evBoostActive ? '#ffffff' : '#0284c7'}
          font-size="6.0"
          font-weight="800"
          text-anchor="middle"
          letter-spacing="0.04em"
        >
          {isRegen ? 'REGEN' : evBoostActive ? 'BOOST' : 'READY'}
        </text>
      {/if}

      <!-- Micro Weather Icon -->
      <g transform="translate(237.5, 37.2) scale(0.38)">
        <path d={weatherSpec.path} fill={weatherSpec.color} />
      </g>

      <!-- Top-Right Rounded Clock Pill Card ('16:00', 1:1 Photo!) -->
      <rect x="251" y="35.8" width="38.5" height="12.2" rx="2.2" fill={cardFill} />
      <text
        x="270.2"
        y="44.8"
        fill={ink}
        font-size={clockSize}
        font-weight="700"
        text-anchor="middle"
        letter-spacing="0.03em"
        style="font-family: {clockFontFamily};"
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>

      <!-- 2. ICONIC SWEEPING CURVED-TO-FLAT TACHOMETER / POWER RIBBON (1:1 Photo!) -->
      {#if speedo.showRpm}
        <text x="95" y="61.5" fill={mutedInk} font-size="6.0" font-weight="600">
          {isEv ? '% POWER' : 'x1000 r/min'}
        </text>

        <!-- Soft Cool-Grey Full Ribbon Track -->
        <path d={PCX_TRACK_PATH} fill={trackFill} />

        <!-- Active Sweeping Ribbon Fill (strictly 0 at standstill, smooth CVT/EV sweep from 0!) -->
        {#if activeRibbonPath}
          <path d={activeRibbonPath} fill={activeFillColor} opacity={screenIsLight ? '0.86' : '0.92'} />
        {/if}

        <!-- Bottom-Right Redline Strip (Petrol: crimson under 10 | EV: electric indigo-cyan high power) -->
        <path
          d={PCX_REDLINE_STRIP}
          fill={isEv ? '#3b82f6' : '#e5483a'}
          opacity={isEv ? '0.78' : '0.92'}
        />

        <!-- 22 Crisp Bottom-Edge Scale Ticks -->
        {#each PCX_TICKS as tk}
          <line
            x1={tk.x1}
            y1={tk.y1}
            x2={tk.x2}
            y2={tk.y2}
            stroke={tk.t <= activeFrac ? (screenIsLight ? '#ffffff' : '#0b0e14') : ink}
            stroke-width={tk.isMajor ? '1.05' : '0.65'}
            opacity={tk.isMajor ? '0.82' : '0.45'}
          />
        {/each}

        <!-- Scale Numbers: 0, 2, 4, 6, 8, 10 (Petrol) or 0, 20, 40, 60, 80, 100 (EV) -->
        {#each scaleLabels as lbl}
          <text
            x={lbl.x}
            y={lbl.y}
            fill={lbl.t > 0 && lbl.t <= activeFrac ? (screenIsLight ? '#ffffff' : '#0b0e14') : ink}
            font-size={isEv && lbl.val.length >= 3 ? '6.2' : '7.4'}
            font-weight="700"
            text-anchor="middle"
          >
            {lbl.val}
          </text>
        {/each}

        <!-- Crisp Vertical Needle Cursor Bar (rests strictly at 0 when idle — exact 1:1 photo red marker!) -->
        <line
          x1={cursorX.toFixed(1)}
          y1={cursorYTop.toFixed(1)}
          x2={cursorX.toFixed(1)}
          y2={cursorYBot.toFixed(1)}
          stroke={cursorColor}
          stroke-width="2.1"
          stroke-linecap="round"
        />
      {/if}

      <!-- 3. CENTER GIANT MODERN SANS-SERIF SPEED + UNIT + HONDA CAUTION/STATUS TILE (1:1 Photo!) -->
      <!-- Subtle Status Tile left of Speed (authentic Honda PCX tile: lights on HSTC / Cruise / ISS Standby / EV Regen) -->
      {#if isEv ? isRegen || evBoostActive : hstcActive || vehicle.cruise || issStandby}
        <rect
          x="134"
          y="107"
          width="22"
          height="13.5"
          rx="2.6"
          fill={isEv
            ? isRegen
              ? '#d1fae5'
              : '#e0f2fe'
            : issStandby && !hstcActive && !vehicle.cruise
              ? '#dcfce7'
              : '#fde68a'}
          stroke={isEv
            ? isRegen
              ? '#10b981'
              : '#0284c7'
            : issStandby && !hstcActive && !vehicle.cruise
              ? '#16a34a'
              : '#f59e0b'}
          stroke-width="0.7"
        />
        <text
          x="145"
          y="116.2"
          fill={isEv
            ? isRegen
              ? '#047857'
              : '#0369a1'
            : issStandby && !hstcActive && !vehicle.cruise
              ? '#15803d'
              : '#92400e'}
          font-size="6.2"
          font-weight="900"
          text-anchor="middle"
        >
          {isEv
            ? isRegen
              ? 'REG'
              : 'PWR'
            : hstcActive
              ? 'HSTC'
              : vehicle.cruise
                ? 'CRS'
                : 'ISS'}
        </text>
      {/if}

      <text
        x="194"
        y="132"
        fill={ink}
        font-size={speedStr.length >= 3 ? '34' : '44'}
        font-weight="600"
        text-anchor="middle"
        letter-spacing="-0.02em"
        style="font-family: {numFontFamily};"
      >
        {speedDisplay}
      </text>
      <text x="194" y="143.5" fill={mutedInk} font-size="8.0" font-weight="600" text-anchor="middle">
        {isMph ? 'mph' : 'km/h'}
      </text>

      <!-- 4. BOTTOM-LEFT VERTICAL 6-SEGMENT FUEL (Petrol) OR BATTERY (EV) CARD (1:1 Photo!) -->
      {#if speedo.showFuel}
        <rect x="72" y="114.5" width="30" height="57" rx="3" fill={cardFill} />
        <text x="82" y="123.5" fill={isEv ? '#10b981' : ink} font-size="7.4" font-weight="800" text-anchor="middle">
          {isEv ? '+' : 'F'}
        </text>

        <!-- Dark Vertical Bar Capsule Housing 6 Segments -->
        <rect x="77" y="126.2" width="10" height="32.4" rx="1.6" fill={screenIsLight ? '#1f2937' : '#080c13'} />
        {#each PCX_FUEL_BARS as fb}
          <rect
            x="78.6"
            y={fb.y}
            width="6.8"
            height="3.4"
            rx="0.5"
            fill={fb.idx < fuelLit
              ? isEv
                ? evBattColor
                : fuelCrit && fb.idx === 0
                  ? blinkPhase
                    ? '#ef4444'
                    : 'rgba(239,68,68,0.28)'
                  : '#f8fafc'
              : 'rgba(255,255,255,0.12)'}
          />
        {/each}

        <text x="82" y="168.0" fill={fuelCrit ? '#ef4444' : ink} font-size="7.4" font-weight="800" text-anchor="middle">
          {isEv ? '–' : 'E'}
        </text>

        <!-- Fuel Pump Icon (Petrol) or Lightning Bolt (EV) right beside bar -->
        <g transform={isEv ? 'translate(89.5, 138.2) scale(0.42)' : 'translate(89.6, 138.5) scale(0.40)'}>
          <path
            d={isEv ? mdiLightningBolt : DASH_ICONS['fuel-low'].path}
            fill={isEv ? evBattColor : fuelCrit && blinkPhase ? '#ef4444' : ink}
          />
        </g>
      {/if}

      <!-- 4b. INTEGRATED ROADSINC VERTICAL NOS CARD (Day/Night aware, nestled cleanly at x=105..127, y=114.5..153.5) -->
      {#if showNos}
        <g>
          <rect
            x="105"
            y="114.5"
            width="22"
            height="39"
            rx="3"
            fill={cardFill}
            stroke={nosBoost ? '#a855f7' : 'none'}
            stroke-width={nosBoost ? '0.8' : '0'}
          />
          {#if speedo.showNitroLabel}
            <text
              x="116"
              y="121.6"
              fill={nosColor}
              font-size="5.3"
              font-weight="900"
              text-anchor="middle"
              letter-spacing="0.04em"
              class={nosBoost ? 'animate-pulse-warn' : ''}
            >
              {nosBoost ? 'BST' : 'NOS'}
            </text>
          {/if}

          <!-- Vertical Dark Capsule housing 5 RoadSync NOS Segments -->
          <rect x="111.2" y="123.6" width="9.6" height="21.4" rx="1.4" fill={screenIsLight ? '#1f2937' : '#080c13'} />
          {#each [0, 1, 2, 3, 4] as nIdx}
            <rect
              x="112.7"
              y={125.1 + (4 - nIdx) * 3.85}
              width="6.6"
              height="2.7"
              rx="0.45"
              fill={nIdx < nosLit ? nosColor : 'rgba(255,255,255,0.12)'}
              class={nIdx < nosLit && nosBoost ? 'animate-pulse-warn' : ''}
            />
          {/each}

          {#if speedo.showNitroLabel}
            <text
              x="116"
              y="151.4"
              fill={nosLow ? '#ef4444' : ink}
              font-size="5.6"
              font-weight="800"
              text-anchor="middle"
              class="tabular-nums"
            >
              {nosPct}%
            </text>
          {/if}
        </g>
      {/if}

      <!-- 5. BOTTOM-CENTER 'TOTAL' ODOMETER PILL CARD (1:1 Photo!) -->
      {#if speedo.odometer}
        <rect x="122" y="156.5" width="102" height="15" rx="2.5" fill={cardFill} />
        <text x="126.5" y="166.5" fill={mutedInk} font-size="6.0" font-weight="700" letter-spacing="0.03em">
          TOTAL
        </text>
        <text
          x="194"
          y="167.2"
          fill={ink}
          font-size="11.2"
          font-weight="700"
          text-anchor="end"
          style="font-family: {clockFontFamily};"
        >
          {odoVal}
        </text>
        <text x="197" y="166.8" fill={mutedInk} font-size="6.2" font-weight="700">
          {distUnit}
        </text>
      {/if}

      <!-- 6. BOTTOM-RIGHT DUAL-PANE CARD: TRIP A + INSTANT KM/L BAR (Petrol) | RANGE + POWER/REGEN BAR (EV) -->
      <rect x="230" y="96" width="60" height="75.5" rx="3.5" fill={cardFill} />
      <!-- Iconic Honda RoadSync Left Mini Scrollbar Indicator Pill -->
      <rect x="231.8" y="118.5" width="2.2" height="7.5" rx="1.1" fill={mutedInk} opacity="0.7" />

      {#if isEv}
        <!-- EV Top Pane: Battery Range + % -->
        <text x="237" y="105.5" fill={mutedInk} font-size="5.8" font-weight="700" letter-spacing="0.04em">
          RANGE
        </text>
        <text
          x="286"
          y="120.0"
          fill={ink}
          font-size="12.6"
          font-weight="700"
          text-anchor="end"
          style="font-family: {clockFontFamily};"
        >
          {evRangeVal}
        </text>
        <text x="286" y="128.5" fill={mutedInk} font-size="5.8" font-weight="700" text-anchor="end">
          {Math.round(clamp(smoothFuel, 0, 100))}% · {distUnit}
        </text>

        <line x1="237" y1="133" x2="286" y2="133" stroke={ink} stroke-width="0.7" opacity="0.35" />

        <!-- EV Bottom Pane: Bi-Directional CHG (Regen) <-> PWR Bar -->
        <rect x="238" y="140.5" width="47" height="8.5" rx="1.2" fill={screenIsLight ? 'rgba(15,23,42,0.10)' : 'rgba(255,255,255,0.08)'} />
        {#if isRegen}
          <rect
            x={(261.5 - regenFrac * 22.5).toFixed(1)}
            y="141.3"
            width={(regenFrac * 22.5).toFixed(1)}
            height="6.9"
            rx="0.8"
            fill="#10b981"
          />
        {:else if activeFrac > 0.01}
          <rect
            x="261.5"
            y="141.3"
            width={(activeFrac * 22.5).toFixed(1)}
            height="6.9"
            rx="0.8"
            fill={evBoostActive ? '#3b82f6' : '#06b6d4'}
          />
        {/if}
        <line x1="261.5" y1="139.5" x2="261.5" y2="150.5" stroke={ink} stroke-width="1.0" />
        <text x="238" y="158.2" fill="#10b981" font-size="5.2" font-weight="800" text-anchor="start">CHG</text>
        <text x="261.5" y="158.2" fill={mutedInk} font-size="5.4" font-weight="700" text-anchor="middle">0</text>
        <text x="285" y="158.2" fill="#0284c7" font-size="5.2" font-weight="800" text-anchor="end">PWR</text>
        <text x="285" y="166.5" fill={mutedInk} font-size="5.6" font-weight="700" text-anchor="end">
          {isRegen ? 'REGEN' : 'E-DRV'}
        </text>
      {:else}
        <!-- Petrol CVT Top Pane: TRIP A + Live km/mi (1:1 Photo!) -->
        <text x="237" y="105.5" fill={mutedInk} font-size="5.8" font-weight="700" letter-spacing="0.04em">
          TRIP A
        </text>
        <text
          x="286"
          y="120.0"
          fill={ink}
          font-size="12.6"
          font-weight="700"
          text-anchor="end"
          style="font-family: {clockFontFamily};"
        >
          {tripVal}
        </text>
        <text x="286" y="128.5" fill={mutedInk} font-size="6.0" font-weight="700" text-anchor="end">
          {distUnit}
        </text>

        <line x1="237" y1="133" x2="286" y2="133" stroke={ink} stroke-width="0.7" opacity="0.4" />

        <!-- Petrol CVT Bottom Pane: Instant Economy Bar 0 — 40 — 80 km/L (1:1 Photo!) -->
        <rect x="238.5" y="140.5" width="46.5" height="8.5" rx="1.2" fill={screenIsLight ? 'rgba(15,23,42,0.10)' : 'rgba(255,255,255,0.08)'} />
        {#if econBarFrac > 0.01}
          <rect
            x="239.2"
            y="141.3"
            width={(econBarFrac * 45.0).toFixed(1)}
            height="6.9"
            rx="0.8"
            fill={economyKml >= 36 ? '#16a34a' : '#f59e0b'}
          />
        {/if}
        <line x1="238.5" y1="139.5" x2="238.5" y2="150.5" stroke={ink} stroke-width="1.05" />
        <line x1="285.0" y1="139.5" x2="285.0" y2="150.5" stroke={ink} stroke-width="1.05" />
        <text x="238.5" y="158.2" fill={ink} font-size="5.8" font-weight="700" text-anchor="middle">0</text>
        <text x="261.8" y="158.2" fill={ink} font-size="5.8" font-weight="700" text-anchor="middle">40</text>
        <text x="285.0" y="158.2" fill={ink} font-size="5.8" font-weight="700" text-anchor="middle">80</text>
        <text x="285.5" y="166.5" fill={mutedInk} font-size="5.8" font-weight="700" text-anchor="end">
          {isMph ? 'mpg' : 'km/L'}
        </text>
      {/if}

      <!-- Recessed Top Overhang Depth Shade & Subtle Glass Sheen -->
      <rect x="66" y="32" width="228" height="5.5" fill={`url(#${uid}-overhang-top)`} pointer-events="none" />
      <path d="M 66 32 L 294 32 L 294 74 Q 180 90 66 106 Z" fill={`url(#${uid}-glass-sheen)`} pointer-events="none" />
    </g>
  </svg>
</div>
