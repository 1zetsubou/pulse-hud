<script lang="ts" module>
  let motoRetroUid = 0;

  const CX = 118;
  const CY = 118;
  const RPM_START = 162; // ~8:25 o'clock (0k)
  const RPM_SWEEP = 216; // sweeps symmetrically across 12 o'clock (270°=6k) to 378° (~3:35 o'clock=12k)

  function polar(r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [CX + r * Math.cos(rad), CY + r * Math.sin(rad)];
  }

  function hexPoly(cx: number, cy: number, r: number): string {
    const pts: string[] = [];
    for (let i = 0; i < 6; i++) {
      const a = (i * 60 * Math.PI) / 180;
      pts.push(`${(cx + r * Math.cos(a)).toFixed(1)},${(cy + r * Math.sin(a)).toFixed(1)}`);
    }
    return pts.join(' ');
  }

  function wedgeSectorPath(rOut: number, rIn: number, aStart: number, aEnd: number): string {
    const a0 = Math.min(aStart, aEnd);
    const a1 = Math.max(aStart, aEnd);
    if (a1 - a0 < 0.25) return '';
    const large = a1 - a0 > 180 ? 1 : 0;
    const [ox0, oy0] = polar(rOut, a0);
    const [ox1, oy1] = polar(rOut, a1);
    const [ix1, iy1] = polar(rIn, a1);
    const [ix0, iy0] = polar(rIn, a0);
    return `M ${ox0.toFixed(2)} ${oy0.toFixed(2)} A ${rOut} ${rOut} 0 ${large} 1 ${ox1.toFixed(2)} ${oy1.toFixed(2)} L ${ix1.toFixed(2)} ${iy1.toFixed(2)} A ${rIn} ${rIn} 0 ${large} 0 ${ix0.toFixed(2)} ${iy0.toFixed(2)} Z`;
  }

  function buildRetroScale(): {
    outerArc: string;
    redArc: string;
    majors: {
      val: number;
      deg: number;
      hex: string;
      tx: number;
      ty: number;
      lx: number;
      ly: number;
      isRed: boolean;
      tri: string;
    }[];
    minors: { x1: number; y1: number; x2: number; y2: number; isRed: boolean }[];
  } {
    const [ax0, ay0] = polar(91.5, RPM_START);
    const [ax1, ay1] = polar(91.5, RPM_START + RPM_SWEEP);
    const outerArc = `M ${ax0.toFixed(2)} ${ay0.toFixed(2)} A 91.5 91.5 0 1 1 ${ax1.toFixed(2)} ${ay1.toFixed(2)}`;

    const redStart = RPM_START + (10 / 12) * RPM_SWEEP;
    const [rx0, ry0] = polar(91.5, redStart);
    const redArc = `M ${rx0.toFixed(2)} ${ry0.toFixed(2)} A 91.5 91.5 0 0 1 ${ax1.toFixed(2)} ${ay1.toFixed(2)}`;

    const majors = [0, 2, 4, 6, 8, 10, 12].map((val) => {
      const deg = RPM_START + (val / 12) * RPM_SWEEP;
      const [hx, hy] = polar(91.5, deg);
      const [lx, ly] = polar(75.5, deg);
      const [tipX, tipY] = polar(62.5, deg);
      const [b1x, b1y] = polar(67.2, deg - 2.3);
      const [b2x, b2y] = polar(67.2, deg + 2.3);
      return {
        val,
        deg,
        hex: hexPoly(hx, hy, 4.1),
        tx: hx,
        ty: hy,
        lx,
        ly,
        isRed: val >= 10,
        tri: `${tipX.toFixed(1)},${tipY.toFixed(1)} ${b1x.toFixed(1)},${b1y.toFixed(1)} ${b2x.toFixed(1)},${b2y.toFixed(1)}`,
      };
    });

    const minors: { x1: number; y1: number; x2: number; y2: number; isRed: boolean }[] = [];
    for (let k = 1; k <= 11; k += 2) {
      const deg = RPM_START + (k / 12) * RPM_SWEEP;
      const [x1, y1] = polar(81.5, deg);
      const [x2, y2] = polar(91.5, deg);
      minors.push({ x1, y1, x2, y2, isRed: k >= 10 });
    }

    return { outerArc, redArc, majors, minors };
  }

  const RETRO_GEO = buildRetroScale();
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
    SEG7_MAP,
    SEG7_PATHS,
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
    accentColor = '#3b82f6',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `mret-${++motoRetroUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let lagRpm = $state(0);
  let smoothFuel = $state(68);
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

  const phys = createSpeedoPhysics('lfa');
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
      lagRpm = phys.lagRpm;

      const kSlow = 1 - Math.exp(-rawDt * 7);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      const slowDone = Math.abs(tFuel - smoothFuel) < 0.05;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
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
    if (compact) {
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      lagRpm = phys.lagRpm;
      smoothFuel = tFuel;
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
  const speedStr = $derived(String(Math.min(999, speedDisplay)).padStart(3, ' '));
  const useSeg7Speed = $derived((speedo.numFont ?? 'default') === 'default');
  const numFontFamily = $derived(SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default);
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'digital'] ?? SPEEDO_FONT_CSS.digital);
  const clockSize = $derived(Number((7.2 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'digital'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  const finishStyle = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return { bezel: `url(#${uid}-bezel-dark)`, rim: '#1f242d', dial: '#010204', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'glass':
        return { bezel: 'rgba(18,22,30,0.82)', rim: 'rgba(255,255,255,0.24)', dial: 'rgba(4,7,12,0.82)', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'light':
        return { bezel: '#cbd5e1', rim: '#94a3b8', dial: '#eef2f7', lcd: `url(#${uid}-lcd-ice)`, light: true };
      case 'carbon':
        return { bezel: `url(#${uid}-carbon)`, rim: '#2d3440', dial: '#020407', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'brushed':
        return { bezel: `url(#${uid}-brushed)`, rim: '#d5dde8', dial: '#030508', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'frosted':
        return { bezel: 'rgba(212,223,237,0.84)', rim: '#ffffff', dial: '#e4ecf5', lcd: `url(#${uid}-lcd-ice)`, light: true };
      case 'neon':
        return { bezel: `url(#${uid}-bezel-black)`, rim: customGlow || accentColor || '#38bdf8', dial: '#020306', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'wood':
        return { bezel: `url(#${uid}-wood)`, rim: '#b47f4d', dial: '#0a0705', lcd: `url(#${uid}-lcd-warm)`, light: false };
      default:
        return { bezel: `url(#${uid}-bezel-black)`, rim: '#252a33', dial: '#020407', lcd: `url(#${uid}-lcd-ice)`, light: false };
    }
  });

  const dialFill = $derived(customFace || finishStyle.dial);
  const dialIsLight = $derived(customFace ? isLightHex(customFace) : finishStyle.light);
  const scaleColor = $derived(customNumbers || (dialIsLight ? '#0f172a' : '#d6f5ff'));
  const needleHalf = $derived(speedo.needle === 'slim' ? 1.5 : speedo.needle === 'bold' ? 3.4 : 2.3);
  const isGlowNeedle = $derived(speedo.needle === 'glow');
  const isRedline = $derived(smoothRpm >= 0.84);
  const shiftFlash = $derived(speedo.shiftLight && isRedline && blinkPhase);

  const rpmDeg = $derived(RPM_START + clamp(smoothRpm, 0, 1) * RPM_SWEEP);
  const lagDeg = $derived(RPM_START + clamp(lagRpm, 0, 1) * RPM_SWEEP);

  // Iconic Photo 5 Translucent Electric-Blue Radial Sweep Fan trailing behind the needle
  const fanColor = $derived(
    customGlow || (isRedline ? '#ef4444' : smoothRpm >= 0.68 ? '#38bdf8' : '#3b82f6')
  );
  const needleBladeColor = $derived(
    customNeedle || (isGlowNeedle ? '#93c5fd' : dialIsLight ? '#1e293b' : '#cbd5e1')
  );

  // Seamless cumulative 18-layer luminous sweep fan trailing behind the needle (zero spoke seams or banding)
  const fanLayers = $derived.by(() => {
    if ((!speedo.glow && !isGlowNeedle) || rpmDeg <= RPM_START + 0.5) return [];
    const velSpan = Math.abs(rpmDeg - lagDeg);
    const baseSpan = isGlowNeedle ? 30 : 22;
    const totalSpan = Math.min(48, Math.max(baseSpan, velSpan + 14));
    const tailDeg = Math.max(RPM_START, rpmDeg - totalSpan);
    const slices = 18;
    const stepOpacity = isGlowNeedle ? 0.024 : 0.02;
    const out: { d: string; opacity: number }[] = [];
    for (let i = 0; i < slices; i++) {
      // Ease-in angle distribution: fades softly at tail, intensifies smoothly right behind needle
      const frac = Math.pow(i / slices, 0.78);
      const a0 = tailDeg + frac * (rpmDeg - tailDeg);
      const d = wedgeSectorPath(84.5, 14, a0, rpmDeg);
      if (d) {
        out.push({ d, opacity: stepOpacity });
      }
    }
    return out;
  });

  // Fuel (5 angled blocks along right of trapezoid LCD)
  const fuelLit = $derived(smoothFuel <= 2 ? 0 : Math.max(1, Math.round(clamp(smoothFuel / 100, 0, 1) * 5)));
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

  // Gear & odometer
  const gearChar = $derived((vehicle.gear || 'N').toUpperCase().slice(0, 1));
  const gearSegs = $derived(SEG7_MAP[gearChar] ?? SEG7_MAP['N']);
  const isNeutral = $derived(gearChar === 'N');
  const odoStr = $derived((vehicle.odoKm * (isMph ? 0.621371 : 1)).toFixed(1));
  const distUnit = $derived(isMph ? 'mi' : 'km');

  const speedSegDigits = $derived(
    [0, 1, 2].map((dIdx) => ({
      dIdx,
      litMap: SEG7_MAP[speedStr[dIdx]] ?? '',
    }))
  );

  // 5 slanted trapezoid fuel blocks + matching graduated height-scale guide rail (1:1 Photo 5)
  // Diagonal slope follows outer trapezoid wall: top F (x≈152, y≈150) -> bottom E (x≈175, y≈186)
  const retroFuelRail = {
    xTop: 151.5,
    yTop: 149.5,
    xBot: 171.5,
    yBot: 184.5,
  };

  const retroFuelTicks = [0, 1, 2, 3, 4, 5].map((idx) => {
    const f = idx / 5; // 0 = top F, 1 = bottom E
    const x = retroFuelRail.xTop + f * (retroFuelRail.xBot - retroFuelRail.xTop);
    const y = retroFuelRail.yTop + f * (retroFuelRail.yBot - retroFuelRail.yTop);
    const isMajor = idx === 0 || idx === 2 || idx === 5;
    const len = isMajor ? 4.4 : 2.8;
    // Tick extends cleanly to the left-downward normal of the rail (dx=-0.87, dy=0.5)
    return {
      x1: Number(x.toFixed(1)),
      y1: Number(y.toFixed(1)),
      x2: Number((x - len * 0.86).toFixed(1)),
      y2: Number((y + len * 0.48).toFixed(1)),
      isMajor,
    };
  });

  const retroFuelPolys = [0, 1, 2, 3, 4].map((fIdx) => {
    // fIdx = 4 (Full top) -> fIdx = 0 (Reserve bottom)
    const segFromTop = 4 - fIdx;
    const f0 = (segFromTop + 0.14) / 5;
    const f1 = (segFromTop + 0.84) / 5;
    const rx0 = retroFuelRail.xTop + f0 * (retroFuelRail.xBot - retroFuelRail.xTop);
    const ry0 = retroFuelRail.yTop + f0 * (retroFuelRail.yBot - retroFuelRail.yTop);
    const rx1 = retroFuelRail.xTop + f1 * (retroFuelRail.xBot - retroFuelRail.xTop);
    const ry1 = retroFuelRail.yTop + f1 * (retroFuelRail.yBot - retroFuelRail.yTop);
    // Blocks sit neatly to the right of the graduated rail (offset +3.2px) and taper slightly toward E
    const barW = 11.2 + fIdx * 0.65;
    const lx0 = rx0 + 3.0;
    const lx1 = rx1 + 3.0;
    return {
      fIdx,
      points: `${lx0.toFixed(1)},${ry0.toFixed(1)} ${(lx0 + barW).toFixed(1)},${ry0.toFixed(1)} ${(lx1 + barW - 1.2).toFixed(1)},${ry1.toFixed(1)} ${lx1.toFixed(1)},${ry1.toFixed(1)}`,
    };
  });

  // Telltales
  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const battWarn = $derived(!vehicle.engineOn || vehicle.engineHealth < 420);
  const weatherSpec = $derived(weatherIconSpec(vehicle.weather, vehicle.isNight));
  const modeSpec = $derived(driveModeBadge(resolveDriveMode(vehicle.driveMode, vehicle.isElectric)));
</script>

<div class="relative inline-flex items-center justify-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <svg
    viewBox="-10 -8 256 256"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[184px] w-[184px] overflow-visible'}
    aria-label="Scrambler Glow Motorcycle Speedometer"
  >
    <defs>
      <!-- Elevated Cylindrical Outer Barrel Skirt (real physical pod thickness & height) -->
      <linearGradient id={`${uid}-barrel-skirt`} x1="16%" y1="8%" x2="84%" y2="92%">
        <stop offset="0%" stop-color="#3c424d" />
        <stop offset="34%" stop-color="#191d24" />
        <stop offset="74%" stop-color="#090b0f" />
        <stop offset="100%" stop-color="#181c23" />
      </linearGradient>

      <!-- Outer Chamfer Bevel catching sharp top-left ambient light -->
      <linearGradient id={`${uid}-outer-chamfer`} x1="14%" y1="10%" x2="86%" y2="90%">
        <stop offset="0%" stop-color="#616a79" />
        <stop offset="28%" stop-color="#2b303a" />
        <stop offset="68%" stop-color="#111419" />
        <stop offset="100%" stop-color="#262c35" />
      </linearGradient>

      <!-- Raised Protective Top Rim Crown -->
      <linearGradient id={`${uid}-bezel-black`} x1="18%" y1="12%" x2="82%" y2="88%">
        <stop offset="0%" stop-color="#3d434f" />
        <stop offset="38%" stop-color="#21252d" />
        <stop offset="74%" stop-color="#14171d" />
        <stop offset="100%" stop-color="#252b34" />
      </linearGradient>

      <linearGradient id={`${uid}-bezel-dark`} x1="18%" y1="12%" x2="82%" y2="88%">
        <stop offset="0%" stop-color="#20242c" />
        <stop offset="50%" stop-color="#0e1116" />
        <stop offset="100%" stop-color="#181c24" />
      </linearGradient>

      <!-- REVERSED Lighting Inner Chamfer & Deep-Dish Protective Well (sunken OLED dial depth!) -->
      <linearGradient id={`${uid}-inner-lip`} x1="15%" y1="12%" x2="85%" y2="88%">
        <stop offset="0%" stop-color="#06080b" />
        <stop offset="50%" stop-color="#1d222b" />
        <stop offset="100%" stop-color="#586272" />
      </linearGradient>

      <linearGradient id={`${uid}-inner-well`} x1="14%" y1="10%" x2="86%" y2="90%">
        <stop offset="0%" stop-color="#030406" />
        <stop offset="38%" stop-color="#0a0d12" />
        <stop offset="74%" stop-color="#252b35" />
        <stop offset="100%" stop-color="#485263" />
      </linearGradient>

      <linearGradient id={`${uid}-brushed`} x1="15%" y1="10%" x2="85%" y2="90%">
        <stop offset="0%" stop-color="#d8e0ea" />
        <stop offset="48%" stop-color="#64748b" />
        <stop offset="100%" stop-color="#cbd5e1" />
      </linearGradient>

      <linearGradient id={`${uid}-chrome`} x1="15%" y1="8%" x2="85%" y2="92%">
        <stop offset="0%" stop-color="#f8fafc" />
        <stop offset="35%" stop-color="#94a3b8" />
        <stop offset="68%" stop-color="#e2e8f0" />
        <stop offset="100%" stop-color="#475569" />
      </linearGradient>

      <radialGradient id={`${uid}-hub`} cx="38%" cy="32%" r="65%">
        <stop offset="0%" stop-color="#49515e" />
        <stop offset="58%" stop-color="#1f232b" />
        <stop offset="100%" stop-color="#0c0e13" />
      </radialGradient>

      <linearGradient id={`${uid}-lcd-ice`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#c6e3f5" />
        <stop offset="50%" stop-color="#aed4ec" />
        <stop offset="100%" stop-color="#8fbcd9" />
      </linearGradient>

      <linearGradient id={`${uid}-lcd-warm`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#e2d9c3" />
        <stop offset="100%" stop-color="#c3b697" />
      </linearGradient>

      <pattern id={`${uid}-carbon`} width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#101318" />
        <rect width="3" height="3" fill="#1c212a" />
        <rect x="3" y="3" width="3" height="3" fill="#1c212a" />
      </pattern>

      <linearGradient id={`${uid}-wood`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#55341b" />
        <stop offset="50%" stop-color="#311c0e" />
        <stop offset="100%" stop-color="#663f22" />
      </linearGradient>

      <!-- Recessed Glass Wall Overhang Vignette (tall bezel wall softly shades outer rim of sunken OLED dial) -->
      <radialGradient id={`${uid}-well-depth`} cx="55%" cy="55%" r="54%">
        <stop offset="0%" stop-color="#000000" stop-opacity="0" />
        <stop offset="74%" stop-color="#000000" stop-opacity="0" />
        <stop offset="89%" stop-color="#000000" stop-opacity="0.26" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0.58" />
      </radialGradient>

      <!-- Subtle top inset depth inside the trapezoid ice-blue LCD recess -->
      <linearGradient id={`${uid}-lcd-inset`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#060910" stop-opacity="0.34" />
        <stop offset="100%" stop-color="#060910" stop-opacity="0" />
      </linearGradient>

      <!-- Crisp Curved Sapphire Anti-Reflective Lens Highlight -->
      <linearGradient id={`${uid}-glass-sheen`} x1="16%" y1="8%" x2="68%" y2="62%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity="0.10" />
        <stop offset="40%" stop-color="#ffffff" stop-opacity="0.018" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>

      <!-- Clip path for lower trapezoid LCD constrained cleanly inside circular dial r=94 -->
      <clipPath id={`${uid}-lcd-clip`}>
        <path d="M 72 143 L 164 143 L 195 178 A 94 94 0 0 1 41 178 Z" />
      </clipPath>
    </defs>

    <!-- ==================== TALL 3D PROTECTIVE CYLINDRICAL BEZEL & DEEP-DISH OLED HOUSING ==================== -->
    <!-- Sleek Upper-Left Outer-Rim Nitro Arc hugging the cylindrical pod bezel -->
    <NitroRimArc
      cx={CX}
      cy={CY}
      r={124.2}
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

    <!-- Layer 1: Elevated Outer Cylindrical Barrel Skirt (offset down-right for real tall housing height) -->
    <circle cx={CX + 1.6} cy={CY + 3.8} r="120.2" fill="#050609" />
    <circle cx={CX + 1.2} cy={CY + 2.8} r="119.2" fill={`url(#${uid}-barrel-skirt)`} stroke="#050709" stroke-width="1.1" />

    <!-- Layer 2: Outer Chamfered Metal Lip catching crisp top-left ambient light -->
    <circle
      cx={CX}
      cy={CY}
      r="117.5"
      fill={`url(#${uid}-outer-chamfer)`}
      stroke={speedo.finish === 'neon' ? finishStyle.rim : '#06080b'}
      stroke-width={speedo.finish === 'neon' ? '2.2' : '1.1'}
    />

    <!-- Layer 3: Raised Matte Protective Top Rim Crown -->
    <circle cx={CX} cy={CY} r="114.6" fill={finishStyle.bezel} />

    <!-- Layer 4: Inner Chamfered Drop-Off Lip + Deep-Dish Recessed Inner Protective Wall (reversed lighting!) -->
    <circle cx={CX} cy={CY} r="104.2" fill={`url(#${uid}-inner-lip)`} />
    <circle cx={CX} cy={CY} r="102.6" fill={`url(#${uid}-inner-well)`} stroke="#040507" stroke-width="0.8" />
    <!-- Thin gasket seating the sunken OLED glass face -->
    <circle cx={CX} cy={CY} r="97.8" fill="#05070a" />
    <circle cx={CX} cy={CY} r="96.5" fill={dialFill} />

    <!-- Upper 216° Analog Tachometer Scale (0..12 x1000RPM) with Hex Jewel Dots -->
    {#if speedo.showRpm}
      <path d={RETRO_GEO.outerArc} fill="none" stroke={scaleColor} stroke-width="1.65" opacity="0.88" />
      <path
        d={RETRO_GEO.redArc}
        fill="none"
        stroke={shiftFlash ? '#ff2d20' : '#ef4444'}
        stroke-width="2.1"
        opacity={isRedline ? 1 : 0.78}
      />

      {#if speedo.ticks !== 'none'}
        {#if speedo.ticks === 'all'}
          {#each RETRO_GEO.minors as m}
            <line
              x1={m.x1}
              y1={m.y1}
              x2={m.x2}
              y2={m.y2}
              stroke={m.isRed ? '#ef4444' : scaleColor}
              stroke-width="1.35"
              stroke-linecap="round"
              opacity="0.85"
            />
          {/each}
        {/if}

        {#each RETRO_GEO.majors as mj}
          <!-- Hexagonal jewel dot on outer ring -->
          <polygon
            points={mj.hex}
            fill={mj.isRed ? '#ef4444' : scaleColor}
            stroke={dialFill}
            stroke-width="0.9"
          />
          <!-- Inner sharp triangular pointer pip -->
          <polygon points={mj.tri} fill={mj.isRed ? '#ef4444' : scaleColor} opacity="0.9" />
          <!-- Bold geometric numeral -->
          <text
            x={mj.lx}
            y={mj.ly}
            fill={mj.isRed ? '#ef4444' : scaleColor}
            font-size="11.5"
            font-weight="900"
            text-anchor="middle"
            dominant-baseline="central"
            style="font-family: {numFontFamily};"
          >
            {mj.val}
          </text>
        {/each}
      {/if}

      <text
        x={CX}
        y="138"
        fill={dialIsLight ? '#334155' : '#cbd5e1'}
        font-size="6.8"
        font-weight="800"
        font-style="italic"
        text-anchor="middle"
        letter-spacing="0.08em"
      >
        X1000RPM
      </text>
    {/if}

    <!-- Upper-Center Dark Dial Telltales (N, Low Beam, High Beam, Left/Right Hollow Turn Arrows) -->
    {#if speedo.showLamps}
      <!-- Top-Center Neutral Green N -->
      <text
        x={CX}
        y="76"
        fill={isNeutral ? '#4ade80' : 'rgba(74,222,128,0.2)'}
        font-size="16"
        font-weight="900"
        text-anchor="middle"
      >
        N
      </text>
      <!-- Left Position / Low Beam Green -->
      <g transform="translate(80, 81) scale(0.56)">
        <path
          d={DASH_ICONS['parking-lights'].path}
          fill={vehicle.lights >= 1 ? '#4ade80' : 'rgba(255,255,255,0.16)'}
        />
      </g>
      <!-- Right High Beam Blue -->
      <g transform="translate(142, 81) scale(0.56)">
        <path
          d={DASH_ICONS['high-beam'].path}
          fill={vehicle.lights === 2 ? DASH_TONE_HEX.blue : 'rgba(255,255,255,0.16)'}
        />
      </g>
      <!-- Left & Right Hollow Green Turn Signal Arrows -->
      <polygon
        points="67,114 77,106 77,110.5 85,110.5 85,117.5 77,117.5 77,122"
        fill={leftIndOn ? '#4ade80' : 'none'}
        stroke={leftIndOn ? '#86efac' : 'rgba(74,222,128,0.34)'}
        stroke-width="1.65"
        stroke-linejoin="round"
      />
      <polygon
        points="169,114 159,106 159,110.5 151,110.5 151,117.5 159,117.5 159,122"
        fill={rightIndOn ? '#4ade80' : 'none'}
        stroke={rightIndOn ? '#86efac' : 'rgba(74,222,128,0.34)'}
        stroke-width="1.65"
        stroke-linejoin="round"
      />
    {/if}

    <!-- ==================== SIGNATURE TRANSLUCENT BLUE GLOW SWEEP FAN + MECHANICAL BOLT NEEDLE ==================== -->
    {#if speedo.showRpm}
      {#each fanLayers as slice}
        <path d={slice.d} fill={fanColor} opacity={slice.opacity} />
      {/each}

      <g transform={`rotate(${rpmDeg.toFixed(2)} ${CX} ${CY})`}>
        {#if isGlowNeedle}
          <polygon
            points={`${CX - 14},${CY} ${CX - 10},${CY - needleHalf - 2.2} ${CX + 78},${CY - 1.2} ${CX + 83},${CY} ${CX + 78},${CY + 1.2} ${CX - 10},${CY + needleHalf + 2.2}`}
            fill={fanColor}
            opacity="0.34"
          />
        {/if}

        <!-- Dual Knife-Edge Facet Mechanical Pointer Blade -->
        <polygon
          points={`${CX - 15},${CY} ${CX - 11},${CY - needleHalf} ${CX + 78.5},${CY - 0.9} ${CX + 82},${CY} ${CX + 78.5},${CY + 0.9} ${CX - 11},${CY + needleHalf}`}
          fill={needleBladeColor}
        />
        <polygon
          points={`${CX - 15},${CY} ${CX + 82},${CY} ${CX + 78.5},${CY + 0.9} ${CX - 11},${CY + needleHalf}`}
          fill="#06080d"
          opacity="0.28"
        />
        <!-- Crisp Luminous Center Spine -->
        <line
          x1={CX - 10}
          y1={CY}
          x2={CX + 79}
          y2={CY}
          stroke={speedo.glow ? '#bae6fd' : '#ffffff'}
          stroke-width="0.7"
          opacity="0.65"
        />
        <!-- Steel Blade Clamp Collar -->
        <rect
          x={CX + 10.5}
          y={CY - needleHalf - 0.5}
          width="3.8"
          height={(needleHalf + 0.5) * 2}
          rx="0.7"
          fill="#151920"
          stroke="rgba(255,255,255,0.22)"
          stroke-width="0.45"
        />

        <!-- 4-Layer Billet Hub + Chrome Ring + Rotating Center Hex Pivot Bolt (compact to clear X1000RPM) -->
        <circle cx={CX} cy={CY} r="11.6" fill="#06080c" />
        <circle cx={CX} cy={CY} r="10.8" fill={`url(#${uid}-chrome)`} />
        <circle cx={CX} cy={CY} r="9.4" fill={`url(#${uid}-hub)`} stroke="#0a0c10" stroke-width="0.55" />
        <circle cx={CX} cy={CY} r="4.9" fill={`url(#${uid}-chrome)`} stroke="#0d1016" stroke-width="0.5" />
        <circle cx={CX} cy={CY} r="3.9" fill="#10141b" />
        <circle cx={CX} cy={CY} r="3.3" fill={`url(#${uid}-chrome)`} />
        <polygon
          points={`${CX + 1.65},${CY} ${CX + 0.82},${CY + 1.43} ${CX - 0.82},${CY + 1.43} ${CX - 1.65},${CY} ${CX - 0.82},${CY - 1.43} ${CX + 0.82},${CY - 1.43}`}
          fill="#141820"
          stroke="rgba(255,255,255,0.24)"
          stroke-width="0.3"
        />
      </g>
    {/if}

    <!-- ==================== BOTTOM TRAPEZOID ICE-BLUE BACKLIT LCD WINDOW ==================== -->
    <g clip-path={`url(#${uid}-lcd-clip)`}>
      <rect x="38" y="142" width="160" height="75" fill={finishStyle.lcd} />

      <!-- Internal Crisp LCD Structural Lines (clean spacing between clock, speed, gear & fuel) -->
      <line x1="60" y1="155.5" x2="138" y2="155.5" stroke="#0f172a" stroke-width="0.85" opacity="0.52" />
      <line x1="134" y1="143" x2="156" y2="198" stroke="#0f172a" stroke-width="0.85" opacity="0.52" />
      <line x1="113" y1="170" x2="144" y2="170" stroke="#0f172a" stroke-width="0.85" opacity="0.52" />
      <line x1="56" y1="186.5" x2="112" y2="186.5" stroke="#0f172a" stroke-width="0.85" opacity="0.48" />

      <!-- Top Header inside LCD: Mode Tag + Weather + Micro Clock (clear of diagonal divider & F) -->
      <text x="72" y="152" fill="#090e17" font-size="6.9" font-weight="900" letter-spacing="0.05em">
        {modeSpec.label}
      </text>
      <g transform="translate(101, 145) scale(0.3)">
        <path d={weatherSpec.path} fill="#090e17" opacity="0.84" />
      </g>
      <text
        x="110"
        y="152"
        fill="#090e17"
        font-size={Math.min(6.7, clockSize)}
        font-weight="800"
        style="font-family: {clockFontFamily};"
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>

      <!-- Giant Left-Center Slanted 7-Segment Speed Readout (ultra-crisp contrast) -->
      {#if useSeg7Speed}
        <g transform="translate(65, 158) skewX(-8) scale(0.49)">
          {#each speedSegDigits as d}
            <g transform={`translate(${d.dIdx * 32}, 0)`}>
              {#each SEG7_PATHS as seg}
                <path d={seg.d} fill="rgba(15,23,42,0.055)" />
                {#if d.litMap.includes(seg.id)}
                  <path d={seg.d} fill="#090e17" />
                {/if}
              {/each}
            </g>
          {/each}
        </g>
      {:else}
        <text
          x="86"
          y="182.5"
          fill="#090e17"
          font-size="25"
          font-weight="900"
          text-anchor="middle"
          style="font-family: {numFontFamily};"
        >
          {speedDisplay}
        </text>
      {/if}

      <text x="115" y="166.5" fill="#090e17" font-size="6.4" font-weight="800" font-style="italic">
        {isMph ? 'mph' : 'km/h'}
      </text>

      <!-- Odometer Readout below Speed -->
      {#if speedo.odometer}
        <text
          x="102"
          y="196.5"
          fill="#090e17"
          font-size="9.2"
          font-weight="800"
          font-style="italic"
          text-anchor="end"
          style="font-family: {clockFontFamily};"
        >
          {odoStr}
        </text>
        <text x="105" y="202" fill="#090e17" font-size="6.1" font-weight="800" font-style="italic">
          {distUnit}
        </text>
      {/if}

      <!-- Lower-Center GEAR Box (14-seg N or 7-Segment Digit + Battery/Cruise Mini Icon) -->
      {#if speedo.showGear}
        <text x="130" y="177.8" fill="#090e17" font-size="5.5" font-weight="900" text-anchor="middle" letter-spacing="0.06em">
          GEAR
        </text>
        {#if isNeutral}
          <g transform="translate(123.5, 180.5) skewX(-6) scale(0.41)">
            <path d="M 3.4 3.6 L 3.4 50.4 L 8.4 45.8 L 8.4 13.5 L 23.6 46.2 L 23.6 50.4 L 28.6 50.4 L 28.6 3.6 L 23.6 8.2 L 23.6 37.5 L 8.4 4.8 Z" fill="#090e17" />
          </g>
        {:else}
          <g transform="translate(123.5, 180.5) skewX(-6) scale(0.41)">
            {#each SEG7_PATHS as seg}
              <path d={seg.d} fill="rgba(15,23,42,0.05)" />
              {#if gearSegs.includes(seg.id)}
                <path d={seg.d} fill="#090e17" />
              {/if}
            {/each}
          </g>
        {/if}
        <!-- Status Mini Icon inside LCD (Cruise / Battery / Engine) -->
        <g transform="translate(140, 190.5) scale(0.37)">
          <path
            d={vehicle.cruise
              ? DASH_ICONS['cruise-on'].path
              : engineWarn
                ? DASH_ICONS['check-engine'].path
                : DASH_ICONS['battery-low'].path}
            fill={vehicle.cruise ? '#15803d' : engineWarn || battWarn ? '#b91c1c' : 'rgba(15,23,42,0.42)'}
          />
        </g>
      {/if}

      <!-- Right Angled 5-Block Fuel Gauge + Graduated Height-Scale Guide Rail (F -> E, 1:1 Photo 5) -->
      {#if speedo.showFuel}
        <text x="142.5" y="151.5" fill="#090e17" font-size="6.4" font-weight="900">F</text>
        <!-- Slanted Graduated Level Guide Line + 6 Height Indicator Ticks -->
        <line
          x1={retroFuelRail.xTop}
          y1={retroFuelRail.yTop}
          x2={retroFuelRail.xBot}
          y2={retroFuelRail.yBot}
          stroke="#090e17"
          stroke-width="1.05"
          stroke-linecap="round"
        />
        {#each retroFuelTicks as tk}
          <line
            x1={tk.x1}
            y1={tk.y1}
            x2={tk.x2}
            y2={tk.y2}
            stroke="#090e17"
            stroke-width={tk.isMajor ? '1.05' : '0.75'}
            stroke-linecap="round"
            opacity={tk.isMajor ? 0.95 : 0.72}
          />
        {/each}

        <g transform="translate(147.5, 165.5) scale(0.34)">
          <path d={DASH_ICONS['fuel-low'].path} fill={fuelCrit && blinkPhase ? '#dc2626' : '#090e17'} />
        </g>
        <text x="159.5" y="187.5" fill={fuelCrit ? '#dc2626' : '#090e17'} font-size="6.4" font-weight="900">E</text>

        <!-- 5 Slanted Right-Edge Fuel Segments aligned along the graduated height rail -->
        {#each retroFuelPolys as fp}
          <polygon
            points={fp.points}
            fill={fp.fIdx < fuelLit ? (fuelCrit && fp.fIdx === 0 ? '#dc2626' : '#090e17') : 'rgba(15,23,42,0.12)'}
          />
        {/each}
      {/if}
      <!-- Subtle top inset depth inside trapezoid LCD recess -->
      <rect x="40" y="143" width="156" height="6" fill={`url(#${uid}-lcd-inset)`} pointer-events="none" />
    </g>

    <!-- Crisp Recessed Trapezoid LCD Window Frame Border -->
    <path
      d="M 72 143 L 164 143 L 195 178 A 94 94 0 0 1 41 178 Z"
      fill="none"
      stroke="#06090e"
      stroke-width="1.9"
    />

    <!-- Recessed Deep-Dish Wall Overhang Depth Vignette + Curved Anti-Reflective Sapphire Sheen -->
    <circle cx={CX} cy={CY} r="96.5" fill={`url(#${uid}-well-depth)`} pointer-events="none" />
    <path
      d="M 42 78 A 86 86 0 0 1 178 55 A 102 102 0 0 0 42 78 Z"
      fill={`url(#${uid}-glass-sheen)`}
      pointer-events="none"
    />
  </svg>
</div>
