<script lang="ts" module>
  let airUidSeq = 0;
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
    variant: 'air_analogue' | 'air_digital';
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

  const uid = `air-${++airUidSeq}`;

  const unit = $derived(speedo.unit ?? vehicle.unit ?? 'kmh');
  const isMph = $derived(unit === 'mph');
  const unitLabel = $derived(isMph ? 'MPH' : 'KM/H');
  const altUnit = $derived(isMph ? 'FT' : 'M');

  const isHeli = $derived(vehicle.airKind === 'heli');

  // Real-world pitot-static & gyroscopic instrument fluid damping (zero car-gear snaps)
  let smoothSpeedMs = $state(0);
  let smoothAltM = $state(0);
  let smoothVs = $state(0);
  let smoothPitch = $state(0);
  let smoothRoll = $state(0);
  let smoothHeading = $state(0);

  let tSpeed = 0;
  let tAlt = 0;
  let tVs = 0;
  let tPitch = 0;
  let tRoll = 0;
  let tHeading = 0;
  let headingInit = false;
  let tweenRaf = 0;
  let tweenLast = 0;

  function ensureTweenLoop() {
    if (tweenRaf) return;
    tweenLast = performance.now();

    const step = (now: number) => {
      const dt = Math.min(0.064, Math.max(0.001, (now - tweenLast) / 1000));
      tweenLast = now;

      smoothSpeedMs += (tSpeed - smoothSpeedMs) * (1 - Math.exp(-dt * 10.5));
      smoothAltM += (tAlt - smoothAltM) * (1 - Math.exp(-dt * 11.0));
      smoothVs += (tVs - smoothVs) * (1 - Math.exp(-dt * 8.5));
      smoothPitch += (tPitch - smoothPitch) * (1 - Math.exp(-dt * 10.5));
      smoothRoll += (tRoll - smoothRoll) * (1 - Math.exp(-dt * 10.5));
      smoothHeading += (tHeading - smoothHeading) * (1 - Math.exp(-dt * 11.5));

      const settled =
        Math.abs(tSpeed - smoothSpeedMs) < 0.02 &&
        Math.abs(tAlt - smoothAltM) < 0.08 &&
        Math.abs(tVs - smoothVs) < 0.03 &&
        Math.abs(tPitch - smoothPitch) < 0.05 &&
        Math.abs(tRoll - smoothRoll) < 0.05 &&
        Math.abs(tHeading - smoothHeading) < 0.04;

      if (settled) {
        smoothSpeedMs = tSpeed;
        smoothAltM = tAlt;
        smoothVs = tVs;
        smoothPitch = tPitch;
        smoothRoll = tRoll;
        smoothHeading = tHeading;
        tweenRaf = 0;
        return;
      }
      tweenRaf = requestAnimationFrame(step);
    };

    tweenRaf = requestAnimationFrame(step);
  }

  $effect(() => {
    tSpeed = Math.max(0, vehicle.speedMs ?? 0);
    tAlt = Math.max(0, vehicle.altitude ?? 0);
    tVs = vehicle.verticalSpeed ?? 0;
    tPitch = clamp(vehicle.pitch ?? 0, -50, 50);
    tRoll = clamp(vehicle.roll ?? 0, -60, 60);

    // Real-world clockwise azimuth (0°=N, 90°=E, 180°=S, 270°=W) unwrapped for zero spin jumps
    const rawHdg = (((360 - (vehicle.heading ?? 0)) % 360) + 360) % 360;
    if (!headingInit) {
      headingInit = true;
      smoothHeading = rawHdg;
      tHeading = rawHdg;
    } else {
      const hDiff = ((rawHdg - tHeading + 540) % 360) - 180;
      tHeading += hDiff;
    }

    if (compact) {
      smoothSpeedMs = tSpeed;
      smoothAltM = tAlt;
      smoothVs = tVs;
      smoothPitch = tPitch;
      smoothRoll = tRoll;
      smoothHeading = tHeading;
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

  const speedFloat = $derived(Math.max(0, smoothSpeedMs * (isMph ? 2.23694 : 3.6)));
  const speedVal = $derived(Math.round(speedFloat));
  const speedFrac = $derived(clamp(speedFloat / (isMph ? 240 : 360), 0, 1));

  const rawAltM = $derived(Math.max(0, smoothAltM));
  const altVal = $derived(Math.round(isMph ? rawAltM * 3.28084 : rawAltM));
  const vsMs = $derived(smoothVs);
  const vsAbs = $derived(Math.abs(vsMs));
  const vsDir = $derived<'up' | 'down' | 'flat'>(vsMs > 0.35 ? 'up' : vsMs < -0.35 ? 'down' : 'flat');
  const vsDisplay = $derived(`${vsMs >= 0 ? '+' : '−'}${Math.abs(vsMs).toFixed(1)}`);

  const pitchDeg = $derived(smoothPitch);
  const rollDeg = $derived(smoothRoll);
  const normHeading = $derived(((smoothHeading % 360) + 360) % 360);
  const headingDeg = $derived(Math.round(normHeading) % 360);
  const fuelPct = $derived(clamp(Math.round(vehicle.fuel ?? 0), 0, 100));
  const enginePct = $derived(
    vehicle.engineOn ? clamp(Math.round((vehicle.engineHealth ?? 1000) / 10), 0, 100) : 0
  );
  const lightsOn = $derived((vehicle.lights ?? 0) > 0);
  const gearDeployed = $derived(vehicle.landingGear !== false);

  // Stall warning when airborne with engine off OR fixed-wing dangerously slow high off ground
  const stallWarn = $derived(
    (rawAltM > 12 && !vehicle.engineOn) ||
      (!isHeli && rawAltM > 22 && vehicle.speedMs < 14 && vehicle.speedMs > 1.5)
  );

  // ===== SYNCED INSTRUMENT GEOMETRY =====
  const airMoving = $derived(!compact && speedFloat > 1.2);
  const airWindDur = $derived(clamp(3.0 - speedFrac * 2.35, 0.48, 3.0));
  const airWindAlpha = $derived(airMoving ? 0.07 + speedFrac * 0.11 : 0.03);

  const vsGlowAlpha = $derived(vsDir === 'flat' ? 0 : clamp(0.06 + (vsAbs / 12) * 0.10, 0.06, 0.16));

  // Live EFIS Attitude indicator pitch scale (4 clean minimal rungs)
  const PITCH_SCALE_PX = 0.68;
  const horizonPitchOffset = $derived(clamp(pitchDeg, -45, 45) * PITCH_SCALE_PX);
  const pitchRungs = [-20, -10, 10, 20].map((deg) => ({
    deg,
    y: 34 - deg * PITCH_SCALE_PX,
    major: deg % 20 === 0,
  }));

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

  // Ensure crisp accent readability on satin-light finishes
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
  const efisSurfaceBg = $derived(
    speedo.colors?.face ||
      (isLightFace
        ? 'linear-gradient(155deg, rgba(236, 245, 253, 0.94) 0%, rgba(204, 222, 242, 0.90) 100%)'
        : 'linear-gradient(155deg, rgba(18, 25, 38, 0.94) 0%, rgba(8, 12, 20, 0.96) 100%)')
  );
  const inkPrimary = $derived(speedo.colors?.numbers || (isLightFace ? '#0c1626' : '#f4f8ff'));
  const inkMuted = $derived(isLightFace ? 'rgba(24, 42, 66, 0.62)' : 'rgba(176, 192, 214, 0.66)');
  const trackStroke = $derived(isLightFace ? 'rgba(15, 27, 43, 0.12)' : 'rgba(255, 255, 255, 0.10)');

  const okGreen = $derived(isLightFace ? '#16a34a' : '#5ef29e');
  const fuelColor = $derived(fuelPct <= 15 ? '#ff4d5e' : fuelPct <= 25 ? '#ffb830' : dialAccent);
  const engColor = $derived(
    !vehicle.engineOn
      ? '#ff4d5e'
      : enginePct <= 25
        ? '#ff4d5e'
        : enginePct <= 55
          ? '#ffb830'
          : okGreen
  );
  const lightLampColor = $derived(
    lightsOn ? okGreen : isLightFace ? 'rgba(15, 27, 43, 0.18)' : 'rgba(255, 255, 255, 0.18)'
  );
  const gearLampColor = $derived(
    gearDeployed ? dialAccent : isLightFace ? 'rgba(15, 27, 43, 0.18)' : 'rgba(255, 255, 255, 0.18)'
  );
  const vsColor = $derived(
    vsMs > 0.6 ? okGreen : vsMs < -3.5 ? '#ffb830' : inkPrimary
  );

  // Cardinal direction helper
  const cardinal = $derived.by(() => {
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'] as const;
    return dirs[Math.floor(((normHeading + 22.5) % 360) / 45)];
  });

  function padParts(val: number, digits: number): { lead: string; main: string; neg: boolean } {
    const neg = val < 0;
    const abs = Math.round(Math.abs(val));
    const str = String(abs);
    const padLen = Math.max(0, digits - str.length);
    return { lead: '0'.repeat(padLen), main: str, neg };
  }

  const spdPad = $derived(padParts(speedVal, 4));
  const altPad = $derived(padParts(altVal, 4));
  const pitchPad = $derived(padParts(Math.round(pitchDeg), 2));
  const rollPad = $derived(padParts(Math.round(rollDeg), 2));
  const fuelPad = $derived(padParts(fuelPct, 3));

  // ===== SMART KNOB SCREEN iF GEOMETRY (212x212 CNC Rotary Bezel + Circular Aviation OLED) =====
  const CX = 106;
  const CY = 106;
  const R_RING = 80;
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

  // 72 precision knurled micro-flutes etched around the CNC rotary metal bezel
  const knurlTicks = Array.from({ length: 72 }, (_, i) => {
    const deg = i * 5;
    const p1 = polar(deg, 97.2);
    const p2 = polar(deg, 103.3);
    const radDiff = ((deg - 225) * Math.PI) / 180;
    const lit = Math.cos(radDiff) > 0;
    return { x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y, lit };
  });

  // Main UDDT rotary airspeed track & 41 ultra-fine radial precision ticks
  const speedTrackD = arcPath(R_RING, START_DEG, END_DEG);
  const TICK_COUNT = 40;
  const rotaryTicks = $derived.by(() => {
    const out: {
      x1: number;
      y1: number;
      x2: number;
      y2: number;
      major: boolean;
      redZone: boolean;
      active: boolean;
    }[] = [];
    for (let i = 0; i <= TICK_COUNT; i++) {
      const frac = i / TICK_COUNT;
      const deg = START_DEG + frac * SWEEP_DEG;
      const major = i % 5 === 0;
      const pOut = polar(deg, 73.0);
      const pIn = polar(deg, major ? 67.6 : 69.8);
      const active = speedVal > 0 && frac <= speedFrac + 0.002;
      out.push({ x1: pIn.x, y1: pIn.y, x2: pOut.x, y2: pOut.y, major, redZone: frac >= 0.85, active });
    }
    return out;
  });

  // Smooth polar-gradient active airspeed arc (28 slices, strict 0 start, silky butt joins)
  const ARC_SLICES = 28;
  const speedArcSlices = $derived.by(() => {
    if (speedVal <= 0 || speedFrac <= 0.004) return [];
    const sweepNow = SWEEP_DEG * speedFrac;
    const [pr, pg, pb] = stallWarn ? [255, 77, 94] : primaryRgb;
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

  const knobTip = $derived(polar(START_DEG + SWEEP_DEG * speedFrac, R_RING));

  // Symmetrical lower Fuel (left wing) & Engine (right wing) micro-arcs
  const WING_SPAN = 34;
  const fuelTrackD = arcPath(R_RING, 96, 96 + WING_SPAN, false);
  const fuelActiveD = $derived(
    fuelPct > 0 ? arcPath(R_RING, 96, 96 + WING_SPAN * (fuelPct / 100), false) : ''
  );
  const engTrackD = arcPath(R_RING, 84, 84 - WING_SPAN, true);
  const engActiveD = $derived(
    enginePct > 0 ? arcPath(R_RING, 84, 84 - WING_SPAN * (enginePct / 100), true) : ''
  );

  // Classic 5-lamp EFIS annunciator with subtle flat fill tints (zero borders/outlines)
  const statusLamps = $derived([
    {
      key: 'ENG',
      active: vehicle.engineOn,
      warn: !vehicle.engineOn || enginePct <= 25,
      color: engColor,
      tint:
        !vehicle.engineOn || enginePct <= 25
          ? 'rgba(255, 77, 94, 0.16)'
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
      color: fuelPct <= 15 ? '#ff4d5e' : fuelPct <= 25 ? '#ffb830' : okGreen,
      tint:
        fuelPct <= 15
          ? 'rgba(255, 77, 94, 0.16)'
          : fuelPct <= 25
            ? 'rgba(255, 184, 48, 0.14)'
            : 'transparent',
    },
    {
      key: isHeli ? 'ROTOR' : 'GEAR',
      active: gearDeployed,
      warn: false,
      color: gearLampColor,
      tint: gearDeployed ? rgbRgba(primaryRgb, isLightFace ? 0.14 : 0.12) : 'transparent',
    },
    {
      key: 'STALL',
      active: stallWarn,
      warn: stallWarn,
      color: stallWarn ? '#ff4d5e' : isLightFace ? 'rgba(15, 27, 43, 0.16)' : 'rgba(255, 255, 255, 0.14)',
      tint: stallWarn ? 'rgba(255, 77, 94, 0.20)' : 'transparent',
    },
  ]);

  const airNosPct = $derived(Math.round(clamp(vehicle.nitro ?? 0, 0, 100)));
  const airNosBoost = $derived(vehicle.nitroActive === true && airNosPct > 0);
  const airNosColor = $derived(airNosBoost ? '#c084fc' : airNosPct > 0 && airNosPct <= 20 ? '#ef4444' : '#38bdf8');
</script>

<div
  class="select-none"
  style={compact
    ? variant === 'air_analogue'
      ? 'transform: scale(0.62); transform-origin: center;'
      : 'transform: scale(0.54); transform-origin: center;'
    : undefined}
>
  {#if variant === 'air_analogue'}
    <!-- 1. AVIATION SMART KNOB CLEAN (iF Circular Rotary Knob OLED + Live Horizon + Synced Airflow) -->
    <div class="relative h-[212px] w-[212px]">
      <svg viewBox="0 0 212 212" class="h-full w-full overflow-visible" aria-hidden="true">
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

          <radialGradient id="{uid}-ambient" cx="50%" cy="26%" r="68%">
            <stop
              offset="0%"
              stop-color={stallWarn
                ? 'rgba(255, 77, 94, 0.24)'
                : rgbRgba(primaryRgb, isLightFace ? 0.13 : 0.17)}
            />
            <stop
              offset="56%"
              stop-color={stallWarn
                ? 'rgba(255, 77, 94, 0.06)'
                : rgbRgba(primaryRgb, isLightFace ? 0.03 : 0.04)}
            />
            <stop offset="100%" stop-color={rgbRgba(primaryRgb, 0)} />
          </radialGradient>

          <clipPath id="{uid}-oled-clip">
            <circle cx={CX} cy={CY} r="92.2" />
          </clipPath>
        </defs>

        <!-- Sleek Upper-Left Outer-Rim Nitro Arc hugging the aviation rotary bezel -->
        <NitroRimArc
          cx={CX}
          cy={CY}
          r={109.5}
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
        <circle cx={CX} cy={CY} r="104.5" fill="url(#{uid}-bezel)" />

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
        <circle cx={CX} cy={CY} r="96.0" fill={isLightFace ? '#d5dfec' : '#0b0e15'} />
        <circle
          cx={CX}
          cy={CY}
          r="94.4"
          fill="none"
          stroke={isLightFace ? 'rgba(255, 255, 255, 0.72)' : 'rgba(255, 255, 255, 0.14)'}
          stroke-width="1"
        />

        <!-- 2.1" Circular Smart OLED Display Surface + Live Horizon + Synced Airflow & Heading Ring -->
        <circle cx={CX} cy={CY} r="93.2" fill={screenFill} />

        <g clip-path={`url(#${uid}-oled-clip)`}>
          <!-- Architectural low-opacity live pitch/roll horizon sphere -->
          <g transform={`rotate(${-rollDeg} ${CX} ${CY}) translate(0 ${pitchDeg * 0.68})`}>
            <rect
              x="-24"
              y="-90"
              width="260"
              height="196"
              fill={isLightFace ? 'rgba(37, 122, 206, 0.10)' : 'rgba(36, 126, 214, 0.16)'}
            />
            <rect
              x="-24"
              y={CY}
              width="260"
              height="196"
              fill={isLightFace ? 'rgba(154, 96, 44, 0.08)' : 'rgba(148, 88, 38, 0.14)'}
            />
            <line
              x1="-24"
              y1={CY}
              x2="236"
              y2={CY}
              stroke={isLightFace ? 'rgba(15, 27, 43, 0.24)' : 'rgba(244, 248, 255, 0.26)'}
              stroke-width="1"
            />
            <!-- Subtle pitch ladder ticks (+/- 15 deg, +/- 30 deg) -->
            {#each [-30, -15, 15, 30] as deg}
              <line
                x1={deg % 30 === 0 ? CX - 16 : CX - 10}
                y1={CY - deg * 0.68}
                x2={deg % 30 === 0 ? CX + 16 : CX + 10}
                y2={CY - deg * 0.68}
                stroke={isLightFace ? 'rgba(15, 27, 43, 0.15)' : 'rgba(244, 248, 255, 0.16)'}
                stroke-width="0.9"
              />
            {/each}
          </g>

          <!-- Synced subtle wind-streamlines drifting across OLED proportional to airspeed -->
          {#if airMoving}
            <g
              class="efis-wind-flow"
              style="animation-duration: {airWindDur.toFixed(2)}s; opacity: {(airWindAlpha * 0.55).toFixed(2)};"
            >
              <line x1="20" y1="68" x2="72" y2="68" stroke={stallWarn ? '#ff4d5e' : dialAccent} stroke-width="0.9" stroke-linecap="round" />
              <line x1="120" y1="84" x2="188" y2="84" stroke={stallWarn ? '#ff4d5e' : dialAccent} stroke-width="0.8" stroke-linecap="round" />
              <line x1="48" y1="128" x2="108" y2="128" stroke={stallWarn ? '#ff4d5e' : dialAccent} stroke-width="0.8" stroke-linecap="round" />
              <line x1="146" y1="142" x2="202" y2="142" stroke={stallWarn ? '#ff4d5e' : dialAccent} stroke-width="0.9" stroke-linecap="round" />
              <line x1="232" y1="68" x2="284" y2="68" stroke={stallWarn ? '#ff4d5e' : dialAccent} stroke-width="0.9" stroke-linecap="round" />
              <line x1="332" y1="84" x2="400" y2="84" stroke={stallWarn ? '#ff4d5e' : dialAccent} stroke-width="0.8" stroke-linecap="round" />
              <line x1="260" y1="128" x2="320" y2="128" stroke={stallWarn ? '#ff4d5e' : dialAccent} stroke-width="0.8" stroke-linecap="round" />
              <line x1="358" y1="142" x2="414" y2="142" stroke={stallWarn ? '#ff4d5e' : dialAccent} stroke-width="0.9" stroke-linecap="round" />
            </g>
          {/if}

          <!-- Ambient top dome lighting wash -->
          <circle cx={CX} cy={CY} r="93.2" fill="url(#{uid}-ambient)" />
        </g>

        <!-- Subtle rotating inner compass azimuth ring ticks synced to -smoothHeading -->
        <g transform={`rotate(${(-normHeading).toFixed(2)} ${CX} ${CY})`} opacity={isLightFace ? '0.26' : '0.22'}>
          {#each [0, 30, 60, 90, 120, 150, 180, 210, 240, 270, 300, 330] as d}
            <line
              x1={CX}
              y1="17.2"
              x2={CX}
              y2={d === 0 ? 22.8 : d % 90 === 0 ? 21.5 : 19.6}
              stroke={d === 0 ? '#ff4d5e' : inkPrimary}
              stroke-width={d % 90 === 0 ? 1.2 : 0.75}
              transform={`rotate(${d} ${CX} ${CY})`}
            />
          {/each}
        </g>

        <!-- Minimal Fixed Aircraft Wing Reference Ticks flanking center readout -->
        <path
          d="M44 106 H54 M158 106 H168"
          fill="none"
          stroke={stallWarn ? '#ff4d5e' : dialAccent}
          stroke-width="1.8"
          stroke-linecap="round"
          opacity="0.78"
        />

        <circle
          cx={CX}
          cy={CY}
          r="92.2"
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
              ? tk.redZone || stallWarn
                ? '#ff4d5e'
                : dialAccent
              : tk.redZone
                ? 'rgba(255, 77, 94, 0.34)'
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

        <!-- Main Rotary Airspeed Track -->
        <path
          d={speedTrackD}
          fill="none"
          stroke={trackStroke}
          stroke-width="5.2"
          stroke-linecap="round"
        />

        <!-- Smooth Polar-Faded Active Rotary Airspeed Arc -->
        {#each speedArcSlices as sl}
          <path d={sl.d} fill="none" stroke={sl.stroke} stroke-width="5.2" stroke-linecap={sl.cap} />
        {/each}

        <!-- Tactile Luminous Rotary Indicator Pip -->
        <circle
          cx={knobTip.x}
          cy={knobTip.y}
          r="4.3"
          fill={isLightFace ? '#ffffff' : '#080c14'}
          stroke={speedVal > 0 ? (stallWarn ? '#ff4d5e' : dialAccent) : trackStroke}
          stroke-width="1.8"
        />
        {#if speedVal > 0}
          <circle cx={knobTip.x} cy={knobTip.y} r="1.8" fill={stallWarn ? '#ff4d5e' : dialAccent} />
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

        <!-- Bottom 6 o'clock Symmetry Marker -->
        <circle
          cx={CX}
          cy={CY + R_RING}
          r="1.5"
          fill={isLightFace ? 'rgba(15, 27, 43, 0.25)' : 'rgba(255, 255, 255, 0.28)'}
        />
      </svg>

      <!-- Clean iF Flat Circular Aviation Screen Content -->
      <div class="pointer-events-none absolute inset-0 flex flex-col items-center justify-center pt-[2px]">
        <!-- Top Craft Pill + Compass Heading -->
        <div class="flex items-center gap-1.5 leading-none">
          <span
            class="rounded-full px-1.5 py-[2px] font-sans text-[7.5px] font-black uppercase tracking-wider leading-none"
            style="background: {rgbRgba(primaryRgb, isLightFace ? 0.16 : 0.20)}; color: {dialAccent};"
          >
            {isHeli ? 'HELI' : 'AIR'}
          </span>
          <span
            class="font-sans text-[9.5px] font-semibold tracking-wider tabular-nums"
            style="color: {inkMuted};"
          >
            {cardinal} {String(headingDeg).padStart(3, '0')}°
          </span>
        </div>

        <!-- Center Hero Airspeed Readout -->
        <span
          class="mt-1.5 text-[41px] font-bold leading-none tracking-tight tabular-nums"
          style="font-family: {numFontCss}; color: {stallWarn ? '#ff4d5e' : inkPrimary};"
        >
          {speedVal}
        </span>

        <!-- Airspeed Unit + Altitude -->
        <div class="mt-1 flex items-center gap-1 text-[9.5px] font-bold uppercase tracking-wider leading-none">
          <span style="color: {dialAccent};">{unitLabel}</span>
          <span style="color: {inkMuted};">·</span>
          <span class="tabular-nums" style="color: {inkPrimary};">
            ALT {altVal}{altUnit}
          </span>
        </div>

        <!-- Clean Flat V/S & Fuel Telemetry Row -->
        <div class="mt-2 flex items-center gap-2 text-[9px] font-bold tabular-nums leading-none">
          <span class="inline-flex items-center gap-1">
            <span style="color: {inkMuted};">V/S</span>
            <span class="font-mono" style="color: {vsColor};">{vsDisplay}</span>
          </span>
          {#if speedo.showFuel !== false}
            <span
              class="h-2.5 w-[1px]"
              style="background: {isLightFace ? 'rgba(15, 27, 43, 0.14)' : 'rgba(255, 255, 255, 0.14)'};"
            ></span>
            <span class="inline-flex items-center gap-1" style="color: {fuelColor};">
              <PulseIcon name="fuel" size={10} />
              <span style="color: {inkPrimary};">{fuelPct}%</span>
            </span>
          {/if}
        </div>

        <!-- Subtle Integrated Bottom Aviation Status Dots / Stall Alert -->
        {#if stallWarn}
          <div class="mt-2 inline-flex animate-pulse-warn items-center gap-1 rounded-full bg-[#ff4d5e]/20 px-2 py-[2px] font-mono text-[8px] font-black tracking-widest text-[#ff4d5e]">
            <span class="h-[4.5px] w-[4.5px] rounded-full bg-[#ff4d5e]"></span>
            <span>STALL</span>
          </div>
        {:else if speedo.showLamps !== false}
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
              <span class="h-[4.5px] w-[4.5px] rounded-full" style="background: {gearLampColor};"></span>
              <span style="color: {gearDeployed ? dialAccent : inkMuted};">{isHeli ? 'RTR' : 'GR'}</span>
            </span>
          </div>
        {/if}
      </div>
    </div>

  {:else}
    <!-- 2. REFINED DIGITAL EFIS GLASS COCKPIT (Each card features its own synced live animated background — zero blur, zero shadow) -->
    <div class="inline-flex w-max flex-col items-stretch gap-1.5 whitespace-nowrap">
      {#if !compact && vehicle.hasNitro === true}
        <div class="flex items-center gap-1.5 px-1">
          <div
            class="h-[3px] w-[124px] overflow-hidden rounded-full"
            style="background: {isLightFace ? 'rgba(15, 27, 43, 0.16)' : 'rgba(255, 255, 255, 0.10)'};"
          >
            <div
              class="h-full rounded-full transition-[width] duration-150 {airNosBoost ? 'animate-pulse-warn' : ''}"
              style="width: {airNosPct}%; background: {airNosColor};"
            ></div>
          </div>
          {#if speedo.showNitroLabel}
            <span
              class="font-sans text-[8.5px] font-extrabold tabular-nums leading-none {airNosBoost ? 'animate-pulse-warn' : ''}"
              style="color: {airNosColor};"
            >
              {airNosBoost ? 'BST' : 'NOS'} {airNosPct}%
            </span>
          {/if}
        </div>
      {/if}
      <div class="flex items-stretch gap-1.5">
        <!-- Attitude Horizon Card (Clean PFD + subtle V/S directional ambient glow) -->
        <div
          class="relative flex w-[112px] flex-col items-center justify-between overflow-hidden rounded-[11px] p-2"
          style="background: {efisSurfaceBg};"
        >
          <!-- Subtle V/S Climb / Descent Edge Ambient Wash (zero clutter lines) -->
          {#if vsGlowAlpha > 0}
            <div
              class="pointer-events-none absolute inset-0 transition-opacity duration-300"
              style="background: {vsDir === 'up'
                ? `linear-gradient(180deg, rgba(94, 242, 158, ${vsGlowAlpha.toFixed(3)}) 0%, rgba(94, 242, 158, 0) 42%)`
                : `linear-gradient(0deg, rgba(255, 184, 48, ${vsGlowAlpha.toFixed(3)}) 0%, rgba(255, 184, 48, 0) 42%)`};"
            ></div>
          {/if}

          <div class="relative z-10 flex w-full items-center justify-between text-[8.5px] font-bold leading-none">
            <span
              class="rounded px-1.5 py-[2px] text-[7.5px] font-black tracking-wider"
              style="background: {rgbRgba(primaryRgb, isLightFace ? 0.16 : 0.18)}; color: {dialAccent};"
            >
              {isHeli ? 'HELI' : 'AIR'}
            </span>
            <span class="font-mono tabular-nums" style="color: {inkPrimary};">
              {String(headingDeg).padStart(3, '0')}° <span style="color: {dialAccent};">{cardinal}</span>
            </span>
          </div>

          <!-- Clean Minimal Artificial Horizon PFD Window -->
          <svg
            viewBox="0 0 92 68"
            class="relative z-10 my-1.5 h-[68px] w-[92px] overflow-hidden rounded-[8px]"
            aria-hidden="true"
          >
            <defs>
              <linearGradient id="{uid}-sky" x1="0%" y1="0%" x2="0%" y2="100%">
                <stop offset="0%" stop-color="#0f4482" />
                <stop offset="100%" stop-color="#368ed4" />
              </linearGradient>
              <linearGradient id="{uid}-earth" x1="0%" y1="0%" x2="0%" y2="100%">
                <stop offset="0%" stop-color="#835026" />
                <stop offset="100%" stop-color="#482912" />
              </linearGradient>
              <clipPath id="{uid}-ladder-clip">
                <rect x="14" y="13" width="64" height="44" rx="2" />
              </clipPath>
            </defs>

            <!-- Live Pitch & Roll Sky/Earth Sphere + Minimal Pitch Ladder -->
            <g transform={`rotate(${-rollDeg.toFixed(2)} 46 34) translate(0 ${horizonPitchOffset.toFixed(2)})`}>
              <rect x="-56" y="-110" width="204" height="144" fill="url(#{uid}-sky)" />
              <rect x="-56" y="34" width="204" height="144" fill="url(#{uid}-earth)" />
              <line x1="-56" y1="34" x2="148" y2="34" stroke="#ffffff" stroke-width="1.25" />

              <g clip-path={`url(#${uid}-ladder-clip)`}>
                {#each pitchRungs as rung}
                  <line
                    x1={rung.major ? 35 : 40}
                    y1={rung.y}
                    x2={rung.major ? 57 : 52}
                    y2={rung.y}
                    stroke="rgba(255, 255, 255, 0.56)"
                    stroke-width={rung.major ? 0.9 : 0.7}
                    stroke-dasharray={rung.deg < 0 ? '2.5 2' : undefined}
                  />
                {/each}
              </g>
            </g>

            <!-- Minimal Top Bank Scale (-30..+30) + Rolling Pointer -->
            {#each [-30, -15, 0, 15, 30] as b}
              <line
                x1="46"
                y1="3.2"
                x2="46"
                y2={b === 0 ? 6.4 : 5.0}
                stroke="rgba(255, 255, 255, 0.72)"
                stroke-width={b === 0 ? 1.2 : 0.8}
                transform={`rotate(${b} 46 34)`}
              />
            {/each}
            <polygon
              points="46,7.4 43.8,11.0 48.2,11.0"
              fill={stallWarn ? '#ff4d5e' : '#ffffff'}
              transform={`rotate(${(-rollDeg).toFixed(2)} 46 34)`}
            />

            <!-- Fixed Central Aircraft Reticle -->
            <path
              d="M24 34 H37.5 L41 37.5 M68 34 H54.5 L51 37.5"
              fill="none"
              stroke={stallWarn ? '#ff4d5e' : primaryCol}
              stroke-width="2"
              stroke-linecap="round"
              stroke-linejoin="round"
            />
            <circle cx="46" cy="34" r="1.7" fill={stallWarn ? '#ff4d5e' : primaryCol} />
          </svg>

          <!-- V/S Readout (clean, zero bar) -->
          <div class="relative z-10 flex w-full items-center justify-between font-mono text-[8.5px] font-bold leading-none tabular-nums">
            <span style="color: {inkMuted};">
              V/S <span style="color: {vsDir === 'up' ? okGreen : vsDir === 'down' ? '#ffb830' : inkMuted};">{vsDir === 'up' ? '▲' : vsDir === 'down' ? '▼' : '·'}</span>
            </span>
            <span style="color: {vsColor};">{vsDisplay}</span>
          </div>
        </div>

        <!-- Clean 3x2 Telemetry Grid (pure frameless tiles, zero background clutter) -->
        <div class="grid grid-cols-[112px_112px_102px] gap-1.5">
          <!-- 1. AIRSPD -->
          <div
            class="flex h-[60px] flex-col justify-between rounded-[10px] px-2.5 py-2"
            style="background: {efisSurfaceBg};"
          >
            <div class="flex items-center justify-between text-[8.5px] font-bold uppercase tracking-wider" style="color: {inkMuted};">
              <span>AIRSPD</span>
              <span style="color: {stallWarn ? '#ff4d5e' : dialAccent};">{unitLabel}</span>
            </div>
            <div
              class="mt-1 text-[20px] font-black leading-none tabular-nums tracking-tight"
              style="font-family: {numFontCss}; color: {stallWarn ? '#ff4d5e' : inkPrimary};"
            >
              <span class="opacity-25">{spdPad.lead}</span>{spdPad.main}
            </div>
          </div>

          <!-- 2. ALT -->
          <div
            class="flex h-[60px] flex-col justify-between rounded-[10px] px-2.5 py-2"
            style="background: {efisSurfaceBg};"
          >
            <div class="flex items-center justify-between text-[8.5px] font-bold uppercase tracking-wider" style="color: {inkMuted};">
              <span>ALT</span>
              <span style="color: {dialAccent};">{altUnit}</span>
            </div>
            <div
              class="mt-1 text-[20px] font-black leading-none tabular-nums tracking-tight"
              style="font-family: {numFontCss}; color: {inkPrimary};"
            >
              <span class="opacity-25">{altPad.lead}</span>{altPad.main}
            </div>
          </div>

          <!-- 3. FUEL -->
          <div
            class="flex h-[60px] flex-col justify-between rounded-[10px] px-2.5 py-2"
            style="background: {efisSurfaceBg};"
          >
            <div class="flex items-center justify-between text-[8.5px] font-bold uppercase tracking-wider" style="color: {inkMuted};">
              <span>FUEL</span>
              <span style="color: {fuelColor};">%</span>
            </div>
            <div
              class="mt-1 text-[20px] font-black leading-none tabular-nums tracking-tight"
              style="font-family: {numFontCss}; color: {fuelPct <= 15 ? '#ff4d5e' : fuelPct <= 25 ? '#ffb830' : inkPrimary};"
            >
              <span class="opacity-25">{fuelPad.lead}</span>{fuelPad.main}
            </div>
          </div>

          <!-- 4. PITCH -->
          <div
            class="flex h-[56px] flex-col justify-between rounded-[10px] px-2.5 py-2"
            style="background: {efisSurfaceBg};"
          >
            <div class="flex items-center justify-between text-[8.5px] font-bold uppercase tracking-wider" style="color: {inkMuted};">
              <span>PITCH</span>
              <span class="font-mono text-[7.5px]" style="color: {inkMuted};">DEG</span>
            </div>
            <div
              class="mt-1 inline-flex items-baseline text-[19px] font-black leading-none tabular-nums tracking-tight"
              style="font-family: {numFontCss}; color: {inkPrimary};"
            >
              <span class="mr-[1px] text-[16px] font-bold opacity-80">{pitchPad.neg ? '−' : '+'}</span><span class="opacity-25">{pitchPad.lead}</span><span>{pitchPad.main}°</span>
            </div>
          </div>

          <!-- 5. ROLL -->
          <div
            class="flex h-[56px] flex-col justify-between rounded-[10px] px-2.5 py-2"
            style="background: {efisSurfaceBg};"
          >
            <div class="flex items-center justify-between text-[8.5px] font-bold uppercase tracking-wider" style="color: {inkMuted};">
              <span>ROLL</span>
              <span class="font-mono text-[7.5px]" style="color: {inkMuted};">BNK</span>
            </div>
            <div
              class="mt-1 inline-flex items-baseline text-[19px] font-black leading-none tabular-nums tracking-tight"
              style="font-family: {numFontCss}; color: {inkPrimary};"
            >
              <span class="mr-[1px] text-[16px] font-bold opacity-80">{rollPad.neg ? '−' : '+'}</span><span class="opacity-25">{rollPad.lead}</span><span>{rollPad.main}°</span>
            </div>
          </div>

          <!-- 6. HDG -->
          <div
            class="flex h-[56px] flex-col justify-between rounded-[10px] px-2.5 py-2"
            style="background: {efisSurfaceBg};"
          >
            <div class="flex items-center justify-between text-[8.5px] font-bold uppercase tracking-wider" style="color: {inkMuted};">
              <span>HDG</span>
              <span style="color: {dialAccent};">{cardinal}</span>
            </div>
            <div
              class="mt-1 text-[19px] font-black leading-none tabular-nums tracking-tight"
              style="font-family: {numFontCss}; color: {dialAccent};"
            >
              {String(headingDeg).padStart(3, '0')}°
            </div>
          </div>
        </div>
      </div>

      <!-- Flush-Aligned Illuminated 5-Lamp Aviation Annunciator Strip (zero borders/outlines) -->
      {#if speedo.showLamps !== false}
        <div
          class="relative grid w-full grid-cols-5 gap-1 overflow-hidden rounded-[9px] p-1"
          style="background: {efisSurfaceBg};"
        >
          {#each statusLamps as lamp}
            <div
              class="flex items-center justify-center gap-1.5 rounded-[5px] px-1.5 py-1 transition-colors duration-150 {lamp.warn ? 'animate-pulse-warn' : ''}"
              style="background: {lamp.tint};"
            >
              <span
                class="h-[5px] w-[5px] shrink-0 rounded-full"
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

<style>
  @keyframes efis-slide-left-212 {
    from {
      transform: translate3d(0, 0, 0);
    }
    to {
      transform: translate3d(-212px, 0, 0);
    }
  }

  .efis-wind-flow {
    animation: efis-slide-left-212 1.8s linear infinite;
    will-change: transform;
  }
</style>
