<script lang="ts" module>
  let evSportUid = 0;

  // Center luminous EV Power % circular gauge geometry (cx=220, cy=101, 0..8 across 138°..402°)
  const DIAL_CX = 220;
  const DIAL_CY = 101;
  const START_DEG = 138;
  const SWEEP_DEG = 264;
  const REDLINE_FRAC = 5 / 8; // 5..8 crimson high-power boost zone (1:1 cockpit photo!)
  const REDLINE_DEG = START_DEG + REDLINE_FRAC * SWEEP_DEG;

  // Precomputed 0..8 major + minor radial ticks (40 steps = 5 subdivisions per unit)
  const DIAL_TICKS = Array.from({ length: 41 }, (_, i) => {
    const t = i / 40;
    const isMajor = i % 5 === 0;
    const deg = START_DEG + t * SWEEP_DEG;
    const rad = (deg * Math.PI) / 180;
    const rOut = 53.6;
    const rIn = isMajor ? 46.8 : 50.0;
    return {
      t,
      isMajor,
      isRed: t >= REDLINE_FRAC - 0.001,
      x1: Number((DIAL_CX + rIn * Math.cos(rad)).toFixed(1)),
      y1: Number((DIAL_CY + rIn * Math.sin(rad)).toFixed(1)),
      x2: Number((DIAL_CX + rOut * Math.cos(rad)).toFixed(1)),
      y2: Number((DIAL_CY + rOut * Math.sin(rad)).toFixed(1)),
    };
  });

  // Precomputed 0..8 numerals cleanly plotted along inner perimeter
  const DIAL_LABELS = [0, 1, 2, 3, 4, 5, 6, 7, 8].map((n) => {
    const t = n / 8;
    const deg = START_DEG + t * SWEEP_DEG;
    const rad = (deg * Math.PI) / 180;
    const r = 39.2;
    return {
      val: String(n),
      t,
      isRed: n >= 6,
      x: Number((DIAL_CX + r * Math.cos(rad)).toFixed(1)),
      y: Number((DIAL_CY + r * Math.sin(rad) + 3.0).toFixed(1)),
    };
  });

  // Left wing concave-rising ENGINE POWER neon fine-bar chart (28 slender lines + 5 slope ticks, 1:1 Image 3!)
  function powerSlopeY(t: number): number {
    return 99.5 - (0.36 * t + 0.64 * t * t) * 28.0;
  }

  const POWER_BARS = Array.from({ length: 28 }, (_, i) => {
    const t = (i + 0.5) / 28;
    const x = 58 + i * 3.16;
    const yBot = 102.5;
    const yTop = powerSlopeY(t) + 1.4;
    return {
      idx: i,
      t,
      x: Number(x.toFixed(1)),
      yTop: Number(yTop.toFixed(1)),
      h: Number(Math.max(1.2, yBot - yTop).toFixed(1)),
    };
  });

  const POWER_SLOPE_TICKS = [0.22, 0.44, 0.64, 0.82, 0.99].map((t) => {
    const x = Number((57 + t * 90).toFixed(1));
    const y = Number(powerSlopeY(t).toFixed(1));
    return { x, y1: Number((y - 3.8).toFixed(1)), y2: Number((y + 0.4).toFixed(1)) };
  });

  // Open horseshoe outer dial rims (broken cleanly at bottom cutout for SPEED / 84 / km/h, 1:1 Image 4!)
  const OUTER_RIM_1 = 'M 178.0 144.6 A 60.5 60.5 0 1 1 262.0 144.6';
  const OUTER_RIM_2 = 'M 179.2 140.5 A 56.8 56.8 0 1 1 260.8 140.5';
  const INNER_HUB_ARC = 'M 196.0 117.2 A 29 29 0 1 1 244.0 117.2';

  // Build annular sector wedge path between rIn and rOut from a0Deg to a1Deg (pure SVG glow fan, zero CSS shadows)
  function annularSectorPath(
    cx: number,
    cy: number,
    rIn: number,
    rOut: number,
    a0Deg: number,
    a1Deg: number
  ): string {
    if (a1Deg - a0Deg < 0.4) return '';
    const r0 = (a0Deg * Math.PI) / 180;
    const r1 = (a1Deg * Math.PI) / 180;
    const large = a1Deg - a0Deg > 180 ? 1 : 0;
    const ox1 = cx + rOut * Math.cos(r0);
    const oy1 = cy + rOut * Math.sin(r0);
    const ox2 = cx + rOut * Math.cos(r1);
    const oy2 = cy + rOut * Math.sin(r1);
    const ix2 = cx + rIn * Math.cos(r1);
    const iy2 = cy + rIn * Math.sin(r1);
    const ix1 = cx + rIn * Math.cos(r0);
    const iy1 = cy + rIn * Math.sin(r0);
    return `M ${ox1.toFixed(2)} ${oy1.toFixed(2)} A ${rOut} ${rOut} 0 ${large} 1 ${ox2.toFixed(2)} ${oy2.toFixed(2)} L ${ix2.toFixed(2)} ${iy2.toFixed(2)} A ${rIn} ${rIn} 0 ${large} 0 ${ix1.toFixed(2)} ${iy1.toFixed(2)} Z`;
  }

  // Multi-layer 3D sculpted automotive EV cockpit binnacle paths (deep sun-visor hood + machined bezel collar + recessed tunnel!)
  const COCKPIT_SHROUD_PATH =
    'M 82,-2 L 358,-2 Q 385,-2 400,22 L 434,85 Q 446,109 434,137 L 420,159 Q 407,177 378,177 L 62,177 Q 33,177 20,159 L 6,137 Q -6,109 6,85 L 40,22 Q 55,-2 82,-2 Z';
  const COCKPIT_BROW_PATH =
    'M 82,0.5 L 358,0.5 Q 383,0.5 397,23 L 431,86 Q 441,106 432,130';
  const COCKPIT_TRIM_PATH =
    'M 85,4 L 355,4 Q 379,4 392,26 L 424,86 Q 436,108 424,134 L 412,154 Q 400,171 374,171 L 66,171 Q 40,171 28,154 L 16,134 Q 4,108 16,86 L 48,26 Q 61,4 85,4 Z';
  const COCKPIT_WELL_PATH =
    'M 88,7.5 L 352,7.5 Q 374,7.5 386,28 L 418,86.5 Q 429,108 418,132 L 406.5,151 Q 396,167 372,167 L 68,167 Q 44,167 33.5,151 L 22,132 Q 11,108 22,86.5 L 54,28 Q 66,7.5 88,7.5 Z';
  const COCKPIT_INNER_PATH =
    'M 90,11 L 350,11 Q 371,11 383,30 L 414,87 Q 425,108 414,131 L 403,149 Q 393,164 370,164 L 70,164 Q 47,164 37,149 L 26,131 Q 15,108 26,87 L 57,30 Q 69,11 90,11 Z';
  const COCKPIT_CHIN_ACCENT =
    'M 23,146 L 31,158 Q 42,174 65,174 L 375,174 Q 398,174 409,158 L 417,146';

  // Curved left-cheek cockpit NOS gauge hugging COCKPIT_INNER_PATH (bottom 0% -> apex -> top 100%)
  function evalEvSportNos(t: number): { x: number; y: number; nx: number; ny: number } {
    const p0x = 43.5, p0y = 145.0;
    const p1x = 18.5, p1y = 106.0;
    const p2x = 50.0, p2y = 58.0;
    const mt = 1 - t;
    const x = mt * mt * p0x + 2 * mt * t * p1x + t * t * p2x;
    const y = mt * mt * p0y + 2 * mt * t * p1y + t * t * p2y;
    const tx = 2 * mt * (p1x - p0x) + 2 * t * (p2x - p1x);
    const ty = 2 * mt * (p1y - p0y) + 2 * t * (p2y - p1y);
    const len = Math.hypot(tx, ty) || 1;
    // Normal points rightward (inward toward cockpit center); -normal points outward toward glass cheek
    return { x, y, nx: -ty / len, ny: tx / len };
  }

  function buildEvSportNosCurve(tStart: number, tEnd: number, normalOffset = 0, steps = 20): string {
    if (tEnd - tStart <= 0.002) return '';
    const pts: string[] = [];
    for (let i = 0; i <= steps; i++) {
      const t = tStart + ((tEnd - tStart) * i) / steps;
      const p = evalEvSportNos(t);
      pts.push(`${(p.x + p.nx * normalOffset).toFixed(1)},${(p.y + p.ny * normalOffset).toFixed(1)}`);
    }
    return `M ${pts[0]} L ${pts.slice(1).join(' L ')}`;
  }

  const EV_SPORT_NOS_TRACK = 'M 43.5 145.0 Q 18.5 106.0 50.0 58.0';
  const EV_SPORT_NOS_RAIL_BASE = buildEvSportNosCurve(0, 0.78, -3.8, 16);
  const EV_SPORT_NOS_RAIL_PEAK = buildEvSportNosCurve(0.78, 1, -3.8, 6);
  const EV_SPORT_NOS_TICKS = [0, 0.5, 1].map((t) => {
    const p = evalEvSportNos(t);
    return {
      isPeak: t >= 0.99,
      x1: Number((p.x - p.nx * 3.8).toFixed(1)),
      y1: Number((p.y - p.ny * 3.8).toFixed(1)),
      x2: Number((p.x + p.nx * 0.4).toFixed(1)),
      y2: Number((p.y + p.ny * 0.4).toFixed(1)),
    };
  });
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import {
    mdiCarElectric,
    mdiCarLightDimmed,
    mdiCarLightHigh,
    mdiCarParkingLights,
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
    accentColor = '#22d3ee',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const uid = `evsp-${++evSportUid}`;

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let lagRpm = $state(0);
  let smoothFuel = $state(59);
  let smoothTemp = $state(88);
  let smoothNos = $state(0);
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

  // Smooth single-gear electric drive physics (strict true 0 at standstill)
  const phys = createSpeedoPhysics('cvt');
  let tFuel = 59;
  let tTemp = 88;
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
      lagRpm = phys.lagRpm;
      const regenNow = phys.rpmDropRate < -0.05 && smoothSpeed > 2.0;
      isRegen = regenNow;
      regenFrac = regenNow ? clamp(Math.abs(phys.rpmDropRate) * 1.35, 0.25, 1) : 0;

      const kSlow = 1 - Math.exp(-rawDt * 6.5);
      const kNos = 1 - Math.exp(-rawDt * 12);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      smoothTemp += (tTemp - smoothTemp) * kSlow;
      smoothNos += (tNos - smoothNos) * kNos;
      const slowDone =
        Math.abs(tFuel - smoothFuel) < 0.05 &&
        Math.abs(tTemp - smoothTemp) < 0.05 &&
        Math.abs(tNos - smoothNos) < 0.08;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
        smoothTemp = tTemp;
        smoothNos = tNos;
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
    const rawDm = (vehicle.driveMode || 'SPORT').toUpperCase();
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
    tTemp = vehicle.coolantTemp;
    tNos = clamp(vehicle.nitro ?? 0, 0, 100);
    if (compact) {
      smoothSpeed = phys.smoothSpeed;
      smoothRpm = phys.smoothRpm;
      lagRpm = phys.lagRpm;
      smoothFuel = tFuel;
      smoothTemp = tTemp;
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
  const tempDisplay = $derived(Math.round(clamp(smoothTemp, 25, 130)));
  const tempFrac = $derived(clamp((tempDisplay - 40) / 85, 0, 1));
  const evRangeVal = $derived(Math.round((clamp(smoothFuel, 0, 100) / 100) * (isMph ? 300 : 482)));

  const evMode = $derived.by<'ECO' | 'NORMAL' | 'SPORT'>(() => {
    const upper = (vehicle.driveMode || 'SPORT').toUpperCase();
    if (upper === 'ECO') return 'ECO';
    if (upper === 'NORMAL' || upper === 'EV') return 'NORMAL';
    return 'SPORT';
  });

  const gearDisplay = $derived.by(() => {
    const g = (vehicle.gear || 'N').toUpperCase();
    if (g === 'P' || g === 'R' || g === 'N' || g === 'D') return g;
    return smoothSpeed > 0.35 ? 'D' : vehicle.engineOn ? 'N' : 'P';
  });

  // Sub-box under Gear D (mirrors photo's [5] box: shows live EV drive stage / mode badge S/N/E or regen R)
  const modeBoxText = $derived(isRegen ? 'R' : evMode === 'SPORT' ? 'S' : evMode === 'ECO' ? 'E' : 'N');

  const isTwoWheeler = $derived(vehicle.type === 'bike' || vehicle.type === 'cycle');

  const numFontFamily = $derived(
    (speedo.numFont ?? 'default') === 'default'
      ? "Inter, 'Segoe UI', system-ui, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'default'] ?? "Inter, system-ui, sans-serif");
  const clockSize = $derived(Number((8.4 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'default'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  // OLED / TFT Day / Night / Auto Mode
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

  // Mode accent tint (electric ice-cyan signature from photo, shifting emerald in ECO/Regen!)
  const primaryCyan = $derived(
    customGlow || (isRegen ? '#10e898' : evMode === 'ECO' ? '#2dd4bf' : '#22d3ee')
  );
  const redZoneColor = '#ff3b30';

  const housingFill = $derived.by(() => {
    if (speedo.finish === 'dark') return '#0c0e13';
    if (speedo.finish === 'glass') return 'rgba(18, 23, 32, 0.90)';
    if (speedo.finish === 'light' || speedo.finish === 'frosted') return '#d4dde8';
    if (speedo.finish === 'carbon') return `url(#${uid}-carbon)`;
    if (speedo.finish === 'brushed') return `url(#${uid}-brushed)`;
    if (speedo.finish === 'wood') return `url(#${uid}-wood)`;
    return `url(#${uid}-housing-grad)`;
  });
  const housingStroke = $derived(
    speedo.finish === 'neon'
      ? customGlow || accentColor || primaryCyan
      : speedo.finish === 'light' || speedo.finish === 'frosted'
        ? 'rgba(15, 23, 42, 0.22)'
        : 'rgba(255, 255, 255, 0.16)'
  );

  const screenBg = $derived(customFace || (resolvedDay ? '#eef3f8' : '#03060a'));
  const faceIsLight = $derived(customFace ? isLightHex(customFace) : resolvedDay);
  const inkColor = $derived(customNumbers || (faceIsLight ? '#0f172a' : '#f8fafc'));
  const mutedInk = $derived(faceIsLight ? '#64748b' : '#8a98ab');
  const glowEnabled = $derived(speedo.glow !== false);

  // Strict true-zero power output (0.000 at standstill -> climbs cleanly 0..8)
  const powerFrac = $derived.by(() => {
    const p = clamp(smoothRpm, 0, 1);
    return p <= 0.004 ? 0 : p;
  });
  const powerPct = $derived(Math.round(powerFrac * 100));
  const needleDeg = $derived(START_DEG + powerFrac * SWEEP_DEG);
  const inRedZone = $derived(powerFrac >= REDLINE_FRAC);
  const needleColor = $derived(
    customNeedle || (isRegen ? '#10e898' : inRedZone ? '#ff453a' : primaryCyan)
  );

  // Needle style width / length & comet trail support (respects speedo.needle & speedo.glow!)
  const needleStyle = $derived(speedo.needle ?? 'default');
  const isGlowNeedle = $derived(needleStyle === 'glow');
  const needleWidth = $derived(needleStyle === 'slim' ? 1.7 : needleStyle === 'bold' ? 3.5 : 2.5);
  const needleTip = $derived(polarPoint(DIAL_CX, DIAL_CY, 51.5, needleDeg));
  const needleTail = $derived(polarPoint(DIAL_CX, DIAL_CY, -9.5, needleDeg));

  // Luminous radial sweep glow fan behind needle (strictly 0 when stopped!)
  const cyanArcPath = svgArcPath(DIAL_CX, DIAL_CY, 54.0, START_DEG, REDLINE_DEG, 1);
  const redArcPath = svgArcPath(DIAL_CX, DIAL_CY, 54.0, REDLINE_DEG, START_DEG + SWEEP_DEG, 1);
  const cyanZoneFan = annularSectorPath(DIAL_CX, DIAL_CY, 30.5, 53.5, START_DEG, REDLINE_DEG);
  const redZoneFan = annularSectorPath(DIAL_CX, DIAL_CY, 30.5, 53.5, REDLINE_DEG, START_DEG + SWEEP_DEG);
  const activeSweepFan = $derived(
    powerFrac > 0.004 ? annularSectorPath(DIAL_CX, DIAL_CY, 29.0, 53.5, START_DEG, needleDeg) : ''
  );

  // Lagging comet motion trail for 'glow' needle style when glow is ON
  const trailSpan = $derived.by(() => {
    if (!isGlowNeedle || !glowEnabled || powerFrac <= 0.008) return null;
    const lagDeg = START_DEG + clamp(lagRpm, 0, 1) * SWEEP_DEG;
    const d0 = Math.min(lagDeg, needleDeg - 4);
    const d1 = Math.max(lagDeg, needleDeg);
    if (d1 - d0 < 1.5) return null;
    return annularSectorPath(DIAL_CX, DIAL_CY, 18.0, 52.0, Math.max(START_DEG, d0), d1);
  });

  // Left-wing live EV telemetry (strictly 0 kW / 0 Nm at standstill!)
  const maxKw = $derived(evMode === 'SPORT' ? 360 : evMode === 'ECO' ? 195 : 265);
  const maxNm = $derived(evMode === 'SPORT' ? 680 : evMode === 'ECO' ? 360 : 510);
  const kwDisplay = $derived.by(() => {
    if (isRegen) return -Math.round(regenFrac * 78);
    if (powerFrac <= 0.004) return 0;
    return Math.round(powerFrac * maxKw);
  });
  const torqueDisplay = $derived.by(() => {
    if (isRegen) return Math.round(regenFrac * 180);
    if (powerFrac <= 0.004) return 0;
    return Math.round(Math.pow(powerFrac, 0.78) * maxNm);
  });
  const avgConsumption = $derived.by(() => {
    const base = evMode === 'SPORT' ? 23.4 : evMode === 'ECO' ? 15.8 : 18.6;
    const load = powerFrac * 6.4 - (isRegen ? 3.2 : 0);
    const kwh100 = clamp(base + load, 11.2, 34.8);
    if (isMph) {
      return `${(62.137 / kwh100).toFixed(1)} mi/kWh`;
    }
    return `${kwh100.toFixed(1)} kWh/100km`;
  });
  const activeBarCount = $derived(powerFrac <= 0.004 ? 0 : Math.ceil(powerFrac * POWER_BARS.length));
  const frontierX = $derived(Number((58 + powerFrac * (146 - 58)).toFixed(1)));
  const frontierTopY = $derived(Number(powerSlopeY(powerFrac).toFixed(1)));

  const battColor = $derived(fuelPct <= 15 ? '#ef4444' : fuelPct <= 25 ? '#f59e0b' : primaryCyan);
  const showNos = $derived(!compact && vehicle.hasNitro === true);
  const nosPct = $derived(Math.round(clamp(smoothNos, 0, 100)));
  const nosFrac = $derived(nosPct <= 0 ? 0 : clamp(smoothNos / 100, 0, 1));
  const nosBoost = $derived(showNos && vehicle.nitroActive === true && nosPct > 0);
  const nosLow = $derived(nosPct > 0 && nosPct <= 20);
  const nosColor = $derived(
    nosBoost ? '#c084fc' : nosLow ? '#ef4444' : faceIsLight ? '#0284c7' : primaryCyan
  );
  const nosFillPath = $derived(
    nosFrac > 0.004 ? buildEvSportNosCurve(0, nosFrac, 0, Math.max(4, Math.round(nosFrac * 20))) : ''
  );
  const nosTip = $derived(nosFrac > 0.004 ? evalEvSportNos(nosFrac) : null);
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
  class="ev-sport-root relative select-none {shaking ? 'ev-sport-shake' : ''}"
  style="width: {compact ? '100%' : '386px'}; height: {compact ? '92px' : 'auto'};"
>
  <svg
    viewBox="-7 -5 454 186"
    class="block h-full w-full overflow-visible"
    aria-label="EV Sport Cockpit Speedometer"
  >
    <defs>
      <!-- Multi-stop 3D sculpted soft-touch matte binnacle hood -->
      <linearGradient id="{uid}-housing-grad" x1="50%" y1="0%" x2="50%" y2="100%">
        <stop offset="0%" stop-color="#454d5b" />
        <stop offset="10%" stop-color="#2a303a" />
        <stop offset="48%" stop-color="#171b22" />
        <stop offset="88%" stop-color="#0b0d12" />
        <stop offset="100%" stop-color="#242a34" />
      </linearGradient>

      <!-- Machined satin-aluminum / gunmetal chamfered bezel collar -->
      <linearGradient id="{uid}-trim-metal" x1="12%" y1="0%" x2="88%" y2="100%">
        <stop offset="0%" stop-color={faceIsLight ? '#94a3b8' : '#586273'} />
        <stop offset="22%" stop-color={faceIsLight ? '#e2e8f0' : '#1f242e'} />
        <stop offset="50%" stop-color={faceIsLight ? '#cbd5e1' : '#3a4250'} />
        <stop offset="78%" stop-color={faceIsLight ? '#94a3b8' : '#171b23'} />
        <stop offset="100%" stop-color={faceIsLight ? '#f1f5f9' : '#657082'} />
      </linearGradient>

      <!-- Deep recessed hood tunnel wall gradient (darkest under top visor, softly lit on lower glass sill!) -->
      <linearGradient id="{uid}-well-depth" x1="50%" y1="0%" x2="50%" y2="100%">
        <stop offset="0%" stop-color="#020305" />
        <stop offset="30%" stop-color="#05070a" />
        <stop offset="84%" stop-color="#0b0e14" />
        <stop offset="100%" stop-color={faceIsLight ? '#94a3b8' : '#242b37'} />
      </linearGradient>

      <!-- Top brow ridge specular catch-light -->
      <linearGradient id="{uid}-brow-specular" x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity="0.04" />
        <stop offset="22%" stop-color="#ffffff" stop-opacity="0.34" />
        <stop offset="50%" stop-color="#ffffff" stop-opacity="0.46" />
        <stop offset="78%" stop-color="#ffffff" stop-opacity="0.30" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0.04" />
      </linearGradient>

      <!-- Brushed metal lower chin dash accent (echoes cockpit aluminum trim) -->
      <linearGradient id="{uid}-chin-metal" x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#94a3b8" stop-opacity="0" />
        <stop offset="14%" stop-color="#cbd5e1" stop-opacity="0.36" />
        <stop offset="50%" stop-color="#64748b" stop-opacity="0.16" />
        <stop offset="86%" stop-color="#cbd5e1" stop-opacity="0.36" />
        <stop offset="100%" stop-color="#94a3b8" stop-opacity="0" />
      </linearGradient>

      <!-- Recessed visor cast shadow & side cheek vignettes inside OLED glass -->
      <linearGradient id="{uid}-hood-shadow" x1="50%" y1="0%" x2="50%" y2="100%">
        <stop offset="0%" stop-color="#000000" stop-opacity={faceIsLight ? '0.16' : '0.68'} />
        <stop offset="45%" stop-color="#000000" stop-opacity={faceIsLight ? '0.05' : '0.22'} />
        <stop offset="100%" stop-color="#000000" stop-opacity="0" />
      </linearGradient>
      <linearGradient id="{uid}-cheek-left" x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#000000" stop-opacity={faceIsLight ? '0.12' : '0.58'} />
        <stop offset="100%" stop-color="#000000" stop-opacity="0" />
      </linearGradient>
      <linearGradient id="{uid}-cheek-right" x1="100%" y1="50%" x2="0%" y2="50%">
        <stop offset="0%" stop-color="#000000" stop-opacity={faceIsLight ? '0.12' : '0.58'} />
        <stop offset="100%" stop-color="#000000" stop-opacity="0" />
      </linearGradient>
      <linearGradient id="{uid}-glass-glint" x1="15%" y1="0%" x2="85%" y2="100%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity={faceIsLight ? '0' : '0.06'} />
        <stop offset="48%" stop-color="#ffffff" stop-opacity={faceIsLight ? '0' : '0.015'} />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>

      <!-- Atmospheric cyan cockpit dome glow behind center dial (r=50% fades cleanly to 0 before ellipse edge) -->
      <radialGradient id="{uid}-ambient-dome" cx="50%" cy="50%" r="50%">
        <stop offset="0%" stop-color={primaryCyan} stop-opacity={glowEnabled && !faceIsLight ? '0.18' : '0.04'} />
        <stop offset="58%" stop-color={primaryCyan} stop-opacity={glowEnabled && !faceIsLight ? '0.04' : '0'} />
        <stop offset="100%" stop-color={primaryCyan} stop-opacity="0" />
      </radialGradient>

      <!-- Center dial subtle cyan & red zone ambient glows -->
      <radialGradient id="{uid}-cyan-zone" cx="50%" cy="50%" r="50%">
        <stop offset="56%" stop-color={primaryCyan} stop-opacity="0.02" />
        <stop offset="92%" stop-color={primaryCyan} stop-opacity={glowEnabled ? '0.28' : '0.14'} />
        <stop offset="100%" stop-color={primaryCyan} stop-opacity={glowEnabled ? '0.42' : '0.22'} />
      </radialGradient>
      <radialGradient id="{uid}-red-zone" cx="50%" cy="50%" r="50%">
        <stop offset="56%" stop-color={redZoneColor} stop-opacity="0.02" />
        <stop offset="92%" stop-color={redZoneColor} stop-opacity={glowEnabled ? '0.30' : '0.16'} />
        <stop offset="100%" stop-color={redZoneColor} stop-opacity={glowEnabled ? '0.48' : '0.26'} />
      </radialGradient>

      <!-- Live needle active radial sweep glow -->
      <radialGradient id="{uid}-active-fan" cx="50%" cy="50%" r="50%">
        <stop offset="52%" stop-color={needleColor} stop-opacity="0.05" />
        <stop offset="86%" stop-color={needleColor} stop-opacity={glowEnabled ? '0.34' : '0.16'} />
        <stop offset="100%" stop-color={needleColor} stop-opacity={glowEnabled ? '0.52' : '0.26'} />
      </radialGradient>

      <!-- Thermal gradient bar (cyan -> amber -> red) -->
      <linearGradient id="{uid}-temp-bar" x1="0%" y1="0%" x2="100%" y2="0%">
        <stop offset="0%" stop-color="#22d3ee" />
        <stop offset="52%" stop-color="#38bdf8" />
        <stop offset="78%" stop-color="#f59e0b" />
        <stop offset="100%" stop-color="#ef4444" />
      </linearGradient>

      <!-- Top mode curved cradle gradients (1:1 glowing cyan concave wing tray) -->
      <linearGradient id="{uid}-cradle-fill" x1="50%" y1="100%" x2="50%" y2="0%">
        <stop offset="0%" stop-color={primaryCyan} stop-opacity={glowEnabled ? (faceIsLight ? '0.24' : '0.36') : '0.14'} />
        <stop offset="42%" stop-color={primaryCyan} stop-opacity={glowEnabled ? (faceIsLight ? '0.07' : '0.10') : '0.04'} />
        <stop offset="100%" stop-color={primaryCyan} stop-opacity="0" />
      </linearGradient>
      <linearGradient id="{uid}-cradle-stroke" x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color={primaryCyan} stop-opacity="0" />
        <stop offset="16%" stop-color={primaryCyan} stop-opacity="0.88" />
        <stop offset="50%" stop-color={faceIsLight ? primaryCyan : '#8ff0ff'} stop-opacity="1" />
        <stop offset="84%" stop-color={primaryCyan} stop-opacity="0.88" />
        <stop offset="100%" stop-color={primaryCyan} stop-opacity="0" />
      </linearGradient>

      <!-- Left ENGINE POWER fine-bar neon frontier glow & header fade (1:1 Image 3) -->
      <linearGradient id="{uid}-pwr-bars" x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color={isRegen ? '#059669' : '#0891b2'} />
        <stop offset="68%" stop-color={isRegen ? '#10e898' : primaryCyan} />
        <stop offset="100%" stop-color={isRegen ? '#a7f3d0' : '#d8fbff'} />
      </linearGradient>
      <radialGradient id="{uid}-pwr-frontier-glow" cx="50%" cy="50%" r="50%">
        <stop offset="0%" stop-color={isRegen ? '#34d399' : '#67e8f9'} stop-opacity={glowEnabled ? '0.52' : '0.18'} />
        <stop offset="100%" stop-color={isRegen ? '#10e898' : primaryCyan} stop-opacity="0" />
      </radialGradient>
      <linearGradient id="{uid}-subtle-rule" x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color={inkColor} stop-opacity="0" />
        <stop offset="25%" stop-color={inkColor} stop-opacity="0.34" />
        <stop offset="75%" stop-color={inkColor} stop-opacity="0.34" />
        <stop offset="100%" stop-color={inkColor} stop-opacity="0" />
      </linearGradient>

      <!-- Bottom sweeping curved wing accent lines flanking SPEED 84 km/h (1:1 Image 4!) -->
      <linearGradient id="{uid}-wing-left" x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color={primaryCyan} stop-opacity="0.12" />
        <stop offset="35%" stop-color={primaryCyan} stop-opacity="0.68" />
        <stop offset="82%" stop-color={faceIsLight ? primaryCyan : '#7eeeff'} stop-opacity="0.88" />
        <stop offset="100%" stop-color={primaryCyan} stop-opacity="0.08" />
      </linearGradient>
      <linearGradient id="{uid}-wing-right" x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color={primaryCyan} stop-opacity="0.08" />
        <stop offset="18%" stop-color={faceIsLight ? primaryCyan : '#7eeeff'} stop-opacity="0.88" />
        <stop offset="65%" stop-color={primaryCyan} stop-opacity="0.68" />
        <stop offset="100%" stop-color={primaryCyan} stop-opacity="0.14" />
      </linearGradient>

      <!-- Pivot hub metallic gradient -->
      <radialGradient id="{uid}-hub-grad" cx="38%" cy="34%" r="62%">
        <stop offset="0%" stop-color="#94a3b8" />
        <stop offset="48%" stop-color="#273140" />
        <stop offset="100%" stop-color="#0a0e14" />
      </radialGradient>

      <!-- Optional finish textures -->
      <pattern id="{uid}-carbon" width="6" height="6" patternUnits="userSpaceOnUse">
        <rect width="6" height="6" fill="#0d1016" />
        <rect x="0" y="0" width="3" height="3" fill="#181d27" />
        <rect x="3" y="3" width="3" height="3" fill="#181d27" />
      </pattern>
      <linearGradient id="{uid}-brushed" x1="0%" y1="0%" x2="100%" y2="0%">
        <stop offset="0%" stop-color="#3f4754" />
        <stop offset="50%" stop-color="#1e232c" />
        <stop offset="100%" stop-color="#3f4754" />
      </linearGradient>
      <linearGradient id="{uid}-wood" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#51311e" />
        <stop offset="100%" stop-color="#26150b" />
      </linearGradient>

      <clipPath id="{uid}-screen-clip">
        <path d={COCKPIT_INNER_PATH} />
      </clipPath>
    </defs>

    <!-- 1. SCULPTED 3D AUTOMOTIVE BINNACLE HOOD & RECESSED GLASS BEZEL (Pure SVG depth, zero CSS shadows!) -->
    <!-- Layer 1: Outer molded soft-touch cowling shroud (thicker glare-shield brow on top) -->
    <path d={COCKPIT_SHROUD_PATH} fill={housingFill} stroke={housingStroke} stroke-width="1.2" />
    <!-- Layer 2: Upper brow ridge specular catch-light -->
    <path d={COCKPIT_BROW_PATH} fill="none" stroke={`url(#${uid}-brow-specular)`} stroke-width="1.15" stroke-linecap="round" />
    <!-- Layer 3: Lower brushed-metal chin dash accent -->
    <path d={COCKPIT_CHIN_ACCENT} fill="none" stroke={`url(#${uid}-chin-metal)`} stroke-width="1.35" stroke-linecap="round" />
    <!-- Layer 4: Stepped machined satin-metal inner bezel collar -->
    <path
      d={COCKPIT_TRIM_PATH}
      fill={`url(#${uid}-trim-metal)`}
      stroke={speedo.finish === 'neon' ? housingStroke : 'rgba(0,0,0,0.68)'}
      stroke-width={speedo.finish === 'neon' ? '1.3' : '0.9'}
    />
    <!-- Layer 5: Deep recessed dark tunnel wall receding down to OLED glass -->
    <path
      d={COCKPIT_WELL_PATH}
      fill={`url(#${uid}-well-depth)`}
      stroke="rgba(0,0,0,0.85)"
      stroke-width="1.1"
    />
    <!-- Layer 6: OLED sapphire glass aperture gasket -->
    <path
      d={COCKPIT_INNER_PATH}
      fill={screenBg}
      stroke={faceIsLight ? 'rgba(15,23,42,0.22)' : 'rgba(255,255,255,0.12)'}
      stroke-width="0.9"
    />

    <!-- 2. PURE OLED COCKPIT INTERIOR -->
    <g clip-path={`url(#${uid}-screen-clip)`}>
      <!-- Ambient cyan cockpit glow -->
      <ellipse cx="220" cy="88" rx="185" ry="76" fill={`url(#${uid}-ambient-dome)`} />

      <!-- TOP HEADER BAR: Lights/Clock | Curved Glowing Mode Cradle | Gear D/[S] + EV Ready -->
      <!-- 1:1 Curved Concave Glowing Mode Tray (Image 1 style) -->
      <g>
        <path
          d="M 164,15 L 176,27.5 Q 181.5,33 189.5,33 L 250.5,33 Q 258.5,33 264,27.5 L 276,15 Z"
          fill={`url(#${uid}-cradle-fill)`}
        />
        {#if glowEnabled}
          <path
            d="M 161,14.5 L 175.5,28.5 Q 181.2,33.6 189.5,33.6 L 250.5,33.6 Q 258.8,33.6 264.5,28.5 L 279,14.5"
            fill="none"
            stroke={`url(#${uid}-cradle-stroke)`}
            stroke-opacity="0.34"
            stroke-width="3.6"
            stroke-linecap="round"
            stroke-linejoin="round"
          />
        {/if}
        <path
          d="M 161,14.5 L 175.5,28.5 Q 181.2,33.6 189.5,33.6 L 250.5,33.6 Q 258.8,33.6 264.5,28.5 L 279,14.5"
          fill="none"
          stroke={`url(#${uid}-cradle-stroke)`}
          stroke-width="1.35"
          stroke-linecap="round"
          stroke-linejoin="round"
        />
        <text
          x="220"
          y="26.5"
          text-anchor="middle"
          fill={isRegen ? '#34d399' : faceIsLight ? '#0369a1' : evMode === 'ECO' ? '#5eead4' : '#7ae9ff'}
          font-size="11.2"
          font-weight="600"
          letter-spacing="1.2"
          font-family="Inter, system-ui, sans-serif"
        >
          {isRegen ? 'REGEN' : evMode}
        </text>
      </g>

      <!-- Top-Left: Weather + Clock + Green Lights Telltales + Turn Left -->
      <g transform="translate(62, 24) scale(0.42)">
        <path d={weatherSpec.path} fill={weatherSpec.color} />
      </g>
      <text
        x="75"
        y="32.5"
        fill={mutedInk}
        font-size={clockSize}
        font-weight="600"
        font-family={clockFontFamily}
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>

      {#if speedo.showLamps}
        <!-- Left Blinker -->
        <g transform="translate(107, 22) scale(0.46)">
          <path d={DASH_ICONS['turn-left'].path} fill={leftTurnOn ? '#22c55e' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'} />
        </g>
        <!-- Parking / Side Lights + Headlights (exact 1:1 glowing green pair left of SPORT!) -->
        <g transform="translate(125, 21.5) scale(0.50)">
          <path
            d={mdiCarParkingLights}
            fill={lowBeamOn || highBeamOn ? '#4ade80' : faceIsLight ? 'rgba(15,23,42,0.20)' : 'rgba(255,255,255,0.18)'}
          />
        </g>
        <g transform="translate(143, 21.5) scale(0.50)">
          <path
            d={highBeamOn ? mdiCarLightHigh : mdiCarLightDimmed}
            fill={highBeamOn ? '#3b82f6' : lowBeamOn ? '#4ade80' : faceIsLight ? 'rgba(15,23,42,0.20)' : 'rgba(255,255,255,0.18)'}
          />
        </g>
        <!-- Car-only left safety telltales (tucked cleanly below lights, clear of curved mode cradle) -->
        {#if hasHarness}
          <g transform="translate(153.5, 40.5) scale(0.48)" class={harnessCrit ? 'animate-pulse-warn' : ''}>
            <path d={DASH_ICONS['racing-harness'].path} fill={harnessColor} />
          </g>
        {:else if seatbeltWarn}
          <g transform="translate(154, 41) scale(0.44)" class={seatbeltAlarm ? 'animate-pulse-warn' : ''}>
            <path d={DASH_ICONS['seatbelt'].path} fill="#ef4444" />
          </g>
        {/if}
        {#if doorWarn}
          <g transform="translate(169, 41) scale(0.44)" class={doorAlarm ? 'animate-pulse-warn' : ''}>
            <path d={DASH_ICONS['door-open'].path} fill="#ef4444" />
          </g>
        {/if}

        <!-- Top-Right: Gear D + Mode Box [S/N/E] + Green EV Ready Car + Right Blinker -->
        {#if speedo.showGear}
          <text
            x="291"
            y="29"
            text-anchor="middle"
            fill={inkColor}
            font-size="13.5"
            font-weight="700"
            font-family="Inter, system-ui, sans-serif"
          >
            {gearDisplay}
          </text>
          <rect
            x="284.5"
            y="33.5"
            width="13"
            height="13.5"
            rx="2.4"
            fill="none"
            stroke={faceIsLight ? 'rgba(15,23,42,0.42)' : 'rgba(255,255,255,0.52)'}
            stroke-width="1.0"
          />
          <text
            x="291"
            y="43.5"
            text-anchor="middle"
            fill={inkColor}
            font-size="9.2"
            font-weight="700"
            font-family="Inter, system-ui, sans-serif"
          >
            {modeBoxText}
          </text>
        {/if}

        <!-- Green EV Car Ready icon (1:1 photo right of Gear D!) -->
        <g transform="translate(326, 28) scale(0.62)">
          <path d={mdiCarElectric} fill={vehicle.engineOn ? '#4ade80' : '#f59e0b'} />
        </g>

        <!-- Right Blinker & Cruise/Handbrake/ABS -->
        <g transform="translate(356, 22) scale(0.46)">
          <path d={DASH_ICONS['turn-right'].path} fill={rightTurnOn ? '#22c55e' : faceIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)'} />
        </g>
        {#if vehicle.cruise}
          <g transform="translate(310, 21) scale(0.46)">
            <path d={DASH_ICONS['cruise-on'].path} fill="#22c55e" />
          </g>
        {/if}
        {#if brakeWarn}
          <g transform="translate(372, 22) scale(0.44)">
            <path d={DASH_ICONS['handbrake'].path} fill="#ef4444" />
          </g>
        {/if}
        {#if vehicle.absActive}
          <g transform="translate(372, 36) scale(0.44)">
            <path d={DASH_ICONS['abs-fault'].path} fill="#f59e0b" />
          </g>
        {/if}
        {#if engWarn}
          <g transform="translate(310, 36) scale(0.44)">
            <path d={DASH_ICONS['battery-low'].path} fill="#f59e0b" />
          </g>
        {/if}
      {/if}

      <!-- 3. LEFT WING: CURVED CHEEK NOS GAUGE + ENGINE POWER CONCAVE FINE-BAR GRAPH (1:1 Image 3) + PWR / TORQUE + SWEEPING AVG (1:1 Image 4) -->
      {#if showNos}
        <g>
          <!-- Outer contoured hairline guide rail echoing hexagonal cockpit cheek -->
          <path
            d={EV_SPORT_NOS_RAIL_BASE}
            fill="none"
            stroke={faceIsLight ? 'rgba(15,23,42,0.34)' : 'rgba(203,213,225,0.42)'}
            stroke-width="0.95"
            stroke-linecap="round"
          />
          <path
            d={EV_SPORT_NOS_RAIL_PEAK}
            fill="none"
            stroke={nosBoost ? '#c084fc' : redZoneColor}
            stroke-width="1.15"
            stroke-linecap="round"
          />
          {#each EV_SPORT_NOS_TICKS as tk}
            <line
              x1={tk.x1}
              y1={tk.y1}
              x2={tk.x2}
              y2={tk.y2}
              stroke={tk.isPeak ? (nosBoost ? '#c084fc' : redZoneColor) : faceIsLight ? 'rgba(15,23,42,0.45)' : 'rgba(226,232,240,0.62)'}
              stroke-width="0.9"
              stroke-linecap="round"
            />
          {/each}

          <!-- Recessed curved NOS channel track -->
          <path
            d={EV_SPORT_NOS_TRACK}
            fill="none"
            stroke={faceIsLight ? 'rgba(15,23,42,0.14)' : 'rgba(255,255,255,0.12)'}
            stroke-width="3.2"
            stroke-linecap="round"
          />

          <!-- Live luminous curved NOS sweep (strictly 0 when empty) -->
          {#if nosFillPath}
            {#if glowEnabled}
              <path
                d={nosFillPath}
                fill="none"
                stroke={nosColor}
                stroke-opacity={nosBoost ? '0.46' : '0.28'}
                stroke-width="6.4"
                stroke-linecap="round"
                class={nosBoost ? 'animate-pulse-warn' : ''}
              />
            {/if}
            <path
              d={nosFillPath}
              fill="none"
              stroke={nosColor}
              stroke-width="3.2"
              stroke-linecap="round"
              class={nosBoost ? 'animate-pulse-warn' : ''}
            />
            {#if nosTip}
              <circle cx={Number(nosTip.x.toFixed(1))} cy={Number(nosTip.y.toFixed(1))} r="1.5" fill="#ffffff" />
            {/if}
          {/if}
          {#if speedo.showNitroLabel}
            <text
              x="24"
              y="104"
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
      <g>
        <text
          x="102"
          y="59.5"
          text-anchor="middle"
          fill={inkColor}
          fill-opacity="0.90"
          font-size="7.2"
          font-weight="600"
          letter-spacing="0.6"
          font-family="Inter, system-ui, sans-serif"
        >
          ENGINE POWER
        </text>
        <!-- Subtle feathered horizontal underline beneath ENGINE POWER (1:1 Image 3) -->
        <line x1="60" y1="63.5" x2="144" y2="63.5" stroke={`url(#${uid}-subtle-rule)`} stroke-width="0.8" />

        <!-- Soft neon cyan frontier bloom behind active bars -->
        {#if powerFrac > 0.004 && glowEnabled}
          <ellipse
            cx={frontierX}
            cy={Number(((frontierTopY + 102.5) * 0.5).toFixed(1))}
            rx="14"
            ry="15"
            fill={`url(#${uid}-pwr-frontier-glow)`}
          />
        {/if}

        <!-- 28 Ultra-Fine Concave-Ascending Neon Bars (strictly 0 lit at standstill!) -->
        {#each POWER_BARS as bar}
          <rect
            x={bar.x}
            y={bar.yTop}
            width="1.65"
            height={bar.h}
            rx="0.4"
            fill={bar.idx < activeBarCount
              ? `url(#${uid}-pwr-bars)`
              : faceIsLight
                ? 'rgba(15,23,42,0.16)'
                : 'rgba(148,163,184,0.30)'}
            fill-opacity={bar.idx < activeBarCount ? '0.96' : '0.58'}
          />
        {/each}

        <!-- 5 Crisp Upward Slope Scale Ticks along curve (1:1 Image 3!) -->
        {#each POWER_SLOPE_TICKS as st}
          <line
            x1={st.x}
            y1={st.y1}
            x2={st.x}
            y2={st.y2}
            stroke={faceIsLight ? '#334155' : '#cbd5e1'}
            stroke-opacity="0.72"
            stroke-width="0.85"
            stroke-linecap="round"
          />
        {/each}

        <!-- Crisp Curved Bright White Concave Slope Outline (1:1 Image 3!) -->
        <path
          d="M 57,99.5 Q 103,92.0 147,71.5"
          fill="none"
          stroke={faceIsLight ? '#0f172a' : '#e2f7ff'}
          stroke-opacity="0.92"
          stroke-width="1.25"
          stroke-linecap="round"
        />

        <!-- Live Luminous Frontier Vertical Needle on Curve -->
        {#if powerFrac > 0.004}
          <line
            x1={frontierX}
            y1={frontierTopY - 3.5}
            x2={frontierX}
            y2="103.5"
            stroke="#ffffff"
            stroke-width="1.15"
            stroke-linecap="round"
          />
        {/if}

        <!-- PWR kW & TORQUE Nm Twin Readouts -->
        <text
          x="58"
          y="114"
          fill={mutedInk}
          font-size="6.3"
          font-weight="600"
          letter-spacing="0.4"
          font-family="Inter, system-ui, sans-serif"
        >
          PWR
        </text>
        <text
          x="58"
          y="125"
          fill={isRegen ? '#10e898' : inkColor}
          font-size="10.0"
          font-weight="700"
          font-family={numFontFamily}
        >
          {kwDisplay}<tspan font-size="7.0" font-weight="500" fill={mutedInk}> kW</tspan>
        </text>

        <text
          x="146"
          y="114"
          text-anchor="end"
          fill={mutedInk}
          font-size="6.3"
          font-weight="600"
          letter-spacing="0.4"
          font-family="Inter, system-ui, sans-serif"
        >
          TORQUE
        </text>
        <text
          x="146"
          y="125"
          text-anchor="end"
          fill={inkColor}
          font-size="10.0"
          font-weight="700"
          font-family={numFontFamily}
        >
          {torqueDisplay}<tspan font-size="7.0" font-weight="500" fill={mutedInk}> Nm</tspan>
        </text>

        <!-- Bottom AVG Above Sweeping Curved Cyan Wing Shelf & Readout Below (1:1 Image 4!) -->
        <text
          x="102"
          y="137.5"
          text-anchor="middle"
          fill={mutedInk}
          font-size="6.6"
          font-weight="600"
          letter-spacing="0.5"
          font-family="Inter, system-ui, sans-serif"
        >
          AVG
        </text>
        {#if glowEnabled}
          <path
            d="M 52,141.5 L 145,141.5 Q 156,141.5 164,149.5 L 178,163.5"
            fill="none"
            stroke={`url(#${uid}-wing-left)`}
            stroke-opacity="0.28"
            stroke-width="3.2"
            stroke-linecap="round"
          />
        {/if}
        <path
          d="M 52,141.5 L 145,141.5 Q 156,141.5 164,149.5 L 178,163.5"
          fill="none"
          stroke={`url(#${uid}-wing-left)`}
          stroke-width="1.1"
          stroke-linecap="round"
        />
        <text
          x="102"
          y="153.5"
          text-anchor="middle"
          fill={inkColor}
          font-size="8.4"
          font-weight="600"
          font-family="Inter, system-ui, sans-serif"
        >
          {avgConsumption}
        </text>
      </g>

      <!-- 4. CENTER HERO: LUMINOUS DUAL-ZONE 0..8 (POWER %) GAUGE + GLOWING NEEDLE + OPEN SPEED CUTOUT -->
      {#if speedo.showRpm}
        <!-- Open horseshoe concentric electric-cyan double bezel rims (never cut through SPEED!) -->
        <path
          d={OUTER_RIM_1}
          fill="none"
          stroke={primaryCyan}
          stroke-opacity={glowEnabled ? '0.68' : '0.36'}
          stroke-width="1.35"
          stroke-linecap="round"
        />
        <path
          d={OUTER_RIM_2}
          fill="none"
          stroke={primaryCyan}
          stroke-opacity={glowEnabled ? '0.34' : '0.18'}
          stroke-width="0.85"
          stroke-linecap="round"
        />

        <!-- Static dual-zone inner ambient fans (0..5 cyan, 5..8 crimson red) -->
        <path d={cyanZoneFan} fill={`url(#${uid}-cyan-zone)`} />
        <path d={redZoneFan} fill={`url(#${uid}-red-zone)`} />

        <!-- Live active sweep glow fan from 0 up to live needle -->
        {#if activeSweepFan}
          <path d={activeSweepFan} fill={`url(#${uid}-active-fan)`} />
        {/if}

        <!-- Optional comet trail when needle === 'glow' & glow ON -->
        {#if trailSpan}
          <path d={trailSpan} fill={needleColor} fill-opacity="0.28" />
        {/if}

        <!-- Outer luminous dual-zone perimeter arcs -->
        <path d={cyanArcPath} fill="none" stroke={primaryCyan} stroke-width="2.4" stroke-linecap="round" />
        <path d={redArcPath} fill="none" stroke={redZoneColor} stroke-width="2.4" stroke-linecap="round" />

        <!-- Inner thin open metallic arc -->
        <path
          d={INNER_HUB_ARC}
          fill="none"
          stroke={faceIsLight ? 'rgba(15,23,42,0.18)' : 'rgba(255,255,255,0.22)'}
          stroke-width="0.9"
          stroke-linecap="round"
        />

        <!-- Radial Ticks (respecting speedo.ticks) -->
        {#if speedo.ticks !== 'none'}
          {#each DIAL_TICKS as tk}
            {#if speedo.ticks === 'all' || tk.isMajor}
              <line
                x1={tk.x1}
                y1={tk.y1}
                x2={tk.x2}
                y2={tk.y2}
                stroke={tk.isRed ? '#ff6961' : tk.t <= powerFrac && powerFrac > 0.004 ? '#ffffff' : faceIsLight ? '#334155' : '#cbd5e1'}
                stroke-opacity={tk.isMajor ? '0.94' : '0.52'}
                stroke-width={tk.isMajor ? '1.35' : '0.75'}
                stroke-linecap="round"
              />
            {/if}
          {/each}
        {/if}

        <!-- Crisp 0..8 Scale Numerals -->
        {#each DIAL_LABELS as lb}
          <text
            x={lb.x}
            y={lb.y}
            text-anchor="middle"
            fill={lb.isRed ? '#ff5a52' : inkColor}
            fill-opacity={lb.t <= powerFrac + 0.04 ? '1' : '0.84'}
            font-size="8.6"
            font-weight="700"
            font-family="Inter, system-ui, sans-serif"
          >
            {lb.val}
          </text>
        {/each}

        <!-- LIVE LUMINOUS SWEEP NEEDLE (strictly at 0 at standstill, supports default/slim/bold/glow!) -->
        {#if glowEnabled || isGlowNeedle}
          <line
            x1={needleTail[0]}
            y1={needleTail[1]}
            x2={needleTip[0]}
            y2={needleTip[1]}
            stroke={needleColor}
            stroke-opacity={isGlowNeedle ? '0.56' : '0.36'}
            stroke-width={needleWidth + 3.4}
            stroke-linecap="round"
          />
        {/if}
        <line
          x1={needleTail[0]}
          y1={needleTail[1]}
          x2={needleTip[0]}
          y2={needleTip[1]}
          stroke={needleColor}
          stroke-width={needleWidth}
          stroke-linecap="round"
        />
        <!-- Crisp white luminous needle core -->
        <line
          x1={DIAL_CX}
          y1={DIAL_CY}
          x2={needleTip[0]}
          y2={needleTip[1]}
          stroke="#ffffff"
          stroke-opacity="0.92"
          stroke-width={Math.max(1.0, needleWidth * 0.45)}
          stroke-linecap="round"
        />
        <!-- Brushed metallic needle pivot hub + fastener dot -->
        <circle
          cx={DIAL_CX}
          cy={DIAL_CY}
          r="6.2"
          fill={`url(#${uid}-hub-grad)`}
          stroke={needleColor}
          stroke-opacity="0.62"
          stroke-width="1.0"
        />
        <circle cx={DIAL_CX} cy={DIAL_CY} r="1.9" fill="#e2e8f0" fill-opacity="0.72" />

        <!-- Right-of-ring floating Power % readout (exact 1:1 photo's '68%' at 2-o'clock!) -->
        <text
          x="291"
          y="67"
          text-anchor="middle"
          fill={inkColor}
          font-size="8.6"
          font-weight="700"
          font-family="Inter, system-ui, sans-serif"
        >
          {powerPct}%
        </text>
      {/if}

      <!-- Bottom-Center Speed Digital Cutout (NO background badge box! Clean open space 1:1 Image 1 & 4) -->
      <text
        x={DIAL_CX}
        y="124.5"
        text-anchor="middle"
        fill={mutedInk}
        font-size="6.4"
        font-weight="600"
        letter-spacing="0.6"
        font-family="Inter, system-ui, sans-serif"
      >
        SPEED
      </text>
      <text
        x={DIAL_CX}
        y="147.5"
        text-anchor="middle"
        fill={inkColor}
        font-size={speedStr.length >= 3 ? '23.5' : '27.5'}
        font-weight="700"
        letter-spacing="-0.6"
        font-family={numFontFamily}
      >
        {speedStr}
      </text>
      <text
        x={DIAL_CX}
        y="158.5"
        text-anchor="middle"
        fill={mutedInk}
        font-size="7.8"
        font-weight="500"
        font-family="Inter, system-ui, sans-serif"
      >
        {isMph ? 'mph' : 'km/h'}
      </text>

      <!-- 5. RIGHT WING: READY + TEMP 88°C BAR + BATTERY 59% BAR + 284 km RANGE (1:1 photo!) -->
      <g>
        <text
          x="334"
          y="60"
          text-anchor="middle"
          fill={isRegen ? '#10e898' : vehicle.engineOn ? '#4ade80' : '#f59e0b'}
          font-size="8.0"
          font-weight="700"
          letter-spacing="0.8"
          font-family="Inter, system-ui, sans-serif"
        >
          {isRegen ? 'REGEN' : vehicle.engineOn ? 'READY' : 'STANDBY'}
        </text>

        <!-- TEMP Module -->
        <text
          x="334"
          y="74.5"
          text-anchor="middle"
          fill={mutedInk}
          font-size="6.8"
          font-weight="600"
          letter-spacing="0.6"
          font-family="Inter, system-ui, sans-serif"
        >
          TEMP
        </text>
        <g transform="translate(302, 78.2) scale(0.52)">
          <path d={DASH_ICONS['coolant-hot'].path} fill={tempDisplay >= 105 ? '#ef4444' : inkColor} fill-opacity="0.90" />
        </g>
        <text
          x="342"
          y="89.2"
          text-anchor="middle"
          fill={tempDisplay >= 105 ? '#ef4444' : inkColor}
          font-size="11.5"
          font-weight="700"
          font-family={numFontFamily}
        >
          {tempDisplay}<tspan font-size="7.4" font-weight="500" fill={mutedInk}> °C</tspan>
        </text>
        <!-- Thermal horizontal track + live gradient bar -->
        <rect
          x="295"
          y="95.5"
          width="78"
          height="3.2"
          rx="1.6"
          fill={faceIsLight ? 'rgba(15,23,42,0.14)' : 'rgba(255,255,255,0.14)'}
        />
        <rect
          x="295"
          y="95.5"
          width={Number((tempFrac * 78).toFixed(1))}
          height="3.2"
          rx="1.6"
          fill={`url(#${uid}-temp-bar)`}
        />
        <rect
          x={Number((295 + tempFrac * 78 - 1.2).toFixed(1))}
          y="94.2"
          width="2.4"
          height="5.8"
          rx="1"
          fill="#ffffff"
        />

        <!-- BATTERY & RANGE Module Integrated on Sweeping Curved Cyan Wing Shelf (1:1 Image 4!) -->
        {#if speedo.showFuel}
          <text
            x="336"
            y="116"
            text-anchor="middle"
            fill={mutedInk}
            font-size="6.6"
            font-weight="600"
            letter-spacing="0.6"
            font-family="Inter, system-ui, sans-serif"
          >
            BATTERY
          </text>

          <!-- Horizontal glowing battery capsule icon (1:1 Image 4!) -->
          <g transform="translate(303, 124.2)">
            <rect
              x="0"
              y="0"
              width="17.5"
              height="9.2"
              rx="1.8"
              fill={faceIsLight ? 'rgba(15,23,42,0.08)' : 'rgba(0,0,0,0.55)'}
              stroke={battColor}
              stroke-width="1.15"
            />
            <rect x="18.2" y="2.5" width="2.0" height="4.2" rx="0.6" fill={battColor} />
            <rect
              x="1.8"
              y="1.8"
              width={Number(((fuelPct / 100) * 13.9).toFixed(1))}
              height="5.6"
              rx="0.9"
              fill={battColor}
            />
          </g>

          <text
            x="348"
            y="132.8"
            text-anchor="middle"
            fill={inkColor}
            font-size="11.8"
            font-weight="700"
            font-family={numFontFamily}
          >
            {fuelPct}<tspan font-size="8.0" font-weight="600" fill={mutedInk}> %</tspan>
          </text>

          <!-- Right sweeping curved wing shelf (mirror of left AVG wing, 1:1 Image 4!) -->
          {#if glowEnabled}
            <path
              d="M 262,163.5 L 276,149.5 Q 284,141.5 295,141.5 L 388,141.5"
              fill="none"
              stroke={`url(#${uid}-wing-right)`}
              stroke-opacity="0.28"
              stroke-width="3.2"
              stroke-linecap="round"
            />
          {/if}
          <path
            d="M 262,163.5 L 276,149.5 Q 284,141.5 295,141.5 L 388,141.5"
            fill="none"
            stroke={`url(#${uid}-wing-right)`}
            stroke-width="1.1"
            stroke-linecap="round"
          />

          <!-- Live glowing battery fill bar integrated right on the horizontal wing shelf -->
          {#if glowEnabled && fuelPct > 0}
            <rect
              x="301"
              y="139.2"
              width={Number(((fuelPct / 100) * 72).toFixed(1))}
              height="4.6"
              rx="2.3"
              fill={battColor}
              fill-opacity="0.34"
            />
          {/if}
          <rect
            x="301"
            y="140.2"
            width={Number(((fuelPct / 100) * 72).toFixed(1))}
            height="2.6"
            rx="1.3"
            fill={battColor}
          />

          <!-- Clean Range & optional subtle Odometer directly underneath shelf -->
          <text
            x="338"
            y="154"
            text-anchor="middle"
            fill={inkColor}
            fill-opacity="0.94"
            font-size="9.2"
            font-weight="600"
            font-family="Inter, system-ui, sans-serif"
          >
            {evRangeVal}<tspan font-size="7.4" font-weight="500" fill={mutedInk}> {isMph ? 'mi' : 'km'}</tspan>{#if speedo.odometer}<tspan font-size="6.8" fill={mutedInk}> · {odoStr}</tspan>{/if}
          </text>
        {/if}
      </g>
      <!-- Recessed binnacle overhang depth cast shadow, cheek vignettes, sill glint & subtle sapphire glass sheen -->
      <rect x="10" y="10" width="420" height="17" fill={`url(#${uid}-hood-shadow)`} />
      <rect x="14" y="10" width="26" height="156" fill={`url(#${uid}-cheek-left)`} />
      <rect x="400" y="10" width="26" height="156" fill={`url(#${uid}-cheek-right)`} />
      {#if glowEnabled}
        <polygon points="15,10 260,10 155,88 15,126" fill={`url(#${uid}-glass-glint)`} />
      {/if}
      <line
        x1="70"
        y1="163.4"
        x2="370"
        y2="163.4"
        stroke={faceIsLight ? 'rgba(15,23,42,0.14)' : 'rgba(255,255,255,0.14)'}
        stroke-width="0.8"
      />
    </g>
  </svg>
</div>

<style>
  .ev-sport-shake {
    animation: ev-sport-shake-kf 0.36s cubic-bezier(0.36, 0.07, 0.19, 0.97);
  }
  @keyframes ev-sport-shake-kf {
    0%, 100% { transform: translate3d(0, 0, 0); }
    20% { transform: translate3d(-4px, 2px, 0); }
    45% { transform: translate3d(4px, -2px, 0); }
    70% { transform: translate3d(-2px, 1px, 0); }
  }
</style>
