<script lang="ts" module>
  let motoRoundUid = 0;

  const CX = 114;
  const CY = 114;
  const RPM_START = 134; // ~7:30 o'clock (0k)
  const RPM_SWEEP = 204; // sweeps clockwise to 338° (~2:15 o'clock = 12k)

  interface RoundRpmPill {
    idx: number;
    x1: number;
    y1: number;
    x2: number;
    y2: number;
    zone: 'idle' | 'mid' | 'red';
  }

  interface RoundRpmLabel {
    text: string;
    x: number;
    y: number;
    deg: number;
  }

  function polar(r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [CX + r * Math.cos(rad), CY + r * Math.sin(rad)];
  }

  function buildRoundGeo(): {
    pills: RoundRpmPill[];
    labels: RoundRpmLabel[];
    fuelSegs: string[];
    fuelChord: { x1: number; y1: number; x2: number; y2: number };
    fuelOuterArc: string;
    fuelTicks: { x1: number; y1: number; x2: number; y2: number; isMajor: boolean }[];
    bezelNotches: { x1: number; y1: number; x2: number; y2: number }[];
    redBezelMark: { x1: number; y1: number; x2: number; y2: number };
  } {
    // 6 intervals between 0, 2, 4, 6, 8, 10, 12 — each interval gets 5 glowing pills, leaving clean slots for numerals
    const pills: RoundRpmPill[] = [];
    const labels: RoundRpmLabel[] = [];
    const LABEL_VALS = [0, 2, 4, 6, 8, 10, 12];
    let idx = 0;

    for (let s = 0; s < LABEL_VALS.length; s++) {
      const deg = RPM_START + (s / (LABEL_VALS.length - 1)) * RPM_SWEEP;
      const [lx, ly] = polar(80.5, deg);
      labels.push({ text: String(LABEL_VALS[s]), x: lx, y: ly, deg });

      if (s < LABEL_VALS.length - 1) {
        const nextDeg = RPM_START + ((s + 1) / (LABEL_VALS.length - 1)) * RPM_SWEEP;
        const innerSpanStart = deg + 5.8;
        const innerSpanEnd = nextDeg - 5.8;
        for (let p = 0; p < 5; p++) {
          const pDeg = innerSpanStart + (p / 4) * (innerSpanEnd - innerSpanStart);
          const [x1, y1] = polar(74.8, pDeg);
          const [x2, y2] = polar(84.4, pDeg);
          const zone: 'idle' | 'mid' | 'red' = s === 0 ? 'idle' : s >= 5 ? 'red' : 'mid';
          pills.push({ idx: idx++, x1, y1, x2, y2, zone });
        }
      }
    }

    // Left Inner Crescent Fuel Gauge — shifted inward cleanly away from RPM pills with graduated scale rail & outer track
    const F_START = 144; // bottom E
    const F_END = 212; // top F
    const F_R = 62.6;
    const RAIL_X_BOT = 67.8;
    const RAIL_Y_BOT = 152.2;
    const RAIL_X_TOP = 65.4;
    const RAIL_Y_TOP = 79.4;

    const railXAtY = (y: number): number => {
      const t = (y - RAIL_Y_BOT) / (RAIL_Y_TOP - RAIL_Y_BOT);
      return RAIL_X_BOT + t * (RAIL_X_TOP - RAIL_X_BOT);
    };

    const fuelSegs: string[] = [];
    const SEG_COUNT = 10;
    for (let i = 0; i < SEG_COUNT; i++) {
      const a0 = F_START + ((i + 0.14) / SEG_COUNT) * (F_END - F_START);
      const a1 = F_START + ((i + 0.86) / SEG_COUNT) * (F_END - F_START);
      const [ox0, oy0] = polar(F_R, a0);
      const [ox1, oy1] = polar(F_R, a1);
      const ix0 = railXAtY(oy0) - 2.3;
      const ix1 = railXAtY(oy1) - 2.3;
      fuelSegs.push(
        `${ox0.toFixed(1)},${oy0.toFixed(1)} ${ox1.toFixed(1)},${oy1.toFixed(1)} ${ix1.toFixed(1)},${oy1.toFixed(1)} ${ix0.toFixed(1)},${oy0.toFixed(1)}`
      );
    }

    // Outer curved fuel track guide rail hugging left arc of crescent
    const [oa0x, oa0y] = polar(F_R + 2.1, F_START - 1.5);
    const [oa1x, oa1y] = polar(F_R + 2.1, F_END + 1.5);
    const fuelOuterArc = `M ${oa0x.toFixed(1)} ${oa0y.toFixed(1)} A ${(F_R + 2.1).toFixed(1)} ${(F_R + 2.1).toFixed(1)} 0 0 1 ${oa1x.toFixed(1)} ${oa1y.toFixed(1)}`;

    // 5 Graduated level ticks (E, 1/4, 1/2, 3/4, F) protruding cleanly rightward along the inner scale rail
    const fuelTicks = [0, 1, 2, 3, 4].map((tIdx) => {
      const f = tIdx / 4;
      const y = RAIL_Y_BOT + f * (RAIL_Y_TOP - RAIL_Y_BOT);
      const x = RAIL_X_BOT + f * (RAIL_X_TOP - RAIL_X_BOT);
      const isMajor = tIdx === 0 || tIdx === 2 || tIdx === 4;
      return {
        x1: Number(x.toFixed(1)),
        y1: Number(y.toFixed(1)),
        x2: Number((x + (isMajor ? 4.4 : 2.8)).toFixed(1)),
        y2: Number(y.toFixed(1)),
        isMajor,
      };
    });

    // 24 Subtle machined recessed grip notches around the raised matte top bezel crown (like real Honda Monkey / Daytona pod)
    const bezelNotches: { x1: number; y1: number; x2: number; y2: number }[] = [];
    for (let n = 0; n < 24; n++) {
      const deg = n * 15;
      // Leave clean space for the crimson redline marker at 286°
      if (Math.abs(deg - 285) < 6) continue;
      const [nx1, ny1] = polar(100.2, deg);
      const [nx2, ny2] = polar(109.2, deg);
      bezelNotches.push({ x1: nx1, y1: ny1, x2: nx2, y2: ny2 });
    }

    // Bezel top-right red marker embedded flush into the raised protective rim at 286°
    const [rx1, ry1] = polar(99.2, 286);
    const [rx2, ry2] = polar(110.2, 286);

    return {
      pills,
      labels,
      fuelSegs,
      fuelChord: { x1: RAIL_X_BOT, y1: RAIL_Y_BOT, x2: RAIL_X_TOP, y2: RAIL_Y_TOP },
      fuelOuterArc,
      fuelTicks,
      bezelNotches,
      redBezelMark: { x1: rx1, y1: ry1, x2: rx2, y2: ry2 },
    };
  }

  const ROUND_GEO = buildRoundGeo();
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
    DOT5X7_MAP,
    driveModeBadge,
    formatRealClock,
    hexValid,
    isLightHex,
    splitClockParts,
    weatherIconSpec,
  } from './speedoUtils';
  import NitroRimArc from './NitroRimArc.svelte';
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
    accentColor = '#34d399',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `mrnd-${++motoRoundUid}`;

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
  const speedDigits = $derived(String(Math.min(999, speedDisplay)).padStart(3, ' ').split(''));
  const useDotSpeed = $derived((speedo.numFont ?? 'default') === 'default');
  const numFontFamily = $derived(SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default);
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'digital'] ?? SPEEDO_FONT_CSS.digital);
  const clockSize = $derived(Number((8.8 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'digital'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customBar = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  const finishStyle = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return { bezel: '#14161a', rim: '#0a0c0f', dial: '#070a0d', light: false };
      case 'glass':
        return { bezel: 'rgba(26,30,38,0.82)', rim: 'rgba(255,255,255,0.22)', dial: 'rgba(8,12,17,0.78)', light: false };
      case 'light':
        return { bezel: '#cbd5e1', rim: '#94a3b8', dial: '#e9eff6', light: true };
      case 'carbon':
        return { bezel: `url(#${uid}-carbon)`, rim: '#2a303a', dial: '#090c10', light: false };
      case 'brushed':
        return { bezel: `url(#${uid}-brushed)`, rim: '#cbd5e1', dial: '#0c1015', light: false };
      case 'frosted':
        return { bezel: 'rgba(210,222,236,0.84)', rim: '#ffffff', dial: '#e4ecf5', light: true };
      case 'neon':
        return { bezel: '#11151d', rim: customGlow || accentColor || '#34d399', dial: '#080c11', light: false };
      case 'wood':
        return { bezel: `url(#${uid}-wood)`, rim: '#b07b49', dial: '#110d0a', light: false };
      default:
        return { bezel: `url(#${uid}-matte-bezel)`, rim: '#262b32', dial: '#0c1215', light: false };
    }
  });

  const dialFill = $derived(customFace || finishStyle.dial);
  const dialIsLight = $derived(customFace ? isLightHex(customFace) : finishStyle.light);
  const primaryInk = $derived(customNumbers || (dialIsLight ? '#0f172a' : '#ffffff'));
  const ghostInk = $derived(dialIsLight ? 'rgba(15,23,42,0.09)' : 'rgba(180,220,205,0.12)');
  const dotGhostInk = $derived(dialIsLight ? 'rgba(15,23,42,0.07)' : 'rgba(255,255,255,0.055)');
  const mintAccent = $derived(customBar || '#34d399');

  const litPills = $derived(smoothRpm <= 0.004 ? 0 : Math.round(clamp(smoothRpm, 0, 1) * ROUND_GEO.pills.length));
  const isRedline = $derived(smoothRpm >= 0.84);
  const shiftFlash = $derived(speedo.shiftLight && isRedline && blinkPhase);

  const fuelLit = $derived(smoothFuel <= 2 ? 0 : Math.max(1, Math.round(clamp(smoothFuel / 100, 0, 1) * 10)));
  const fuelCrit = $derived(smoothFuel <= 19);

  const needsBlink = $derived(
    !compact && (vehicle.indicators !== false || fuelCrit || (speedo.shiftLight && isRedline))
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

  const gearChar = $derived((vehicle.gear || 'N').toUpperCase().slice(0, 1));
  const gearDots = $derived(DOT5X7_MAP[gearChar] ?? DOT5X7_MAP['N']);
  const isNeutral = $derived(gearChar === 'N');
  const odoStr = $derived(String(Math.round(vehicle.odoKm * (isMph ? 0.621371 : 1))).padStart(6, '0'));

  const speedDigitRows = $derived(
    speedDigits.map((ch, dIdx) => ({
      dIdx,
      rows: DOT5X7_MAP[ch] ?? DOT5X7_MAP[' '],
    }))
  );

  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const oilWarn = $derived(vehicle.engineOn && vehicle.oilPressure < 1.3);
  const tempHot = $derived(smoothCoolant >= 106);
  const weatherSpec = $derived(weatherIconSpec(vehicle.weather, vehicle.isNight));
  const modeSpec = $derived(driveModeBadge(resolveDriveMode(vehicle.driveMode, vehicle.isElectric)));
</script>

<div class="relative inline-flex items-center justify-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <svg
    viewBox="-10 -8 248 248"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[184px] w-[184px] overflow-visible'}
    aria-label="Neo-Retro Dot Matrix Motorcycle Speedometer"
  >
    <defs>
      <!-- Outer Tall Protective Cylindrical Barrel Body (3D extrusion depth) -->
      <linearGradient id={`${uid}-barrel-skirt`} x1="16%" y1="8%" x2="84%" y2="92%">
        <stop offset="0%" stop-color="#3c424c" />
        <stop offset="32%" stop-color="#191c22" />
        <stop offset="72%" stop-color="#0a0c10" />
        <stop offset="100%" stop-color="#181b21" />
      </linearGradient>

      <!-- Outer Chamfer Bevel catching top-left light -->
      <linearGradient id={`${uid}-outer-chamfer`} x1="14%" y1="10%" x2="86%" y2="90%">
        <stop offset="0%" stop-color="#616977" />
        <stop offset="28%" stop-color="#2c313a" />
        <stop offset="68%" stop-color="#12151a" />
        <stop offset="100%" stop-color="#262b34" />
      </linearGradient>

      <!-- Raised Top Protective Crown Face -->
      <linearGradient id={`${uid}-matte-bezel`} x1="18%" y1="12%" x2="82%" y2="88%">
        <stop offset="0%" stop-color="#414752" />
        <stop offset="36%" stop-color="#252931" />
        <stop offset="72%" stop-color="#16191f" />
        <stop offset="100%" stop-color="#282d36" />
      </linearGradient>

      <!-- REVERSED Lighting Deep-Dish Recessed Inner Wall (creates genuine physical height/depth illusion!) -->
      <linearGradient id={`${uid}-inner-well`} x1="14%" y1="10%" x2="86%" y2="90%">
        <stop offset="0%" stop-color="#040507" />
        <stop offset="38%" stop-color="#0b0e12" />
        <stop offset="74%" stop-color="#242a33" />
        <stop offset="100%" stop-color="#454e5b" />
      </linearGradient>

      <!-- Inner Lip Chamfer Edge (recessed step downward toward lens) -->
      <linearGradient id={`${uid}-inner-lip`} x1="15%" y1="12%" x2="85%" y2="88%">
        <stop offset="0%" stop-color="#07090c" />
        <stop offset="50%" stop-color="#1d222b" />
        <stop offset="100%" stop-color="#5a6372" />
      </linearGradient>

      <!-- Brushed Aluminum Side Trip/Mode Push Button (7:30 o'clock) -->
      <linearGradient id={`${uid}-side-btn`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#cbd5e1" />
        <stop offset="45%" stop-color="#64748b" />
        <stop offset="100%" stop-color="#1e293b" />
      </linearGradient>

      <linearGradient id={`${uid}-brushed`} x1="15%" y1="10%" x2="85%" y2="90%">
        <stop offset="0%" stop-color="#d5dde8" />
        <stop offset="48%" stop-color="#64748b" />
        <stop offset="100%" stop-color="#cbd5e1" />
      </linearGradient>

      <pattern id={`${uid}-carbon`} width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#111419" />
        <rect width="3" height="3" fill="#1d222b" />
        <rect x="3" y="3" width="3" height="3" fill="#1d222b" />
      </pattern>

      <linearGradient id={`${uid}-wood`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#53331b" />
        <stop offset="50%" stop-color="#301c0e" />
        <stop offset="100%" stop-color="#643e21" />
      </linearGradient>

      <!-- Recessed Glass Depth Overhang Vignette (top-left tall bezel wall shades sunken dial perimeter) -->
      <radialGradient id={`${uid}-well-depth`} cx="55%" cy="55%" r="54%">
        <stop offset="0%" stop-color="#000000" stop-opacity="0" />
        <stop offset="72%" stop-color="#000000" stop-opacity="0" />
        <stop offset="88%" stop-color="#000000" stop-opacity="0.28" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0.62" />
      </radialGradient>

      <!-- Crisp Curved Sapphire Anti-Reflective Sheen -->
      <linearGradient id={`${uid}-glass-sheen`} x1="18%" y1="8%" x2="68%" y2="62%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity="0.11" />
        <stop offset="42%" stop-color="#ffffff" stop-opacity="0.02" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>
    </defs>

    <!-- ==================== TALL 3D PROTECTIVE CYLINDRICAL BEZEL & DEEP-DISH HOUSING ==================== -->
    <!-- Side Machined Trip/Mode Reset Push Button at 7:30 o'clock (exact Photo 3 hardware detail) -->
    <g transform={`rotate(144 ${CX} ${CY})`}>
      <rect
        x={CX + 109}
        y={CY - 8.5}
        width="10.5"
        height="17"
        rx="3.2"
        fill={`url(#${uid}-side-btn)`}
        stroke="#0b0e13"
        stroke-width="1"
      />
      <line x1={CX + 114.5} y1={CY - 6.5} x2={CX + 114.5} y2={CY + 6.5} stroke="#0f172a" stroke-width="0.7" opacity="0.55" />
      <line x1={CX + 116.8} y1={CY - 5.5} x2={CX + 116.8} y2={CY + 5.5} stroke="#f8fafc" stroke-width="0.6" opacity="0.45" />
    </g>

    <!-- Sleek Upper-Left Outer-Rim Nitro Arc hugging the cylindrical pod bezel -->
    <NitroRimArc
      cx={CX}
      cy={CY}
      r={119.5}
      startDeg={165}
      endDeg={235}
      nitro={vehicle.nitro}
      active={!compact && vehicle.hasNitro === true}
      boosting={vehicle.nitroActive === true}
      glow={speedo.glow}
      showLabel={speedo.showNitroLabel === true}
      strokeWidth={3.1}
      labelDeg={200}
      labelOffset={9}
    />

    <!-- Layer 1: Elevated Outer Cylindrical Housing Barrel Skirt (offset down-right for real tall 3D barrel height!) -->
    <circle cx={CX + 1.6} cy={CY + 3.8} r="115.5" fill="#05070a" />
    <circle cx={CX + 1.2} cy={CY + 2.8} r="114.5" fill={`url(#${uid}-barrel-skirt)`} stroke="#050709" stroke-width="1.1" />

    <!-- Layer 2: Outer Chamfered Metal Lip catching top-left grazing light -->
    <circle
      cx={CX}
      cy={CY}
      r="113"
      fill={`url(#${uid}-outer-chamfer)`}
      stroke={speedo.finish === 'neon' ? finishStyle.rim : '#07090d'}
      stroke-width={speedo.finish === 'neon' ? '2.2' : '1.1'}
    />

    <!-- Layer 3: Raised Flat CNC Protective Top Rim Crown -->
    <circle cx={CX} cy={CY} r="110.2" fill={finishStyle.bezel} />

    <!-- Subtle 24 Machined Radial Bezel Grip Notches around the raised top rim (Photo 3 tactile texture) -->
    {#each ROUND_GEO.bezelNotches as bn}
      <line
        x1={bn.x1}
        y1={bn.y1}
        x2={bn.x2}
        y2={bn.y2}
        stroke="#080a0e"
        stroke-width="2.1"
        stroke-linecap="round"
        opacity="0.48"
      />
      <line
        x1={bn.x1 + 0.6}
        y1={bn.y1 + 0.6}
        x2={bn.x2 + 0.6}
        y2={bn.y2 + 0.6}
        stroke="#ffffff"
        stroke-width="0.55"
        stroke-linecap="round"
        opacity="0.09"
      />
    {/each}

    <!-- Layer 4: Inner Chamfered Drop-Off Lip (reversed lighting — bright lower-right catch, dark upper-left overhang) -->
    <circle cx={CX} cy={CY} r="99.4" fill={`url(#${uid}-inner-lip)`} />

    <!-- Layer 5: Deep-Dish Recessed Inner Vertical Protective Wall (6.7px deep well shielding the screen!) -->
    <circle cx={CX} cy={CY} r="97.8" fill={`url(#${uid}-inner-well)`} stroke="#040507" stroke-width="0.8" />
    <!-- Thin gasket collar seating the sunken glass lens -->
    <circle cx={CX} cy={CY} r="92.8" fill="#05070a" />
    <circle cx={CX} cy={CY} r="91.5" fill={dialFill} />

    <!-- Signature 12:30 Red Notch embedded flush inside the raised matte protective rim -->
    <line
      x1={ROUND_GEO.redBezelMark.x1}
      y1={ROUND_GEO.redBezelMark.y1}
      x2={ROUND_GEO.redBezelMark.x2}
      y2={ROUND_GEO.redBezelMark.y2}
      stroke="#080a0d"
      stroke-width="5.2"
      stroke-linecap="round"
    />
    <line
      x1={ROUND_GEO.redBezelMark.x1}
      y1={ROUND_GEO.redBezelMark.y1}
      x2={ROUND_GEO.redBezelMark.x2}
      y2={ROUND_GEO.redBezelMark.y2}
      stroke="#dc2626"
      stroke-width="3.2"
      stroke-linecap="round"
    />

    <!-- Outer Segmented Pill-LED RPM Ring (0..12 x1000) -->
    {#if speedo.showRpm}
      {#each ROUND_GEO.pills as pill}
        {#if pill.idx < litPills && speedo.glow}
          <line
            x1={pill.x1}
            y1={pill.y1}
            x2={pill.x2}
            y2={pill.y2}
            stroke={customGlow || (pill.zone === 'idle' ? '#facc15' : pill.zone === 'red' ? '#ef4444' : mintAccent)}
            stroke-width="6.2"
            stroke-linecap="round"
            opacity="0.24"
          />
        {/if}
        <line
          x1={pill.x1}
          y1={pill.y1}
          x2={pill.x2}
          y2={pill.y2}
          stroke={pill.idx < litPills ? (pill.zone === 'idle' ? '#facc15' : pill.zone === 'red' ? '#ef4444' : mintAccent) : ghostInk}
          stroke-width="3.1"
          stroke-linecap="round"
          opacity={pill.idx < litPills && shiftFlash && pill.zone === 'red' ? 0.5 : 1}
        />
      {/each}

      {#if speedo.ticks !== 'none'}
        {#each ROUND_GEO.labels as lbl, idx}
          {#if speedo.ticks === 'all' || idx % 2 === 0}
            <text
              x={lbl.x}
              y={lbl.y}
              fill={lbl.text === '12' && isRedline ? '#ef4444' : primaryInk}
              font-size="8.6"
              font-weight="700"
              text-anchor="middle"
              dominant-baseline="central"
              style="font-family: {numFontFamily};"
            >
              {lbl.text}
            </text>
          {/if}
        {/each}
      {/if}
    {/if}

    <!-- Left Inner White Crescent Fuel Arc (E -> F, 10 bars + graduated scale rail & curved outer track) -->
    {#if speedo.showFuel}
      <!-- Subtle curved outer track framing the crescent -->
      <path
        d={ROUND_GEO.fuelOuterArc}
        fill="none"
        stroke={primaryInk}
        stroke-width="0.9"
        stroke-linecap="round"
        opacity="0.34"
      />
      <!-- Crisp inner straight level scale rail + 5 graduated E / 1/4 / 1/2 / 3/4 / F tick marks -->
      <line
        x1={ROUND_GEO.fuelChord.x1}
        y1={ROUND_GEO.fuelChord.y1}
        x2={ROUND_GEO.fuelChord.x2}
        y2={ROUND_GEO.fuelChord.y2}
        stroke={primaryInk}
        stroke-width="1.2"
        stroke-linecap="round"
        opacity="0.88"
      />
      {#each ROUND_GEO.fuelTicks as ft}
        <line
          x1={ft.x1}
          y1={ft.y1}
          x2={ft.x2}
          y2={ft.y2}
          stroke={primaryInk}
          stroke-width={ft.isMajor ? '1.2' : '0.85'}
          stroke-linecap="round"
          opacity={ft.isMajor ? 0.9 : 0.55}
        />
      {/each}

      <text x="66.5" y="72.5" fill={primaryInk} font-size="8.2" font-weight="800" text-anchor="middle">F</text>
      <text x="69.5" y="161.5" fill={fuelCrit ? '#ef4444' : primaryInk} font-size="8.2" font-weight="800" text-anchor="middle">E</text>
      <g transform="translate(67.5, 165.5) scale(0.42)">
        <path d={DASH_ICONS['fuel-low'].path} fill={fuelCrit && blinkPhase ? '#ef4444' : primaryInk} />
      </g>

      {#each ROUND_GEO.fuelSegs as poly, idx}
        <polygon
          points={poly}
          fill={idx < fuelLit ? (fuelCrit && idx <= 1 ? '#ef4444' : primaryInk) : ghostInk}
          opacity={idx < fuelLit && fuelCrit && !blinkPhase ? 0.35 : 1}
        />
      {/each}
    {/if}

    <!-- Upper Center GEAR + 5x7 Dot-Matrix Gear Digit + Micro Weather/Clock (zero overlap with RPM ring) -->
    {#if speedo.showGear}
      <text x="100" y="66.5" fill={dialIsLight ? '#475569' : '#94a3b8'} font-size="7.1" font-weight="700" text-anchor="end">
        GEAR
      </text>
      <g transform="translate(105, 53)">
        {#each gearDots as row, ry}
          {#each row.split('') as bit, rx}
            <circle
              cx={rx * 2.55}
              cy={ry * 2.6}
              r="0.96"
              fill={bit === '1' ? (isNeutral ? '#4ade80' : isRedline ? '#f97316' : primaryInk) : dotGhostInk}
            />
          {/each}
        {/each}
      </g>
    {/if}

    <!-- Micro Clock + Weather safely tucked inside the upper-right dial bay -->
    <g transform="translate(124, 58)">
      <g transform="translate(0, 1) scale(0.34)">
        <path d={weatherSpec.path} fill={weatherSpec.color} />
      </g>
      <text
        x="10"
        y="8.5"
        fill={dialIsLight ? '#334155' : '#cbd5e1'}
        font-size={Math.min(7.8, clockSize)}
        font-weight="700"
        style="font-family: {clockFontFamily};"
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>
    </g>

    <!-- Center Giant Dot-Matrix LED Speed Readout (crisp white dots for instant readability) -->
    {#if useDotSpeed}
      <g transform="translate(81, 80)">
        {#each speedDigitRows as d}
          <g transform={`translate(${d.dIdx * 25.5}, 0)`}>
            {#each d.rows as row, ry}
              {#each row.split('') as bit, rx}
                <circle
                  cx={rx * 4.15}
                  cy={ry * 4.55}
                  r="1.52"
                  fill={bit === '1' ? primaryInk : dotGhostInk}
                />
              {/each}
            {/each}
          </g>
        {/each}
      </g>
    {:else}
      <text
        x="120"
        y="112"
        fill={primaryInk}
        font-size="36"
        font-weight="800"
        text-anchor="middle"
        style="font-family: {numFontFamily};"
      >
        {speedDisplay}
      </text>
    {/if}

    <!-- Speed Unit + Drive Mode Mini Tag -->
    <text x="160" y="109" fill={dialIsLight ? '#334155' : '#cbd5e1'} font-size="8.4" font-weight="700">
      {isMph ? 'mph' : 'km/h'}
    </text>
    <text x="161" y="96" fill={modeSpec.color} font-size="6.4" font-weight="800" letter-spacing="0.06em">
      {modeSpec.label}
    </text>

    <!-- TOTAL Odometer Row -->
    {#if speedo.odometer}
      <text x="86" y="128" fill={dialIsLight ? '#475569' : '#94a3b8'} font-size="6.6" font-weight="800">TOTAL</text>
      <text
        x="133"
        y="128.5"
        fill={primaryInk}
        font-size="11.2"
        font-weight="800"
        text-anchor="middle"
        letter-spacing="0.05em"
        style="font-family: {clockFontFamily};"
      >
        {odoStr}
      </text>
      <text x="160" y="128" fill={dialIsLight ? '#475569' : '#94a3b8'} font-size="6.8" font-weight="700">
        {isMph ? 'mi' : 'km'}
      </text>
    {/if}

    <!-- Lower Motorcycle Telltale Icons + Iconic Luminous Green N -->
    {#if speedo.showLamps}
      <!-- Row 1: Left Turn, Oil, Check Engine, Coolant Temp, Right Turn -->
      <polygon
        points="82,145 89,140 89,143 94,143 94,147 89,147 89,150"
        fill={leftIndOn ? '#4ade80' : ghostInk}
      />
      <g transform="translate(101, 138.5) scale(0.5)">
        <path d={DASH_ICONS['oil-low'].path} fill={oilWarn ? '#ef4444' : ghostInk} />
      </g>
      <g transform="translate(120, 138.5) scale(0.5)">
        <path d={DASH_ICONS['check-engine'].path} fill={engineWarn ? '#f59e0b' : ghostInk} />
      </g>
      <g transform="translate(139, 138.5) scale(0.5)">
        <path d={DASH_ICONS['coolant-hot'].path} fill={tempHot ? '#ef4444' : ghostInk} />
      </g>
      <polygon
        points="167,145 160,140 160,143 155,143 155,147 160,147 160,150"
        fill={rightIndOn ? '#4ade80' : ghostInk}
      />

      <!-- Row 2: Cruise/HISS, High Beam, ABS -->
      <text
        x="108"
        y="164"
        fill={vehicle.cruise ? '#4ade80' : ghostInk}
        font-size="6.4"
        font-weight="800"
        text-anchor="middle"
        letter-spacing="0.06em"
      >
        {vehicle.cruise ? 'CRUISE' : 'HISS'}
      </text>
      <g transform="translate(124, 155.5) scale(0.5)">
        <path
          d={DASH_ICONS['high-beam'].path}
          fill={vehicle.lights === 2 ? DASH_TONE_HEX.blue : vehicle.lights === 1 ? '#4ade80' : ghostInk}
        />
      </g>
      <g transform="translate(144, 155.5) scale(0.5)">
        <path d={DASH_ICONS['abs-fault'].path} fill={vehicle.absActive ? '#f59e0b' : ghostInk} />
      </g>

      <!-- Bottom Center Iconic Luminous Green N (Neutral) -->
      {#if isNeutral && speedo.glow}
        <circle cx="118" cy="183" r="11" fill="#4ade80" opacity="0.2" />
      {/if}
      <text
        x="118"
        y="189"
        fill={isNeutral ? '#4ade80' : ghostInk}
        font-size="18"
        font-weight="900"
        text-anchor="middle"
      >
        N
      </text>
    {/if}

    <!-- Recessed Glass Wall Overhang Depth Vignette + Curved Anti-Reflective Lens Sheen -->
    <circle cx={CX} cy={CY} r="91.5" fill={`url(#${uid}-well-depth)`} pointer-events="none" />
    <path
      d="M 42 78 A 82 82 0 0 1 172 56 A 96 96 0 0 0 42 78 Z"
      fill={`url(#${uid}-glass-sheen)`}
      pointer-events="none"
    />
  </svg>
</div>
