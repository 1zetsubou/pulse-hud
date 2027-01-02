<script lang="ts" module>
  let motoTriumphUid = 0;

  // Left Analog Speedometer Dial Center
  const CX = 102;
  const CY = 112;
  const SPD_START = 74; // ~5:30 o'clock (0 km/h — clean separation from lower-right N/Fuel/Hazard/Turn bay)
  const SPD_SWEEP = 210; // sweeps clockwise around left -> top (284° = max speed)

  // Right LCD Wing Curved RPM Arch Center (bottom-left of LCD bay so RPM wraps OVER & RIGHT of Gear digit, 1:1 Triumph Speed 400)
  const ARC_X = 128;
  const ARC_Y = 164;

  function polar(r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [CX + r * Math.cos(rad), CY + r * Math.sin(rad)];
  }

  function arcPolar(r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [ARC_X + r * Math.cos(rad), ARC_Y + r * Math.sin(rad)];
  }

  function arcD(r: number, a0: number, a1: number): string {
    const [x0, y0] = polar(r, a0);
    const [x1, y1] = polar(r, a1);
    const large = Math.abs(a1 - a0) > 180 ? 1 : 0;
    return `M ${x0.toFixed(2)} ${y0.toFixed(2)} A ${r} ${r} 0 ${large} 1 ${x1.toFixed(2)} ${y1.toFixed(2)}`;
  }

  // 1:1 Triumph Speed 400 Curved RPM Arch (0 at bottom-right sweeping UP & LEFT over Gear to 12 + tapered top redline wedge)
  function buildTriumphWingGeo(): {
    bars: { idx: number; poly: string; isRed: boolean }[];
    redWedgePoly: string;
    innerArcPath: string;
    outerArcPath: string;
    divArcPath: string;
    odoBoxPath: string;
    tickMarks: { x1: number; y1: number; x2: number; y2: number; isRed: boolean }[];
    labels: { val: string; x: number; y: number; isRed: boolean }[];
    fuelBlocks: { idx: number; poly: string }[];
  } {
    const COUNT = 22; // 0..10k crisp curved radial bars (10..12k uses the signature bold tapered cap wedge + 2 upper bars)
    const A_START = -10; // 0 RPM (bottom-right, generous clearance above bottom LCD border)
    const A_END = -58; // 12k RPM (top-left)
    const R_IN = 74;
    const R_OUT = 88;
    const bars: { idx: number; poly: string; isRed: boolean }[] = [];

    for (let i = 0; i < COUNT; i++) {
      const a0 = A_START + (i / COUNT) * (A_END - A_START);
      const a1 = A_START + ((i + 0.68) / COUNT) * (A_END - A_START);
      const [ix0, iy0] = arcPolar(R_IN, a0);
      const [ox0, oy0] = arcPolar(R_OUT, a0);
      const [ox1, oy1] = arcPolar(R_OUT, a1);
      const [ix1, iy1] = arcPolar(R_IN, a1);
      bars.push({
        idx: i,
        poly: `${ix0.toFixed(1)},${iy0.toFixed(1)} ${ox0.toFixed(1)},${oy0.toFixed(1)} ${ox1.toFixed(1)},${oy1.toFixed(1)} ${ix1.toFixed(1)},${iy1.toFixed(1)}`,
        isRed: i >= 18,
      });
    }

    // Iconic Triumph solid tapered top-left redline wedge cap above 12k (-60° -> -71°)
    const [wIn0x, wIn0y] = arcPolar(R_IN, -60);
    const [wOut0x, wOut0y] = arcPolar(R_OUT, -60);
    const [wOut1x, wOut1y] = arcPolar(R_OUT + 1.5, -70);
    const [wIn1x, wIn1y] = arcPolar(R_IN + 5.5, -70);
    const redWedgePoly = `${wIn0x.toFixed(1)},${wIn0y.toFixed(1)} ${wOut0x.toFixed(1)},${wOut0y.toFixed(1)} ${wOut1x.toFixed(1)},${wOut1y.toFixed(1)} ${wIn1x.toFixed(1)},${wIn1y.toFixed(1)}`;

    // Inner & Outer thin curved RPM frame lines
    const [in0x, in0y] = arcPolar(R_IN - 1.5, A_START + 0.5);
    const [in1x, in1y] = arcPolar(R_IN - 1.5, A_END - 1);
    const innerArcPath = `M ${in0x.toFixed(1)} ${in0y.toFixed(1)} A ${R_IN - 1.5} ${R_IN - 1.5} 0 0 0 ${in1x.toFixed(1)} ${in1y.toFixed(1)}`;

    const [out0x, out0y] = arcPolar(R_OUT + 1.5, A_START + 0.5);
    const [out1x, out1y] = arcPolar(R_OUT + 1.5, A_END - 1);
    const outerArcPath = `M ${out0x.toFixed(1)} ${out0y.toFixed(1)} A ${R_OUT + 1.5} ${R_OUT + 1.5} 0 0 0 ${out1x.toFixed(1)} ${out1y.toFixed(1)}`;

    // Major ticks & numerals (0, 2, 4, 6, 8, 10, 12) curving neatly outside the arch
    const tickMarks = [0, 2, 4, 6, 8, 10, 12].map((val, i) => {
      const deg = A_START + (i / 6) * (A_END - A_START);
      const [x1, y1] = arcPolar(R_OUT + 1.5, deg);
      const [x2, y2] = arcPolar(R_OUT + 4.5, deg);
      return { x1, y1, x2, y2, isRed: val >= 10 };
    });

    const labels = [0, 2, 4, 6, 8, 10, 12].map((val, i) => {
      const deg = A_START + (i / 6) * (A_END - A_START);
      const [x, y] = arcPolar(R_OUT + 10.2, deg);
      return { val: String(val), x, y, isRed: val >= 10 };
    });

    // Smooth curved contour divider separating Left RPM/Gear Bay from Right ODO/TRIP/Fuel Bay (exact Photo 1 curvature)
    const [dBotX, dBotY] = arcPolar(106.5, -10);
    const [dTopX, dTopY] = arcPolar(106.5, -60);
    const divArcPath = `M ${dBotX.toFixed(1)} ${dBotY.toFixed(1)} A 106.5 106.5 0 0 0 ${dTopX.toFixed(1)} ${dTopY.toFixed(1)} L ${(dTopX + 2).toFixed(1)} 54`;

    // Framed rounded ODO/TRIP readout box hugging the curved contour on the left (1:1 Photo 1!)
    const [bTopX, bTopY] = arcPolar(110.5, -55);
    const [bBotX, bBotY] = arcPolar(110.5, -26);
    const odoBoxPath = `M ${bTopX.toFixed(1)} ${bTopY.toFixed(1)} L 311 69 Q 315 69 315 73 L 312.5 107.5 Q 312 111.5 308 112 L ${bBotX.toFixed(1)} ${bBotY.toFixed(1)} A 110.5 110.5 0 0 0 ${bTopX.toFixed(1)} ${bTopY.toFixed(1)} Z`;

    // Stepped-ramp 8-segment fuel gauge blocks parallel to bottom LCD edge (generous clearance for E, rail & F)
    const fuelBlocks: { idx: number; poly: string }[] = [];
    const F_COUNT = 8;
    for (let f = 0; f < F_COUNT; f++) {
      const t0 = f / F_COUNT;
      const t1 = (f + 0.78) / F_COUNT;
      const x0 = 247.5 + t0 * 50;
      const x1 = 247.5 + t1 * 50;
      const yBot0 = 138.0 - t0 * 2.2;
      const yBot1 = 138.0 - t1 * 2.2;
      const h0 = 5.2 + t0 * 3.2;
      const h1 = 5.2 + t1 * 3.2;
      fuelBlocks.push({
        idx: f,
        poly: `${x0.toFixed(1)},${(yBot0 - h0).toFixed(1)} ${x1.toFixed(1)},${(yBot1 - h1).toFixed(1)} ${x1.toFixed(1)},${yBot1.toFixed(1)} ${x0.toFixed(1)},${yBot0.toFixed(1)}`,
      });
    }

    return {
      bars,
      redWedgePoly,
      innerArcPath,
      outerArcPath,
      divArcPath,
      odoBoxPath,
      tickMarks,
      labels,
      fuelBlocks,
    };
  }

  const TRIUMPH_WING = buildTriumphWingGeo();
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
    accentColor = '#38bdf8',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `mtri-${++motoTriumphUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let lagSpeed = $state(0);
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

  const phys = createSpeedoPhysics('lfa');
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
      lagSpeed += (smoothSpeed - lagSpeed) * (1 - Math.exp(-rawDt * 9));

      const kSlow = 1 - Math.exp(-rawDt * 7);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      smoothCoolant += (tCool - smoothCoolant) * kSlow;
      const slowDone =
        Math.abs(tFuel - smoothFuel) < 0.05 &&
        Math.abs(tCool - smoothCoolant) < 0.05 &&
        Math.abs(smoothSpeed - lagSpeed) < 0.05;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
        smoothCoolant = tCool;
        lagSpeed = smoothSpeed;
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
      lagSpeed = phys.smoothSpeed;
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
  const maxDialSpeed = $derived(isMph ? 140 : 220);
  const speedUnitVal = $derived(Math.max(0, smoothSpeed * (isMph ? 2.23694 : 3.6)));
  const speedFrac = $derived(clamp(speedUnitVal / maxDialSpeed, 0, 1));
  const lagSpeedFrac = $derived(clamp((lagSpeed * (isMph ? 2.23694 : 3.6)) / maxDialSpeed, 0, 1));
  const speedNeedleDeg = $derived(SPD_START + speedFrac * SPD_SWEEP);
  const lagNeedleDeg = $derived(SPD_START + lagSpeedFrac * SPD_SWEEP);

  const speedTicks = $derived.by(() => {
    const majorCount = isMph ? 7 : 11;
    const subPerMajor = 2;
    const total = majorCount * subPerMajor;
    return Array.from({ length: total + 1 }, (_, i) => {
      const deg = SPD_START + (i / total) * SPD_SWEEP;
      const isMajor = i % subPerMajor === 0;
      const [x1, y1] = polar(isMajor ? 65.5 : 68.5, deg);
      const [x2, y2] = polar(74.8, deg);
      const [lx, ly] = polar(83.2, deg);
      return {
        x1,
        y1,
        x2,
        y2,
        lx,
        ly,
        isMajor,
        label: isMajor ? String((i / subPerMajor) * 20) : '',
      };
    });
  });

  const numFontFamily = $derived(
    speedo.numFont === 'default'
      ? "'Pulse BarlowCondensed', Inter, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'digital'] ?? SPEEDO_FONT_CSS.digital);
  const clockSize = $derived(Number((10.0 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'digital'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  const finishStyle = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return { bezel: `url(#${uid}-bezel-dark)`, dial: '#0c0e13', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'glass':
        return { bezel: `url(#${uid}-bezel-silver)`, dial: 'rgba(13,17,24,0.82)', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'light':
        return { bezel: `url(#${uid}-bezel-silver)`, dial: '#ebeff5', lcd: `url(#${uid}-lcd-ice)`, light: true };
      case 'carbon':
        return { bezel: `url(#${uid}-carbon)`, dial: '#0d1015', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'brushed':
        return { bezel: `url(#${uid}-bezel-silver)`, dial: '#12161d', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'frosted':
        return { bezel: `url(#${uid}-bezel-silver)`, dial: '#e3ebf4', lcd: `url(#${uid}-lcd-ice)`, light: true };
      case 'neon':
        return { bezel: `url(#${uid}-bezel-dark)`, dial: '#0a0d14', lcd: `url(#${uid}-lcd-ice)`, light: false };
      case 'wood':
        return { bezel: `url(#${uid}-wood)`, dial: '#15100c', lcd: `url(#${uid}-lcd-warm)`, light: false };
      default:
        return { bezel: `url(#${uid}-bezel-silver)`, dial: '#14171d', lcd: `url(#${uid}-lcd-ice)`, light: false };
    }
  });

  const dialFill = $derived(customFace || finishStyle.dial);
  const dialIsLight = $derived(customFace ? isLightHex(customFace) : finishStyle.light);
  const numeralColor = $derived(customNumbers || (dialIsLight ? '#111827' : '#f1f5f9'));
  const needleHalf = $derived(speedo.needle === 'slim' ? 1.4 : speedo.needle === 'bold' ? 3.2 : 2.2);
  const needleFill = $derived(customNeedle || (dialIsLight ? '#dc2626' : '#f8fafc'));
  const glowTint = $derived(customGlow || accentColor || '#38bdf8');
  const isGlowNeedle = $derived(speedo.needle === 'glow');
  const showTrail = $derived(isGlowNeedle && speedo.glow && Math.abs(speedNeedleDeg - lagNeedleDeg) > 0.6);

  // Authentic Triumph steel-indigo monochrome LCD ink
  const lcdInk = '#1d2d44';
  const lcdGhost = 'rgba(29, 45, 68, 0.11)';

  // Wing LCD live readouts (strictly 0 lit at 0 RPM)
  const litWingBars = $derived(smoothRpm <= 0.004 ? 0 : Math.round(clamp(smoothRpm, 0, 1) * TRIUMPH_WING.bars.length));
  const isRedline = $derived(smoothRpm >= 0.84);
  const fuelLit = $derived(smoothFuel <= 2 ? 0 : Math.max(1, Math.round(clamp(smoothFuel / 100, 0, 1) * 8)));
  const fuelCrit = $derived(smoothFuel <= 19);

  const needsBlink = $derived(!compact && (vehicle.indicators !== false || fuelCrit));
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
  const gearSegs = $derived(SEG7_MAP[gearChar] ?? SEG7_MAP['N']);
  const isNeutral = $derived(gearChar === 'N');
  const odoStr = $derived(String(Math.min(99999, Math.round(vehicle.odoKm * (isMph ? 0.621371 : 1)))));
  const odoSegDigits = $derived(
    odoStr.split('').map((ch, idx) => ({
      idx,
      litMap: SEG7_MAP[ch] ?? '',
    }))
  );
  const distUnit = $derived(isMph ? 'mi' : 'km');

  // Telltale states
  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const oilWarn = $derived(vehicle.engineOn && vehicle.oilPressure < 1.3);
  const tempHot = $derived(smoothCoolant >= 106);
  const weatherSpec = $derived(weatherIconSpec(vehicle.weather, vehicle.isNight));
  const modeSpec = $derived(driveModeBadge(resolveDriveMode(vehicle.driveMode, vehicle.isElectric)));

  const trailWedgePath = $derived.by(() => {
    if (!showTrail) return '';
    const a0 = Math.min(lagNeedleDeg, speedNeedleDeg);
    const a1 = Math.max(lagNeedleDeg, speedNeedleDeg);
    const [x0, y0] = polar(70, a0);
    const [x1, y1] = polar(70, a1);
    const [ix1, iy1] = polar(22, a1);
    const [ix0, iy0] = polar(22, a0);
    return `M ${x0.toFixed(1)} ${y0.toFixed(1)} A 70 70 0 0 1 ${x1.toFixed(1)} ${y1.toFixed(1)} L ${ix1.toFixed(1)} ${iy1.toFixed(1)} A 22 22 0 0 0 ${ix0.toFixed(1)} ${iy0.toFixed(1)} Z`;
  });
</script>

<div class="relative inline-flex items-center justify-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <svg
    viewBox="-6 0 356 222"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[170px] w-[266px] overflow-visible'}
    aria-label="Cafe Hybrid Motorcycle Speedometer"
  >
    <defs>
      <!-- Bright Machined Brushed Aluminum Triumph Bezel & Shoulder Bridge -->
      <linearGradient id={`${uid}-bezel-silver`} x1="8%" y1="0%" x2="90%" y2="100%">
        <stop offset="0%" stop-color="#f8fafc" />
        <stop offset="20%" stop-color="#cfd8e3" />
        <stop offset="46%" stop-color="#eef3f8" />
        <stop offset="74%" stop-color="#9aa5b5" />
        <stop offset="100%" stop-color="#dde4ed" />
      </linearGradient>

      <linearGradient id={`${uid}-bezel-dark`} x1="12%" y1="6%" x2="88%" y2="94%">
        <stop offset="0%" stop-color="#475569" />
        <stop offset="50%" stop-color="#1e242e" />
        <stop offset="100%" stop-color="#334155" />
      </linearGradient>

      <linearGradient id={`${uid}-bezel-outer`} x1="12%" y1="0%" x2="88%" y2="100%">
        <stop offset="0%" stop-color="#272d37" />
        <stop offset="55%" stop-color="#14181f" />
        <stop offset="100%" stop-color="#0b0e13" />
      </linearGradient>

      <linearGradient id={`${uid}-rib-well`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#5a6473" />
        <stop offset="45%" stop-color="#b8c3d1" />
        <stop offset="100%" stop-color="#eef3f8" />
      </linearGradient>

      <!-- Authentic Cool Backlit Triumph Ice-Blue LCD -->
      <linearGradient id={`${uid}-lcd-ice`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#d2e4f2" />
        <stop offset="48%" stop-color="#bdd5e8" />
        <stop offset="100%" stop-color="#a5c3db" />
      </linearGradient>

      <linearGradient id={`${uid}-lcd-warm`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#e2dac5" />
        <stop offset="100%" stop-color="#c4b89a" />
      </linearGradient>

      <linearGradient id={`${uid}-hub-cap`} x1="18%" y1="15%" x2="85%" y2="85%">
        <stop offset="0%" stop-color="#f8fafc" />
        <stop offset="48%" stop-color="#bcc6d3" />
        <stop offset="100%" stop-color="#6d7785" />
      </linearGradient>

      <pattern id={`${uid}-carbon`} width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#13171e" />
        <rect width="3" height="3" fill="#222834" />
        <rect x="3" y="3" width="3" height="3" fill="#222834" />
      </pattern>

      <linearGradient id={`${uid}-wood`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#633d20" />
        <stop offset="50%" stop-color="#3b2310" />
        <stop offset="100%" stop-color="#784a28" />
      </linearGradient>

      <!-- Rounded Authentic Triumph Asymmetric LCD Window Clip -->
      <clipPath id={`${uid}-wing-clip`}>
        <path
          d="M 155 56 L 311 50 Q 322 50 322 61 L 318 128 Q 317 139 306 141 L 246 145 Q 238 146 233 150 Q 228 154 221 154.5 L 156 157 Q 147 157 147 148 L 147 64 Q 147 56 155 56 Z"
        />
      </clipPath>
    </defs>

    <!-- ==================== 3-TIER SCULPTED TRIUMPH HOUSING & BRIGHT BRUSHED SILVER SHOULDER ==================== -->
    <!-- Sleek Upper-Left Outer-Rim Nitro Arc hugging the Triumph analog dial shell -->
    <NitroRimArc
      cx={CX}
      cy={CY}
      r={108.5}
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

    <!-- Outer Matte Black Housing Shell -->
    <path
      d="M 102 9 A 103 103 0 1 0 198 156 L 236 154 Q 246 154 252 150 L 316 146 Q 336 144 338 124 L 341 58 Q 341 37 320 35 L 274 28 Q 226 20 184 22 Q 152 9 102 9 Z"
      fill={`url(#${uid}-bezel-outer)`}
      stroke={speedo.finish === 'neon' ? glowTint : '#07090d'}
      stroke-width={speedo.finish === 'neon' ? '2.2' : '1.35'}
    />

    <!-- Bright Brushed-Silver Metallic Ring + Upper Sculpted Triumph Shoulder Bridge (1:1 Photo 1) -->
    <path
      d="M 102 15 A 97 97 0 1 0 193 151 L 214 150 L 214 48 L 284 44 Q 290 43 290 38 Q 289 32 281 30 L 204 26 Q 164 15 102 15 Z"
      fill={finishStyle.bezel}
      stroke="#0b0e14"
      stroke-width="0.9"
    />

    <!-- Signature 3 Deep Carved Metallic Shoulder Ribs seated squarely in the bright silver bridge -->
    {#each [0, 1, 2] as rib}
      <rect
        x={194 + rib * 25}
        y={31.2 + rib * 1.4}
        width="18.5"
        height="6.4"
        rx="3"
        fill={`url(#${uid}-rib-well)`}
        stroke="#475569"
        stroke-width="0.7"
        transform={`rotate(3.5 ${194 + rib * 25} ${31.2 + rib * 1.4})`}
      />
    {/each}

    <!-- Matte Black Molded LCD Bezel Collar Wrapping Tightly Around the Ice-Blue Wing -->
    <path
      d="M 152 50 L 313 44 Q 329 44 329 60 L 325 130 Q 324 145 309 147 L 236 152 Q 228 153 222 157 Q 217 160 210 160.5 L 154 163 Q 142 163 142 151 L 142 61 Q 142 50 152 50 Z"
      fill="#101319"
      stroke="#05070a"
      stroke-width="1"
    />

    <!-- Recessed Dark Left Analog Speedo Dial Face -->
    <circle cx={CX} cy={CY} r="89.5" fill={dialFill} stroke="#07090e" stroke-width="1.3" />

    <!-- Left Circular Analog Speedometer Track, Ticks & Numerals -->
    <path
      d={arcD(67.5, SPD_START, SPD_START + SPD_SWEEP)}
      fill="none"
      stroke={dialIsLight ? 'rgba(17,24,39,0.55)' : 'rgba(241,245,249,0.72)'}
      stroke-width="1.35"
    />

    {#if speedo.ticks !== 'none'}
      {#each speedTicks as tk}
        {#if speedo.ticks === 'all' || tk.isMajor}
          <line
            x1={tk.x1}
            y1={tk.y1}
            x2={tk.x2}
            y2={tk.y2}
            stroke={numeralColor}
            stroke-width={tk.isMajor ? '1.75' : '1.0'}
            stroke-linecap="round"
            opacity={tk.isMajor ? 0.95 : 0.65}
          />
        {/if}
        {#if tk.isMajor}
          <text
            x={tk.lx}
            y={tk.ly}
            fill={numeralColor}
            font-size="9.3"
            font-weight="700"
            text-anchor="middle"
            dominant-baseline="central"
            style="font-family: {numFontFamily};"
          >
            {tk.label}
          </text>
        {/if}
      {/each}
    {/if}

    <text
      x="141"
      y="43"
      fill={dialIsLight ? '#475569' : '#cbd5e1'}
      font-size="7.4"
      font-weight="700"
      text-anchor="middle"
    >
      {isMph ? 'mph' : 'km/h'}
    </text>

    <!-- Inner Arc Telltale Icons curving cleanly inside Left Speedo Dial (motorcycle-only, zero car/door icons) -->
    {#if speedo.showLamps}
      <!-- Cruise Control -->
      <g transform="translate(60, 68) scale(0.46)">
        <path d={DASH_ICONS['cruise-on'].path} fill={vehicle.cruise ? '#22c55e' : 'rgba(255,255,255,0.14)'} />
      </g>
      <!-- Check Engine -->
      <g transform="translate(50, 84) scale(0.48)">
        <path d={DASH_ICONS['check-engine'].path} fill={engineWarn ? '#f59e0b' : 'rgba(255,255,255,0.14)'} />
      </g>
      <!-- Low Beam Green -->
      <g transform="translate(68, 86) scale(0.46)">
        <path d={DASH_ICONS['low-beam'].path} fill={vehicle.lights >= 1 ? '#22c55e' : 'rgba(255,255,255,0.14)'} />
      </g>
      <!-- Oil Pressure Red -->
      <g transform="translate(47, 104) scale(0.48)">
        <path d={DASH_ICONS['oil-low'].path} fill={oilWarn ? '#ef4444' : 'rgba(255,255,255,0.14)'} />
      </g>
      <!-- Coolant Temp Red -->
      <g transform="translate(51, 124) scale(0.48)">
        <path d={DASH_ICONS['coolant-hot'].path} fill={tempHot ? '#ef4444' : 'rgba(255,255,255,0.14)'} />
      </g>
      <!-- High Beam Blue -->
      <g transform="translate(76, 127) scale(0.48)">
        <path d={DASH_ICONS['high-beam'].path} fill={vehicle.lights === 2 ? DASH_TONE_HEX.blue : 'rgba(255,255,255,0.14)'} />
      </g>
      <!-- ABS Amber -->
      <g transform="translate(67, 144) scale(0.48)">
        <path d={DASH_ICONS['abs-fault'].path} fill={vehicle.absActive ? '#f59e0b' : 'rgba(255,255,255,0.14)'} />
      </g>

      <!-- Lower-Right 2x2 Telltale Cluster below LCD Wing: N, Fuel Low, Hazard, Turn Arrows (100% clear of 0 tick & needle) -->
      <text
        x="134.5"
        y="172.5"
        fill={isNeutral ? '#22c55e' : 'rgba(34,197,94,0.24)'}
        font-size="11.5"
        font-weight="900"
        text-anchor="middle"
      >
        N
      </text>
      <g transform="translate(146, 164) scale(0.4)">
        <path d={DASH_ICONS['fuel-low'].path} fill={fuelCrit && blinkPhase ? '#f59e0b' : 'rgba(255,255,255,0.16)'} />
      </g>
      <g transform="translate(130, 176.2) scale(0.39)">
        <path d={DASH_ICONS['electrical-fault'].path} fill={vehicle.indicators === 'hazard' && blinkPhase ? '#ef4444' : 'rgba(255,255,255,0.16)'} />
      </g>
      <g transform="translate(142, 175.2) scale(0.41)">
        <path
          d={DASH_ICONS['turn-signals'].path}
          fill={leftIndOn || rightIndOn ? '#22c55e' : 'rgba(255,255,255,0.16)'}
        />
      </g>
    {/if}

    <!-- ==================== 1:1 TRIUMPH SPEED 400 ICE-BLUE BACKLIT LCD WING ==================== -->
    <path
      d="M 155 56 L 311 50 Q 322 50 322 61 L 318 128 Q 317 139 306 141 L 246 145 Q 238 146 233 150 Q 228 154 221 154.5 L 156 157 Q 147 157 147 148 L 147 64 Q 147 56 155 56 Z"
      fill={finishStyle.lcd}
      stroke="#14181f"
      stroke-width="2.6"
    />

    <g clip-path={`url(#${uid}-wing-clip)`}>
      <!-- Smooth Curved Contour Divider between Left RPM/Gear Bay and Right ODO/Fuel Bay -->
      <path d={TRIUMPH_WING.divArcPath} fill="none" stroke={lcdInk} stroke-width="1.05" opacity="0.58" />

      <!-- ===== LEFT LCD BAY: RPM x 1000, Weather/Sun, Big Gear Digit, Wrench, & Curved Overhead RPM Arch ===== -->
      {#if speedo.showRpm}
        <text x="152" y="67.5" fill={lcdInk} font-size="5.3" font-weight="800" opacity="0.88">RPM×</text>
        <text x="152" y="73.5" fill={lcdInk} font-size="5.3" font-weight="800" opacity="0.88">1000</text>

        <!-- Curved Inner & Outer Thin RPM Scale Rails -->
        <path d={TRIUMPH_WING.innerArcPath} fill="none" stroke={lcdInk} stroke-width="0.85" opacity="0.65" />
        <path d={TRIUMPH_WING.outerArcPath} fill="none" stroke={lcdInk} stroke-width="0.9" opacity="0.72" />

        <!-- Signature Solid Tapered Top-Left Redline Cap Wedge (1:1 Photo 1) -->
        <polygon
          points={TRIUMPH_WING.redWedgePoly}
          fill={isRedline ? '#dc2626' : lcdInk}
          opacity={isRedline ? 0.96 : 0.78}
        />

        <!-- 22 Curved Radial RPM Segments Wrapping Over & Right of Gear Digit -->
        {#each TRIUMPH_WING.bars as bar}
          <polygon
            points={bar.poly}
            fill={bar.idx < litWingBars ? (bar.isRed && isRedline ? '#dc2626' : lcdInk) : lcdGhost}
          />
        {/each}

        <!-- Major Scale Ticks & Numerals (0, 2, 4, 6, 8, 10, 12) -->
        {#each TRIUMPH_WING.tickMarks as tm}
          <line
            x1={tm.x1}
            y1={tm.y1}
            x2={tm.x2}
            y2={tm.y2}
            stroke={tm.isRed && isRedline ? '#dc2626' : lcdInk}
            stroke-width="0.95"
            opacity="0.78"
          />
        {/each}
        {#each TRIUMPH_WING.labels as lbl}
          <text
            x={lbl.x}
            y={lbl.y}
            fill={lbl.isRed && isRedline ? '#dc2626' : lcdInk}
            font-size="7.1"
            font-weight="800"
            text-anchor="middle"
            dominant-baseline="central"
          >
            {lbl.val}
          </text>
        {/each}
      {/if}

      <!-- Weather / Sun Icon + Big Crisp 7-Segment Gear Digit + Bottom Wrench/Cruise Icon -->
      {#if speedo.showGear}
        <g transform="translate(152.5, 95) scale(0.41)">
          <path d={weatherSpec.path} fill={lcdInk} opacity="0.86" />
        </g>

        {#if isNeutral}
          <g transform="translate(155, 111) skewX(-5) scale(0.56)">
            <path d="M 3.4 3.6 L 3.4 50.4 L 8.4 45.8 L 8.4 13.5 L 23.6 46.2 L 23.6 50.4 L 28.6 50.4 L 28.6 3.6 L 23.6 8.2 L 23.6 37.5 L 8.4 4.8 Z" fill={lcdInk} />
          </g>
        {:else}
          <g transform="translate(155, 111) skewX(-5) scale(0.56)">
            {#each SEG7_PATHS as seg}
              <path d={seg.d} fill="rgba(29,45,68,0.08)" />
              {#if gearSegs.includes(seg.id)}
                <path d={seg.d} fill={lcdInk} />
              {/if}
            {/each}
          </g>
        {/if}

        <g transform="translate(161, 144.5) scale(0.37)">
          <path
            d={vehicle.cruise ? DASH_ICONS['cruise-on'].path : DASH_ICONS['drivetrain-fault'].path}
            fill={vehicle.cruise ? '#15803d' : engineWarn ? '#b45309' : 'rgba(29,45,68,0.48)'}
          />
        </g>
      {/if}

      <!-- ===== RIGHT LCD BAY: ODO / TRIP 1 2 Header + Curved Framed Box + Clock + Stepped Fuel Bar ===== -->
      <text x="197" y="64.5" fill={lcdInk} font-size="7.2" font-weight="900">ODO</text>
      <text x="225" y="64.5" fill={lcdInk} font-size="6.8" font-weight="700" opacity="0.56">TRIP 1 2</text>
      <text x="313" y="63.5" fill={lcdInk} font-size="6.4" font-weight="800" text-anchor="end" opacity="0.82">
        {modeSpec.label}
      </text>

      <!-- Rounded Framed ODO / TRIP Information Box following the curved contour (1:1 Photo 1) -->
      <path d={TRIUMPH_WING.odoBoxPath} fill="none" stroke={lcdInk} stroke-width="0.9" opacity="0.62" />

      <!-- Left Micro Telemetry Symbols inside ODO Box (Range Fuel Pump + Avg Ø, 1:1 Photo 1) -->
      <g transform="translate(206, 78.5) scale(0.34)">
        <path d={DASH_ICONS['fuel-low'].path} fill={lcdInk} opacity="0.72" />
      </g>
      <text x="220" y="98" fill={lcdInk} font-size="7.4" font-weight="700" opacity="0.68">Ø</text>

      <!-- Main Odometer Slender 7-Segment LCD Digits + Unit -->
      {#if speedo.odometer}
        {#if (speedo.numFont ?? 'default') === 'default'}
          <g transform={`translate(${308 - odoSegDigits.length * 14.2}, 75.5) skewX(-6) scale(0.41)`}>
            {#each odoSegDigits as d}
              <g transform={`translate(${d.idx * 34}, 0)`}>
                {#each SEG7_PATHS as seg}
                  <path d={seg.d} fill="rgba(29,45,68,0.06)" />
                  {#if d.litMap.includes(seg.id)}
                    <path d={seg.d} fill={lcdInk} />
                  {/if}
                {/each}
              </g>
            {/each}
          </g>
        {:else}
          <text
            x="306"
            y="95.5"
            fill={lcdInk}
            font-size="18.5"
            font-weight="800"
            text-anchor="end"
            style="font-family: {clockFontFamily};"
          >
            {odoStr}
          </text>
        {/if}
        <text x="284" y="106.5" fill={lcdInk} font-size="6.8" font-weight="800" text-anchor="middle" opacity="0.82">
          {distUnit}
        </text>
      {/if}

      <!-- Digital Clock Row directly above Stepped Fuel Bar (1:1 Photo 1) -->
      <text
        x="307"
        y="121.5"
        fill={lcdInk}
        font-size={clockSize}
        font-weight="800"
        font-style="italic"
        text-anchor="end"
        style="font-family: {clockFontFamily};"
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>

      <!-- Stepped-Ramp 8-Segment Fuel Bar + Continuous Bottom Frame (parallel to bottom edge, zero clipping on F) -->
      {#if speedo.showFuel}
        <g transform="translate(232, 128) scale(0.37)">
          <path d={DASH_ICONS['fuel-low'].path} fill={fuelCrit && blinkPhase ? '#dc2626' : lcdInk} />
        </g>
        <text x="242" y="138" fill={lcdInk} font-size="5.3" font-weight="800">E</text>

        <!-- 8 Stepped Fuel Blocks climbing smoothly from E -> F -->
        {#each TRIUMPH_WING.fuelBlocks as fb}
          <polygon
            points={fb.poly}
            fill={fb.idx < fuelLit ? (fuelCrit && fb.idx <= 1 ? '#dc2626' : lcdInk) : lcdGhost}
          />
        {/each}

        <!-- Continuous Triumph Fuel Baseline & End Brackets (sloped cleanly inside LCD margin) -->
        <path
          d="M 246.5 135.2 L 246.5 139.4 L 298.2 137.2 L 298.2 127.2"
          fill="none"
          stroke={lcdInk}
          stroke-width="0.85"
          opacity="0.72"
        />
        <text x="301" y="136.5" fill={lcdInk} font-size="5.3" font-weight="800">F</text>
      {/if}
    </g>

    <!-- ==================== REAL 3D MECHANICAL SPEED NEEDLE (TRIUMPH SILVER-BAR HUB + BOLT) ==================== -->
    {#if showTrail}
      <path d={trailWedgePath} fill={glowTint} opacity="0.22" />
    {/if}

    <g transform={`rotate(${speedNeedleDeg.toFixed(2)} ${CX} ${CY})`}>
      {#if isGlowNeedle}
        <polygon
          points={`${CX - 18},${CY} ${CX + 72},${CY} ${CX + 69},${CY + needleHalf + 2.2} ${CX - 15},${CY + needleHalf + 2.2}`}
          fill={glowTint}
          opacity="0.26"
        />
        <polygon
          points={`${CX - 18},${CY} ${CX - 15},${CY - needleHalf - 2.2} ${CX + 69},${CY - needleHalf - 2.2} ${CX + 72},${CY}`}
          fill={glowTint}
          opacity="0.26"
        />
      {/if}

      <!-- Dual Knife-Edge Facet Tapered Pointer Blade -->
      <polygon
        points={`${CX - 19},${CY} ${CX - 15},${CY - needleHalf} ${CX + 69.5},${CY - 0.85} ${CX + 72.5},${CY} ${CX + 69.5},${CY + 0.85} ${CX - 15},${CY + needleHalf}`}
        fill={isGlowNeedle ? glowTint : needleFill}
      />
      <polygon
        points={`${CX - 19},${CY} ${CX + 72.5},${CY} ${CX + 69.5},${CY + 0.85} ${CX - 15},${CY + needleHalf}`}
        fill="#07090d"
        opacity="0.22"
      />
      <line x1={CX - 14} y1={CY} x2={CX + 69} y2={CY} stroke="#ffffff" stroke-width="0.55" opacity="0.5" />

      <!-- Signature Brushed-Silver Triumph Center Cap + Raised Chrome Bar + Rotating Pivot Bolt -->
      <circle cx={CX} cy={CY} r="13.8" fill="#07090d" />
      <circle cx={CX} cy={CY} r="12.6" fill={`url(#${uid}-hub-cap)`} stroke="#1f2937" stroke-width="0.6" />
      <rect
        x={CX - 11.8}
        y={CY - 2.3}
        width="23.6"
        height="4.6"
        rx="2.2"
        fill="#f1f5f9"
        stroke="#475569"
        stroke-width="0.65"
      />
      <circle cx={CX} cy={CY} r="3.4" fill={`url(#${uid}-bezel-silver)`} stroke="#1e293b" stroke-width="0.55" />
      <polygon
        points={`${CX + 1.55},${CY} ${CX + 0.78},${CY + 1.35} ${CX - 0.78},${CY + 1.35} ${CX - 1.55},${CY} ${CX - 0.78},${CY - 1.35} ${CX + 0.78},${CY - 1.35}`}
        fill="#1e293b"
      />
    </g>
  </svg>
</div>
