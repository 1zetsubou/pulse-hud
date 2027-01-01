<script lang="ts">
  import { onMount } from 'svelte';
  import PulseIcon from '$lib/components/icons/PulseIcon.svelte';
  import { DEFAULT_SETTINGS, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import type { ClockMode, SpeedoConfig, VehicleState } from '$lib/types';

  interface Props {
    vehicle: VehicleState;
    speedo?: SpeedoConfig;
    variant: 'cycle_modern' | 'cycle_computer' | 'cycle_minimal';
    clockMode?: ClockMode;
    accentColor?: string;
    compact?: boolean;
  }

  let {
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    variant,
    clockMode = 'game',
    accentColor = '#6be6ff',
    compact = false,
  }: Props = $props();

  const unit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(unit === 'mph');
  const unitLabel = $derived(isMph ? 'MPH' : 'KM/H');
  const unitLower = $derived(isMph ? 'mph' : 'km/h');
  const altUnit = $derived(isMph ? 'FT' : 'M');

  // Real-world bicycle physics: wheel momentum + freewheel hub (0 RPM/Watts when coasting or braking) + physiological HR lag
  let smoothSpeedMs = $state(0);
  let smoothCadence = $state(0);
  let smoothWatts = $state(0);
  let smoothBpm = $state(72);
  let realClock = $state('');

  function formatRealNow(): string {
    const d = new Date();
    return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
  }

  $effect(() => {
    if (compact || clockMode !== 'real') return;
    realClock = formatRealNow();
    const id = window.setInterval(() => {
      realClock = formatRealNow();
    }, 10000);
    return () => window.clearInterval(id);
  });

  let tSpeed = 0;
  let tCad = 0;
  let tWatts = 0;
  let tHr = 72;
  let tweenRaf = 0;
  let tweenLast = 0;

  function ensureTweenLoop() {
    if (tweenRaf) return;
    tweenLast = performance.now();

    const step = (now: number) => {
      const dt = Math.min(0.064, Math.max(0.001, (now - tweenLast) / 1000));
      tweenLast = now;

      smoothSpeedMs += (tSpeed - smoothSpeedMs) * (1 - Math.exp(-dt * 12));
      smoothCadence += (tCad - smoothCadence) * (1 - Math.exp(-dt * (tCad === 0 ? 10 : 8)));
      smoothWatts += (tWatts - smoothWatts) * (1 - Math.exp(-dt * (tWatts === 0 ? 12 : 8.5)));
      // Human heart rate rises & recovers organically (slower physiological inertia than wheel speed)
      smoothBpm += (tHr - smoothBpm) * (1 - Math.exp(-dt * (tHr > smoothBpm ? 1.5 : 0.85)));

      const settled =
        Math.abs(tSpeed - smoothSpeedMs) < 0.015 &&
        Math.abs(tCad - smoothCadence) < 0.25 &&
        Math.abs(tWatts - smoothWatts) < 0.5 &&
        Math.abs(tHr - smoothBpm) < 0.2;

      if (settled) {
        smoothSpeedMs = tSpeed;
        smoothCadence = tCad;
        smoothWatts = tWatts;
        smoothBpm = tHr;
        tweenRaf = 0;
        return;
      }
      tweenRaf = requestAnimationFrame(step);
    };

    tweenRaf = requestAnimationFrame(step);
  }

  $effect(() => {
    const targetSpd = Math.max(0, vehicle.speedMs ?? 0);
    const pedalEffort = clamp(vehicle.rpm ?? 0, 0, 1);
    const spdNorm = clamp(targetSpd / 14.5, 0, 1);
    // Freewheel disengages immediately when rider stops pedaling (rpm <= 0.03) or comes to a stop
    const activelyPedaling = targetSpd > 0.25 && pedalEffort > 0.03;
    tSpeed = targetSpd;
    tCad = activelyPedaling ? clamp(34 + pedalEffort * 64 + spdNorm * 16, 0, 118) : 0;
    tWatts = activelyPedaling ? clamp(35 + pedalEffort * 255 + spdNorm * 130, 0, 440) : 0;
    tHr = clamp(70 + (tWatts / 400) * 106 + spdNorm * 14, 68, 184);

    if (compact) {
      smoothSpeedMs = tSpeed;
      smoothCadence = tCad;
      smoothWatts = tWatts;
      smoothBpm = tHr;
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

  const speedVal = $derived(Math.max(0, Math.round(smoothSpeedMs * (isMph ? 2.23694 : 3.6))));
  const maxSpeed = $derived(isMph ? 40 : 60);
  const speedFrac = $derived(clamp((smoothSpeedMs * (isMph ? 2.23694 : 3.6)) / maxSpeed, 0, 1));

  const rawAltM = $derived(Math.max(0, vehicle.altitude ?? 0));
  const altDisplay = $derived(Math.round(isMph ? rawAltM * 3.28084 : rawAltM));

  const cadenceRpm = $derived(Math.round(smoothCadence));
  const heartBpm = $derived(Math.round(smoothBpm));
  const tripVal = $derived((vehicle.tripKm * (isMph ? 0.621371 : 1)).toFixed(1));
  const tripUnit = $derived(isMph ? 'MI' : 'KM');

  const numFontCss = $derived(SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default);
  const primaryCol = $derived(speedo.colors?.needle || accentColor || '#6be6ff');

  // Parse hex helper for smooth polar comet sweep & light-mode contrast tuning
  function parseRgb(hex: string): [number, number, number] {
    const clean = (hex || '').trim().replace('#', '');
    if (/^[0-9a-fA-F]{6}$/.test(clean)) {
      return [
        parseInt(clean.slice(0, 2), 16),
        parseInt(clean.slice(2, 4), 16),
        parseInt(clean.slice(4, 6), 16),
      ];
    }
    return [226, 232, 240];
  }

  function rgbRgba(rgb: [number, number, number], alpha: number): string {
    return `rgba(${rgb[0]}, ${rgb[1]}, ${rgb[2]}, ${alpha.toFixed(3)})`;
  }

  const primaryRgb = $derived(parseRgb(primaryCol));

  // Dedicated Light / Dark LCD mode for GPS Bike Computer (driven by Settings -> TFT Screen Mode)
  const compLightMode = $derived.by(() => {
    const theme = speedo.tftTheme ?? 'auto';
    if (theme === 'day') return true;
    if (theme === 'night') return false;
    return vehicle.isNight !== true;
  });

  // Ensure accent stays vibrant and readable on bright Light LCD screen
  const compAccent = $derived.by(() => {
    if (!compLightMode) return primaryCol;
    const [r, g, b] = primaryRgb;
    const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    if (lum <= 0.6) return primaryCol;
    return `rgb(${Math.round(r * 0.55)}, ${Math.round(g * 0.55)}, ${Math.round(b * 0.55)})`;
  });

  const isLightFinish = $derived(speedo.finish === 'light' || speedo.finish === 'frosted');
  const minBg = $derived(
    speedo.colors?.face ||
      (isLightFinish
        ? 'linear-gradient(138deg, rgba(224, 243, 255, 0.28) 0%, rgba(176, 214, 244, 0.16) 50%, rgba(206, 232, 252, 0.24) 100%), rgba(18, 32, 48, 0.62)'
        : 'linear-gradient(138deg, rgba(220, 238, 255, 0.10) 0%, rgba(15, 21, 32, 0.88) 100%)')
  );
  const minInk = $derived(speedo.colors?.numbers || '#f4f8ff');
  const minMuted = $derived('rgba(198, 214, 234, 0.68)');

  const clockStr = $derived(
    clockMode === 'real' ? realClock || formatRealNow() : vehicle.clock || '00:00'
  );

  // ===== CYCLE RING GEOMETRY (Frameless hairline outer arch + swept polar-fade comet ribbon) =====
  const CX = 112;
  const CY = 108;
  const R_OUTER = 77;
  const R_BAND_OUT = 68.5;
  const R_BAND_IN = 49;
  const START_DEG = 152; // Bottom-left (0)
  const SWEEP_DEG = 236; // Clean open horseshoe arch across top to bottom-right (MAX)
  const END_DEG = START_DEG + SWEEP_DEG;

  function polar(deg: number, r: number): { x: number; y: number } {
    const rad = (deg * Math.PI) / 180;
    return { x: CX + Math.cos(rad) * r, y: CY + Math.sin(rad) * r };
  }

  function arcPath(r: number, a0: number, a1: number): string {
    const p0 = polar(a0, r);
    const p1 = polar(a1, r);
    const large = a1 - a0 > 180 ? 1 : 0;
    return `M ${p0.x.toFixed(2)} ${p0.y.toFixed(2)} A ${r} ${r} 0 ${large} 1 ${p1.x.toFixed(2)} ${p1.y.toFixed(2)}`;
  }

  function sectorPath(rIn: number, rOut: number, a0: number, a1: number): string {
    const o0 = polar(a0, rOut);
    const o1 = polar(a1, rOut);
    const i1 = polar(a1, rIn);
    const i0 = polar(a0, rIn);
    const large = a1 - a0 > 180 ? 1 : 0;
    return `M ${o0.x.toFixed(2)} ${o0.y.toFixed(2)} A ${rOut} ${rOut} 0 ${large} 1 ${o1.x.toFixed(2)} ${o1.y.toFixed(2)} L ${i1.x.toFixed(2)} ${i1.y.toFixed(2)} A ${rIn} ${rIn} 0 ${large} 0 ${i0.x.toFixed(2)} ${i0.y.toFixed(2)} Z`;
  }

  const outerHairlineD = arcPath(R_OUTER, START_DEG, END_DEG);
  const startCapIn = polar(START_DEG, R_OUTER - 8);
  const startCapOut = polar(START_DEG, R_OUTER);
  const endCapIn = polar(END_DEG, R_OUTER - 8);
  const endCapOut = polar(END_DEG, R_OUTER);

  // Perimeter ticks & labels (0..60 km/h or 0..40 mph)
  const scaleMajorCount = $derived(isMph ? 4 : 6);
  const scaleTicks = $derived.by(() => {
    const majorN = scaleMajorCount;
    const totalSteps = majorN * 2;
    const items: {
      x1: number;
      y1: number;
      x2: number;
      y2: number;
      lx: number;
      ly: number;
      label: string;
      major: boolean;
      isEnd: boolean;
    }[] = [];

    for (let i = 0; i <= totalSteps; i++) {
      const frac = i / totalSteps;
      const deg = START_DEG + frac * SWEEP_DEG;
      const major = i % 2 === 0;
      const pOut = polar(deg, R_OUTER);
      const pIn = polar(deg, major ? R_OUTER - 6.5 : R_OUTER - 3.6);
      const pLbl = polar(deg, R_OUTER + 14);
      items.push({
        x1: pIn.x,
        y1: pIn.y,
        x2: pOut.x,
        y2: pOut.y,
        lx: pLbl.x,
        ly: pLbl.y,
        label: major ? String(Math.round(frac * maxSpeed)) : '',
        major,
        isEnd: i === 0 || i === totalSteps,
      });
    }
    return items;
  });

  // Smooth 36-slice polar comet sweep from 0 up to exact current speed angle
  const WEDGE_SLICES = 36;
  const cometSlices = $derived.by(() => {
    const sweepNow = SWEEP_DEG * speedFrac;
    if (sweepNow < 0.8) return [];
    const [pr, pg, pb] = primaryRgb;
    // Deep indigo-slate twilight tail blended smoothly into radiant leading primaryCol
    const tr = Math.round(18 + pr * 0.22);
    const tg = Math.round(26 + pg * 0.22);
    const tb = Math.round(52 + pb * 0.28);

    const step = sweepNow / WEDGE_SLICES;
    const out: { d: string; fill: string }[] = [];
    for (let i = 0; i < WEDGE_SLICES; i++) {
      const t = (i + 0.5) / WEDGE_SLICES;
      const a0 = START_DEG + i * step;
      const a1 = START_DEG + Math.min(sweepNow, (i + 1) * step + 0.55);
      const mix = Math.pow(t, 1.35);
      const r = Math.round(tr + (pr - tr) * mix);
      const g = Math.round(tg + (pg - tg) * mix);
      const b = Math.round(tb + (pb - tb) * mix);
      const alpha = 0.04 + Math.pow(t, 1.75) * 0.92;
      out.push({
        d: sectorPath(R_BAND_IN, R_BAND_OUT, a0, a1),
        fill: `rgba(${r}, ${g}, ${b}, ${alpha.toFixed(3)})`,
      });
    }
    return out;
  });

  const leadEdge = $derived.by(() => {
    if (speedFrac <= 0.008) return null;
    const deg = START_DEG + SWEEP_DEG * speedFrac;
    return {
      pIn: polar(deg, R_BAND_IN),
      pOut: polar(deg, R_BAND_OUT),
    };
  });
</script>

<div
  class="select-none"
  style={compact ? 'transform: scale(0.68); transform-origin: center;' : undefined}
>
  {#if variant === 'cycle_modern'}
    <!-- 1. CYCLE RING: Frameless hairline arch + smooth polar comet gradient ribbon (zero pill box, zero blur) -->
    <div class="relative h-[182px] w-[224px]">
      <svg viewBox="0 0 224 182" class="h-full w-full overflow-visible" aria-hidden="true">
        <!-- Smooth polar-faded comet ribbon from 0 to active speed -->
        {#each cometSlices as sl}
          <path d={sl.d} fill={sl.fill} />
        {/each}

        <!-- Crisp leading tip highlight line at active speed angle -->
        {#if leadEdge}
          <line
            x1={leadEdge.pIn.x}
            y1={leadEdge.pIn.y}
            x2={leadEdge.pOut.x}
            y2={leadEdge.pOut.y}
            stroke={primaryCol}
            stroke-width="2"
            stroke-linecap="butt"
          />
        {/if}

        <!-- Crisp thin outer perimeter hairline arc + inward end brackets -->
        <path
          d={outerHairlineD}
          fill="none"
          stroke="rgba(244, 248, 255, 0.90)"
          stroke-width="1.35"
          stroke-linecap="butt"
        />
        <line
          x1={startCapIn.x}
          y1={startCapIn.y}
          x2={startCapOut.x}
          y2={startCapOut.y}
          stroke="rgba(244, 248, 255, 0.92)"
          stroke-width="1.45"
        />
        <line
          x1={endCapIn.x}
          y1={endCapIn.y}
          x2={endCapOut.x}
          y2={endCapOut.y}
          stroke="rgba(244, 248, 255, 0.92)"
          stroke-width="1.45"
        />

        <!-- Inward scale ticks & crisp outer perimeter numerals -->
        {#each scaleTicks as tk}
          {#if !tk.isEnd}
            <line
              x1={tk.x1}
              y1={tk.y1}
              x2={tk.x2}
              y2={tk.y2}
              stroke={tk.major ? 'rgba(244, 248, 255, 0.88)' : 'rgba(244, 248, 255, 0.50)'}
              stroke-width={tk.major ? 1.25 : 0.95}
            />
          {/if}
          {#if tk.label}
            <text
              x={tk.lx}
              y={tk.ly}
              text-anchor="middle"
              dominant-baseline="central"
              fill="rgba(244, 248, 255, 0.86)"
              font-size="8.5"
              font-weight="600"
              style="font-family: {numFontCss};"
            >
              {tk.label}
            </text>
          {/if}
        {/each}
      </svg>

      <!-- Clean bold wide center readout matching reference layout -->
      <div class="pointer-events-none absolute inset-0 flex flex-col items-center justify-center pt-[22px]">
        <div class="flex items-baseline gap-1.5 leading-none">
          <span
            class="text-[40px] font-extrabold leading-none tracking-tight tabular-nums"
            style="font-family: {numFontCss}; color: {speedo.colors?.numbers || '#ffffff'};"
          >
            {speedVal}
          </span>
          <span class="text-[11px] font-semibold tracking-wide text-white/85">
            {unitLower}
          </span>
        </div>
        <span class="mt-1.5 text-[10.5px] font-medium uppercase tracking-[0.22em] text-white/75">
          SPEED
        </span>
        <span class="mt-1 font-sans text-[9px] font-semibold tracking-wider tabular-nums text-white/55">
          ALT {altDisplay}{altUnit}
        </span>
      </div>
    </div>

  {:else if variant === 'cycle_computer'}
    <!-- 2. GPS BIKE COMPUTER: Ruggedized head unit supporting Light (Day) & Dark (Night) TFT Screen Mode -->
    <div
      class="relative flex w-[178px] flex-col rounded-[22px] p-[8px]"
      style="background: linear-gradient(160deg, #2b3341 0%, #161b25 55%, #0e121a 100%); border: 1.5px solid rgba(255,255,255,0.13);"
    >
      <!-- Sculpted physical side buttons -->
      <span class="pointer-events-none absolute -left-[3px] top-[46px] h-[22px] w-[3px] rounded-l bg-[#3c4657]"></span>
      <span class="pointer-events-none absolute -right-[3px] top-[42px] h-[18px] w-[3px] rounded-r bg-[#3c4657]"></span>
      <span class="pointer-events-none absolute -right-[3px] top-[68px] h-[18px] w-[3px] rounded-r bg-[#3c4657]"></span>

      <!-- Adaptive Light (Day) / Dark (Night) Cycling Screen -->
      <div
        class="flex flex-col overflow-hidden rounded-[15px] transition-colors duration-200"
        style="
          background: {compLightMode ? '#eef4fa' : '#0a0f18'};
          border: 1px solid {compLightMode ? 'rgba(15, 27, 43, 0.14)' : 'rgba(255, 255, 255, 0.08)'};
        "
      >
        <!-- Top GPS & theme status bar -->
        <div
          class="flex items-center justify-between px-2.5 py-1.5 text-[9px] font-bold tracking-wider"
          style="
            background: {compLightMode ? '#dfe9f4' : 'rgba(255, 255, 255, 0.045)'};
            color: {compLightMode ? '#435a75' : 'rgba(182, 196, 216, 0.72)'};
          "
        >
          <span class="inline-flex items-center gap-1" style="color: {compAccent};">
            <span class="h-[5px] w-[5px] rounded-full" style="background: {compAccent};"></span>
            <span>GPS</span>
          </span>
          <span class="tabular-nums">{clockStr}</span>
        </div>

        <!-- Upper row: Cadence | Elevation -->
        <div
          class="grid grid-cols-2"
          style="
            border-top: 1px solid {compLightMode ? 'rgba(15, 27, 43, 0.10)' : 'rgba(255, 255, 255, 0.08)'};
            border-bottom: 1px solid {compLightMode ? 'rgba(15, 27, 43, 0.10)' : 'rgba(255, 255, 255, 0.08)'};
          "
        >
          <div
            class="flex flex-col items-center py-1.5"
            style="border-right: 1px solid {compLightMode ? 'rgba(15, 27, 43, 0.10)' : 'rgba(255, 255, 255, 0.08)'};"
          >
            <span
              class="text-[8.5px] font-bold uppercase tracking-wider"
              style="color: {compLightMode ? '#526882' : 'rgba(182, 196, 216, 0.65)'};"
            >
              CADENCE
            </span>
            <div class="mt-0.5 flex items-baseline gap-0.5">
              <span
                class="text-[16px] font-extrabold leading-none tabular-nums"
                style="color: {compLightMode ? '#0b1524' : '#f4f8ff'};"
              >
                {cadenceRpm}
              </span>
              <span
                class="text-[8px] font-bold"
                style="color: {compLightMode ? '#526882' : 'rgba(182, 196, 216, 0.65)'};"
              >
                RPM
              </span>
            </div>
          </div>

          <div class="flex flex-col items-center py-1.5">
            <span
              class="text-[8.5px] font-bold uppercase tracking-wider"
              style="color: {compLightMode ? '#526882' : 'rgba(182, 196, 216, 0.65)'};"
            >
              ELEV
            </span>
            <div class="mt-0.5 flex items-baseline gap-0.5">
              <span
                class="text-[16px] font-extrabold leading-none tabular-nums"
                style="color: {compLightMode ? '#0b1524' : '#f4f8ff'};"
              >
                {altDisplay}
              </span>
              <span
                class="text-[8px] font-bold"
                style="color: {compLightMode ? '#526882' : 'rgba(182, 196, 216, 0.65)'};"
              >
                {altUnit}
              </span>
            </div>
          </div>
        </div>

        <!-- Center hero speed & effort bar -->
        <div class="flex flex-col items-center px-3 py-3">
          <span
            class="text-[9px] font-bold uppercase tracking-[0.14em]"
            style="color: {compLightMode ? '#526882' : 'rgba(182, 196, 216, 0.65)'};"
          >
            SPEED
          </span>
          <div class="mt-0.5 flex items-baseline gap-1">
            <span
              class="text-[44px] font-black leading-none tabular-nums"
              style="font-family: {numFontCss}; color: {compLightMode ? '#0b1524' : (speedo.colors?.numbers || '#f4f8ff')};"
            >
              {speedVal}
            </span>
            <span class="text-[10px] font-extrabold uppercase" style="color: {compAccent};">
              {unitLabel}
            </span>
          </div>
          <div
            class="mt-2.5 h-[4.5px] w-full overflow-hidden rounded-full"
            style="background: {compLightMode ? 'rgba(15, 27, 43, 0.12)' : 'rgba(255, 255, 255, 0.10)'};"
          >
            <div
              class="h-full rounded-full transition-[width] duration-150"
              style="width: {Math.round(speedFrac * 100)}%; background: {compAccent};"
            ></div>
          </div>
        </div>

        <!-- Bottom row: Heart Rate | Trip -->
        <div
          class="grid grid-cols-2"
          style="border-top: 1px solid {compLightMode ? 'rgba(15, 27, 43, 0.10)' : 'rgba(255, 255, 255, 0.08)'};"
        >
          <div
            class="flex flex-col items-center py-1.5"
            style="border-right: 1px solid {compLightMode ? 'rgba(15, 27, 43, 0.10)' : 'rgba(255, 255, 255, 0.08)'};"
          >
            <span
              class="text-[8.5px] font-bold uppercase tracking-wider"
              style="color: {compLightMode ? '#dc2626' : '#ff5f72'};"
            >
              HEART
            </span>
            <div class="mt-0.5 flex items-baseline gap-0.5">
              <span
                class="text-[15px] font-extrabold leading-none tabular-nums"
                style="color: {compLightMode ? '#0b1524' : '#f4f8ff'};"
              >
                {heartBpm}
              </span>
              <span
                class="text-[8px] font-bold"
                style="color: {compLightMode ? '#526882' : 'rgba(182, 196, 216, 0.65)'};"
              >
                BPM
              </span>
            </div>
          </div>

          <div class="flex flex-col items-center py-1.5">
            <span
              class="text-[8.5px] font-bold uppercase tracking-wider"
              style="color: {compLightMode ? '#526882' : 'rgba(182, 196, 216, 0.65)'};"
            >
              {speedo.odometer !== false ? 'TRIP' : 'POWER'}
            </span>
            <div class="mt-0.5 flex items-baseline gap-0.5">
              <span
                class="text-[15px] font-extrabold leading-none tabular-nums"
                style="color: {compLightMode ? '#0b1524' : '#f4f8ff'};"
              >
                {speedo.odometer !== false ? tripVal : Math.round(smoothWatts)}
              </span>
              <span
                class="text-[8px] font-bold"
                style="color: {compLightMode ? '#526882' : 'rgba(182, 196, 216, 0.65)'};"
              >
                {speedo.odometer !== false ? tripUnit : 'W'}
              </span>
            </div>
          </div>
        </div>
      </div>

      <!-- Subtle bottom bezel chin indicator -->
      <div class="mt-1.5 flex items-center justify-center">
        <span class="h-[3px] w-7 rounded-full bg-white/[0.16]"></span>
      </div>
    </div>

  {:else}
    <!-- 3. CYCLE MINIMAL: Refined horizontal pill preserving the clean compact silhouette + embedded speed bar -->
    <div
      class="relative inline-flex h-[48px] w-max flex-col justify-center overflow-hidden whitespace-nowrap rounded-[12px] px-3"
      style="background: {minBg};"
    >
      <div class="flex items-center gap-2.5 pb-[2px]">
        <!-- Compact tinted bicycle icon badge -->
        <span
          class="flex h-[26px] w-[26px] shrink-0 items-center justify-center rounded-[8px]"
          style="background: {rgbRgba(primaryRgb, 0.18)}; color: {primaryCol};"
        >
          <PulseIcon name="cycle" size={14} />
        </span>

        <!-- Primary Speed + Unit -->
        <div class="flex items-baseline gap-1.5 leading-none">
          <span
            class="text-[26px] font-black leading-none tabular-nums"
            style="font-family: {numFontCss}; color: {minInk};"
          >
            {speedVal}
          </span>
          <span class="text-[9.5px] font-extrabold uppercase tracking-wider" style="color: {primaryCol};">
            {unitLabel}
          </span>
        </div>

        <span class="h-5 w-[1px] shrink-0 bg-white/[0.14]"></span>

        <!-- Compact Elevation + Cadence telemetry -->
        <div class="flex items-center gap-2.5 leading-none">
          <div class="flex flex-col gap-0.5">
            <span class="text-[8px] font-bold uppercase tracking-wider" style="color: {minMuted};">
              ALT
            </span>
            <span class="font-sans text-[11px] font-bold tabular-nums" style="color: {minInk};">
              {altDisplay}{altUnit}
            </span>
          </div>

          <div class="flex flex-col gap-0.5">
            <span class="text-[8px] font-bold uppercase tracking-wider" style="color: {minMuted};">
              CAD
            </span>
            <span class="font-sans text-[11px] font-bold tabular-nums" style="color: {minInk};">
              {cadenceRpm}
            </span>
          </div>
        </div>
      </div>

      <!-- Razor-thin bottom effort / speed progress track -->
      <div class="absolute inset-x-0 bottom-0 h-[2.5px] bg-white/[0.08]">
        <div
          class="h-full transition-[width] duration-150"
          style="width: {Math.round(speedFrac * 100)}%; background: {primaryCol};"
        ></div>
      </div>
    </div>
  {/if}
</div>
