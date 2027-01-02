<script lang="ts" module>
  let boatUidSeq = 0;
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import PulseIcon from '$lib/components/icons/PulseIcon.svelte';
  import NitroRimArc from './NitroRimArc.svelte';
  import { DEFAULT_SETTINGS, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import type { SpeedoConfig, VehicleState } from '$lib/types';

  interface Props {
    vehicle: VehicleState;
    speedo?: SpeedoConfig;
    variant: 'boat_modern' | 'boat_minimal';
    accentColor?: string;
    compact?: boolean;
  }

  let {
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    variant,
    accentColor = '#6be6ff',
    compact = false,
  }: Props = $props();

  const uid = `boat-${++boatUidSeq}`;

  const unit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(unit === 'mph');
  const unitLabel = $derived(isMph ? 'MPH' : 'KM/H');

  // Real-world marine hydrodynamic speed damping (smooth water inertia, zero car-gear steps)
  let smoothSpeedMs = $state(0);

  let tSpeed = 0;
  let tweenRaf = 0;
  let tweenLast = 0;

  function ensureTweenLoop() {
    if (tweenRaf) return;
    tweenLast = performance.now();

    const step = (now: number) => {
      const dt = Math.min(0.064, Math.max(0.001, (now - tweenLast) / 1000));
      tweenLast = now;

      // Heavy fluid water inertia: slightly smoother glide when settling off-plane
      const rate = tSpeed >= smoothSpeedMs ? 10.5 : 7.5;
      smoothSpeedMs += (tSpeed - smoothSpeedMs) * (1 - Math.exp(-dt * rate));

      if (Math.abs(tSpeed - smoothSpeedMs) < 0.015) {
        smoothSpeedMs = tSpeed;
        tweenRaf = 0;
        return;
      }
      tweenRaf = requestAnimationFrame(step);
    };

    tweenRaf = requestAnimationFrame(step);
  }

  $effect(() => {
    tSpeed = Math.max(0, vehicle.speedMs ?? 0);
    if (compact) {
      smoothSpeedMs = tSpeed;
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
  const knots = $derived(Math.max(0, Math.round(smoothSpeedMs * 1.94384)));
  const speedFrac = $derived(clamp((smoothSpeedMs * (isMph ? 2.23694 : 3.6)) / (isMph ? 75 : 120), 0, 1));

  const fuelPct = $derived(clamp(Math.round(vehicle.fuel ?? 0), 0, 100));
  const enginePct = $derived(
    vehicle.engineOn ? clamp(Math.round((vehicle.engineHealth ?? 1000) / 10), 0, 100) : 0
  );
  const headingDeg = $derived(Math.round((((360 - (vehicle.heading ?? 0)) % 360) + 360) % 360) % 360);
  const cardinal = $derived.by(() => {
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'] as const;
    return dirs[Math.round(headingDeg / 45) % 8];
  });
  // Authentic marine direct-drive throttle binnacle state: F (Forward) / N (Neutral) / R (Reverse) — never car 1-6 gears
  const gearLabel = $derived(
    vehicle.gear === 'R' ? 'R' : speedVal > 0 || vehicle.gear === 'F' ? 'F' : 'N'
  );
  const anchored = $derived(vehicle.anchored === true);
  const lightsOn = $derived((vehicle.lights ?? 0) > 0);

  const numFontCss = $derived(SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default);
  const primaryCol = $derived(speedo.colors?.needle || accentColor || '#6be6ff');
  const isLightFace = $derived(speedo.finish === 'light' || speedo.finish === 'frosted');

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

  // Keep accent vibrant & legible on bright satin-light screen finishes
  const dialAccent = $derived.by(() => {
    if (!isLightFace) return primaryCol;
    const [r, g, b] = primaryRgb;
    const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    if (lum <= 0.62) return primaryCol;
    return `rgb(${Math.round(r * 0.56)}, ${Math.round(g * 0.56)}, ${Math.round(b * 0.56)})`;
  });

  const screenFill = $derived(
    speedo.colors?.face || (isLightFace ? '#f2f6fb' : '#06090f')
  );
  const minSurfaceBg = $derived(
    speedo.colors?.face ||
      (isLightFace
        ? 'linear-gradient(145deg, rgba(232, 243, 253, 0.90) 0%, rgba(202, 222, 242, 0.86) 100%)'
        : 'linear-gradient(145deg, rgba(20, 27, 39, 0.90) 0%, rgba(10, 14, 21, 0.92) 100%)')
  );
  const minBorder = $derived(
    isLightFace ? 'rgba(15, 27, 43, 0.14)' : 'rgba(255, 255, 255, 0.085)'
  );
  const inkPrimary = $derived(speedo.colors?.numbers || (isLightFace ? '#0c1626' : '#f4f8ff'));
  const inkMuted = $derived(isLightFace ? 'rgba(24, 42, 66, 0.62)' : 'rgba(176, 192, 214, 0.66)');
  const trackStroke = $derived(isLightFace ? 'rgba(15, 27, 43, 0.12)' : 'rgba(255, 255, 255, 0.10)');

  const fuelColor = $derived(fuelPct <= 15 ? '#ff4d5e' : fuelPct <= 25 ? '#ffb830' : dialAccent);
  const engColor = $derived(
    !vehicle.engineOn
      ? '#ff4d5e'
      : enginePct <= 25
        ? '#ff4d5e'
        : enginePct <= 55
          ? '#ffb830'
          : isLightFace
            ? '#16a34a'
            : '#5ef29e'
  );
  const lightLampColor = $derived(
    lightsOn
      ? isLightFace
        ? '#16a34a'
        : '#5ef29e'
      : isLightFace
        ? 'rgba(15, 27, 43, 0.18)'
        : 'rgba(255, 255, 255, 0.18)'
  );
  const anchorLampColor = $derived(
    anchored
      ? dialAccent
      : isLightFace
        ? 'rgba(15, 27, 43, 0.18)'
        : 'rgba(255, 255, 255, 0.18)'
  );

  // ===== SMART KNOB SCREEN iF GEOMETRY (204x204 CNC Rotary Bezel + Circular OLED) =====
  const CX = 102;
  const CY = 102;
  const R_RING = 76;
  const START_DEG = 142; // Bottom-left 0
  const SWEEP_DEG = 256; // Precision UDDT rotary arch across top to bottom-right MAX
  const END_DEG = START_DEG + SWEEP_DEG;

  function polar(deg: number, r: number): { x: number; y: number } {
    const rad = (deg * Math.PI) / 180;
    return { x: CX + Math.cos(rad) * r, y: CY + Math.sin(rad) * r };
  }

  function arcPath(r: number, a0: number, a1: number, ccw = false): string {
    const p0 = polar(a0, r);
    const p1 = polar(a1, r);
    const span = Math.abs(a1 - a0);
    const large = span > 180 ? 1 : 0;
    const sweepFlag = ccw ? 0 : 1;
    return `M ${p0.x.toFixed(2)} ${p0.y.toFixed(2)} A ${r} ${r} 0 ${large} ${sweepFlag} ${p1.x.toFixed(2)} ${p1.y.toFixed(2)}`;
  }

  // 72 precision knurled micro-flutes etched around the physical rotary metal bezel
  const knurlTicks = Array.from({ length: 72 }, (_, i) => {
    const deg = i * 5;
    const p1 = polar(deg, 93.4);
    const p2 = polar(deg, 99.3);
    // Subtle specular lighting modulation from top-left (~225deg)
    const radDiff = ((deg - 225) * Math.PI) / 180;
    const lit = Math.cos(radDiff) > 0;
    return { x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y, lit };
  });

  // Main UDDT rotary track & 41 ultra-fine radial precision ticks inside the ring
  const speedTrackD = arcPath(R_RING, START_DEG, END_DEG);
  const TICK_COUNT = 40;
  const rotaryTicks = $derived.by(() => {
    const out: {
      x1: number;
      y1: number;
      x2: number;
      y2: number;
      major: boolean;
      active: boolean;
    }[] = [];
    for (let i = 0; i <= TICK_COUNT; i++) {
      const frac = i / TICK_COUNT;
      const deg = START_DEG + frac * SWEEP_DEG;
      const major = i % 5 === 0;
      const pOut = polar(deg, 69.2);
      const pIn = polar(deg, major ? 64.0 : 66.2);
      const active = speedVal > 0 && frac <= speedFrac + 0.002;
      out.push({ x1: pIn.x, y1: pIn.y, x2: pOut.x, y2: pOut.y, major, active });
    }
    return out;
  });

  // Smooth polar-gradient speed arc (28 micro-segments from exact 0 up to active speed angle)
  const ARC_SLICES = 28;
  const speedArcSlices = $derived.by(() => {
    if (speedVal <= 0 || speedFrac <= 0.004) return [];
    const sweepNow = SWEEP_DEG * speedFrac;
    const [pr, pg, pb] = primaryRgb;
    const tr = isLightFace ? Math.round(145 + pr * 0.25) : Math.round(24 + pr * 0.30);
    const tg = isLightFace ? Math.round(165 + pg * 0.25) : Math.round(34 + pg * 0.30);
    const tb = isLightFace ? Math.round(190 + pb * 0.25) : Math.round(52 + pb * 0.34);

    const step = sweepNow / ARC_SLICES;
    const out: { d: string; stroke: string; cap: 'round' | 'butt' }[] = [];
    for (let i = 0; i < ARC_SLICES; i++) {
      const t = (i + 0.5) / ARC_SLICES;
      const a0 = START_DEG + i * step;
      const a1 = START_DEG + Math.min(sweepNow, (i + 1) * step + 0.25);
      const mix = Math.pow(t, 1.15);
      const r = Math.round(tr + (pr - tr) * mix);
      const g = Math.round(tg + (pg - tg) * mix);
      const b = Math.round(tb + (pb - tb) * mix);
      const alpha = isLightFace ? 0.38 + t * 0.62 : 0.26 + Math.pow(t, 1.2) * 0.74;
      out.push({
        d: arcPath(R_RING, a0, a1),
        stroke: `rgba(${r}, ${g}, ${b}, ${alpha.toFixed(3)})`,
        cap: i === 0 ? 'round' : 'butt',
      });
    }
    return out;
  });

  // Tactile rotary indicator pip on the perimeter ring
  const knobTip = $derived(polar(START_DEG + SWEEP_DEG * speedFrac, R_RING));

  // Symmetrical bottom dual micro-arcs inside the lower 104deg gap (Fuel left wing, Engine right wing)
  const WING_SPAN = 34;
  const fuelTrackD = arcPath(R_RING, 96, 96 + WING_SPAN, false);
  const fuelActiveD = $derived(
    fuelPct > 0 ? arcPath(R_RING, 96, 96 + WING_SPAN * (fuelPct / 100), false) : ''
  );
  const engTrackD = arcPath(R_RING, 84, 84 - WING_SPAN, true);
  const engActiveD = $derived(
    enginePct > 0 ? arcPath(R_RING, 84, 84 - WING_SPAN * (enginePct / 100), true) : ''
  );

  // Classic 4-lamp annunciator for Marine Minimal
  const statusLamps = $derived([
    {
      key: 'ENG',
      active: vehicle.engineOn,
      warn: !vehicle.engineOn || enginePct <= 25,
      color: engColor,
      tint: !vehicle.engineOn || enginePct <= 25
        ? 'rgba(255, 77, 94, 0.14)'
        : isLightFace
          ? 'rgba(22, 163, 74, 0.12)'
          : 'rgba(94, 242, 158, 0.10)',
    },
    {
      key: 'LIGHT',
      active: lightsOn,
      warn: false,
      color: lightLampColor,
      tint: lightsOn
        ? isLightFace
          ? 'rgba(22, 163, 74, 0.12)'
          : 'rgba(94, 242, 158, 0.10)'
        : 'transparent',
    },
    {
      key: 'FUEL',
      active: fuelPct > 20,
      warn: fuelPct <= 20,
      color: fuelPct <= 20 ? '#ffb830' : isLightFace ? '#16a34a' : '#5ef29e',
      tint: fuelPct <= 20
        ? 'rgba(255, 184, 48, 0.15)'
        : 'transparent',
    },
    {
      key: 'ANCHOR',
      active: anchored,
      warn: false,
      color: anchorLampColor,
      tint: anchored ? rgbRgba(primaryRgb, isLightFace ? 0.14 : 0.13) : 'transparent',
    },
  ]);

  const minNosPct = $derived(Math.round(clamp(vehicle.nitro ?? 0, 0, 100)));
  const minNosBoost = $derived(vehicle.nitroActive === true && minNosPct > 0);
  const minNosColor = $derived(minNosBoost ? '#c084fc' : minNosPct > 0 && minNosPct <= 20 ? '#ef4444' : '#38bdf8');
</script>

<div
  class="select-none"
  style={compact ? 'transform: scale(0.64); transform-origin: center;' : undefined}
>
  {#if variant === 'boat_modern'}
    <!-- 1. SMART KNOB CLEAN (iF Circular Rotary Knob Screen Layout — zero blur, zero shadow) -->
    <div class="relative h-[204px] w-[204px]">
      <svg viewBox="0 0 204 204" class="h-full w-full overflow-visible" aria-hidden="true">
        <defs>
          <linearGradient id="{uid}-bezel" x1="12%" y1="10%" x2="88%" y2="90%">
            {#if isLightFace}
              <stop offset="0%" stop-color="#e8eff7" />
              <stop offset="46%" stop-color="#c6d2e0" />
              <stop offset="76%" stop-color="#a2b2c5" />
              <stop offset="100%" stop-color="#dae3ee" />
            {:else}
              <stop offset="0%" stop-color="#3c4454" />
              <stop offset="44%" stop-color="#1e2430" />
              <stop offset="76%" stop-color="#10141c" />
              <stop offset="100%" stop-color="#2c3341" />
            {/if}
          </linearGradient>

          <radialGradient id="{uid}-ambient" cx="50%" cy="28%" r="68%">
            <stop offset="0%" stop-color={rgbRgba(primaryRgb, isLightFace ? 0.13 : 0.17)} />
            <stop offset="56%" stop-color={rgbRgba(primaryRgb, isLightFace ? 0.03 : 0.04)} />
            <stop offset="100%" stop-color={rgbRgba(primaryRgb, 0)} />
          </radialGradient>
        </defs>

        <!-- Sleek Upper-Left Outer-Rim Nitro Arc hugging the marine rotary bezel -->
        <NitroRimArc
          cx={CX}
          cy={CY}
          r={105.5}
          startDeg={165}
          endDeg={235}
          nitro={vehicle.nitro}
          active={!compact && vehicle.hasNitro === true}
          boosting={vehicle.nitroActive === true}
          glow={speedo.glow}
          showLabel={speedo.showNitroLabel === true}
          lightSurface={isLightFace}
          strokeWidth={3.0}
          labelDeg={200}
          labelOffset={8.5}
          labelFontSize={7.8}
        />

        <!-- Sculptural CNC Anodized Rotary Knob Outer Ring -->
        <circle cx={CX} cy={CY} r="100.5" fill="url(#{uid}-bezel)" />

        <!-- 72 Precision Knurled Tactile Flutes -->
        {#each knurlTicks as kt}
          <line
            x1={kt.x1}
            y1={kt.y1}
            x2={kt.x2}
            y2={kt.y2}
            stroke={isLightFace
              ? kt.lit
                ? 'rgba(255, 255, 255, 0.55)'
                : 'rgba(20, 32, 48, 0.18)'
              : kt.lit
                ? 'rgba(255, 255, 255, 0.16)'
                : 'rgba(0, 0, 0, 0.34)'}
            stroke-width="1"
          />
        {/each}

        <!-- Recessed Chamfer Collar & Specular Lip -->
        <circle cx={CX} cy={CY} r="92.2" fill={isLightFace ? '#d5dfec' : '#0b0e15'} />
        <circle
          cx={CX}
          cy={CY}
          r="90.6"
          fill="none"
          stroke={isLightFace ? 'rgba(255, 255, 255, 0.72)' : 'rgba(255, 255, 255, 0.14)'}
          stroke-width="1"
        />

        <!-- 2.1" Circular Smart OLED Display Surface -->
        <circle cx={CX} cy={CY} r="89.5" fill={screenFill} />
        <circle cx={CX} cy={CY} r="89.5" fill="url(#{uid}-ambient)" />
        <circle
          cx={CX}
          cy={CY}
          r="88.6"
          fill="none"
          stroke={isLightFace ? 'rgba(15, 27, 43, 0.10)' : 'rgba(255, 255, 255, 0.06)'}
          stroke-width="0.9"
        />

        <!-- UDDT Ultra-Fine Radial Precision Ticks (41 steps, strict 0 start) -->
        {#each rotaryTicks as tk}
          <line
            x1={tk.x1}
            y1={tk.y1}
            x2={tk.x2}
            y2={tk.y2}
            stroke={tk.active
              ? dialAccent
              : isLightFace
                ? tk.major
                  ? 'rgba(15, 27, 43, 0.28)'
                  : 'rgba(15, 27, 43, 0.14)'
                : tk.major
                  ? 'rgba(255, 255, 255, 0.26)'
                  : 'rgba(255, 255, 255, 0.12)'}
            stroke-width={tk.major ? 1.35 : 0.9}
            stroke-linecap="round"
          />
        {/each}

        <!-- Main Rotary Speed Track -->
        <path
          d={speedTrackD}
          fill="none"
          stroke={trackStroke}
          stroke-width="5.2"
          stroke-linecap="round"
        />

        <!-- Smooth Polar-Faded Active Rotary Speed Arc -->
        {#each speedArcSlices as sl}
          <path d={sl.d} fill="none" stroke={sl.stroke} stroke-width="5.2" stroke-linecap={sl.cap} />
        {/each}

        <!-- Tactile Luminous Rotary Indicator Pip -->
        <circle
          cx={knobTip.x}
          cy={knobTip.y}
          r="4.3"
          fill={isLightFace ? '#ffffff' : '#080c14'}
          stroke={speedVal > 0 ? dialAccent : trackStroke}
          stroke-width="1.8"
        />
        {#if speedVal > 0}
          <circle cx={knobTip.x} cy={knobTip.y} r="1.8" fill={dialAccent} />
        {/if}

        <!-- Lower Symmetrical Fuel (Left) & Engine (Right) Micro-Arcs -->
        {#if speedo.showFuel !== false}
          <path d={fuelTrackD} fill="none" stroke={trackStroke} stroke-width="3.2" stroke-linecap="round" />
          {#if fuelActiveD}
            <path d={fuelActiveD} fill="none" stroke={fuelColor} stroke-width="3.2" stroke-linecap="round" />
          {/if}
        {/if}

        <path d={engTrackD} fill="none" stroke={trackStroke} stroke-width="3.2" stroke-linecap="round" />
        {#if engActiveD}
          <path d={engActiveD} fill="none" stroke={engColor} stroke-width="3.2" stroke-linecap="round" />
        {/if}

        <!-- Center Bottom 6 o'clock Symmetry Marker -->
        <circle
          cx={CX}
          cy={CY + R_RING}
          r="1.5"
          fill={isLightFace ? 'rgba(15, 27, 43, 0.25)' : 'rgba(255, 255, 255, 0.28)'}
        />
      </svg>

      <!-- Clean iF Flat Circular Screen Content -->
      <div class="pointer-events-none absolute inset-0 flex flex-col items-center justify-center pt-[2px]">
        <!-- Top Compass Heading + Gear Chip -->
        <div class="flex items-center gap-1.5 leading-none">
          <span
            class="font-sans text-[9.5px] font-semibold tracking-wider tabular-nums"
            style="color: {inkMuted};"
          >
            {cardinal} {String(headingDeg).padStart(3, '0')}°
          </span>
          {#if speedo.showGear !== false}
            <span
              class="flex h-[15px] w-[15px] items-center justify-center rounded-full font-sans text-[8.5px] font-black leading-none"
              style="background: {dialAccent}; color: {isLightFace ? '#ffffff' : '#080c14'};"
            >
              {gearLabel}
            </span>
          {/if}
        </div>

        <!-- Center Hero Speed Readout -->
        <span
          class="mt-1.5 text-[42px] font-bold leading-none tracking-tight tabular-nums"
          style="font-family: {numFontCss}; color: {inkPrimary};"
        >
          {speedVal}
        </span>

        <!-- Dual Marine Unit + Knots -->
        <div class="mt-1 flex items-center gap-1 text-[9.5px] font-bold uppercase tracking-wider leading-none">
          <span style="color: {dialAccent};">{unitLabel}</span>
          <span style="color: {inkMuted};">·</span>
          <span class="tabular-nums" style="color: {inkMuted};">{knots} KT</span>
        </div>

        <!-- Clean Flat Fuel & Engine Telemetry Row -->
        <div class="mt-2.5 flex items-center gap-2.5 text-[9px] font-bold tabular-nums leading-none">
          {#if speedo.showFuel !== false}
            <span class="inline-flex items-center gap-1" style="color: {fuelColor};">
              <PulseIcon name="fuel" size={10} />
              <span style="color: {inkPrimary};">{fuelPct}%</span>
            </span>
            <span
              class="h-2.5 w-[1px]"
              style="background: {isLightFace ? 'rgba(15, 27, 43, 0.14)' : 'rgba(255, 255, 255, 0.14)'};"
            ></span>
          {/if}
          <span class="inline-flex items-center gap-1" style="color: {engColor};">
            <PulseIcon name="wrench" size={10} />
            <span style="color: {inkPrimary};">{enginePct}%</span>
          </span>
        </div>

        <!-- Subtle Integrated Bottom Status Dots (ENG · LGT · ANC) -->
        {#if speedo.showLamps !== false}
          <div class="mt-2 flex items-center gap-2 font-mono text-[7.5px] font-bold tracking-wider leading-none">
            <span class="inline-flex items-center gap-1">
              <span
                class="h-[4.5px] w-[4.5px] rounded-full {!vehicle.engineOn || enginePct <= 25 ? 'animate-pulse-warn' : ''}"
                style="background: {engColor};"
              ></span>
              <span style="color: {vehicle.engineOn ? inkMuted : '#ff4d5e'};">ENG</span>
            </span>
            <span class="inline-flex items-center gap-1">
              <span class="h-[4.5px] w-[4.5px] rounded-full" style="background: {lightLampColor};"></span>
              <span style="color: {lightsOn ? inkPrimary : inkMuted};">LGT</span>
            </span>
            <span class="inline-flex items-center gap-1">
              <span class="h-[4.5px] w-[4.5px] rounded-full" style="background: {anchorLampColor};"></span>
              <span style="color: {anchored ? dialAccent : inkMuted};">ANC</span>
            </span>
          </div>
        {/if}
      </div>
    </div>

  {:else}
    <!-- 2. MARINE MINIMAL: Refined horizontal 2-row silhouette preserving the original layout -->
    <div class="inline-flex w-max flex-col items-stretch gap-1.5 whitespace-nowrap">
      {#if !compact && vehicle.hasNitro === true}
        <div class="flex items-center gap-1.5 px-1">
          <div
            class="h-[3px] w-[112px] overflow-hidden rounded-full"
            style="background: {isLightFace ? 'rgba(15, 27, 43, 0.16)' : 'rgba(255, 255, 255, 0.10)'};"
          >
            <div
              class="h-full rounded-full transition-[width] duration-150 {minNosBoost ? 'animate-pulse-warn' : ''}"
              style="width: {minNosPct}%; background: {minNosColor};"
            ></div>
          </div>
          {#if speedo.showNitroLabel}
            <span
              class="font-sans text-[8.5px] font-extrabold tabular-nums leading-none {minNosBoost ? 'animate-pulse-warn' : ''}"
              style="color: {minNosColor};"
            >
              {minNosBoost ? 'BST' : 'NOS'} {minNosPct}%
            </span>
          {/if}
        </div>
      {/if}
      <div class="flex items-stretch gap-1.5">
        <!-- Refined Fuel & Engine Horizontal Bars with crisp live % readouts -->
        <div
          class="flex w-[126px] flex-col justify-center gap-1.5 rounded-[10px] px-2.5 py-2"
          style="background: {minSurfaceBg}; border: 1px solid {minBorder};"
        >
          {#if speedo.showFuel !== false}
            <div class="flex items-center gap-1.5">
              <span class="shrink-0" style="color: {fuelColor};">
                <PulseIcon name="fuel" size={11} />
              </span>
              <div
                class="h-[4.5px] flex-1 overflow-hidden rounded-full"
                style="background: {isLightFace ? 'rgba(15, 27, 43, 0.12)' : 'rgba(255, 255, 255, 0.11)'};"
              >
                <div
                  class="h-full rounded-full transition-[width] duration-150"
                  style="width: {fuelPct}%; background: {fuelColor};"
                ></div>
              </div>
              <span
                class="w-[24px] text-right font-sans text-[8.5px] font-bold tabular-nums leading-none"
                style="color: {fuelPct <= 20 ? fuelColor : inkMuted};"
              >
                {fuelPct}%
              </span>
            </div>
          {/if}

          <div class="flex items-center gap-1.5">
            <span class="shrink-0" style="color: {engColor};">
              <PulseIcon name="wrench" size={11} />
            </span>
            <div
              class="h-[4.5px] flex-1 overflow-hidden rounded-full"
              style="background: {isLightFace ? 'rgba(15, 27, 43, 0.12)' : 'rgba(255, 255, 255, 0.11)'};"
            >
              <div
                class="h-full rounded-full transition-[width] duration-150"
                style="width: {enginePct}%; background: {engColor};"
              ></div>
            </div>
            <span
              class="w-[24px] text-right font-sans text-[8.5px] font-bold tabular-nums leading-none"
              style="color: {!vehicle.engineOn || enginePct <= 25 ? engColor : inkMuted};"
            >
              {enginePct}%
            </span>
          </div>
        </div>

        <!-- Refined Marine Speed + Gear + Knots/Heading Pod with bottom speed micro-bar -->
        <div
          class="relative flex h-[46px] min-w-[138px] items-center justify-between gap-2.5 overflow-hidden rounded-[10px] px-3 pb-[2px]"
          style="background: {minSurfaceBg}; border: 1px solid {minBorder};"
        >
          <div class="flex items-center gap-2">
            {#if speedo.showGear !== false}
              <span
                class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-full font-sans text-[10px] font-black leading-none"
                style="background: {dialAccent}; color: {isLightFace ? '#ffffff' : '#090d14'};"
              >
                {gearLabel}
              </span>
            {/if}
            <span
              class="text-[25px] font-black leading-none tabular-nums"
              style="font-family: {numFontCss}; color: {inkPrimary};"
            >
              {speedVal}
            </span>
          </div>

          <div class="flex flex-col items-end leading-none">
            <span class="text-[9px] font-extrabold uppercase tracking-wider" style="color: {dialAccent};">
              {unitLabel}
            </span>
            <span class="mt-0.5 text-[8.5px] font-semibold tabular-nums" style="color: {inkMuted};">
              {knots} KT · {cardinal}
            </span>
          </div>

          <!-- Embedded razor-thin bottom speed progress bar (exact 0% at rest) -->
          <div
            class="absolute inset-x-0 bottom-0 h-[2px]"
            style="background: {isLightFace ? 'rgba(15, 27, 43, 0.08)' : 'rgba(255, 255, 255, 0.07)'};"
          >
            <div
              class="h-full transition-[width] duration-150"
              style="width: {Math.round(speedFrac * 100)}%; background: {dialAccent};"
            ></div>
          </div>
        </div>
      </div>

      <!-- Flush-aligned 4-lamp Marine Annunciator Bar -->
      {#if speedo.showLamps !== false}
        <div
          class="grid w-full grid-cols-4 gap-1 rounded-[9px] p-1"
          style="background: {minSurfaceBg}; border: 1px solid {minBorder};"
        >
          {#each statusLamps as lamp}
            <div
              class="flex items-center justify-center gap-1.5 rounded-[5px] px-1.5 py-1 transition-colors duration-150"
              style="background: {lamp.tint};"
            >
              <span
                class="h-[5px] w-[5px] shrink-0 rounded-full {lamp.warn ? 'animate-pulse-warn' : ''}"
                style="background: {lamp.color};"
              ></span>
              <span
                class="font-mono text-[8.5px] font-bold leading-none tracking-wider"
                style="color: {lamp.active || lamp.warn ? inkPrimary : inkMuted};"
              >
                {lamp.key}
              </span>
            </div>
          {/each}
        </div>
      {/if}
    </div>
  {/if}
</div>
