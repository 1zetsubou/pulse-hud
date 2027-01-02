<script lang="ts" module>
  let motoLcdUid = 0;

  interface LcdRpmSeg {
    idx: number;
    pct: number;
    poly: string;
    isRedline: boolean;
  }

  interface LcdRpmLabel {
    text: string;
    x: number;
    y: number;
    isRed: boolean;
  }

  function evalLcdCurve(u: number): { x: number; y: number; tx: number; ty: number } {
    // Smooth elbow curve: 0..0.44 rises bottom-left -> top-left knee; 0.44..1 sweeps gently across top
    if (u <= 0.44) {
      const t = u / 0.44;
      const omt = 1 - t;
      const p0x = 42, p0y = 114;
      const p1x = 58, p1y = 50;
      const p2x = 124, p2y = 44;
      const x = omt * omt * p0x + 2 * omt * t * p1x + t * t * p2x;
      const y = omt * omt * p0y + 2 * omt * t * p1y + t * t * p2y;
      const dx = 2 * omt * (p1x - p0x) + 2 * t * (p2x - p1x);
      const dy = 2 * omt * (p1y - p0y) + 2 * t * (p2y - p1y);
      const len = Math.hypot(dx, dy) || 1;
      return { x, y, tx: dx / len, ty: dy / len };
    }
    const t = (u - 0.44) / 0.56;
    const omt = 1 - t;
    const p0x = 124, p0y = 44;
    const p1x = 204, p1y = 37;
    const p2x = 282, p2y = 39;
    const x = omt * omt * p0x + 2 * omt * t * p1x + t * t * p2x;
    const y = omt * omt * p0y + 2 * omt * t * p1y + t * t * p2y;
    const dx = 2 * omt * (p1x - p0x) + 2 * t * (p2x - p1x);
    const dy = 2 * omt * (p1y - p0y) + 2 * t * (p2y - p1y);
    const len = Math.hypot(dx, dy) || 1;
    return { x, y, tx: dx / len, ty: dy / len };
  }

  function buildLcdRpmGeometry(): {
    segments: LcdRpmSeg[];
    labels: LcdRpmLabel[];
    blueRail: string;
    redRail: string;
  } {
    const COUNT = 28;
    const segments: LcdRpmSeg[] = [];

    for (let i = 0; i < COUNT; i++) {
      const u0 = i / COUNT;
      const u1 = (i + 0.72) / COUNT;
      const a = evalLcdCurve(u0);
      const b = evalLcdCurve(u1);
      // Outward normal points up/left from curve (tx, ty) -> (ty, -tx)
      const anx = a.ty;
      const any = -a.tx;
      const bnx = b.ty;
      const bny = -b.tx;

      // Chunky bars at bottom-left tapering crisply along the upper straightaway
      const thickA = 20 - 10.5 * Math.pow(u0, 0.72);
      const thickB = 20 - 10.5 * Math.pow(u1, 0.72);

      // Slight forward racing slant on upper segments
      const slant = 2.6 * u0;
      const ox0 = a.x;
      const oy0 = a.y;
      const ox1 = b.x;
      const oy1 = b.y;
      const ix0 = a.x - anx * thickA - a.tx * slant;
      const iy0 = a.y - any * thickA - a.ty * slant;
      const ix1 = b.x - bnx * thickB - b.tx * slant;
      const iy1 = b.y - bny * thickB - b.ty * slant;

      segments.push({
        idx: i,
        pct: i / (COUNT - 1),
        poly: `${ox0.toFixed(1)},${oy0.toFixed(1)} ${ox1.toFixed(1)},${oy1.toFixed(1)} ${ix1.toFixed(1)},${iy1.toFixed(1)} ${ix0.toFixed(1)},${iy0.toFixed(1)}`,
        isRedline: i >= 20,
      });
    }

    // Outer cyan rail (0..8 -> u 0..0.70) and crimson redline rail (9..12 -> u 0.71..1.0)
    const railPts = (uStart: number, uEnd: number, steps: number): string => {
      const pts: string[] = [];
      for (let s = 0; s <= steps; s++) {
        const u = uStart + (uEnd - uStart) * (s / steps);
        const p = evalLcdCurve(u);
        const nx = p.ty;
        const ny = -p.tx;
        pts.push(`${(p.x + nx * 5.2).toFixed(1)},${(p.y + ny * 5.2).toFixed(1)}`);
      }
      return `M ${pts.join(' L ')}`;
    };

    const labels: LcdRpmLabel[] = [];
    for (let k = 0; k <= 12; k++) {
      const u = k / 12;
      const p = evalLcdCurve(u);
      const nx = p.ty;
      const ny = -p.tx;
      const dist = k <= 4 ? 14.5 : 13.5;
      labels.push({
        text: String(k),
        x: Number((p.x + nx * dist).toFixed(1)),
        y: Number((p.y + ny * dist).toFixed(1)),
        isRed: k >= 9,
      });
    }

    return {
      segments,
      labels,
      blueRail: railPts(0, 0.7, 26),
      redRail: railPts(0.715, 1.0, 14),
    };
  }

  const LCD_RPM_GEO = buildLcdRpmGeometry();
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
    accentColor = '#0ea5e9',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `mlcd-${++motoLcdUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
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

  const phys = createSpeedoPhysics('s2000');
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
  const clockSize = $derived(Number((14.5 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'digital'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customBar = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  const finishStyle = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return { shell: `url(#${uid}-bezel-dark)`, screen: '#010203', border: 'rgba(255,255,255,0.12)', light: false };
      case 'glass':
        return { shell: 'rgba(12,16,24,0.82)', screen: 'rgba(3,5,9,0.82)', border: 'rgba(255,255,255,0.22)', light: false };
      case 'light':
        return { shell: '#cbd5e1', screen: '#e9eff6', border: 'rgba(15,23,42,0.22)', light: true };
      case 'carbon':
        return { shell: `url(#${uid}-carbon)`, screen: '#020305', border: 'rgba(255,255,255,0.16)', light: false };
      case 'brushed':
        return { shell: `url(#${uid}-brushed)`, screen: '#020305', border: 'rgba(226,232,240,0.34)', light: false };
      case 'frosted':
        return { shell: 'rgba(210,222,236,0.82)', screen: 'rgba(232,240,248,0.9)', border: 'rgba(255,255,255,0.55)', light: true };
      case 'neon':
        return { shell: `url(#${uid}-bezel-oled)`, screen: '#010204', border: customGlow || accentColor || '#0ea5e9', light: false };
      case 'wood':
        return { shell: `url(#${uid}-wood)`, screen: '#0a0705', border: 'rgba(214,166,112,0.42)', light: false };
      default:
        return { shell: `url(#${uid}-bezel-oled)`, screen: '#020305', border: 'rgba(255,255,255,0.14)', light: false };
    }
  });

  const screenFill = $derived(customFace || finishStyle.screen);
  const screenIsLight = $derived(customFace ? isLightHex(customFace) : finishStyle.light);
  const primaryInk = $derived(customNumbers || (screenIsLight ? '#0f172a' : '#f8fafc'));
  const ghostInk = $derived(screenIsLight ? 'rgba(15,23,42,0.06)' : 'rgba(255,255,255,0.042)');
  const railAccent = $derived(customGlow || '#0ea5e9');
  const activeBarColor = $derived(customBar || (screenIsLight ? '#0f172a' : '#f8fafc'));

  const litRpmBars = $derived(smoothRpm <= 0.004 ? 0 : Math.round(clamp(smoothRpm, 0, 1) * LCD_RPM_GEO.segments.length));
  const isRedline = $derived(smoothRpm >= 0.84);
  const shiftFlash = $derived(speedo.shiftLight && isRedline && blinkPhase);

  // Fuel segments (5 curved segments left F -> right E; rightmost is red reserve)
  const fuelRatio = $derived(clamp(smoothFuel / 100, 0, 1));
  const fuelLitCount = $derived(smoothFuel <= 2 ? 0 : Math.max(1, Math.round(fuelRatio * 5)));
  const fuelCrit = $derived(smoothFuel <= 19);
  const fuelRange = $derived(Math.round(smoothFuel * 4.4 * (isMph ? 0.621371 : 1)));

  // Integrated in-display NOS gauge (bottom-right OLED bay mirroring bottom-left Fuel)
  const showNos = $derived(!compact && vehicle.hasNitro === true);
  const nosPct = $derived(Math.round(clamp(vehicle.nitro ?? 0, 0, 100)));
  const nosLitCount = $derived(nosPct <= 0 ? 0 : Math.max(1, Math.round((nosPct / 100) * 5)));
  const nosBoost = $derived(showNos && vehicle.nitroActive === true && nosPct > 0);
  const nosLow = $derived(nosPct > 0 && nosPct <= 20);
  const nosColor = $derived(nosBoost ? '#c084fc' : nosLow ? '#ef4444' : railAccent);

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
  const odoValue = $derived(
    (vehicle.odoKm * (isMph ? 0.621371 : 1)).toFixed(1).padStart(7, '0')
  );

  const speedSegDigits = $derived(
    [0, 1, 2].map((dIdx) => ({
      dIdx,
      litMap: SEG7_MAP[speedStr[dIdx]] ?? '',
    }))
  );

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
    viewBox="-8 -7 376 200"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[164px] w-[308px] overflow-visible'}
    aria-label="Street LCD Motorcycle Speedometer"
  >
    <defs>
      <!-- Outer Tall Protective Housing Barrel Skirt (physical 3D height) -->
      <linearGradient id={`${uid}-lcd-skirt`} x1="12%" y1="4%" x2="88%" y2="96%">
        <stop offset="0%" stop-color="#3b414d" />
        <stop offset="35%" stop-color="#191d24" />
        <stop offset="76%" stop-color="#080a0e" />
        <stop offset="100%" stop-color="#1a1f28" />
      </linearGradient>

      <!-- Outer Chamfer Bevel catching crisp top-left light -->
      <linearGradient id={`${uid}-lcd-chamfer`} x1="10%" y1="0%" x2="90%" y2="100%">
        <stop offset="0%" stop-color="#616a79" />
        <stop offset="28%" stop-color="#2b303a" />
        <stop offset="70%" stop-color="#111419" />
        <stop offset="100%" stop-color="#262c35" />
      </linearGradient>

      <!-- Raised Matte Protective Top Bezel Frame -->
      <linearGradient id={`${uid}-bezel-oled`} x1="12%" y1="6%" x2="88%" y2="94%">
        <stop offset="0%" stop-color="#333944" />
        <stop offset="38%" stop-color="#1c2028" />
        <stop offset="74%" stop-color="#12151b" />
        <stop offset="100%" stop-color="#222730" />
      </linearGradient>

      <linearGradient id={`${uid}-bezel-dark`} x1="12%" y1="6%" x2="88%" y2="94%">
        <stop offset="0%" stop-color="#1f242c" />
        <stop offset="50%" stop-color="#0d1015" />
        <stop offset="100%" stop-color="#181c23" />
      </linearGradient>

      <!-- REVERSED Lighting Deep-Dish Recessed Inner Wall (protects sunken OLED screen!) -->
      <linearGradient id={`${uid}-lcd-well`} x1="10%" y1="4%" x2="90%" y2="96%">
        <stop offset="0%" stop-color="#020304" />
        <stop offset="40%" stop-color="#090c11" />
        <stop offset="76%" stop-color="#262d38" />
        <stop offset="100%" stop-color="#485263" />
      </linearGradient>

      <!-- Top/Left Recessed Wall Overhang Rim Shade on Sunken OLED Glass -->
      <linearGradient id={`${uid}-overhang-top`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#000000" stop-opacity="0.62" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0" />
      </linearGradient>
      <linearGradient id={`${uid}-overhang-left`} x1="0%" y1="0%" x2="100%" y2="0%">
        <stop offset="0%" stop-color="#000000" stop-opacity="0.52" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0" />
      </linearGradient>

      <linearGradient id={`${uid}-glass-sheen`} x1="0%" y1="0%" x2="72%" y2="85%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity="0.068" />
        <stop offset="34%" stop-color="#ffffff" stop-opacity="0.014" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>

      <linearGradient id={`${uid}-brushed`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#586477" />
        <stop offset="45%" stop-color="#1e293b" />
        <stop offset="100%" stop-color="#475569" />
      </linearGradient>

      <pattern id={`${uid}-carbon`} width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#101318" />
        <rect width="3" height="3" fill="#1a1f27" />
        <rect x="3" y="3" width="3" height="3" fill="#1a1f27" />
      </pattern>

      <linearGradient id={`${uid}-wood`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#4e3019" />
        <stop offset="50%" stop-color="#2e1b0d" />
        <stop offset="100%" stop-color="#5d3a1f" />
      </linearGradient>

      <radialGradient id={`${uid}-sensor`} cx="40%" cy="35%" r="60%">
        <stop offset="0%" stop-color="#525866" />
        <stop offset="70%" stop-color="#2b303a" />
        <stop offset="100%" stop-color="#181b21" />
      </radialGradient>

      <clipPath id={`${uid}-screen-clip`}>
        <rect x="9" y="9" width="342" height="166" rx="10.5" />
      </clipPath>
    </defs>

    <!-- ==================== DEEP-DISH PROTECTIVE 3D BEZEL HOUSING & SUNKEN OLED PANEL ==================== -->
    <!-- Layer 1: Extruded Outer Protective Chassis Skirt (elevated down-right depth) -->
    <rect x="-2.5" y="1" width="367.5" height="189.5" rx="18" fill="#050608" />
    <rect x="-3" y="0" width="367" height="188.5" rx="17.5" fill={`url(#${uid}-lcd-skirt)`} stroke="#06080b" stroke-width="1.1" />

    <!-- Layer 2: Outer Chamfered Top-Left Highlight Lip -->
    <rect
      x="-3.5"
      y="-2.5"
      width="367"
      height="188"
      rx="17"
      fill={`url(#${uid}-lcd-chamfer)`}
      stroke={speedo.finish === 'neon' ? finishStyle.border : '#06080c'}
      stroke-width={speedo.finish === 'neon' ? '2.2' : '1.1'}
    />

    <!-- Layer 3: Raised Matte Protective Top Bezel Crown -->
    <rect x="-1" y="0" width="362" height="183" rx="15" fill={finishStyle.shell} />

    <!-- Layer 4: Recessed Sloped Inner Protective Wall (reversed lighting -> sunken OLED glass depth!) -->
    <rect x="4.5" y="5" width="351" height="173" rx="13" fill={`url(#${uid}-lcd-well)`} stroke="#030406" stroke-width="0.9" />

    <!-- Layer 5: True Pitch-Black Sunken OLED LCD Panel -->
    <rect
      x="9"
      y="9"
      width="342"
      height="166"
      rx="10.5"
      fill={screenFill}
      stroke={screenIsLight ? 'rgba(15,23,42,0.14)' : 'rgba(255,255,255,0.045)'}
      stroke-width="0.85"
    />

    <!-- Top Turn Signals (Hollow Moto Green Arrows) -->
    {#if speedo.showLamps}
      <polygon
        points="24,25 32,18 32,22 40,22 40,28 32,28 32,32"
        fill={leftIndOn ? '#22c55e' : 'none'}
        stroke={leftIndOn ? '#4ade80' : screenIsLight ? 'rgba(22,163,74,0.3)' : 'rgba(34,197,94,0.34)'}
        stroke-width="1.6"
        stroke-linejoin="round"
      />
      <polygon
        points="336,25 328,18 328,22 320,22 320,28 328,28 328,32"
        fill={rightIndOn ? '#22c55e' : 'none'}
        stroke={rightIndOn ? '#4ade80' : screenIsLight ? 'rgba(22,163,74,0.3)' : 'rgba(34,197,94,0.34)'}
        stroke-width="1.6"
        stroke-linejoin="round"
      />
    {/if}

    <!-- Left Ambient Sensor Circle & Amber Shift/Warning LED -->
    <circle cx="30" cy="57" r="9.2" fill={`url(#${uid}-sensor)`} stroke="#717887" stroke-width="1.25" />
    <circle
      cx="49"
      cy="44"
      r="4.9"
      fill={shiftFlash ? '#ff2a20' : isRedline ? '#f97316' : engineWarn ? '#f59e0b' : 'rgba(249,115,22,0.28)'}
    />
    {#if speedo.glow && (shiftFlash || isRedline)}
      <circle cx="49" cy="44" r="8" fill="#ff3b30" opacity="0.24" />
    {/if}

    <!-- Sweeping Curved RPM Tachometer (0..12 x1000r/min) -->
    {#if speedo.showRpm}
      <text
        x="79"
        y="25"
        fill={screenIsLight ? '#475569' : '#cbd5e1'}
        font-size="8.2"
        font-weight="700"
        font-style="italic"
        text-anchor="middle"
      >
        x1000r/min
      </text>

      <!-- Outer Cyan & Redline Guide Rails -->
      <path d={LCD_RPM_GEO.blueRail} fill="none" stroke={railAccent} stroke-width="2.3" stroke-linecap="round" />
      <path d={LCD_RPM_GEO.redRail} fill="none" stroke="#ef4444" stroke-width="2.5" stroke-linecap="round" />

      <!-- RPM Numerals 0..12 -->
      {#if speedo.ticks !== 'none'}
        {#each LCD_RPM_GEO.labels as lbl, idx}
          {#if speedo.ticks === 'all' || idx % 2 === 0}
            <text
              x={lbl.x}
              y={lbl.y}
              fill={lbl.isRed ? '#ef4444' : primaryInk}
              font-size="10.2"
              font-weight="800"
              font-style="italic"
              text-anchor="middle"
              dominant-baseline="central"
              style="font-family: {numFontFamily};"
            >
              {lbl.text}
            </text>
          {/if}
        {/each}
      {/if}

      <!-- 28 Segmented Curved LCD RPM Bars -->
      {#each LCD_RPM_GEO.segments as seg}
        {#if seg.idx < litRpmBars && speedo.glow}
          <polygon
            points={seg.poly}
            fill={seg.isRedline ? '#ef4444' : railAccent}
            opacity="0.28"
            stroke={seg.isRedline ? '#ef4444' : railAccent}
            stroke-width="2.4"
            stroke-linejoin="round"
          />
        {/if}
        <polygon
          points={seg.poly}
          fill={seg.idx < litRpmBars ? (seg.isRedline ? '#ef4444' : activeBarColor) : ghostInk}
          opacity={seg.idx < litRpmBars ? (shiftFlash && seg.isRedline ? 0.65 : 1) : 1}
        />
      {/each}
    {/if}

    <!-- Middle Telltale Icon Row (Service/Cruise, Neutral N, High Beam, Check Engine, Battery, Lights) -->
    {#if speedo.showLamps}
      <g transform="translate(130, 62.5)">
        <!-- Cruise / Wrench -->
        <g transform="translate(0, 0) scale(0.55)">
          <path
            d={vehicle.cruise ? DASH_ICONS['cruise-on'].path : DASH_ICONS['drivetrain-fault'].path}
            fill={vehicle.cruise ? '#22c55e' : engineWarn ? '#f59e0b' : ghostInk}
          />
        </g>
        <!-- Neutral Green N -->
        <text
          x="25"
          y="10.5"
          fill={isNeutral ? '#22c55e' : screenIsLight ? 'rgba(22,163,74,0.22)' : 'rgba(34,197,94,0.22)'}
          font-size="12.5"
          font-weight="900"
          text-anchor="middle"
        >
          N
        </text>
        <!-- High Beam Blue -->
        <g transform="translate(38, 0) scale(0.55)">
          <path
            d={DASH_ICONS['high-beam'].path}
            fill={vehicle.lights === 2 ? DASH_TONE_HEX.blue : ghostInk}
          />
        </g>
        <!-- Check Engine Amber -->
        <g transform="translate(57, 0) scale(0.55)">
          <path
            d={DASH_ICONS['check-engine'].path}
            fill={engineWarn ? '#f59e0b' : ghostInk}
          />
        </g>
        <!-- Battery / Oil Red -->
        <g transform="translate(76, 0) scale(0.55)">
          <path
            d={DASH_ICONS['battery-low'].path}
            fill={battWarn ? '#ef4444' : ghostInk}
          />
        </g>
        <!-- Position / Low Beam Green -->
        <g transform="translate(95, 0) scale(0.55)">
          <path
            d={DASH_ICONS['parking-lights'].path}
            fill={vehicle.lights >= 1 ? '#22c55e' : ghostInk}
          />
        </g>
      </g>
    {/if}

    <!-- Top-Right Weather + Digital Clock (blinking colon) -->
    <g transform="translate(248, 63)">
      <g transform="translate(0, 1) scale(0.47)">
        <path d={weatherSpec.path} fill={weatherSpec.color} />
      </g>
      <text
        x="48"
        y="11"
        fill={primaryInk}
        font-size={clockSize}
        font-weight="800"
        text-anchor="middle"
        style="font-family: {clockFontFamily};"
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>
    </g>

    <!-- Center Giant Speed Readout (Crisp Slanted 7-Seg by default or User Font) -->
    {#if useSeg7Speed}
      <g transform="translate(120, 86) skewX(-6)">
        {#each speedSegDigits as d}
          <g transform={`translate(${d.dIdx * 36}, 0) scale(0.94)`}>
            {#each SEG7_PATHS as seg}
              <path d={seg.d} fill={ghostInk} />
              {#if d.litMap.includes(seg.id)}
                <path d={seg.d} fill={primaryInk} />
              {/if}
            {/each}
          </g>
        {/each}
      </g>
    {:else}
      <text
        x="172"
        y="128"
        fill={primaryInk}
        font-size="48"
        font-weight="800"
        text-anchor="middle"
        style="font-family: {numFontFamily};"
      >
        {speedDisplay}
      </text>
    {/if}

    <!-- Speed Unit & Drive Mode Badge -->
    <text
      x="229"
      y="126"
      fill={screenIsLight ? '#334155' : '#cbd5e1'}
      font-size="10.2"
      font-weight="800"
      font-style="italic"
    >
      {isMph ? 'mph' : 'km/h'}
    </text>
    <g transform="translate(228, 96)">
      <g transform="scale(0.42)">
        <path d={modeSpec.path} fill={modeSpec.color} />
      </g>
      <text x="12" y="8" fill={modeSpec.color} font-size="7.6" font-weight="800" letter-spacing="0.06em">
        {modeSpec.label}
      </text>
    </g>

    <!-- Right-Side Amber 7-Segment GEAR Indicator -->
    {#if speedo.showGear}
      <text
        x="312"
        y="94"
        fill="#f97316"
        font-size="9.5"
        font-weight="800"
        text-anchor="middle"
        letter-spacing="0.06em"
      >
        GEAR
      </text>
      <g transform="translate(298, 98) skewX(-5) scale(0.83)">
        {#each SEG7_PATHS as seg}
          <path d={seg.d} fill={ghostInk} />
          {#if gearSegs.includes(seg.id)}
            <path d={seg.d} fill={isNeutral ? '#22c55e' : isRedline ? '#ef4444' : '#f97316'} />
          {/if}
        {/each}
      </g>
    {/if}

    <!-- Bottom-Left Curved Fuel Gauge (F [pump] E + 5 Curved Blue/Red Segments + Cyan Bracket) -->
    {#if speedo.showFuel}
      <g>
        <!-- Cyan outer L-bracket -->
        <path
          d="M 28 134 L 28 144 Q 28 160 44 160 L 106 160"
          fill="none"
          stroke={railAccent}
          stroke-width="2.2"
          stroke-linecap="round"
        />
        <text x="66" y="141" fill={primaryInk} font-size="10.5" font-weight="800" text-anchor="middle">F</text>
        <g transform="translate(76, 131) scale(0.48)">
          <path d={DASH_ICONS['fuel-low'].path} fill={fuelCrit && blinkPhase ? '#ef4444' : '#f97316'} />
        </g>
        <text x="98" y="141" fill={primaryInk} font-size="10.5" font-weight="800" text-anchor="middle">E</text>

        <!-- 5 Curved Fuel Segments (Left=Full 4 cyan-blue -> Right=Empty 1 red reserve) -->
        <!-- Seg 5 (Top-left Full) -->
        <polygon points="34,134 56,134 56,143 34,144" fill={fuelLitCount >= 5 ? railAccent : ghostInk} />
        <!-- Seg 4 (Corner Curve) -->
        <polygon points="35,146 58,145 64,155 43,155" fill={fuelLitCount >= 4 ? railAccent : ghostInk} />
        <!-- Seg 3 -->
        <polygon points="65,147 75,147 75,155 66,155" fill={fuelLitCount >= 3 ? railAccent : ghostInk} />
        <!-- Seg 2 -->
        <polygon points="78,147 88,147 88,155 78,155" fill={fuelLitCount >= 2 ? railAccent : ghostInk} />
        <!-- Seg 1 (Red Reserve near E) -->
        <polygon
          points="91,147 103,147 103,155 91,155"
          fill={fuelLitCount >= 1 ? (fuelCrit && !blinkPhase ? 'rgba(239,68,68,0.3)' : '#ef4444') : ghostInk}
        />

        <!-- Compact % or Range Readout -->
        <text
          x="68"
          y="169"
          fill={fuelCrit ? '#ef4444' : screenIsLight ? '#475569' : '#94a3b8'}
          font-size="7.2"
          font-weight="700"
          text-anchor="middle"
        >
          {speedo.fuelDisplay === 'range' ? `${fuelRange} ${isMph ? 'mi' : 'km'}` : `${Math.round(smoothFuel)}%`}
        </text>
      </g>
    {/if}

    <!-- Bottom-Center TOTAL / TRIP Odometer -->
    {#if speedo.odometer}
      <text x="116" y="151" fill={screenIsLight ? '#475569' : '#cbd5e1'} font-size="6.8" font-weight="800">TOTAL</text>
      <text x="116" y="160" fill={screenIsLight ? '#64748b' : '#64748b'} font-size="6.8" font-weight="700">TRIP</text>
      <text
        x="186"
        y="161"
        fill={primaryInk}
        font-size="17.5"
        font-weight="800"
        text-anchor="middle"
        letter-spacing="0.06em"
        style="font-family: {clockFontFamily};"
      >
        {odoValue}
      </text>
      <text x="234" y="161" fill={screenIsLight ? '#475569' : '#cbd5e1'} font-size="7.4" font-weight="700" font-style="italic">
        {isMph ? 'mile' : 'km'}
      </text>
    {/if}

    <!-- Bottom-Right Smooth Curved Cyan Accent Rail (mirrors left Fuel curve) + Integrated OLED NOS Bar -->
    <path
      d="M 258 160 L 311 160 Q 323 160 331 151 L 337 143"
      fill="none"
      stroke={showNos && nosBoost ? '#c084fc' : railAccent}
      stroke-width="2.2"
      stroke-linecap="round"
      stroke-linejoin="round"
    />
    {#if showNos}
      <g>
        <!-- 5 Smooth Street LCD NOS Segments curving cleanly into the rounded bottom-right rail -->
        <rect x="260" y="149" width="10" height="7.5" rx="1.2" fill={nosLitCount >= 1 ? nosColor : ghostInk} class={nosBoost ? 'animate-pulse-warn' : ''} />
        <rect x="272.5" y="149" width="10" height="7.5" rx="1.2" fill={nosLitCount >= 2 ? nosColor : ghostInk} class={nosBoost ? 'animate-pulse-warn' : ''} />
        <rect x="285" y="149" width="10" height="7.5" rx="1.2" fill={nosLitCount >= 3 ? nosColor : ghostInk} class={nosBoost ? 'animate-pulse-warn' : ''} />
        <rect x="297.5" y="149" width="10" height="7.5" rx="1.2" fill={nosLitCount >= 4 ? nosColor : ghostInk} class={nosBoost ? 'animate-pulse-warn' : ''} />
        <path
          d="M 310.5 149 L 313 149 Q 319.5 149 324.4 144.2 L 326.8 141.6 L 332.2 146.2 L 329.6 149.2 Q 323.5 156.5 313.5 156.5 L 310.5 156.5 Z"
          fill={nosLitCount >= 5 ? (nosBoost ? '#c084fc' : '#38bdf8') : ghostInk}
          class={nosBoost ? 'animate-pulse-warn' : ''}
        />

        {#if speedo.showNitroLabel}
          <text
            x="261"
            y="169"
            fill={nosColor}
            font-size="7.2"
            font-weight="900"
            letter-spacing="0.06em"
          >
            {nosBoost ? 'BOOST' : 'NOS'}
          </text>
          <text
            x="315"
            y="169"
            fill={nosLow ? '#ef4444' : primaryInk}
            font-size="7.4"
            font-weight="800"
            text-anchor="end"
            class="tabular-nums"
          >
            {nosPct}%
          </text>
        {/if}
      </g>
    {/if}

    <!-- Recessed Inner Bezel Overhang Shade + Subtle Anti-Reflective OLED Glass Sheen -->
    <g clip-path={`url(#${uid}-screen-clip)`} pointer-events="none">
      <rect x="9" y="9" width="342" height="10" fill={`url(#${uid}-overhang-top)`} />
      <rect x="9" y="9" width="9" height="166" fill={`url(#${uid}-overhang-left)`} />
      <path d="M 9 9 L 351 9 L 351 48 Q 185 70 9 102 Z" fill={`url(#${uid}-glass-sheen)`} />
    </g>
  </svg>
</div>
