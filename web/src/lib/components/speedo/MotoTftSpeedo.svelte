<script lang="ts" module>
  let motoTftUid = 0;

  interface TftRampSeg {
    idx: number;
    poly: string;
    isRedline: boolean;
  }

  function evalRampSpine(t: number): { x: number; y: number } {
    // 3-piece signature KTM/Superbike ascending ramp with knees at EXACT integer segment boundaries:
    // 0.00..0.40 (segs 0..7):  flat bottom-left (x: 20 -> 148, y: 129)
    // 0.40..0.70 (segs 8..13): diagonal climb   (x: 148 -> 232, y: 129 -> 68)
    // 0.70..1.00 (segs 14..19): flat upper-right plateau (x: 232 -> 346, y: 68)
    if (t <= 0.4) {
      const f = t / 0.4;
      return { x: 20 + f * 128, y: 129 };
    }
    if (t <= 0.7) {
      const f = (t - 0.4) / 0.3;
      return { x: 148 + f * 84, y: 129 - f * 61 };
    }
    const f = (t - 0.7) / 0.3;
    return { x: 232 + f * 114, y: 68 };
  }

  function buildTftRampSegments(): {
    segments: TftRampSeg[];
    majorTicks: { label: string; x: number; y: number; red: boolean; big?: boolean }[];
    dividerLines: { x1: number; y1: number; x2: number; y2: number }[];
    outlinePath: string;
    redCapPath: string;
    redWedgePoly: string;
    fuelTrackPath: string;
    fuelSegs: string[];
  } {
    const COUNT = 20; // 0.5k per segment across 0..10k; knees land cleanly on idx=8 (4k) & idx=14 (7k)
    const HALF_H = 12.5;
    const SLANT_TOP = -7;
    const SLANT_BOT = 5;
    const segments: TftRampSeg[] = [];

    for (let i = 0; i < COUNT; i++) {
      const t0 = i / COUNT;
      const t1 = (i + 1) / COUNT;
      const p0 = evalRampSpine(t0);
      const p1 = evalRampSpine(t1);
      const x0t = p0.x + (i === 0 ? 0 : SLANT_TOP);
      const x1t = p1.x + (i === COUNT - 1 ? 0 : SLANT_TOP);
      const x0b = p0.x + (i === 0 ? 0 : SLANT_BOT);
      const x1b = p1.x + (i === COUNT - 1 ? 0 : SLANT_BOT);

      segments.push({
        idx: i,
        poly: `${x0t.toFixed(1)},${(p0.y - HALF_H).toFixed(1)} ${x1t.toFixed(1)},${(p1.y - HALF_H).toFixed(1)} ${x1b.toFixed(1)},${(p1.y + HALF_H).toFixed(1)} ${x0b.toFixed(1)},${(p0.y + HALF_H).toFixed(1)}`,
        isRedline: i >= 16,
      });
    }

    // Major divider slits at 1k..9k
    const dividerLines: { x1: number; y1: number; x2: number; y2: number }[] = [];
    for (let k = 1; k <= 9; k++) {
      const p = evalRampSpine(k / 10);
      dividerLines.push({
        x1: Number((p.x + SLANT_TOP).toFixed(1)),
        y1: Number((p.y - HALF_H - 0.5).toFixed(1)),
        x2: Number((p.x + SLANT_BOT).toFixed(1)),
        y2: Number((p.y + HALF_H + 0.5).toFixed(1)),
      });
    }

    const majorTicks: { label: string; x: number; y: number; red: boolean; big?: boolean }[] = [
      { label: '0', x: 24, y: 152, red: false },
      { label: '1', x: 52, y: 152, red: false },
      { label: '2', x: 84, y: 152, red: false },
      { label: '3', x: 116, y: 152, red: false },
      { label: '4', x: 148, y: 152, red: false },
      { label: '5', x: 185, y: 135, red: false, big: true },
      { label: '6', x: 209, y: 116, red: false },
      { label: '7', x: 229, y: 98, red: false },
      { label: '8', x: 263, y: 46, red: true },
      { label: '9', x: 299, y: 46, red: true },
      { label: '10', x: 334, y: 46, red: true },
    ];

    // Exact ramp frame outline matching knees at x=141 (top 4k), x=225 (top 7k), x=237 (bot 7k), x=153 (bot 4k)
    const outlinePath =
      'M 20 116.5 L 141 116.5 L 225 55.5 L 346 55.5 L 346 80.5 L 237 80.5 L 153 141.5 L 20 141.5 Z';
    // Flush upper redline rail aligned dead-on with the 7k top knee (225, 55.5) -> (346, 55.5)
    const redCapPath = 'M 225 54.8 L 346 54.8';
    const redWedgePoly = '328,55.5 346,55.5 346,80.5 339,80.5';

    // 6 diagonal fuel bars STRICTLY PARALLEL to the 4k->7k ramp top slope (141, 116.5) -> (225, 55.5)
    // Unit tangent along ramp slope: dx=84, dy=-61, len=103.81 -> (tx=0.8092, ty=-0.5876), normal up-left (nx=-0.5876, ny=-0.8092)
    const SX = 141;
    const SY = 116.5;
    const TX = 84 / Math.hypot(84, -61);
    const TY = -61 / Math.hypot(84, -61);
    const NX = -TY; // -(-0.5876)? Wait: normal pointing UP-LEFT from (+0.809, -0.588) is (ty, -tx) = (-0.588, -0.809)!
    const UP_X = TY;
    const UP_Y = -TX;
    void NX;

    const FUEL_GAP = 3.2; // clean parallel clearance off the ramp bevel
    const FUEL_THICK = 3.9;
    const DIST_START = 3.5;
    const DIST_END = 93.5;
    const F_COUNT = 6;
    const fuelSegs: string[] = [];

    for (let s = 0; s < F_COUNT; s++) {
      const d0 = DIST_START + (s / F_COUNT) * (DIST_END - DIST_START);
      const d1 = DIST_START + ((s + 0.8) / F_COUNT) * (DIST_END - DIST_START);
      const bx0 = SX + TX * d0 + UP_X * FUEL_GAP;
      const by0 = SY + TY * d0 + UP_Y * FUEL_GAP;
      const bx1 = SX + TX * d1 + UP_X * FUEL_GAP;
      const by1 = SY + TY * d1 + UP_Y * FUEL_GAP;
      const tx0 = bx0 + UP_X * FUEL_THICK;
      const ty0 = by0 + UP_Y * FUEL_THICK;
      const tx1 = bx1 + UP_X * FUEL_THICK;
      const ty1 = by1 + UP_Y * FUEL_THICK;
      fuelSegs.push(
        `${bx0.toFixed(1)},${by0.toFixed(1)} ${bx1.toFixed(1)},${by1.toFixed(1)} ${tx1.toFixed(1)},${ty1.toFixed(1)} ${tx0.toFixed(1)},${ty0.toFixed(1)}`
      );
    }

    // Sleek dark continuous cradle connecting TRIP ribbon -> Fuel Pump housing -> parallel diagonal fuel track (zero notch!)
    const trEndX = SX + TX * (DIST_END + 2) + UP_X * (FUEL_GAP - 1.2);
    const trEndY = SY + TY * (DIST_END + 2) + UP_Y * (FUEL_GAP - 1.2);
    const trTopX = SX + TX * (DIST_END + 2) + UP_X * (FUEL_GAP + FUEL_THICK + 1.5);
    const trTopY = SY + TY * (DIST_END + 2) + UP_Y * (FUEL_GAP + FUEL_THICK + 1.5);
    const trBaseTopX = SX + UP_X * (FUEL_GAP + FUEL_THICK + 1.5);
    const trBaseTopY = SY + UP_Y * (FUEL_GAP + FUEL_THICK + 1.5);
    // Exact intersection of horizontal cradle top (y=101.2) with the upper parallel diagonal slope
    const dMiter = (101.2 - trBaseTopY) / TY;
    const miterX = trBaseTopX + TX * dMiter;
    const fuelTrackPath = `M 111.5 114.5 L 119.5 101.2 L ${miterX.toFixed(1)} 101.2 L ${trTopX.toFixed(1)} ${trTopY.toFixed(1)} L ${trEndX.toFixed(1)} ${trEndY.toFixed(1)} L 140 114.5 Z`;

    return {
      segments,
      majorTicks,
      dividerLines,
      outlinePath,
      redCapPath,
      redWedgePoly,
      fuelTrackPath,
      fuelSegs,
    };
  }

  const TFT_GEO = buildTftRampSegments();
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import { DASH_ICONS, DASH_TONE_HEX } from '$lib/components/icons/dashIcons';
  import { DEFAULT_SETTINGS, SPEEDO_CLOCK_SCALE, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import {
    createSpeedoPhysics,
    resolveDriveMode,
    stepSpeedoPhysics,
    syncSpeedoPhysicsTargets,
  } from '$lib/speedoPhysics';
  import {
    driveModeBadge,
    formatRealClock,
    hexValid,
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
    accentColor = '#f59e0b',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `mtft-${++motoTftUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let smoothFuel = $state(68);
  let smoothCoolant = $state(82);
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

      const kSlow = 1 - Math.exp(-rawDt * 7);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      smoothCoolant += (tCool - smoothCoolant) * kSlow;
      const slowDone = Math.abs(tFuel - smoothFuel) < 0.05 && Math.abs(tCool - smoothCoolant) < 0.05;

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
    syncSpeedoPhysicsTargets(
      phys,
      vehicle.speedMs,
      vehicle.rpm,
      vehicle.gear,
      resolveDriveMode(vehicle.driveMode, vehicle.isElectric),
      compact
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
  const numFontFamily = $derived(
    speedo.numFont === 'default'
      ? "'Pulse ChakraPetch', 'Pulse Oxanium', Inter, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'wide'] ?? SPEEDO_FONT_CSS.wide);
  const clockSize = $derived(Number((10.5 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'wide'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customBar = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  const finishStyle = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return { bezel: `url(#${uid}-bezel-dark)`, screen: '#010203', border: 'rgba(255,255,255,0.12)', light: false };
      case 'glass':
        return { bezel: 'rgba(15,18,24,0.82)', screen: 'rgba(2,4,8,0.82)', border: 'rgba(255,255,255,0.24)', light: false };
      case 'light':
        return { bezel: '#cbd5e1', screen: '#eef2f7', border: 'rgba(15,23,42,0.22)', light: true };
      case 'carbon':
        return { bezel: `url(#${uid}-carbon)`, screen: '#020305', border: 'rgba(255,255,255,0.16)', light: false };
      case 'brushed':
        return { bezel: `url(#${uid}-brushed)`, screen: '#020305', border: 'rgba(226,232,240,0.34)', light: false };
      case 'frosted':
        return { bezel: 'rgba(214,224,238,0.84)', screen: 'rgba(236,242,249,0.9)', border: 'rgba(255,255,255,0.52)', light: true };
      case 'neon':
        return { bezel: `url(#${uid}-bezel-oled)`, screen: '#010204', border: customGlow || accentColor || '#ff8a00', light: false };
      case 'wood':
        return { bezel: `url(#${uid}-wood)`, screen: '#080503', border: 'rgba(214,166,112,0.42)', light: false };
      default:
        // True OLED deep-black screen framed by a raised matte anodized motorcycle TFT bezel
        return { bezel: `url(#${uid}-bezel-oled)`, screen: '#020304', border: 'rgba(255,255,255,0.14)', light: false };
    }
  });

  const tftTheme = $derived(speedo.tftTheme ?? 'auto');
  const effectiveLight = $derived(
    tftTheme === 'day' ? true : tftTheme === 'night' ? false : finishStyle.light
  );
  const screenFill = $derived(
    customFace || (tftTheme === 'day' ? '#eef2f7' : tftTheme === 'night' ? '#020304' : finishStyle.screen)
  );
  const screenIsLight = $derived(customFace ? isLightHex(customFace) : effectiveLight);
  const primaryInk = $derived(customNumbers || (screenIsLight ? '#0f172a' : '#ffffff'));
  const mutedInk = $derived(screenIsLight ? '#475569' : '#94a3b8');
  const rampAccent = $derived(customBar || '#ffaa00');
  const lineAccent = $derived(customGlow || '#f59e0b');

  const litRampSegs = $derived(smoothRpm <= 0.004 ? 0 : Math.round(clamp(smoothRpm, 0, 1) * TFT_GEO.segments.length));
  const isRedline = $derived(smoothRpm >= 0.8);
  const shiftFlash = $derived(speedo.shiftLight && smoothRpm >= 0.88 && blinkPhase);

  const fuelLit = $derived(smoothFuel <= 2 ? 0 : Math.max(1, Math.round(clamp(smoothFuel / 100, 0, 1) * 6)));
  const fuelCrit = $derived(smoothFuel <= 19);
  const fuelRange = $derived(Math.round(smoothFuel * 4.4 * (isMph ? 0.621371 : 1)));

  // Integrated Superbike OLED TFT NOS Module (between ramp slope & framed Gear box)
  const showNos = $derived(!compact && vehicle.hasNitro === true);
  const nosPct = $derived(Math.round(clamp(vehicle.nitro ?? 0, 0, 100)));
  const nosLit = $derived(nosPct <= 0 ? 0 : Math.max(1, Math.round((nosPct / 100) * 8)));
  const nosBoost = $derived(showNos && vehicle.nitroActive === true && nosPct > 0);
  const nosLow = $derived(nosPct > 0 && nosPct <= 20);
  const nosColor = $derived(nosBoost ? '#c084fc' : nosLow ? '#ef4444' : '#38bdf8');

  const needsBlink = $derived(
    !compact && (vehicle.indicators !== false || fuelCrit || (speedo.shiftLight && smoothRpm >= 0.88))
  );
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

  const tempFrac = $derived(clamp((smoothCoolant - 45) / 80, 0, 1));
  const tempLit = $derived(Math.max(1, Math.round(tempFrac * 6)));
  const tempHot = $derived(smoothCoolant >= 106);

  const gearLabel = $derived((vehicle.gear || 'N').toUpperCase().slice(0, 1));
  const isNeutral = $derived(gearLabel === 'N');
  const odoStr = $derived(String(Math.round(vehicle.odoKm * (isMph ? 0.621371 : 1))).padStart(6, '0'));
  const tripStr = $derived((vehicle.tripKm * (isMph ? 0.621371 : 1)).toFixed(1));
  const distUnit = $derived(isMph ? 'mi' : 'km');

  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const weatherSpec = $derived(weatherIconSpec(vehicle.weather, vehicle.isNight));
  const modeSpec = $derived(driveModeBadge(resolveDriveMode(vehicle.driveMode, vehicle.isElectric)));
  const tireTemp = $derived(Math.round(clamp(vehicle.ambientTemp + smoothSpeed * 0.25, 18, 65)));
</script>

<div class="relative inline-flex items-center justify-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <svg
    viewBox="-10 -8 390 212"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[170px] w-[314px] overflow-visible'}
    aria-label="Superbike OLED TFT Motorcycle Speedometer"
  >
    <defs>
      <!-- Raised 3D TFT Barrel Skirt (physical frame depth & height) -->
      <linearGradient id={`${uid}-tft-skirt`} x1="12%" y1="4%" x2="88%" y2="96%">
        <stop offset="0%" stop-color="#3a404b" />
        <stop offset="35%" stop-color="#191d24" />
        <stop offset="75%" stop-color="#090b0f" />
        <stop offset="100%" stop-color="#1a1f27" />
      </linearGradient>

      <!-- Outer Chamfer Bevel catching crisp top-left ambient light -->
      <linearGradient id={`${uid}-tft-chamfer`} x1="10%" y1="0%" x2="90%" y2="100%">
        <stop offset="0%" stop-color="#606877" />
        <stop offset="28%" stop-color="#2b303a" />
        <stop offset="70%" stop-color="#111419" />
        <stop offset="100%" stop-color="#252b34" />
      </linearGradient>

      <!-- Raised Protective Matte Anodized TFT Top Bezel -->
      <linearGradient id={`${uid}-bezel-oled`} x1="12%" y1="6%" x2="88%" y2="94%">
        <stop offset="0%" stop-color="#333944" />
        <stop offset="38%" stop-color="#1c2028" />
        <stop offset="74%" stop-color="#12151b" />
        <stop offset="100%" stop-color="#222730" />
      </linearGradient>

      <linearGradient id={`${uid}-bezel-dark`} x1="12%" y1="6%" x2="88%" y2="94%">
        <stop offset="0%" stop-color="#1f232b" />
        <stop offset="50%" stop-color="#0e1116" />
        <stop offset="100%" stop-color="#181c23" />
      </linearGradient>

      <!-- REVERSED Lighting Recessed Inner Bezel Well (gives sunken OLED glass real height/depth!) -->
      <linearGradient id={`${uid}-tft-well`} x1="10%" y1="4%" x2="90%" y2="96%">
        <stop offset="0%" stop-color="#020304" />
        <stop offset="42%" stop-color="#0a0d12" />
        <stop offset="78%" stop-color="#262d38" />
        <stop offset="100%" stop-color="#485262" />
      </linearGradient>

      <!-- Side Knurled Mounting Lugs (subtle authentic Photo 2 motorcycle TFT hardware) -->
      <linearGradient id={`${uid}-lug`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#3b424d" />
        <stop offset="50%" stop-color="#181c23" />
        <stop offset="100%" stop-color="#0c0e13" />
      </linearGradient>

      <linearGradient id={`${uid}-divider`} x1="0%" y1="0%" x2="100%" y2="0%">
        <stop offset="0%" stop-color={lineAccent} stop-opacity="0" />
        <stop offset="20%" stop-color={lineAccent} stop-opacity="1" />
        <stop offset="80%" stop-color={lineAccent} stop-opacity="1" />
        <stop offset="100%" stop-color={lineAccent} stop-opacity="0" />
      </linearGradient>

      <linearGradient id={`${uid}-ramp-fill`} x1="0%" y1="100%" x2="100%" y2="0%">
        <stop offset="0%" stop-color={rampAccent} />
        <stop offset="68%" stop-color="#ff7b00" />
        <stop offset="100%" stop-color="#ef4444" />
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

      <!-- Subtle OLED Anti-Reflective Glass Sheen -->
      <linearGradient id={`${uid}-oled-sheen`} x1="0%" y1="0%" x2="72%" y2="85%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity="0.065" />
        <stop offset="32%" stop-color="#ffffff" stop-opacity="0.015" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>

      <!-- Exact Ramp Channel Clip Path so all 20 segments & glow sit 100% flush with zero corner gap -->
      <clipPath id={`${uid}-ramp-clip`}>
        <path d={TFT_GEO.outlinePath} />
      </clipPath>
    </defs>

    <!-- ==================== RAISED 3D PROTECTIVE MOTORCYCLE TFT HOUSING & SUNKEN OLED SCREEN ==================== -->
    <!-- Subtle Knurled Side Mounting Knobs (left & right, Photo 2 rugged moto TFT feel) -->
    <rect x="-7" y="70" width="9" height="54" rx="3" fill={`url(#${uid}-lug)`} stroke="#07090c" stroke-width="0.9" />
    <rect x="368" y="70" width="9" height="54" rx="3" fill={`url(#${uid}-lug)`} stroke="#07090c" stroke-width="0.9" />
    {#each [78, 86, 94, 102, 110, 118] as ky}
      <line x1="-5.5" y1={ky} x2="-0.5" y2={ky} stroke="#06080b" stroke-width="1.2" opacity="0.7" />
      <line x1="370.5" y1={ky} x2="375.5" y2={ky} stroke="#06080b" stroke-width="1.2" opacity="0.7" />
    {/each}

    <!-- Layer 1: Extruded Tall Outer Protective TFT Chassis Skirt (offset down-right for real physical height) -->
    <rect x="0.5" y="2.5" width="371.5" height="195.5" rx="16" fill="#050608" />
    <rect x="0" y="1.5" width="371" height="194.5" rx="15.5" fill={`url(#${uid}-tft-skirt)`} stroke="#06080b" stroke-width="1.1" />

    <!-- Layer 2: Outer Chamfered Top-Left Highlight Lip -->
    <rect
      x="-0.5"
      y="-1"
      width="371"
      height="194"
      rx="15"
      fill={`url(#${uid}-tft-chamfer)`}
      stroke={speedo.finish === 'neon' ? finishStyle.border : '#06080c'}
      stroke-width={speedo.finish === 'neon' ? '2.2' : '1.1'}
    />

    <!-- Layer 3: Raised Matte Protective Top Bezel Frame -->
    <rect x="1.8" y="1.2" width="366.4" height="189.6" rx="13.2" fill={finishStyle.bezel} />

    <!-- Layer 4: Recessed Sloped Inner Bezel Well (reversed lighting -> sunken OLED glass depth!) -->
    <rect x="7.2" y="6.8" width="355.6" height="178.4" rx="10" fill={`url(#${uid}-tft-well)`} stroke="#030406" stroke-width="0.9" />

    <!-- Layer 5: True Pitch-Black Sunken OLED Glass Display Panel -->
    <rect
      x="10.2"
      y="9.8"
      width="349.6"
      height="172.4"
      rx="7.5"
      fill={screenFill}
      stroke={screenIsLight ? 'rgba(15,23,42,0.14)' : 'rgba(255,255,255,0.045)'}
      stroke-width="0.8"
    />

    <!-- Top Bar: Live Clock + Weather + Drive Mode | ODO -->
    <text
      x="23"
      y="23"
      fill={primaryInk}
      font-size={clockSize}
      font-weight="700"
      style="font-family: {clockFontFamily};"
    >
      {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
    </text>
    <g transform="translate(69, 13.5) scale(0.45)">
      <path d={weatherSpec.path} fill={weatherSpec.color} />
    </g>
    <g transform="translate(88, 13.5)">
      <g transform="scale(0.44)">
        <path d={modeSpec.path} fill={modeSpec.color} />
      </g>
      <text x="12.5" y="9" fill={modeSpec.color} font-size="8" font-weight="800" letter-spacing="0.08em">
        {modeSpec.label}
      </text>
    </g>

    {#if speedo.odometer}
      <text x="266" y="23" fill={mutedInk} font-size="8.2" font-weight="700" letter-spacing="0.06em" text-anchor="end">ODO</text>
      <text
        x="347"
        y="23"
        fill={primaryInk}
        font-size="10.2"
        font-weight="700"
        text-anchor="end"
        style="font-family: {clockFontFamily};"
      >
        {odoStr} <tspan fill={mutedInk} font-size="8">{distUnit}</tspan>
      </text>
    {/if}

    <!-- Top & Bottom Crisp Luminous Amber OLED Hairline Dividers -->
    <rect x="18" y="29" width="334" height="1.4" fill={`url(#${uid}-divider)`} />
    <rect x="18" y="162" width="334" height="1.4" fill={`url(#${uid}-divider)`} />

    <!-- Giant Upper-Left Speed Readout -->
    <text
      x="100"
      y="84"
      fill={shiftFlash ? '#ff3b30' : primaryInk}
      font-size="49"
      font-weight="700"
      text-anchor="middle"
      letter-spacing="0.01em"
      style="font-family: {numFontFamily};"
    >
      {speedDisplay}
    </text>
    <text x="166" y="54" fill={mutedInk} font-size="9.5" font-weight="700" font-style="italic">
      {isMph ? 'mph' : 'km/h'}
    </text>

    <!-- TRIP / Fuel Info Banner above Flat Base -->
    {#if speedo.odometer || speedo.showFuel}
      <text x="22" y="99" fill={mutedInk} font-size="7.4" font-weight="700">
        {speedo.fuelDisplay === 'range' ? 'RNG' : 'FUEL'}
      </text>
      <text x="108" y="99" fill={primaryInk} font-size="7.8" font-weight="700" text-anchor="end">
        {speedo.fuelDisplay === 'range' ? `${fuelRange} ${distUnit}` : `${Math.round(smoothFuel)}%`}
      </text>

      <!-- Signature Orange TRIP Banner Ribbon cleanly mitered into the Fuel Pump Cradle -->
      <polygon points="20,101.6 117.5,101.6 109.5,114.2 20,114.2" fill={rampAccent} />
      <text x="24" y="110.6" fill="#090b0f" font-size="7.6" font-weight="800">TRIP</text>
      <text x="105" y="110.6" fill="#090b0f" font-size="7.8" font-weight="800" text-anchor="end">
        {tripStr} {distUnit}
      </text>
    {/if}

    <!-- Integrated Fuel Pump Cradle & 6 Strictly-Parallel Diagonal Fuel Bars hugging the 4k->7k Slope (1:1 Photo 2!) -->
    {#if speedo.showFuel}
      <path
        d={TFT_GEO.fuelTrackPath}
        fill={screenIsLight ? 'rgba(15,23,42,0.08)' : '#151920'}
        stroke={screenIsLight ? 'rgba(15,23,42,0.22)' : 'rgba(255,255,255,0.2)'}
        stroke-width="0.75"
        stroke-linejoin="round"
      />
      <g transform="translate(124, 102.6) scale(0.45)">
        <path d={DASH_ICONS['fuel-low'].path} fill={fuelCrit && blinkPhase ? '#ef4444' : primaryInk} />
      </g>
      {#each TFT_GEO.fuelSegs as poly, idx}
        <polygon
          points={poly}
          fill={idx < fuelLit ? (fuelCrit ? '#ef4444' : primaryInk) : screenIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'}
        />
      {/each}
    {/if}

    <!-- Signature Ascending Ramp Tachometer (0..10 x1000 rpm — exact knee alignment & clipped flush!) -->
    {#if speedo.showRpm}
      <!-- Dark Ramp Channel Backing -->
      <path
        d={TFT_GEO.outlinePath}
        fill={screenIsLight ? 'rgba(15,23,42,0.09)' : '#14181f'}
        stroke={screenIsLight ? 'rgba(15,23,42,0.22)' : 'rgba(255,255,255,0.22)'}
        stroke-width="0.9"
        stroke-linejoin="round"
      />

      <!-- 20 Slanted Ramp Segments strictly clipped inside the exact ramp outline (zero top-knee gap!) -->
      <g clip-path={`url(#${uid}-ramp-clip)`}>
        {#each TFT_GEO.segments as seg}
          {#if seg.idx < litRampSegs}
            {#if speedo.glow}
              <polygon
                points={seg.poly}
                fill={seg.isRedline ? '#ef4444' : rampAccent}
                opacity="0.22"
                stroke={seg.isRedline ? '#ef4444' : rampAccent}
                stroke-width="2.2"
              />
            {/if}
            <polygon
              points={seg.poly}
              fill={seg.isRedline ? '#ef4444' : `url(#${uid}-ramp-fill)`}
              opacity={shiftFlash && seg.isRedline ? 0.65 : 1}
            />
          {/if}
        {/each}

        <!-- Red End Wedge -->
        <polygon points={TFT_GEO.redWedgePoly} fill="#ef4444" opacity={isRedline ? 1 : 0.78} />

        <!-- Crisp Diagonal 1k Slit Dividers -->
        {#each TFT_GEO.dividerLines as ln}
          <line x1={ln.x1} y1={ln.y1} x2={ln.x2} y2={ln.y2} stroke={screenFill} stroke-width="1.4" />
        {/each}
      </g>

      <!-- Clean Flush Outer Channel Border & Redline Top Cap Rail -->
      <path
        d={TFT_GEO.outlinePath}
        fill="none"
        stroke={screenIsLight ? 'rgba(15,23,42,0.25)' : 'rgba(255,255,255,0.26)'}
        stroke-width="0.85"
        stroke-linejoin="round"
      />
      <path d={TFT_GEO.redCapPath} fill="none" stroke="#ef4444" stroke-width="2.3" stroke-linecap="butt" />

      <!-- Ramp Scale Numerals 0..10 -->
      {#if speedo.ticks !== 'none'}
        {#each TFT_GEO.majorTicks as tk, idx}
          {#if speedo.ticks === 'all' || idx % 2 === 0}
            <text
              x={tk.x}
              y={tk.y}
              fill={tk.red ? '#ef4444' : tk.big ? primaryInk : mutedInk}
              font-size={tk.big ? '14' : '9.2'}
              font-weight={tk.big ? '800' : '700'}
              font-style="italic"
              text-anchor="middle"
              style="font-family: {numFontFamily};"
            >
              {tk.label}
            </text>
          {/if}
        {/each}
      {/if}

      <text x="333" y="77" fill={mutedInk} font-size="6.8" font-weight="700" font-style="italic" text-anchor="end">
        x 1000 rpm
      </text>
    {/if}

    <!-- Coolant Temp Shelf beneath 8..10k Plateau -->
    <g transform="translate(252, 86)">
      <g transform="scale(0.46)">
        <path d={DASH_ICONS['coolant-hot'].path} fill={tempHot ? '#ef4444' : mutedInk} />
      </g>
      <text x="31" y="10.5" fill={tempHot ? '#ef4444' : primaryInk} font-size="8.2" font-weight="700" text-anchor="middle">
        {Math.round(smoothCoolant)}°C
      </text>
      {#each [0, 1, 2, 3, 4, 5] as tIdx}
        <polygon
          points={`${48 + tIdx * 7.6},2.5 ${54 + tIdx * 7.6},2.5 ${52.8 + tIdx * 7.6},6.8 ${46.8 + tIdx * 7.6},6.8`}
          fill={tIdx < tempLit ? (tIdx >= 5 || tempHot ? '#ef4444' : primaryInk) : screenIsLight ? 'rgba(15,23,42,0.14)' : 'rgba(255,255,255,0.16)'}
        />
      {/each}
    </g>

    <!-- Integrated Superbike OLED TFT NOS Bar (cleanly tucked between 5k/6k ramp & Gear box) -->
    {#if showNos}
      <g transform="translate(222, 118)">
        {#if speedo.showNitroLabel}
          <!-- Mini Pressurized NOS Cylinder + Label + % -->
          <g fill={nosColor} class={nosBoost ? 'animate-pulse-warn' : ''}>
            <rect x="1.5" y="1" width="4.2" height="1.2" rx="0.4" />
            <rect x="0.8" y="2.8" width="5.6" height="8.2" rx="1.8" />
          </g>
          <text
            x="10"
            y="9.6"
            fill={nosColor}
            font-size="7.4"
            font-weight="900"
            letter-spacing="0.06em"
          >
            {nosBoost ? 'BOOST' : 'NOS'}
          </text>
          <text
            x="72"
            y="9.6"
            fill={nosLow ? '#ef4444' : primaryInk}
            font-size="8.2"
            font-weight="800"
            text-anchor="end"
            class="tabular-nums"
          >
            {nosPct}%
          </text>
        {/if}

        <!-- Framed 8-Segment Slanted Motorsport Bar matching Coolant & Ramp style -->
        <rect
          x="0"
          y="14"
          width="72"
          height="13.5"
          rx="2.2"
          fill={screenIsLight ? 'rgba(15,23,42,0.08)' : '#0f131a'}
          stroke={nosBoost ? '#c084fc' : screenIsLight ? 'rgba(15,23,42,0.22)' : 'rgba(255,255,255,0.22)'}
          stroke-width="0.8"
        />
        {#each [0, 1, 2, 3, 4, 5, 6, 7] as nIdx}
          <polygon
            points={`${4.2 + nIdx * 8.2},16.6 ${10.4 + nIdx * 8.2},16.6 ${8.8 + nIdx * 8.2},24.9 ${2.6 + nIdx * 8.2},24.9`}
            fill={nIdx < nosLit
              ? nosBoost
                ? '#c084fc'
                : nIdx >= 6
                  ? '#f97316'
                  : nosColor
              : screenIsLight
                ? 'rgba(15,23,42,0.14)'
                : 'rgba(255,255,255,0.13)'}
            class={nIdx < nosLit && nosBoost ? 'animate-pulse-warn' : ''}
          />
        {/each}
      </g>
    {/if}

    <!-- Bottom-Right Framed Square Gear Box -->
    {#if speedo.showGear}
      <rect
        x="301"
        y="113"
        width="39"
        height="39"
        rx="4"
        fill={screenIsLight ? 'rgba(15,23,42,0.06)' : '#0a0d12'}
        stroke={isNeutral ? '#22c55e' : isRedline ? '#ef4444' : screenIsLight ? 'rgba(15,23,42,0.45)' : 'rgba(255,255,255,0.72)'}
        stroke-width="1.35"
      />
      <text
        x="320.5"
        y="141.5"
        fill={isNeutral ? '#22c55e' : isRedline ? '#ef4444' : primaryInk}
        font-size="25"
        font-weight="800"
        text-anchor="middle"
        style="font-family: {numFontFamily};"
      >
        {gearLabel}
      </text>
    {/if}

    <!-- Bottom Telemetry & Telltales Strip -->
    {#if speedo.showLamps}
      <g transform="translate(22, 168)">
        <polygon
          points="0,5.5 6,1 6,3.8 11,3.8 11,7.2 6,7.2 6,10"
          fill={leftIndOn ? '#22c55e' : 'rgba(255,255,255,0.16)'}
        />
        <polygon
          points="27,5.5 21,1 21,3.8 16,3.8 16,7.2 21,7.2 21,10"
          fill={rightIndOn ? '#22c55e' : 'rgba(255,255,255,0.16)'}
        />
        <g transform="translate(36, -0.5) scale(0.48)">
          <path
            d={vehicle.lights === 2 ? DASH_ICONS['high-beam'].path : DASH_ICONS['low-beam'].path}
            fill={vehicle.lights === 2 ? DASH_TONE_HEX.blue : vehicle.lights === 1 ? '#22c55e' : 'rgba(255,255,255,0.16)'}
          />
        </g>
        <g transform="translate(54, -0.5) scale(0.48)">
          <path
            d={DASH_ICONS['cruise-on'].path}
            fill={vehicle.cruise ? '#22c55e' : 'rgba(255,255,255,0.16)'}
          />
        </g>
        <g transform="translate(72, -0.5) scale(0.48)">
          <path
            d={DASH_ICONS['abs-fault'].path}
            fill={vehicle.absActive ? '#f59e0b' : 'rgba(255,255,255,0.16)'}
          />
        </g>
        <g transform="translate(90, -0.5) scale(0.48)">
          <path
            d={DASH_ICONS['check-engine'].path}
            fill={engineWarn ? '#ef4444' : 'rgba(255,255,255,0.16)'}
          />
        </g>
      </g>
    {/if}

    <!-- Tire Pressure / Temp Telemetry (crisp evenly-spaced FW & RW pairs) -->
    <text x="272" y="176.5" fill={mutedInk} font-size="8.1" font-weight="700" text-anchor="end">
      FW <tspan fill={primaryInk}>2.5</tspan><tspan dx="1.5" font-size="6.3">Bar</tspan><tspan dx="3.5" fill={primaryInk}>{tireTemp}°C</tspan>
    </text>
    <text x="348" y="176.5" fill={mutedInk} font-size="8.1" font-weight="700" text-anchor="end">
      RW <tspan fill={primaryInk}>2.5</tspan><tspan dx="1.5" font-size="6.3">Bar</tspan><tspan dx="3.5" fill={primaryInk}>{tireTemp + 2}°C</tspan>
    </text>

    <!-- Subtle OLED Top-Left Anti-Reflective Glass Sheen & Recessed Inner Edge -->
    <path
      d="M 10.2 17.3 Q 10.2 9.8 17.7 9.8 L 352.3 9.8 Q 359.8 9.8 359.8 17.3 L 359.8 48 Q 185 68 10.2 96 Z"
      fill={`url(#${uid}-oled-sheen)`}
      pointer-events="none"
    />
  </svg>
</div>
