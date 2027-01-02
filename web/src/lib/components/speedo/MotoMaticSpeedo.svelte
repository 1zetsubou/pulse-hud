<script lang="ts" module>
  let motoMaticUid = 0;

  // Upright bold rectangular 7-segment geometry for the Upper NMAX Monochrome LCD (digit box: 26 x 40)
  const NMAX_SEG7_PATHS: { id: string; d: string }[] = [
    { id: 'a', d: 'M 4.2 1.2 L 21.8 1.2 L 18.6 6.2 L 7.4 6.2 Z' },
    { id: 'b', d: 'M 23.6 2.6 L 23.6 18.8 L 18.4 16.8 L 18.4 7.0 Z' },
    { id: 'c', d: 'M 23.6 21.2 L 23.6 37.4 L 18.4 33.0 L 18.4 23.2 Z' },
    { id: 'd', d: 'M 4.2 38.8 L 21.8 38.8 L 18.6 33.8 L 7.4 33.8 Z' },
    { id: 'e', d: 'M 2.4 21.2 L 2.4 37.4 L 7.6 33.0 L 7.6 23.2 Z' },
    { id: 'f', d: 'M 2.4 2.6 L 2.4 18.8 L 7.6 16.8 L 7.6 7.0 Z' },
    { id: 'g', d: 'M 4.6 20.0 L 8.0 17.4 L 18.0 17.4 L 21.4 20.0 L 18.0 22.6 L 8.0 22.6 Z' },
  ];

  // Upper LCD horizontal 6-bar fuel gauge segments (E -> F left to right, 1:1 NMAX Turbo upper screen)
  const NMAX_FUEL_BARS = [0, 1, 2, 3, 4, 5].map((idx) => ({
    idx,
    x: Number((217.0 + idx * 3.8).toFixed(1)),
  }));

  // Lower TFT curved 3D perspective tachometer geometry (0..10 x1000 r/min)
  const TACH_X0 = 112.0;
  const TACH_SPAN = 132.0;
  const TACH_Y_TOP = 102.0;

  function tachYBot(t: number): number {
    return 134.0 - Math.sin(t * Math.PI) * 2.4;
  }

  function tachCurvePath(t: number): string {
    const xt = TACH_X0 + t * TACH_SPAN;
    const yb = tachYBot(t);
    const xm = xt + 3.4;
    const ym = (TACH_Y_TOP + yb) * 0.5;
    const xb = xt + 5.2;
    return `M ${xt.toFixed(1)} ${TACH_Y_TOP.toFixed(1)} Q ${xm.toFixed(1)} ${ym.toFixed(1)} ${xb.toFixed(1)} ${yb.toFixed(1)}`;
  }

  const TACH_RIBS = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map((n) => {
    const t = n / 10;
    return {
      n,
      t,
      path: tachCurvePath(t),
      labelX: Number((TACH_X0 + t * TACH_SPAN + 5.2).toFixed(1)),
    };
  });

  const TACH_DOTS = [0, 1, 2, 3, 4, 5, 6, 7, 8].map((n) => {
    const t = (n + 0.5) / 10;
    return {
      n,
      t,
      cx: Number((TACH_X0 + t * TACH_SPAN + 5.2).toFixed(1)),
    };
  });

  // Lower TFT bottom base arc directly beneath the curved tach ribs
  const TACH_BASE_ARC = `M ${(TACH_X0 + 3.2).toFixed(1)} 134.2 Q ${(TACH_X0 + TACH_SPAN * 0.5 + 5.2).toFixed(1)} 130.6 ${(TACH_X0 + TACH_SPAN + 7.2).toFixed(1)} 134.2`;

  // Lower TFT YECVT 3-stage ascending turbo wedges (1:1 NMAX Turbo Tech MAX photo!)
  const YECVT_WEDGES: { level: 1 | 2 | 3; poly: string; gradSuffix: string }[] = [
    { level: 1, poly: '148.0,174.5 177.2,174.5 179.8,167.8 150.4,170.2', gradSuffix: 'yecvt-1' },
    { level: 2, poly: '180.6,174.5 211.0,174.5 213.8,165.0 183.2,167.5', gradSuffix: 'yecvt-2' },
    { level: 3, poly: '214.4,174.5 247.2,174.5 250.0,162.0 217.2,164.7', gradSuffix: 'yecvt-3' },
  ];

  // Curved boomerang NOS LED segments hugging the NMAX left hexagonal smoked wing contour
  function buildNmaxNosSegments(): {
    railPath: string;
    trackPath: string;
    segs: { idx: number; poly: string }[];
  } {
    const p0x = 60.0, p0y = 155.0;
    const p1x = 22.0, p1y = 108.0;
    const p2x = 50.0, p2y = 83.0;

    const evalQ = (t: number) => {
      const mt = 1 - t;
      const x = mt * mt * p0x + 2 * mt * t * p1x + t * t * p2x;
      const y = mt * mt * p0y + 2 * mt * t * p1y + t * t * p2y;
      const tx = 2 * mt * (p1x - p0x) + 2 * t * (p2x - p1x);
      const ty = 2 * mt * (p1y - p0y) + 2 * t * (p2y - p1y);
      const len = Math.hypot(tx, ty) || 1;
      const nx = -ty / len;
      const ny = tx / len;
      return { x, y, nx, ny };
    };

    const COUNT = 7;
    const HALF_W = 2.6;
    const GAP = 0.028;
    const segs: { idx: number; poly: string }[] = [];

    for (let i = 0; i < COUNT; i++) {
      const t0 = i / COUNT + (i === 0 ? 0 : GAP * 0.5);
      const t1 = (i + 1) / COUNT - (i === COUNT - 1 ? 0 : GAP * 0.5);
      const tm = (t0 + t1) * 0.5;
      const a = evalQ(t0);
      const m = evalQ(tm);
      const b = evalQ(t1);
      const pts = [
        `${(a.x - a.nx * HALF_W).toFixed(1)},${(a.y - a.ny * HALF_W).toFixed(1)}`,
        `${(m.x - m.nx * HALF_W).toFixed(1)},${(m.y - m.ny * HALF_W).toFixed(1)}`,
        `${(b.x - b.nx * HALF_W).toFixed(1)},${(b.y - b.ny * HALF_W).toFixed(1)}`,
        `${(b.x + b.nx * HALF_W).toFixed(1)},${(b.y + b.ny * HALF_W).toFixed(1)}`,
        `${(m.x + m.nx * HALF_W).toFixed(1)},${(m.y + m.ny * HALF_W).toFixed(1)}`,
        `${(a.x + a.nx * HALF_W).toFixed(1)},${(a.y + a.ny * HALF_W).toFixed(1)}`,
      ];
      segs.push({ idx: i, poly: pts.join(' ') });
    }

    const railPts: string[] = [];
    for (let s = 0; s <= 16; s++) {
      const p = evalQ(s / 16);
      railPts.push(`${(p.x - p.nx * 4.4).toFixed(1)},${(p.y - p.ny * 4.4).toFixed(1)}`);
    }
    const railPath = `M ${railPts[0]} L ${railPts.slice(1).join(' L ')}`;
    const trackPath = `M ${p0x} ${p0y} Q ${p1x} ${p1y} ${p2x} ${p2y}`;
    return { railPath, trackPath, segs };
  }

  const NMAX_NOS_GEO = buildNmaxNosSegments();
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import { mdiLightningBolt } from '@mdi/js';
  import { DASH_ICONS, DASH_TONE_HEX } from '$lib/components/icons/dashIcons';
  import { DEFAULT_SETTINGS, SPEEDO_CLOCK_SCALE, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import { hudStore } from '$lib/stores/hud.svelte';
  import {
    createSpeedoPhysics,
    resolveCvtDriveMode,
    stepSpeedoPhysics,
    syncSpeedoPhysicsTargets,
  } from '$lib/speedoPhysics';
  import {
    SEG7_MAP,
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
    forceEv?: boolean;
  }

  let {
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    clockMode = 'game',
    accentColor = '#38bdf8',
    crashSeq = 0,
    compact = false,
    forceEv = false,
  }: Props = $props();

  const uid = `mmat-${++motoMaticUid}`;
  const isEv = $derived(Boolean(forceEv || vehicle.isElectric || vehicle.type === 'ev'));

  let smoothSpeed = $state(0);
  let smoothRpm = $state(0);
  let smoothFuel = $state(68);
  let smoothCoolant = $state(82);
  let isRegen = $state(false);
  let regenLevel = $state<0 | 1 | 2 | 3>(0);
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

  // Dedicated CVT / YECVT roller & pulley physics (zero manual stepped-gear drops!)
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
      regenLevel = regenNow
        ? (clamp(Math.round(Math.abs(phys.rpmDropRate) * 4.2), 1, 3) as 1 | 2 | 3)
        : 0;

      const kSlow = 1 - Math.exp(-rawDt * 7);
      smoothFuel += (tFuel - smoothFuel) * kSlow;
      smoothCoolant += (tCool - smoothCoolant) * kSlow;
      const slowDone = Math.abs(tFuel - smoothFuel) < 0.05 && Math.abs(tCool - smoothCoolant) < 0.05;

      if (!physMoving && slowDone) {
        smoothFuel = tFuel;
        smoothCoolant = tCool;
        isRegen = false;
        regenLevel = 0;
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
      resolveCvtDriveMode(vehicle.driveMode),
      compact,
      performance.now(),
      vehicle.yShift ?? 0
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
  const speedSegDigits = $derived(
    speedStr.split('').map((ch, idx) => ({
      idx,
      litMap: SEG7_MAP[ch] ?? '',
    }))
  );

  // Auto-fit 1/2/3 bold upright NMAX digits cleanly inside upper LCD (x: 112..178) without overlapping km/h or fuel
  const speedSegScale = $derived(speedSegDigits.length >= 3 ? 0.78 : 0.94);
  const speedSegX = $derived.by(() => {
    const n = speedSegDigits.length;
    const w = ((n - 1) * 28.5 + 26) * speedSegScale;
    const rightAnchor = n === 1 ? 168.5 : 176.5;
    return Number((rightAnchor - w).toFixed(1));
  });
  const speedSegY = $derived(speedSegDigits.length >= 3 ? 30.2 : 27.2);

  const useSeg7Speed = $derived((speedo.numFont ?? 'default') === 'default');
  const numFontFamily = $derived(SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default);
  const clockFontFamily = $derived(SPEEDO_FONT_CSS[speedo.clockFont ?? 'digital'] ?? SPEEDO_FONT_CSS.digital);
  const clockSize = $derived(Number((10.4 * (SPEEDO_CLOCK_SCALE[speedo.clockFont ?? 'digital'] ?? 1)).toFixed(1)));
  const clockParts = $derived(splitClockParts(clockMode === 'real' ? realClock || formatRealClock() : vehicle.clock));

  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));
  const customGlow = $derived(hexValid(speedo.colors?.glow));

  // Finish adapts outer cowl & inner satin-silver bridge while preserving crisp OLED dual-screen readability
  const finishStyle = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
        return {
          cowl: `url(#${uid}-cowl-dark)`,
          bridge: `url(#${uid}-bridge-dark)`,
          upperLcd: '#08090d',
          tftBg: '#030508',
          border: 'rgba(255,255,255,0.12)',
          light: false,
        };
      case 'glass':
        return {
          cowl: 'rgba(16,20,28,0.86)',
          bridge: `url(#${uid}-bridge-silver)`,
          upperLcd: 'rgba(10,12,17,0.92)',
          tftBg: 'rgba(4,6,10,0.94)',
          border: 'rgba(255,255,255,0.22)',
          light: false,
        };
      case 'light':
        return {
          cowl: '#cbd5e1',
          bridge: `url(#${uid}-bridge-light)`,
          upperLcd: '#e2e8f0',
          tftBg: '#f1f5f9',
          border: 'rgba(15,23,42,0.22)',
          light: true,
        };
      case 'carbon':
        return {
          cowl: `url(#${uid}-carbon)`,
          bridge: `url(#${uid}-bridge-silver)`,
          upperLcd: '#0a0c10',
          tftBg: '#04060a',
          border: 'rgba(255,255,255,0.16)',
          light: false,
        };
      case 'brushed':
        return {
          cowl: `url(#${uid}-brushed)`,
          bridge: `url(#${uid}-bridge-silver)`,
          upperLcd: '#0b0d12',
          tftBg: '#04060a',
          border: 'rgba(226,232,240,0.34)',
          light: false,
        };
      case 'frosted':
        return {
          cowl: 'rgba(210,222,236,0.86)',
          bridge: `url(#${uid}-bridge-light)`,
          upperLcd: '#dbe4ee',
          tftBg: '#eef2f6',
          border: 'rgba(255,255,255,0.52)',
          light: true,
        };
      case 'neon':
        return {
          cowl: `url(#${uid}-cowl-matte)`,
          bridge: `url(#${uid}-bridge-dark)`,
          upperLcd: '#07090e',
          tftBg: '#03050a',
          border: customGlow || accentColor || '#38bdf8',
          light: false,
        };
      case 'wood':
        return {
          cowl: `url(#${uid}-wood)`,
          bridge: `url(#${uid}-bridge-silver)`,
          upperLcd: '#110d09',
          tftBg: '#080604',
          border: 'rgba(214,166,112,0.42)',
          light: false,
        };
      default:
        return {
          cowl: `url(#${uid}-cowl-matte)`,
          bridge: `url(#${uid}-bridge-silver)`,
          upperLcd: '#0b0d12',
          tftBg: '#04060a',
          border: 'rgba(255,255,255,0.14)',
          light: false,
        };
    }
  });

  const tftTheme = $derived(speedo.tftTheme ?? 'auto');
  const effectiveLight = $derived(
    tftTheme === 'day' ? true : tftTheme === 'night' ? false : finishStyle.light
  );
  const tftFill = $derived(
    customFace || (tftTheme === 'day' ? '#edf2f7' : tftTheme === 'night' ? '#04060a' : finishStyle.tftBg)
  );
  const upperFill = $derived(
    customFace || (tftTheme === 'day' ? '#e2e8f0' : tftTheme === 'night' ? '#0b0d12' : finishStyle.upperLcd)
  );
  const screenIsLight = $derived(customFace ? isLightHex(customFace) : effectiveLight);
  const ink = $derived(customNumbers || (screenIsLight ? '#0f172a' : '#f4f7fb'));
  const mutedInk = $derived(screenIsLight ? 'rgba(15,23,42,0.34)' : 'rgba(244,247,251,0.28)');
  const ghostInk = $derived(screenIsLight ? 'rgba(15,23,42,0.09)' : 'rgba(244,247,251,0.09)');
  const gridRibInk = $derived(screenIsLight ? 'rgba(15,23,42,0.16)' : 'rgba(255,255,255,0.14)');

  // Authentic Dual-Mode Telemetry:
  // - Petrol CVT (NMAX Turbo Tech MAX): TOWN / SPORT + automatic VVA (~6,000 RPM) + Y-Shift 1-2-3
  // - Electric EV (EV Dual TFT): Electric POWER % + automatic REGEN / BOOST + E-Drive 1-2-3 (zero petrol/CVT clutter!)
  const cvtMode = $derived(resolveCvtDriveMode(vehicle.driveMode));
  const evMode = $derived.by<'ECO' | 'NORMAL' | 'SPORT'>(() => {
    const upper = (vehicle.driveMode || 'NORMAL').toUpperCase();
    if (upper === 'ECO') return 'ECO';
    if (upper === 'SPORT' || upper === 'RACE') return 'SPORT';
    return 'NORMAL';
  });
  const isSportMode = $derived(!isEv && cvtMode === 'SPORT');
  const yShift = $derived(clamp(Math.round(vehicle.yShift ?? 0), 0, 3) as 0 | 1 | 2 | 3);
  const vvaActive = $derived(!isEv && vehicle.engineOn && smoothRpm >= hudStore.vvaRpmThreshold);
  const evBoostActive = $derived(isEv && vehicle.engineOn && !isRegen && smoothRpm >= 0.68);
  const isEcoActive = $derived(
    isEv
      ? vehicle.engineOn && (isRegen || smoothRpm < 0.48)
      : vehicle.engineOn && !isSportMode && yShift === 0 && smoothRpm < 0.64
  );

  // Unified 3-stage bar level (Petrol CVT -> Y-Shift 0..3; Electric EV -> live E-Drive / Regen stage 0..3)
  const activeStage = $derived.by<0 | 1 | 2 | 3>(() => {
    if (!isEv) return yShift;
    if (compact) return yShift > 0 ? yShift : 2;
    if (isRegen) return regenLevel;
    if (!vehicle.engineOn || (smoothSpeed <= 0.25 && smoothRpm <= 0.02)) return 0;
    const autoPower: 0 | 1 | 2 | 3 =
      smoothRpm >= 0.72 ? 3 : smoothRpm >= 0.4 ? 2 : smoothRpm >= 0.1 ? 1 : 0;
    return Math.max(autoPower, yShift) as 0 | 1 | 2 | 3;
  });

  // Live curved tachometer sweep position (0..10k r/min)
  const rpmFrac = $derived(clamp(smoothRpm, 0, 1));
  const rpmK = $derived(rpmFrac * 10);
  const cursorPath = $derived(tachCurvePath(rpmFrac));
  const cursorTopX = $derived(TACH_X0 + rpmFrac * TACH_SPAN);
  const cursorBotX = $derived(cursorTopX + 5.2);
  const cursorBotY = $derived(tachYBot(rpmFrac));
  const cursorMidX = $derived(cursorTopX + 3.4);
  const cursorMidY = $derived((TACH_Y_TOP + cursorBotY) * 0.5);

  // Sweeping luminous aurora fill trailing cleanly left of the curved cursor needle
  const tachTrailPath = $derived.by(() => {
    const trailStartT = Math.max(0, rpmFrac - 0.36);
    const sxTop = TACH_X0 + trailStartT * TACH_SPAN;
    const sxBot = sxTop + 5.2;
    const syBot = tachYBot(trailStartT);
    const sxMid = sxTop + 3.4;
    const syMid = (TACH_Y_TOP + syBot) * 0.5;
    return `M ${sxTop.toFixed(1)} ${TACH_Y_TOP.toFixed(1)} L ${cursorTopX.toFixed(1)} ${TACH_Y_TOP.toFixed(1)} Q ${cursorMidX.toFixed(1)} ${cursorMidY.toFixed(1)} ${cursorBotX.toFixed(1)} ${cursorBotY.toFixed(1)} L ${sxBot.toFixed(1)} ${syBot.toFixed(1)} Q ${sxMid.toFixed(1)} ${syMid.toFixed(1)} ${sxTop.toFixed(1)} ${TACH_Y_TOP.toFixed(1)} Z`;
  });

  // Aurora sweep tint syncs live with EV Power/Regen or Petrol Y-Shift Turbo & VVA
  const sweepAccent = $derived.by(() => {
    if (customNeedle) return customNeedle;
    if (isEv) {
      if (isRegen) return '#10b981';
      if (evBoostActive || activeStage >= 3) return '#6366f1';
      if (activeStage === 2) return '#38bdf8';
      return '#22d3ee';
    }
    if (yShift >= 3) return '#ef4444';
    if (yShift === 2) return '#f97316';
    if (yShift === 1) return '#fbbf24';
    if (isSportMode && vvaActive) return '#f97316';
    if (vvaActive) return '#38bdf8';
    return '#5eead4';
  });

  // Dynamic economy / EV battery range telemetry
  const economyKml = $derived.by(() => {
    const base = isSportMode ? 33.4 : 48.6;
    const loadDrop = rpmFrac * (isSportMode ? 11.4 : 11.8);
    const yShiftPenalty = yShift * (isSportMode ? 2.6 : 3.2);
    return clamp(base - loadDrop - yShiftPenalty, 14.5, 53.5);
  });
  const evRangeVal = $derived(Math.round(smoothFuel * 2.8 * (isMph ? 0.621371 : 1)));
  const economyText = $derived.by(() => {
    if (isEv) {
      const pct = Math.round(clamp(smoothFuel, 0, 100));
      return `${pct}% · ${evRangeVal} ${isMph ? 'mi' : 'km'}`;
    }
    if (speedo.fuelDisplay === 'range') {
      return `${Math.round(smoothFuel * 2.4 * (isMph ? 0.621371 : 1))} ${isMph ? 'mi' : 'km'}`;
    }
    return isMph ? `${(economyKml * 2.35215).toFixed(1)} mpg` : `${economyKml.toFixed(1)} km/L`;
  });

  const fuelLit = $derived(smoothFuel <= 1 ? 0 : Math.max(1, Math.round(clamp(smoothFuel / 100, 0, 1) * 6)));
  const fuelCrit = $derived(smoothFuel <= 19);

  // Integrated Left-Wing Curved Boomerang LED NOS Gauge (follows NMAX hexagonal cowl curve)
  const showNos = $derived(!compact && vehicle.hasNitro === true);
  const nosPct = $derived(Math.round(clamp(vehicle.nitro ?? 0, 0, 100)));
  const nosLit = $derived(nosPct <= 0 ? 0 : Math.max(1, Math.round((nosPct / 100) * NMAX_NOS_GEO.segs.length)));
  const nosBoost = $derived(showNos && vehicle.nitroActive === true && nosPct > 0);
  const nosLow = $derived(nosPct > 0 && nosPct <= 20);
  const nosColor = $derived(nosBoost ? '#c084fc' : nosLow ? '#ef4444' : '#38bdf8');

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
  const batteryBarColor = $derived(
    fuelCrit ? (blinkPhase ? '#ef4444' : 'rgba(239,68,68,0.3)') : smoothFuel <= 34 ? '#f59e0b' : '#34d399'
  );
  const odoVal = $derived(Math.round(vehicle.odoKm * (isMph ? 0.621371 : 1)));

  const leftIndOn = $derived((vehicle.indicators === 'left' || vehicle.indicators === 'hazard') && blinkPhase);
  const rightIndOn = $derived((vehicle.indicators === 'right' || vehicle.indicators === 'hazard') && blinkPhase);
  const engineWarn = $derived(vehicle.engineOn && vehicle.engineHealth < 650);
  const tempHot = $derived(smoothCoolant >= 106);
  const tcsActive = $derived(vehicle.engineOn && (vehicle.absActive || (isSportMode && smoothRpm >= 0.88 && smoothSpeed > 8)));
  const weatherSpec = $derived(weatherIconSpec(vehicle.weather, vehicle.isNight));
</script>

<div class="relative inline-flex items-center justify-center select-none {shaking ? 'animate-speedo-shake' : ''}">
  <svg
    viewBox="-8 -8 376 232"
    class={compact ? 'block h-full w-full overflow-visible' : 'block h-[180px] w-[292px] overflow-visible'}
    aria-label="NMAX Turbo Tech MAX Dual-Screen YECVT Speedometer"
  >
    <defs>
      <!-- Outer Tall Protective Hexagonal Scooter Cowl -->
      <linearGradient id={`${uid}-cowl-skirt`} x1="12%" y1="4%" x2="88%" y2="96%">
        <stop offset="0%" stop-color="#363c46" />
        <stop offset="38%" stop-color="#151920" />
        <stop offset="78%" stop-color="#07090d" />
        <stop offset="100%" stop-color="#181d25" />
      </linearGradient>

      <linearGradient id={`${uid}-cowl-chamfer`} x1="10%" y1="0%" x2="90%" y2="100%">
        <stop offset="0%" stop-color="#8b95a5" />
        <stop offset="22%" stop-color="#3a414e" />
        <stop offset="68%" stop-color="#11141b" />
        <stop offset="100%" stop-color="#2c323d" />
      </linearGradient>

      <linearGradient id={`${uid}-cowl-matte`} x1="14%" y1="6%" x2="86%" y2="94%">
        <stop offset="0%" stop-color="#2a2f39" />
        <stop offset="44%" stop-color="#161a22" />
        <stop offset="80%" stop-color="#0c0f14" />
        <stop offset="100%" stop-color="#1d222c" />
      </linearGradient>

      <linearGradient id={`${uid}-cowl-dark`} x1="14%" y1="6%" x2="86%" y2="94%">
        <stop offset="0%" stop-color="#191d25" />
        <stop offset="50%" stop-color="#0a0d12" />
        <stop offset="100%" stop-color="#151921" />
      </linearGradient>

      <!-- Signature Yamaha NMAX Turbo Tech MAX Satin-Titanium Inner H-Bridge Frame (1:1 Photo 2!) -->
      <linearGradient id={`${uid}-bridge-silver`} x1="10%" y1="0%" x2="90%" y2="100%">
        <stop offset="0%" stop-color="#a2aab6" />
        <stop offset="28%" stop-color="#7c8491" />
        <stop offset="62%" stop-color="#5d6572" />
        <stop offset="86%" stop-color="#767f8c" />
        <stop offset="100%" stop-color="#4c535f" />
      </linearGradient>

      <linearGradient id={`${uid}-bridge-dark`} x1="10%" y1="0%" x2="90%" y2="100%">
        <stop offset="0%" stop-color="#434b59" />
        <stop offset="45%" stop-color="#232833" />
        <stop offset="100%" stop-color="#323946" />
      </linearGradient>

      <linearGradient id={`${uid}-bridge-light`} x1="10%" y1="0%" x2="90%" y2="100%">
        <stop offset="0%" stop-color="#e2e8f0" />
        <stop offset="50%" stop-color="#94a3b8" />
        <stop offset="100%" stop-color="#cbd5e1" />
      </linearGradient>

      <linearGradient id={`${uid}-turn-pod`} x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#8b93a0" />
        <stop offset="55%" stop-color="#68707d" />
        <stop offset="100%" stop-color="#4d5460" />
      </linearGradient>

      <!-- Deep Recessed OLED Well Walls (reversed lighting for authentic tall bezel depth) -->
      <linearGradient id={`${uid}-recess-well`} x1="12%" y1="0%" x2="88%" y2="100%">
        <stop offset="0%" stop-color="#05070b" />
        <stop offset="55%" stop-color="#11151d" />
        <stop offset="100%" stop-color="#2c3340" />
      </linearGradient>

      <linearGradient id={`${uid}-overhang-top`} x1="0%" y1="0%" x2="0%" y2="100%">
        <stop offset="0%" stop-color="#000000" stop-opacity="0.65" />
        <stop offset="100%" stop-color="#000000" stop-opacity="0" />
      </linearGradient>

      <linearGradient id={`${uid}-glass-sheen`} x1="0%" y1="0%" x2="72%" y2="85%">
        <stop offset="0%" stop-color="#ffffff" stop-opacity="0.09" />
        <stop offset="30%" stop-color="#ffffff" stop-opacity="0.015" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
      </linearGradient>

      <!-- Sweeping Curved Tachometer Aurora Trail Gradient -->
      <linearGradient
        id={`${uid}-tach-trail`}
        gradientUnits="userSpaceOnUse"
        x1={Math.max(TACH_X0, cursorTopX - 48)}
        y1="118"
        x2={cursorBotX}
        y2="118"
      >
        <stop offset="0%" stop-color={sweepAccent} stop-opacity="0" />
        <stop offset="52%" stop-color={sweepAccent} stop-opacity="0.22" />
        <stop offset="86%" stop-color={sweepAccent} stop-opacity="0.58" />
        <stop offset="100%" stop-color="#ffffff" stop-opacity="0.88" />
      </linearGradient>

      <!-- Circular S-Mode (Crimson) & T-Mode (Cyan-Teal) Radial Halos (zero CSS shadow!) -->
      <radialGradient id={`${uid}-mode-sport`} cx="50%" cy="46%" r="54%">
        <stop offset="0%" stop-color="#ff453a" stop-opacity="0.92" />
        <stop offset="55%" stop-color="#b91c1c" stop-opacity="0.52" />
        <stop offset="84%" stop-color="#450a0a" stop-opacity="0.22" />
        <stop offset="100%" stop-color="#ef4444" stop-opacity="0.72" />
      </radialGradient>

      <radialGradient id={`${uid}-mode-town`} cx="50%" cy="46%" r="54%">
        <stop offset="0%" stop-color="#38bdf8" stop-opacity="0.88" />
        <stop offset="55%" stop-color="#0284c7" stop-opacity="0.48" />
        <stop offset="84%" stop-color="#082f49" stop-opacity="0.22" />
        <stop offset="100%" stop-color="#38bdf8" stop-opacity="0.72" />
      </radialGradient>

      <radialGradient id={`${uid}-mode-ev`} cx="50%" cy="46%" r="54%">
        <stop offset="0%" stop-color="#22d3ee" stop-opacity="0.90" />
        <stop offset="52%" stop-color="#059669" stop-opacity="0.50" />
        <stop offset="84%" stop-color="#022c22" stop-opacity="0.24" />
        <stop offset="100%" stop-color="#34d399" stop-opacity="0.76" />
      </radialGradient>

      <!-- YECVT 3-Stage Ascending Turbo Gradients (Petrol: Amber -> Coral -> Crimson) -->
      <linearGradient id={`${uid}-yecvt-1`} x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#f59e0b" />
        <stop offset="100%" stop-color="#fb923c" />
      </linearGradient>
      <linearGradient id={`${uid}-yecvt-2`} x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#f97316" />
        <stop offset="100%" stop-color="#ef4444" />
      </linearGradient>
      <linearGradient id={`${uid}-yecvt-3`} x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#ef4444" />
        <stop offset="100%" stop-color="#dc2626" />
      </linearGradient>

      <!-- EV E-Drive & Regen 3-Stage Ascending Gradients (Cyan -> Electric Blue -> Indigo / Emerald Regen) -->
      <linearGradient id={`${uid}-ev-1`} x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#22d3ee" />
        <stop offset="100%" stop-color="#38bdf8" />
      </linearGradient>
      <linearGradient id={`${uid}-ev-2`} x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#38bdf8" />
        <stop offset="100%" stop-color="#3b82f6" />
      </linearGradient>
      <linearGradient id={`${uid}-ev-3`} x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#3b82f6" />
        <stop offset="100%" stop-color="#818cf8" />
      </linearGradient>
      <linearGradient id={`${uid}-regen-bar`} x1="0%" y1="50%" x2="100%" y2="50%">
        <stop offset="0%" stop-color="#34d399" />
        <stop offset="100%" stop-color="#10b981" />
      </linearGradient>

      <!-- Additional Finish Textures -->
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

      <clipPath id={`${uid}-upper-clip`}>
        <rect x="109" y="23" width="142" height="46" rx="2" />
      </clipPath>
      <clipPath id={`${uid}-tft-clip`}>
        <rect x="104" y="81" width="152" height="106" rx="2.5" />
      </clipPath>
    </defs>

    <!-- ==================== 1:1 YAMAHA NMAX TURBO TECH MAX HEXAGONAL COWL ==================== -->
    <!-- Layer 1: Extruded Tall Protective Cowl Skirt -->
    <path
      d="M 102 6 L 258 6 Q 282 6 298 22 L 348 92 Q 358 108 348 124 L 302 192 Q 288 208 264 208 L 96 208 Q 72 208 58 192 L 12 124 Q 2 108 12 92 L 62 22 Q 78 6 102 6 Z"
      fill="#030406"
      transform="translate(1.5, 3.4)"
    />
    <path
      d="M 102 6 L 258 6 Q 282 6 298 22 L 348 92 Q 358 108 348 124 L 302 192 Q 288 208 264 208 L 96 208 Q 72 208 58 192 L 12 124 Q 2 108 12 92 L 62 22 Q 78 6 102 6 Z"
      fill={`url(#${uid}-cowl-skirt)`}
      stroke="#05070a"
      stroke-width="1.1"
      transform="translate(1, 2.3)"
    />

    <!-- Layer 2: Outer Metallic Chamfer Lip -->
    <path
      d="M 102 3 L 258 3 Q 282 3 298 19 L 348 89 Q 358 105 348 121 L 302 189 Q 288 205 264 205 L 96 205 Q 72 205 58 189 L 12 121 Q 2 105 12 89 L 62 19 Q 78 3 102 3 Z"
      fill={`url(#${uid}-cowl-chamfer)`}
      stroke={speedo.finish === 'neon' ? finishStyle.border : '#06080c'}
      stroke-width={speedo.finish === 'neon' ? '2.2' : '1.1'}
    />

    <!-- Layer 3: Sculpted Matte Scooter Dashboard Body -->
    <path
      d="M 104 7.5 L 256 7.5 Q 278 7.5 293 22.5 L 342 91 Q 351 105 342 119 L 297 185 Q 284 200 262 200 L 98 200 Q 76 200 63 185 L 18 119 Q 9 105 18 91 L 67 22.5 Q 82 7.5 104 7.5 Z"
      fill={finishStyle.cowl}
    />

    <!-- Layer 4: Deep Recessed Instrument Bay -->
    <path
      d="M 106 14 L 254 14 Q 273 14 286 27 L 333 93 Q 341 105 333 117 L 292 180 Q 281 194 261 194 L 99 194 Q 79 194 68 180 L 27 117 Q 19 105 27 93 L 74 27 Q 87 14 106 14 Z"
      fill={`url(#${uid}-recess-well)`}
      stroke="#040508"
      stroke-width="1"
    />

    <!-- ===== LEFT & RIGHT SMOKED TELLTALE WING PANELS (100% MOTORCYCLE-ONLY!) ===== -->
    <!-- Left Smoked Wing -->
    <path
      d="M 55 75 L 92 77 L 92 188 L 79 188 Q 70 188 64 178 L 31 119 Q 24 107 31 95 L 44 79 Q 48 75 55 75 Z"
      fill="#0a0c11"
      stroke="rgba(255,255,255,0.08)"
      stroke-width="0.8"
    />
    <!-- Integrated Curved Boomerang 7-LED NOS Gauge hugging the NMAX Left Hexagonal Cowl -->
    {#if showNos}
      <g>
        <!-- Smooth outer curved hairline rail echoing the hexagonal wing contour -->
        <path
          d={NMAX_NOS_GEO.railPath}
          fill="none"
          stroke={nosBoost ? 'rgba(192,132,252,0.65)' : 'rgba(148,163,184,0.34)'}
          stroke-width="1.0"
          stroke-linecap="round"
        />
        <!-- Subtle curved recessed channel groove -->
        <path
          d={NMAX_NOS_GEO.trackPath}
          fill="none"
          stroke="#05070b"
          stroke-width="6.8"
          stroke-linecap="round"
        />
        <!-- 7 Contoured Curved LED Segments sweeping from bottom (0%) around apex to top (100%) -->
        {#each NMAX_NOS_GEO.segs as seg}
          <polygon
            points={seg.poly}
            fill={seg.idx < nosLit
              ? nosBoost
                ? '#c084fc'
                : seg.idx >= 6
                  ? '#f97316'
                  : nosColor
              : 'rgba(255,255,255,0.10)'}
            class={seg.idx < nosLit && nosBoost ? 'animate-pulse-warn' : ''}
          />
        {/each}
        {#if speedo.showNitroLabel}
          <text
            x="24"
            y="112"
            fill={nosBoost ? '#c084fc' : nosLow ? '#ef4444' : '#eef4fb'}
            stroke="rgba(6,9,16,0.9)"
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
    <!-- Right Smoked Wing (Mirrored) -->
    <path
      d="M 305 75 L 268 77 L 268 188 L 281 188 Q 290 188 296 178 L 329 119 Q 336 107 329 95 L 316 79 Q 312 75 305 75 Z"
      fill="#0a0c11"
      stroke="rgba(255,255,255,0.08)"
      stroke-width="0.8"
    />

    <!-- ===== SIGNATURE SATIN-SILVER BRUSHED H-FRAME BRIDGE (1:1 NMAX TURBO TECH MAX!) ===== -->
    <path
      d="M 105 17.5 L 255 17.5 Q 271 17.5 282 28.5 L 304 61 Q 308 67 300 71 L 266 74.5 L 266 189 Q 266 193 260 193 L 100 193 Q 94 193 94 189 L 94 74.5 L 60 71 Q 52 67 56 61 L 78 28.5 Q 89 17.5 105 17.5 Z"
      fill={finishStyle.bridge}
      stroke="rgba(255,255,255,0.22)"
      stroke-width="0.8"
    />

    <!-- ===== TOP-LEFT & TOP-RIGHT BRUSHED-SILVER TURN-SIGNAL PODS (1:1 PHOTO 2!) ===== -->
    <!-- Left Turn Pod -->
    <path
      d="M 88 23 L 101 23 L 101 64 L 63 64 Q 58 64 61 59 L 81 28 Q 84 23 88 23 Z"
      fill={leftIndOn && speedo.showLamps ? 'rgba(34,197,94,0.34)' : `url(#${uid}-turn-pod)`}
      stroke="#1e222b"
      stroke-width="1"
    />
    {#if speedo.showLamps}
      <polygon
        points="73,45 83,38.5 83,42.3 90,42.3 90,47.7 83,47.7 83,51.5"
        fill={leftIndOn ? '#22c55e' : '#181c24'}
      />
    {/if}

    <!-- Right Turn Pod (Mirrored) -->
    <path
      d="M 272 23 L 259 23 L 259 64 L 297 64 Q 302 64 299 59 L 279 28 Q 276 23 272 23 Z"
      fill={rightIndOn && speedo.showLamps ? 'rgba(34,197,94,0.34)' : `url(#${uid}-turn-pod)`}
      stroke="#1e222b"
      stroke-width="1"
    />
    {#if speedo.showLamps}
      <polygon
        points="287,45 277,38.5 277,42.3 270,42.3 270,47.7 277,47.7 277,51.5"
        fill={rightIndOn ? '#22c55e' : '#181c24'}
      />
    {/if}

    <!-- ===== MOTORCYCLE-ONLY TELLTALES IN LEFT & RIGHT SMOKED WINGS (1:1 PHOTO 2!) ===== -->
    {#if speedo.showLamps}
      <!-- LEFT WING: High/Low Beam, TCS, Cruise, CVT (exact mirror symmetry with right wing!) -->
      <g transform="translate(69, 85) scale(0.56)">
        <path
          d={DASH_ICONS['high-beam'].path}
          fill={vehicle.lights === 2 ? DASH_TONE_HEX.blue : vehicle.lights === 1 ? '#22c55e' : 'rgba(255,255,255,0.22)'}
        />
      </g>
      <text
        x="76"
        y="120"
        fill={tcsActive ? '#f97316' : 'rgba(255,255,255,0.22)'}
        font-size="9.4"
        font-weight="900"
        text-anchor="middle"
        letter-spacing="0.03em"
      >
        TCS
      </text>
      <g transform="translate(69.3, 134) scale(0.56)">
        <path d={DASH_ICONS['cruise-on'].path} fill={vehicle.cruise ? '#22c55e' : 'rgba(255,255,255,0.20)'} />
      </g>
      <text
        x="78"
        y="172.5"
        fill={isEv
          ? vehicle.engineOn
            ? '#22c55e'
            : 'rgba(255,255,255,0.20)'
          : engineWarn
            ? '#f59e0b'
            : vehicle.engineOn
              ? 'rgba(244,247,251,0.74)'
              : 'rgba(255,255,255,0.20)'}
        font-size={isEv ? '7.2' : '8.6'}
        font-weight="800"
        text-anchor="middle"
        letter-spacing={isEv ? '0.03em' : '0.06em'}
      >
        {isEv ? 'READY' : 'CVT'}
      </text>

      <!-- RIGHT WING: Check Engine / EV Battery Fault, Coolant/Batt Temp, (ABS), Stop-Start (A) / Regen Bolt -->
      <g transform="translate(277.6, 85) scale(0.56)">
        <path
          d={isEv ? DASH_ICONS['ev-range-low'].path : DASH_ICONS['check-engine'].path}
          fill={isEv
            ? fuelCrit || engineWarn
              ? '#f59e0b'
              : 'rgba(255,255,255,0.20)'
            : engineWarn
              ? '#f59e0b'
              : 'rgba(255,255,255,0.20)'}
        />
      </g>
      <g transform="translate(277.3, 110) scale(0.56)">
        <path d={DASH_ICONS['coolant-hot'].path} fill={tempHot ? '#ef4444' : 'rgba(255,255,255,0.20)'} />
      </g>
      <g transform="translate(276.8, 134) scale(0.60)">
        <path d={DASH_ICONS['abs-fault'].path} fill={vehicle.absActive ? '#f97316' : 'rgba(255,255,255,0.20)'} />
      </g>
      <!-- Encircled Stop & Start (A) on Petrol CVT / Encircled Regen Bolt on Electric EV -->
      <circle
        cx="282"
        cy="169"
        r="6.4"
        fill="none"
        stroke={isEcoActive ? '#22c55e' : 'rgba(255,255,255,0.22)'}
        stroke-width="1.25"
      />
      {#if isEv}
        <g transform="translate(277.2, 164.2) scale(0.4)">
          <path d={mdiLightningBolt} fill={isEcoActive ? '#22c55e' : 'rgba(255,255,255,0.24)'} />
        </g>
      {:else}
        <text
          x="282"
          y="172.4"
          fill={isEcoActive ? '#22c55e' : 'rgba(255,255,255,0.22)'}
          font-size="8.6"
          font-weight="800"
          text-anchor="middle"
        >
          A
        </text>
      {/if}
    {/if}

    <!-- ==================== SCREEN 1 (UPPER): MONOCHROME NEGATIVE LCD (SPEED + FUEL + ODO) ==================== -->
    <rect x="106.5" y="20.5" width="147" height="51" rx="3" fill="#07090d" stroke="#2c3340" stroke-width="0.9" />
    <rect x="109" y="23" width="142" height="46" rx="2" fill={upperFill} />

    <g clip-path={`url(#${uid}-upper-clip)`}>
      <!-- Giant Upright Bold NMAX Speed Readout -->
      {#if useSeg7Speed}
        <g transform={`translate(${speedSegX}, ${speedSegY}) scale(${speedSegScale})`}>
          {#each speedSegDigits as d}
            <g transform={`translate(${d.idx * 28.5}, 0)`}>
              {#each NMAX_SEG7_PATHS as seg}
                <path d={seg.d} fill={ghostInk} />
                {#if d.litMap.includes(seg.id)}
                  <path d={seg.d} fill={ink} />
                {/if}
              {/each}
            </g>
          {/each}
        </g>
      {:else}
        <text
          x="148"
          y="59.5"
          fill={ink}
          font-size={speedStr.length >= 3 ? '31' : '38'}
          font-weight="800"
          text-anchor="middle"
          style="font-family: {numFontFamily};"
        >
          {speedDisplay}
        </text>
      {/if}

      <text x="179.5" y="65.2" fill={mutedInk} font-size="6.0" font-weight="800" text-anchor="start">
        {isMph ? 'mph' : 'km/h'}
      </text>

      <!-- Upper-Right Horizontal 6-Bar Fuel (Petrol) or Battery (EV) Gauge -->
      {#if speedo.showFuel}
        <rect
          x="196"
          y="26.8"
          width="51.5"
          height="16.4"
          rx="1.2"
          fill="none"
          stroke={mutedInk}
          stroke-width="0.85"
        />
        <text x="200.5" y="38.0" fill={fuelCrit ? '#ef4444' : ink} font-size="7.4" font-weight="900" text-anchor="middle">
          {isEv ? '–' : 'E'}
        </text>
        <line x1="205.2" y1="26.8" x2="205.2" y2="43.2" stroke={mutedInk} stroke-width="0.7" />
        <g transform={isEv ? 'translate(206.1, 30.6) scale(0.36)' : 'translate(206.3, 30.8) scale(0.34)'}>
          <path
            d={isEv ? mdiLightningBolt : DASH_ICONS['fuel-low'].path}
            fill={isEv ? batteryBarColor : fuelCrit && blinkPhase ? '#ef4444' : ink}
          />
        </g>
        <line x1="215.2" y1="26.8" x2="215.2" y2="43.2" stroke={mutedInk} stroke-width="0.7" />

        {#each NMAX_FUEL_BARS as fb}
          <rect
            x={fb.x}
            y="29.3"
            width="2.9"
            height="11.4"
            rx="0.5"
            fill={fb.idx < fuelLit
              ? isEv
                ? batteryBarColor
                : fuelCrit && fb.idx === 0
                  ? blinkPhase
                    ? '#ef4444'
                    : 'rgba(239,68,68,0.28)'
                  : ink
              : ghostInk}
          />
        {/each}

        <text x="243.5" y="38.0" fill={isEv ? '#34d399' : ink} font-size="7.2" font-weight="900" text-anchor="middle">
          {isEv ? '+' : 'F'}
        </text>
      {/if}

      <!-- Subtle Horizontal Divider & Lower-Right ODO Readout (1:1 Photo 2!) -->
      <line x1="196" y1="46.2" x2="247.5" y2="46.2" stroke={mutedInk} stroke-width="0.7" />
      {#if speedo.odometer}
        <text x="196.5" y="54.2" fill={mutedInk} font-size="5.8" font-weight="800" letter-spacing="0.06em">
          ODO
        </text>
        <text
          x="247"
          y="65.2"
          fill={ink}
          font-size="11.6"
          font-weight="800"
          text-anchor="end"
          letter-spacing="0.04em"
          style="font-family: {clockFontFamily};"
        >
          {odoVal}
        </text>
      {/if}

      <!-- Recessed Top Overhang Depth Shade & Subtle Glass Sheen -->
      <rect x="109" y="23" width="142" height="5.5" fill={`url(#${uid}-overhang-top)`} pointer-events="none" />
      <path d="M 109 23 L 251 23 L 251 42 Q 180 50 109 56 Z" fill={`url(#${uid}-glass-sheen)`} pointer-events="none" />
    </g>

    <!-- ==================== SCREEN 2 (LOWER): FULL-COLOR OLED TFT (CURVED RPM + S/T MODE + YECVT 1-2-3) ==================== -->
    <rect x="101.5" y="78.5" width="157" height="111" rx="3.2" fill="#06080c" stroke="#2c3340" stroke-width="0.95" />
    <rect x="104" y="81" width="152" height="106" rx="2.5" fill={tftFill} />

    <g clip-path={`url(#${uid}-tft-clip)`}>
      <!-- 1. TFT Header Bar: Clock + Weather + Automatic VVA + Top-Right [S/T] [1/2/3] Squares (1:1 Photo 2!) -->
      <text
        x="110"
        y="94.5"
        fill={ink}
        font-size={clockSize}
        font-weight="800"
        text-anchor="start"
        letter-spacing="0.05em"
        style="font-family: {clockFontFamily};"
      >
        {clockParts.hh}<tspan class={compact ? '' : 'animate-clock-colon'}>:</tspan>{clockParts.mm}
      </text>
      <g transform="translate(148, 85.4) scale(0.36)">
        <path d={weatherSpec.path} fill={weatherSpec.color} opacity="0.92" />
      </g>

      <!-- Automatic Status Pill: VVA on Petrol CVT | REGEN / BOOST / ECO on Electric EV -->
      <rect
        x={isEv ? '170' : '174'}
        y="85.2"
        width={isEv ? '32' : '25'}
        height="9.4"
        rx="1.6"
        fill={isEv
          ? isRegen
            ? '#22c55e'
            : evBoostActive
              ? '#22d3ee'
              : 'none'
          : vvaActive
            ? '#38bdf8'
            : 'none'}
        stroke={isEv
          ? isRegen
            ? '#22c55e'
            : evBoostActive
              ? '#22d3ee'
              : gridRibInk
          : vvaActive
            ? '#38bdf8'
            : gridRibInk}
        stroke-width="0.8"
      />
      <text
        x="186"
        y="92.0"
        fill={isEv
          ? isRegen || evBoostActive
            ? '#04121f'
            : mutedInk
          : vvaActive
            ? '#04121f'
            : mutedInk}
        font-size="5.8"
        font-weight="900"
        text-anchor="middle"
        letter-spacing="0.06em"
      >
        {isEv ? (isRegen ? 'REGEN' : evBoostActive ? 'BOOST' : 'ECO') : 'VVA'}
      </text>

      <!-- Top-Right Iconic [ S / T / E ] + [ 1 / 2 / 3 ] Squares (1:1 Photo 2!) -->
      <rect
        x="225.5"
        y="84.5"
        width="11.4"
        height="10.8"
        rx="1.5"
        fill={isEv
          ? isRegen
            ? '#10b981'
            : evMode === 'SPORT'
              ? '#e11d48'
              : evMode === 'ECO'
                ? '#10b981'
                : '#06b6d4'
          : isSportMode
            ? '#e11d48'
            : '#0284c7'}
      />
      <text
        x="231.2"
        y="92.6"
        fill="#ffffff"
        font-size="8.0"
        font-weight="900"
        text-anchor="middle"
      >
        {isEv ? (evMode === 'SPORT' ? 'S' : evMode === 'ECO' ? 'E' : 'N') : isSportMode ? 'S' : 'T'}
      </text>

      <rect
        x="239.2"
        y="84.5"
        width="11.4"
        height="10.8"
        rx="1.5"
        fill={activeStage > 0 ? (screenIsLight ? '#0f172a' : '#f8fafc') : 'none'}
        stroke={activeStage > 0 ? (screenIsLight ? '#0f172a' : '#f8fafc') : mutedInk}
        stroke-width="0.9"
      />
      <text
        x="244.9"
        y="92.6"
        fill={activeStage > 0 ? (screenIsLight ? '#ffffff' : '#0b0e14') : mutedInk}
        font-size="8.0"
        font-weight="900"
        text-anchor="middle"
      >
        {activeStage > 0 ? activeStage : '–'}
      </text>

      <line x1="107" y1="98.6" x2="253" y2="98.6" stroke={gridRibInk} stroke-width="0.7" />

      <!-- 2. Iconic Curved 3D Perspective Tachometer with Luminous Sweep Trail (1:1 Photo 2!) -->
      {#if speedo.showRpm}
        <!-- Curved vertical grid ribs (0..10 x1000 r/min) -->
        {#each TACH_RIBS as rib}
          <path d={rib.path} fill="none" stroke={gridRibInk} stroke-width="0.7" />
        {/each}

        <!-- Luminous aurora sweep trailing left behind the bright white curved cursor -->
        {#if rpmFrac > 0.01}
          <path d={tachTrailPath} fill={`url(#${uid}-tach-trail)`} />
        {/if}

        <!-- Razor-sharp curved RPM cursor line (high contrast in both Day & Night TFT!) -->
        <path
          d={cursorPath}
          fill="none"
          stroke={customNeedle || (screenIsLight ? '#0f172a' : '#ffffff')}
          stroke-width="2.0"
          stroke-linecap="round"
        />

        <!-- Gently arched baseline under the tach ribs -->
        <path d={TACH_BASE_ARC} fill="none" stroke={mutedInk} stroke-width="0.85" />

        <!-- Dynamic scale numbers 0 · 1 · 2 · 3 · 4 · 5 · 6 · 7 · 8 · 9 (lit bright white up to active RPM!) -->
        {#each TACH_RIBS as rib}
          {#if rib.n <= 9}
            <text
              x={rib.labelX}
              y="142.8"
              fill={rib.n <= rpmK + 0.08 ? ink : mutedInk}
              font-size="7.4"
              font-weight="700"
              text-anchor="middle"
            >
              {rib.n}
            </text>
          {/if}
        {/each}
        {#each TACH_DOTS as dot}
          <circle
            cx={dot.cx}
            cy="140.4"
            r="0.8"
            fill={dot.n + 0.5 <= rpmK + 0.05 ? ink : mutedInk}
          />
        {/each}
        <text x="251" y="149.2" fill={mutedInk} font-size="4.8" font-weight="700" text-anchor="end">
          {isEv ? 'x10% PWR' : 'x1000 r/min'}
        </text>
      {/if}

      <!-- 3. Bottom Zone: Circular Mode Ring (S/T on Petrol CVT | EV on Electric) + 3-Stage Ascending Bar -->
      <circle
        cx="126"
        cy="168.5"
        r="15.2"
        fill={isEv ? `url(#${uid}-mode-ev)` : isSportMode ? `url(#${uid}-mode-sport)` : `url(#${uid}-mode-town)`}
        stroke={isEv ? (isRegen ? '#34d399' : '#22d3ee') : isSportMode ? '#ff5247' : '#38bdf8'}
        stroke-width="1.35"
      />
      <circle
        cx="126"
        cy="168.5"
        r="12.6"
        fill="none"
        stroke="rgba(255,255,255,0.22)"
        stroke-width="0.6"
      />
      <text
        x="126"
        y="168.5"
        fill="#ffffff"
        font-size={isEv ? '10.6' : '13.2'}
        font-weight="900"
        font-style="italic"
        text-anchor="middle"
      >
        {isEv ? 'EV' : isSportMode ? 'S' : 'T'}
      </text>
      <text
        x="126"
        y="176.8"
        fill="rgba(255,255,255,0.88)"
        font-size="5.4"
        font-weight="800"
        text-anchor="middle"
        letter-spacing="0.08em"
      >
        MODE
      </text>

      <!-- Right Stage Title (YECVT on Petrol | E-DRIVE / REGEN on EV) + Live Economy / Battery Range -->
      <text
        x="148"
        y="159.2"
        fill={isEv && isRegen ? '#34d399' : ink}
        font-size="7.0"
        font-weight="800"
        letter-spacing="0.06em"
      >
        {isEv ? (isRegen ? 'REGEN' : 'E-DRIVE') : 'YECVT'}
      </text>
      <text x="250" y="159.2" fill={mutedInk} font-size="6.0" font-weight="700" text-anchor="end">
        {economyText}
      </text>

      <!-- 3 Ascending Stage Wedges (Petrol YECVT 1-2-3 | Electric E-Drive / Regen 1-2-3) -->
      {#each YECVT_WEDGES as w}
        <polygon
          points={w.poly}
          fill={activeStage >= w.level
            ? isEv
              ? isRegen
                ? `url(#${uid}-regen-bar)`
                : `url(#${uid}-ev-${w.level})`
              : `url(#${uid}-${w.gradSuffix})`
            : screenIsLight
              ? 'rgba(15,23,42,0.08)'
              : 'rgba(255,255,255,0.06)'}
          stroke={activeStage >= w.level
            ? screenIsLight
              ? 'rgba(15,23,42,0.24)'
              : 'rgba(255,255,255,0.35)'
            : gridRibInk}
          stroke-width="0.7"
          stroke-linejoin="round"
        />
      {/each}

      <!-- Bottom Scale Rail: ——— 1 ——— 2 ——— 3 -->
      <line x1="148" y1="180.5" x2="171.5" y2="180.5" stroke={activeStage >= 1 ? ink : mutedInk} stroke-width="0.85" />
      <text x="176.5" y="183.0" fill={activeStage >= 1 ? ink : mutedInk} font-size="7.0" font-weight="800" text-anchor="middle">
        1
      </text>
      <line x1="182" y1="180.5" x2="205.5" y2="180.5" stroke={activeStage >= 2 ? ink : mutedInk} stroke-width="0.85" />
      <text x="210.5" y="183.0" fill={activeStage >= 2 ? ink : mutedInk} font-size="7.0" font-weight="800" text-anchor="middle">
        2
      </text>
      <line x1="216" y1="180.5" x2="240.5" y2="180.5" stroke={activeStage >= 3 ? ink : mutedInk} stroke-width="0.85" />
      <text x="245.5" y="183.0" fill={activeStage >= 3 ? ink : mutedInk} font-size="7.0" font-weight="800" text-anchor="middle">
        3
      </text>

      <!-- Recessed Top Overhang Depth Shade & Subtle Anti-Reflective Glass Sheen -->
      <rect x="104" y="81" width="152" height="6.5" fill={`url(#${uid}-overhang-top)`} pointer-events="none" />
      <path d="M 104 81 L 256 81 L 256 116 Q 180 132 104 148 Z" fill={`url(#${uid}-glass-sheen)`} pointer-events="none" />
    </g>
  </svg>
</div>
