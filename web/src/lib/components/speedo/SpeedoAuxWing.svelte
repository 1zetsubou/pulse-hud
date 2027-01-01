<script lang="ts" module>
  let auxUidSeq = 0;

  type AuxThemeId =
    | 'lfa'
    | 's2000'
    | 'classic'
    | 'ev'
    | 'moto_round'
    | 'moto_tft'
    | 'marine'
    | 'aviation';

  interface AuxProfile {
    theme: AuxThemeId;
    heightPx: number;
    radius: number;
    spanDeg: number; // total sweep centered on 180° (left flank)
    barWidth: number;
    segmented: boolean;
    segments: number;
    rimNormal: string;
    rimPeak: string;
    tickColor: string;
    barIdle: string;
    barHigh: string;
    barBoost: string;
    barLow: string;
    trackStroke: string;
    gapRightPx: number;
    roundedCap: boolean;
    lightSurface: boolean;
  }
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import { DEFAULT_SETTINGS, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import type { SpeedoConfig, SpeedoModelId, VehicleState } from '$lib/types';

  interface Props {
    model: SpeedoModelId;
    vehicle: VehicleState;
    speedo?: SpeedoConfig;
    accentColor?: string;
    showNitro: boolean;
  }

  let {
    model,
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    accentColor = '#6be6ff',
    showNitro,
  }: Props = $props();

  const uid = `aux-${++auxUidSeq}`;

  // Smooth fluid animation for NOS level (strict 0 start, 0% = empty)
  let smoothNitro = $state(0);
  let targetNitro = 0;
  let rafId = 0;
  let lastTs = 0;

  function ensureTween() {
    if (rafId) return;
    lastTs = performance.now();
    const step = (now: number) => {
      const dt = Math.min(0.064, Math.max(0.001, (now - lastTs) / 1000));
      lastTs = now;
      smoothNitro += (targetNitro - smoothNitro) * (1 - Math.exp(-dt * 12));
      if (Math.abs(targetNitro - smoothNitro) < 0.08) {
        smoothNitro = targetNitro;
        rafId = 0;
        return;
      }
      rafId = requestAnimationFrame(step);
    };
    rafId = requestAnimationFrame(step);
  }

  $effect(() => {
    targetNitro = clamp(vehicle.nitro ?? 0, 0, 100);
    ensureTween();
  });

  onMount(() => {
    return () => {
      if (rafId) {
        cancelAnimationFrame(rafId);
        rafId = 0;
      }
    };
  });

  const nitroPct = $derived(Math.round(clamp(smoothNitro, 0, 100)));
  const nitroFrac = $derived(nitroPct <= 0 ? 0 : clamp(smoothNitro / 100, 0, 1));
  const boosting = $derived(showNitro && vehicle.nitroActive === true && nitroPct > 0);
  const nitroLow = $derived(nitroPct > 0 && nitroPct <= 20);

  const numFontCss = $derived(SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default);

  // Resolve adaptive design profile per speedometer model (matches curvature, height, ticks, color language & finish)
  const profile = $derived.by<AuxProfile>(() => {
    const isLight =
      speedo.finish === 'light' ||
      speedo.finish === 'frosted' ||
      ((model === 'moto_pcx' || model === 'ev_pcx') &&
        (speedo.tftTheme === 'day' || (speedo.tftTheme !== 'night' && vehicle.isNight !== true)));
    const customAccent =
      speedo.colors?.needle && /^#[0-9a-f]{6}$/i.test(speedo.colors.needle)
        ? speedo.colors.needle
        : accentColor || '#38bdf8';

    switch (model) {
      case 'lfa':
        return {
          theme: 'lfa',
          heightPx: 162,
          radius: 132,
          spanDeg: 58,
          barWidth: 6.8,
          segmented: false,
          segments: 0,
          rimNormal: 'rgba(226, 236, 248, 0.72)',
          rimPeak: '#ef4444',
          tickColor: 'rgba(232, 240, 250, 0.82)',
          barIdle: '#38bdf8',
          barHigh: '#60a5fa',
          barBoost: '#c084fc',
          barLow: '#f05252',
          trackStroke: 'rgba(8, 12, 20, 0.50)',
          gapRightPx: -6,
          roundedCap: false,
          lightSurface: false,
        };
      case 's2000':
        return {
          theme: 's2000',
          heightPx: 146,
          radius: 120,
          spanDeg: 56,
          barWidth: 7.4,
          segmented: true,
          segments: 12,
          rimNormal: 'rgba(251, 146, 60, 0.64)',
          rimPeak: '#ef4444',
          tickColor: 'rgba(253, 186, 116, 0.82)',
          barIdle: '#38bdf8',
          barHigh: '#fb923c',
          barBoost: '#f97316',
          barLow: '#ef4444',
          trackStroke: 'rgba(12, 14, 20, 0.52)',
          gapRightPx: -2,
          roundedCap: false,
          lightSurface: false,
        };
      case 'vintage':
        return {
          theme: 'classic',
          heightPx: 164,
          radius: 112,
          spanDeg: 66,
          barWidth: 6.0,
          segmented: false,
          segments: 0,
          rimNormal: 'rgba(218, 224, 232, 0.78)',
          rimPeak: '#dc2626',
          tickColor: 'rgba(236, 240, 245, 0.86)',
          barIdle: '#e2e8f0',
          barHigh: '#38bdf8',
          barBoost: '#fbbf24',
          barLow: '#ef4444',
          trackStroke: 'rgba(12, 15, 20, 0.54)',
          gapRightPx: -2,
          roundedCap: false,
          lightSurface: false,
        };
      case 'miata':
        return {
          theme: 'classic',
          heightPx: 136,
          radius: 106,
          spanDeg: 62,
          barWidth: 5.8,
          segmented: false,
          segments: 0,
          rimNormal: 'rgba(214, 222, 232, 0.76)',
          rimPeak: '#dc2626',
          tickColor: 'rgba(236, 240, 245, 0.84)',
          barIdle: '#e2e8f0',
          barHigh: '#38bdf8',
          barBoost: '#fbbf24',
          barLow: '#ef4444',
          trackStroke: 'rgba(12, 15, 20, 0.54)',
          gapRightPx: 4,
          roundedCap: false,
          lightSurface: false,
        };
      case 'ev_orb':
        return {
          theme: 'ev',
          heightPx: 162,
          radius: 114,
          spanDeg: 66,
          barWidth: 6.2,
          segmented: false,
          segments: 0,
          rimNormal: 'rgba(56, 189, 248, 0.68)',
          rimPeak: '#c084fc',
          tickColor: 'rgba(186, 230, 253, 0.82)',
          barIdle: '#22d3ee',
          barHigh: '#38bdf8',
          barBoost: '#c084fc',
          barLow: '#ff4d5e',
          trackStroke: 'rgba(8, 14, 26, 0.50)',
          gapRightPx: -4,
          roundedCap: true,
          lightSurface: false,
        };
      case 'ev_sport':
      case 'ev_drive':
      case 'ev_dual':
      case 'ev_pcx':
        return {
          theme: 'ev',
          heightPx: 144,
          radius: 126,
          spanDeg: 54,
          barWidth: 6.4,
          segmented: false,
          segments: 0,
          rimNormal: isLight ? 'rgba(15, 23, 42, 0.55)' : 'rgba(56, 189, 248, 0.65)',
          rimPeak: '#c084fc',
          tickColor: isLight ? 'rgba(15, 23, 42, 0.72)' : 'rgba(186, 230, 253, 0.80)',
          barIdle: '#22d3ee',
          barHigh: '#38bdf8',
          barBoost: '#c084fc',
          barLow: '#ff4d5e',
          trackStroke: isLight ? 'rgba(15, 23, 42, 0.24)' : 'rgba(8, 14, 26, 0.50)',
          gapRightPx: 2,
          roundedCap: true,
          lightSurface: isLight,
        };
      case 'moto_round':
      case 'moto_retro':
      case 'moto_triumph':
        return {
          theme: 'moto_round',
          heightPx: 150,
          radius: 106,
          spanDeg: 66,
          barWidth: 6.0,
          segmented: false,
          segments: 0,
          rimNormal: 'rgba(216, 226, 240, 0.72)',
          rimPeak: '#f97316',
          tickColor: 'rgba(226, 236, 248, 0.82)',
          barIdle: '#38bdf8',
          barHigh: '#60a5fa',
          barBoost: '#fb923c',
          barLow: '#ef4444',
          trackStroke: 'rgba(10, 14, 22, 0.50)',
          gapRightPx: -2,
          roundedCap: false,
          lightSurface: false,
        };
      case 'moto_lcd':
      case 'moto_tft':
      case 'moto_matic':
      case 'moto_pcx':
        return {
          theme: 'moto_tft',
          heightPx: 144,
          radius: 124,
          spanDeg: 54,
          barWidth: 6.4,
          segmented: false,
          segments: 0,
          rimNormal: isLight ? 'rgba(15, 23, 42, 0.56)' : 'rgba(226, 236, 248, 0.68)',
          rimPeak: '#f97316',
          tickColor: isLight ? 'rgba(15, 23, 42, 0.72)' : 'rgba(232, 240, 250, 0.80)',
          barIdle: '#38bdf8',
          barHigh: '#38bdf8',
          barBoost: '#f97316',
          barLow: '#ef4444',
          trackStroke: isLight ? 'rgba(15, 23, 42, 0.24)' : 'rgba(10, 14, 22, 0.50)',
          gapRightPx: 2,
          roundedCap: false,
          lightSurface: isLight,
        };
      case 'boat_modern':
      case 'boat_minimal':
        return {
          theme: 'marine',
          heightPx: model === 'boat_modern' ? 154 : 108,
          radius: model === 'boat_modern' ? 110 : 96,
          spanDeg: model === 'boat_modern' ? 64 : 52,
          barWidth: 5.8,
          segmented: false,
          segments: 0,
          rimNormal: isLight ? 'rgba(15, 27, 43, 0.55)' : 'rgba(186, 230, 253, 0.68)',
          rimPeak: '#ef4444',
          tickColor: isLight ? 'rgba(15, 27, 43, 0.72)' : 'rgba(224, 242, 254, 0.82)',
          barIdle: customAccent,
          barHigh: '#38bdf8',
          barBoost: '#c084fc',
          barLow: '#ff4d5e',
          trackStroke: isLight ? 'rgba(15, 27, 43, 0.24)' : 'rgba(8, 12, 20, 0.50)',
          gapRightPx: model === 'boat_modern' ? -2 : 4,
          roundedCap: true,
          lightSurface: isLight,
        };
      case 'air_analogue':
      case 'air_digital':
      default:
        return {
          theme: 'aviation',
          heightPx: model === 'air_analogue' ? 158 : 132,
          radius: model === 'air_analogue' ? 112 : 118,
          spanDeg: model === 'air_analogue' ? 64 : 54,
          barWidth: 6.0,
          segmented: false,
          segments: 0,
          rimNormal: isLight ? 'rgba(15, 27, 43, 0.56)' : 'rgba(216, 230, 246, 0.70)',
          rimPeak: '#ef4444',
          tickColor: isLight ? 'rgba(15, 27, 43, 0.74)' : 'rgba(226, 238, 252, 0.82)',
          barIdle: customAccent,
          barHigh: '#38bdf8',
          barBoost: '#c084fc',
          barLow: '#ff4d5e',
          trackStroke: isLight ? 'rgba(15, 27, 43, 0.24)' : 'rgba(8, 12, 20, 0.50)',
          gapRightPx: model === 'air_analogue' ? -2 : 4,
          roundedCap: false,
          lightSurface: isLight,
        };
    }
  });

  // ViewBox geometry: arc sweeps along the left side (bottom = 180 - span/2 -> top = 180 + span/2)
  const VB_W = 86;
  const VB_H = 166;
  const CY = VB_H / 2;
  // Position circle center so outermost rim sits cleanly around x = 14 at 180°
  const CX = $derived(14 + profile.radius);
  const R_RIM = $derived(profile.radius);
  const R_BAR = $derived(profile.radius - 7.2);
  const START_DEG = $derived(180 - profile.spanDeg / 2); // bottom (0%)
  const END_DEG = $derived(180 + profile.spanDeg / 2);   // top (100%)
  const PEAK_DEG = $derived(START_DEG + profile.spanDeg * 0.78); // top 22% accent zone

  function polar(r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [CX + r * Math.cos(rad), CY + r * Math.sin(rad)];
  }

  function arcPath(r: number, a0: number, a1: number): string {
    const [x0, y0] = polar(r, a0);
    const [x1, y1] = polar(r, a1);
    const large = Math.abs(a1 - a0) > 180 ? 1 : 0;
    return `M ${x0.toFixed(2)} ${y0.toFixed(2)} A ${r} ${r} 0 ${large} 1 ${x1.toFixed(2)} ${y1.toFixed(2)}`;
  }

  const rimNormalD = $derived(arcPath(R_RIM, START_DEG, PEAK_DEG));
  const rimPeakD = $derived(arcPath(R_RIM, PEAK_DEG, END_DEG));
  const trackD = $derived(arcPath(R_BAR, START_DEG, END_DEG));
  const activeFillD = $derived(
    !profile.segmented && nitroFrac > 0
      ? arcPath(R_BAR, START_DEG, START_DEG + profile.spanDeg * nitroFrac)
      : ''
  );

  // Discrete curved LED segments (for S2000 JDM arch style)
  const ledSegments = $derived.by(() => {
    if (!profile.segmented || profile.segments <= 0) return [];
    const n = profile.segments;
    const gapDeg = 1.45;
    const segSpan = (profile.spanDeg - gapDeg * (n - 1)) / n;
    const activeCount = nitroPct <= 0 ? 0 : Math.ceil(nitroFrac * n);
    const out: { d: string; lit: boolean; peak: boolean }[] = [];
    for (let i = 0; i < n; i++) {
      const a0 = START_DEG + i * (segSpan + gapDeg);
      const a1 = a0 + segSpan;
      out.push({
        d: arcPath(R_BAR, a0, a1),
        lit: i < activeCount,
        peak: i >= Math.floor(n * 0.78),
      });
    }
    return out;
  });

  // 5 radial gauge ticks (0%, 25%, 50%, 75%, 100%) — exactly echoing Image 3
  const ticks = $derived(
    [0, 0.25, 0.5, 0.75, 1].map((f) => {
      const deg = START_DEG + profile.spanDeg * f;
      const major = f === 0 || f === 0.5 || f === 1;
      const [x0, y0] = polar(R_RIM - (major ? 8.2 : 5.4), deg);
      const [x1, y1] = polar(R_RIM, deg);
      return { x0, y0, x1, y1, major, peak: f >= 0.78 };
    })
  );

  const labelTop = $derived(polar(R_RIM - 15.5, END_DEG + 1.5));
  const labelMid = $derived(polar(R_RIM - 14.5, 180));
  const labelBot = $derived(polar(R_RIM - 15.5, START_DEG - 1.5));

  const activeBarColor = $derived(
    boosting
      ? profile.barBoost
      : nitroLow
        ? profile.barLow
        : nitroPct >= 80
          ? profile.barHigh
          : profile.barIdle
  );

  const inkPrimary = $derived(profile.lightSurface ? '#0f172a' : '#eef4fb');
  const inkStroke = $derived(profile.lightSurface ? 'rgba(248, 250, 252, 0.85)' : 'rgba(6, 9, 16, 0.88)');

  // Dedicated Physical Circular Mini-Pod Mode for compact/round motorcycle clusters (moto_round, moto_retro, moto_triumph)
  const isCircularMotoPod = $derived(
    model === 'moto_round' || model === 'moto_retro' || model === 'moto_triumph'
  );
  const POD_CX = 50;
  const POD_CY = 50;
  const POD_START = 140; // bottom-left (0%)
  const POD_SWEEP = 260; // across top to bottom-right (100%)

  function podPolar(r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [POD_CX + r * Math.cos(rad), POD_CY + r * Math.sin(rad)];
  }

  function podArc(r: number, a0: number, a1: number): string {
    const [x0, y0] = podPolar(r, a0);
    const [x1, y1] = podPolar(r, a1);
    const large = Math.abs(a1 - a0) > 180 ? 1 : 0;
    return `M ${x0.toFixed(2)} ${y0.toFixed(2)} A ${r} ${r} 0 ${large} 1 ${x1.toFixed(2)} ${y1.toFixed(2)}`;
  }

  // 14 Radial Pill LEDs for Neo-Retro Dot Circular Pod (strict 0 start)
  const dotPodPills = $derived.by(() => {
    const count = 14;
    const lit = nitroPct <= 0 ? 0 : Math.ceil(nitroFrac * count);
    return Array.from({ length: count }, (_, i) => {
      const deg = POD_START + (i / (count - 1)) * POD_SWEEP;
      const [x1, y1] = podPolar(31.5, deg);
      const [x2, y2] = podPolar(37.5, deg);
      return { x1, y1, x2, y2, lit: i < lit, peak: i >= 11 };
    });
  });

  // Analog Mini-Dial Ticks + Needle Angle for Scrambler Glow & Cafe Hybrid Pods (strict 0 start)
  const podNeedleDeg = $derived(POD_START + nitroFrac * POD_SWEEP);
  const podSweepTrack = podArc(34.5, POD_START, POD_START + POD_SWEEP);
  const podPeakArc = podArc(36.2, POD_START + POD_SWEEP * 0.78, POD_START + POD_SWEEP);
  const podActiveArc = $derived(
    nitroFrac > 0.004 ? podArc(34.5, POD_START, POD_START + POD_SWEEP * nitroFrac) : ''
  );
  const podSweepFan = $derived.by(() => {
    if (nitroFrac <= 0.008) return '';
    const a0 = POD_START;
    const a1 = POD_START + POD_SWEEP * nitroFrac;
    const [ox0, oy0] = podPolar(35.5, a0);
    const [ox1, oy1] = podPolar(35.5, a1);
    const [ix1, iy1] = podPolar(13, a1);
    const [ix0, iy0] = podPolar(13, a0);
    const large = a1 - a0 > 180 ? 1 : 0;
    return `M ${ox0.toFixed(1)} ${oy0.toFixed(1)} A 35.5 35.5 0 ${large} 1 ${ox1.toFixed(1)} ${oy1.toFixed(1)} L ${ix1.toFixed(1)} ${iy1.toFixed(1)} A 13 13 0 ${large} 0 ${ix0.toFixed(1)} ${iy0.toFixed(1)} Z`;
  });
  const podDialTicks = Array.from({ length: 11 }, (_, i) => {
    const f = i / 10;
    const deg = POD_START + f * POD_SWEEP;
    const major = i % 2 === 0;
    const [x1, y1] = podPolar(major ? 30.2 : 32.2, deg);
    const [x2, y2] = podPolar(36.0, deg);
    return { x1, y1, x2, y2, major, peak: f >= 0.8 };
  });
</script>

{#if showNitro}
  <div
    class="pointer-events-none relative flex shrink-0 flex-col items-end justify-center select-none"
    style="margin-right: {isCircularMotoPod ? 6 : profile.gapRightPx}px;"
  >
    {#if showNitro && isCircularMotoPod}
      <!-- BESPOKE PHYSICAL CIRCULAR MOTORCYCLE AUXILIARY NOS POD (Dot LED / Scrambler Glow / Cafe Hybrid) -->
      <svg
        viewBox="-4 -4 108 108"
        class="block overflow-visible"
        style="height: {model === 'moto_triumph' ? 78 : 84}px; width: {model === 'moto_triumph' ? 78 : 84}px;"
        aria-label="Motorcycle Auxiliary Nitrous Pod"
      >
        <defs>
          <linearGradient id="{uid}-pod-skirt" x1="16%" y1="8%" x2="84%" y2="92%">
            <stop offset="0%" stop-color="#3c424c" />
            <stop offset="35%" stop-color="#181c22" />
            <stop offset="76%" stop-color="#080a0e" />
            <stop offset="100%" stop-color="#1a1f28" />
          </linearGradient>
          <linearGradient id="{uid}-pod-chamfer" x1="14%" y1="10%" x2="86%" y2="90%">
            <stop offset="0%" stop-color="#616a79" />
            <stop offset="30%" stop-color="#2b303a" />
            <stop offset="72%" stop-color="#111419" />
            <stop offset="100%" stop-color="#262c35" />
          </linearGradient>
          <linearGradient id="{uid}-pod-silver" x1="8%" y1="0%" x2="90%" y2="100%">
            <stop offset="0%" stop-color="#f8fafc" />
            <stop offset="22%" stop-color="#cfd8e3" />
            <stop offset="48%" stop-color="#eef3f8" />
            <stop offset="76%" stop-color="#9aa5b5" />
            <stop offset="100%" stop-color="#dde4ed" />
          </linearGradient>
          <linearGradient id="{uid}-pod-well" x1="14%" y1="10%" x2="86%" y2="90%">
            <stop offset="0%" stop-color="#030406" />
            <stop offset="42%" stop-color="#0c1016" />
            <stop offset="78%" stop-color="#262d38" />
            <stop offset="100%" stop-color="#485263" />
          </linearGradient>
          <linearGradient id="{uid}-pod-ice" x1="0%" y1="0%" x2="100%" y2="100%">
            <stop offset="0%" stop-color="#d2e4f2" />
            <stop offset="100%" stop-color="#a5c3db" />
          </linearGradient>
          <linearGradient id="{uid}-pod-sheen" x1="15%" y1="8%" x2="70%" y2="62%">
            <stop offset="0%" stop-color="#ffffff" stop-opacity="0.11" />
            <stop offset="42%" stop-color="#ffffff" stop-opacity="0.015" />
            <stop offset="100%" stop-color="#ffffff" stop-opacity="0" />
          </linearGradient>
        </defs>

        <!-- 3D Cylindrical Protective Pod Housing -->
        <circle cx={POD_CX + 1.2} cy={POD_CY + 2.4} r="49" fill="#050609" />
        <circle cx={POD_CX + 0.8} cy={POD_CY + 1.6} r="48.2" fill={`url(#${uid}-pod-skirt)`} stroke="#06080c" stroke-width="0.9" />
        <circle
          cx={POD_CX}
          cy={POD_CY}
          r="46.8"
          fill={model === 'moto_triumph' ? `url(#${uid}-pod-silver)` : `url(#${uid}-pod-chamfer)`}
          stroke={boosting ? '#c084fc' : '#080a0f'}
          stroke-width={boosting ? '1.6' : '0.9'}
        />
        {#if model !== 'moto_triumph'}
          <circle cx={POD_CX} cy={POD_CY} r="45.2" fill="#1e232b" />
        {/if}
        <circle cx={POD_CX} cy={POD_CY} r="41.4" fill={`url(#${uid}-pod-well)`} stroke="#05070a" stroke-width="0.7" />
        <circle
          cx={POD_CX}
          cy={POD_CY}
          r="39.2"
          fill={model === 'moto_round' ? '#0b1114' : model === 'moto_triumph' ? '#14171d' : '#090d14'}
        />

        {#if model === 'moto_round'}
          <!-- 1. NEO-RETRO DOT MATRIX CIRCULAR POD: 14 Radial Pill LEDs + Center NOS & % -->
          {#each dotPodPills as p}
            <line
              x1={p.x1}
              y1={p.y1}
              x2={p.x2}
              y2={p.y2}
              stroke={p.lit
                ? boosting
                  ? '#c084fc'
                  : nitroLow
                    ? '#ef4444'
                    : p.peak
                      ? '#f97316'
                      : '#34d399'
                : 'rgba(180, 220, 205, 0.14)'}
              stroke-width="3.6"
              stroke-linecap="round"
              class={p.lit && boosting ? 'animate-pulse-warn' : ''}
            />
          {/each}

          <!-- Center Pressurized NOS Cylinder + Crisp Readout -->
          <g transform="translate(50, 42)" fill={boosting ? '#c084fc' : nitroLow ? '#ef4444' : '#34d399'}>
            <rect x="-2.4" y="-8.5" width="4.8" height="1.5" rx="0.5" />
            <rect x="-1.2" y="-7.0" width="2.4" height="1.8" rx="0.3" />
            <path d="M-3.5 -3.6 C-3.5 -5.2 -2.0 -5.6 0 -5.6 C2.0 -5.6 3.5 -5.2 3.5 -3.6 V4.5 C3.5 5.4 2.7 6.0 1.8 6.0 H-1.8 C-2.7 6.0 -3.5 5.4 -3.5 4.5 Z" />
            <path d="M0.7 -3.4 L-1.8 0.4 H0.1 L-0.7 3.6 L1.9 -0.5 H0 Z" fill="#0b1114" />
          </g>
          <text
            x="50"
            y="62"
            fill={boosting ? '#c084fc' : nitroLow ? '#ef4444' : '#f8fafc'}
            font-size="12.5"
            font-weight="800"
            text-anchor="middle"
            class="tabular-nums"
            style="font-family: {numFontCss};"
          >
            {nitroPct}%
          </text>
          <text
            x="50"
            y="72.5"
            fill={boosting ? '#c084fc' : '#64748b'}
            font-size="6.4"
            font-weight="900"
            text-anchor="middle"
            letter-spacing="0.12em"
          >
            {boosting ? 'BOOST' : 'NOS'}
          </text>

        {:else if model === 'moto_retro'}
          <!-- 2. SCRAMBLER GLOW CIRCULAR MINI-DIAL: Luminous Sweep Fan + Real Mechanical Bolt Needle -->
          {#if podSweepFan}
            <path d={podSweepFan} fill={boosting ? '#c084fc' : nitroLow ? '#ef4444' : '#38bdf8'} opacity="0.22" />
          {/if}
          <path d={podSweepTrack} fill="none" stroke="rgba(255,255,255,0.12)" stroke-width="2.2" stroke-linecap="round" />
          <path d={podPeakArc} fill="none" stroke="#ef4444" stroke-width="1.6" />
          {#if podActiveArc}
            <path
              d={podActiveArc}
              fill="none"
              stroke={boosting ? '#c084fc' : nitroLow ? '#ef4444' : '#38bdf8'}
              stroke-width="2.6"
              stroke-linecap="round"
              class={boosting ? 'animate-pulse-warn' : ''}
            />
          {/if}
          {#each podDialTicks as tk}
            <line
              x1={tk.x1}
              y1={tk.y1}
              x2={tk.x2}
              y2={tk.y2}
              stroke={tk.peak ? '#ef4444' : '#e2e8f0'}
              stroke-width={tk.major ? 1.3 : 0.8}
              opacity={tk.major ? 0.92 : 0.65}
            />
          {/each}

          <!-- Lower Ice-Blue Mini LCD Bay -->
          <rect x="30" y="65" width="40" height="15" rx="3" fill={`url(#${uid}-pod-ice)`} stroke="#0a0e16" stroke-width="0.9" />
          <text
            x="50"
            y="75.5"
            fill={nitroLow ? '#dc2626' : '#0f172a'}
            font-size="9.2"
            font-weight="900"
            text-anchor="middle"
            class="tabular-nums"
            style="font-family: {numFontCss};"
          >
            {nitroPct}%
          </text>
          <text x="50" y="31" fill={boosting ? '#c084fc' : '#38bdf8'} font-size="6.8" font-weight="900" text-anchor="middle" letter-spacing="0.1em">
            {boosting ? 'BOOST' : 'NOS'}
          </text>

          <!-- Sweeping Scrambler Mechanical Needle + Chrome Pivot Bolt -->
          <g transform={`rotate(${podNeedleDeg.toFixed(1)} ${POD_CX} ${POD_CY})`}>
            <polygon
              points={`${POD_CX - 6},${POD_CY} ${POD_CX - 4},${POD_CY - 1.6} ${POD_CX + 31},${POD_CY - 0.5} ${POD_CX + 33},${POD_CY} ${POD_CX + 31},${POD_CY + 0.5} ${POD_CX - 4},${POD_CY + 1.6}`}
              fill={boosting ? '#c084fc' : '#f8fafc'}
            />
            <circle cx={POD_CX} cy={POD_CY} r="5.5" fill="#06080c" />
            <circle cx={POD_CX} cy={POD_CY} r="4.6" fill={`url(#${uid}-pod-silver)`} />
            <circle cx={POD_CX} cy={POD_CY} r="2.2" fill="#111620" />
          </g>

        {:else}
          <!-- 3. CAFE HYBRID (TRIUMPH) BRUSHED-ALUMINUM MINI-DIAL + ICE-BLUE LCD -->
          <path d={podPeakArc} fill="none" stroke="#dc2626" stroke-width="1.8" />
          {#each podDialTicks as tk}
            <line
              x1={tk.x1}
              y1={tk.y1}
              x2={tk.x2}
              y2={tk.y2}
              stroke={tk.peak ? '#dc2626' : '#f1f5f9'}
              stroke-width={tk.major ? 1.35 : 0.85}
              opacity={tk.major ? 0.94 : 0.65}
            />
          {/each}

          <text x="50" y="30" fill="#cbd5e1" font-size="6.4" font-weight="800" text-anchor="middle" letter-spacing="0.12em">
            {boosting ? 'BOOST' : 'NOS'}
          </text>

          <!-- Signature Cool Ice-Blue Triumph Monochrome Mini-LCD -->
          <rect x="29" y="64.5" width="42" height="15.5" rx="3" fill={`url(#${uid}-pod-ice)`} stroke="#14181f" stroke-width="1" />
          <text
            x="50"
            y="75.2"
            fill={nitroLow ? '#dc2626' : '#1d2d44'}
            font-size="9.2"
            font-weight="900"
            text-anchor="middle"
            class="tabular-nums"
            style="font-family: {numFontCss};"
          >
            {nitroPct}%
          </text>

          <!-- Triumph Tapered Steel Needle + Brushed-Silver Bar Center Cap -->
          <g transform={`rotate(${podNeedleDeg.toFixed(1)} ${POD_CX} ${POD_CY})`}>
            <polygon
              points={`${POD_CX - 7},${POD_CY} ${POD_CX - 5},${POD_CY - 1.5} ${POD_CX + 30.5},${POD_CY - 0.5} ${POD_CX + 32.5},${POD_CY} ${POD_CX + 30.5},${POD_CY + 0.5} ${POD_CX - 5},${POD_CY + 1.5}`}
              fill={boosting ? '#38bdf8' : '#f8fafc'}
            />
            <circle cx={POD_CX} cy={POD_CY} r="6.0" fill="#07090d" />
            <circle cx={POD_CX} cy={POD_CY} r="5.1" fill={`url(#${uid}-pod-silver)`} />
            <rect x={POD_CX - 4.6} y={POD_CY - 1.0} width="9.2" height="2.0" rx="0.9" fill="#f1f5f9" stroke="#475569" stroke-width="0.4" />
          </g>
        {/if}

        <!-- Subtle Sapphire Glass Highlight -->
        <path d="M 16 32 A 39 39 0 0 1 82 28 Q 50 42 16 32 Z" fill={`url(#${uid}-pod-sheen)`} pointer-events="none" />
      </svg>

    {:else if showNitro}
      <svg
        viewBox="0 0 {VB_W} {VB_H}"
        class="block overflow-visible"
        style="height: {profile.heightPx}px; width: {Math.round((profile.heightPx * VB_W) / VB_H)}px;"
        aria-label="Nitrous Oxide Gauge"
      >
        <defs>
          <linearGradient id="{uid}-boost-grad" x1="0%" y1="100%" x2="0%" y2="0%">
            <stop offset="0%" stop-color={profile.barIdle} />
            <stop offset="65%" stop-color={profile.barHigh} />
            <stop offset="100%" stop-color={profile.barBoost} />
          </linearGradient>
        </defs>

        <!-- Empty Curved Groove Track (zero background box) -->
        {#if profile.segmented}
          {#each ledSegments as seg}
            <path
              d={seg.d}
              fill="none"
              stroke={seg.lit
                ? boosting
                  ? profile.barBoost
                  : seg.peak
                    ? profile.rimPeak
                    : activeBarColor
                : profile.trackStroke}
              stroke-width={profile.barWidth}
              stroke-linecap="butt"
              class={seg.lit && boosting ? 'animate-pulse-warn' : ''}
            />
          {/each}
        {:else}
          <path
            d={trackD}
            fill="none"
            stroke={profile.trackStroke}
            stroke-width={profile.barWidth}
            stroke-linecap={profile.roundedCap ? 'round' : 'butt'}
          />
          {#if activeFillD}
            <path
              d={activeFillD}
              fill="none"
              stroke={boosting ? `url(#${uid}-boost-grad)` : activeBarColor}
              stroke-width={profile.barWidth}
              stroke-linecap={profile.roundedCap ? 'round' : 'butt'}
              class={boosting ? 'animate-pulse-warn' : ''}
            />
          {/if}
        {/if}

        <!-- Crisp Outer Hairline Rim + Red/Boost Peak Zone (exact Image 3 anatomy) -->
        <path d={rimNormalD} fill="none" stroke={profile.rimNormal} stroke-width="1.35" />
        <path
          d={rimPeakD}
          fill="none"
          stroke={boosting ? profile.barBoost : profile.rimPeak}
          stroke-width="1.85"
        />

        <!-- Radial Scale Ticks -->
        {#each ticks as tk}
          <line
            x1={tk.x0}
            y1={tk.y0}
            x2={tk.x1}
            y2={tk.y1}
            stroke={tk.peak ? (boosting ? profile.barBoost : profile.rimPeak) : profile.tickColor}
            stroke-width={tk.major ? 1.25 : 0.95}
          />
        {/each}

        <!-- Crisp Micro Scale Labels (100 / 50 / 0) -->
        <text
          x={labelTop[0] + 2}
          y={labelTop[1] + 2}
          fill={inkPrimary}
          stroke={inkStroke}
          stroke-width="2.4"
          stroke-linejoin="round"
          paint-order="stroke"
          font-size="9.2"
          font-weight="700"
          text-anchor="start"
          class="tabular-nums"
          style="font-family: {numFontCss};"
        >
          100
        </text>
        <text
          x={labelMid[0] + 1}
          y={labelMid[1] + 3}
          fill={inkPrimary}
          stroke={inkStroke}
          stroke-width="2.4"
          stroke-linejoin="round"
          paint-order="stroke"
          font-size="8.6"
          font-weight="600"
          text-anchor="start"
          opacity="0.82"
          class="tabular-nums"
          style="font-family: {numFontCss};"
        >
          50
        </text>
        <text
          x={labelBot[0] + 3}
          y={labelBot[1] + 2}
          fill={nitroLow ? '#ff4d5e' : inkPrimary}
          stroke={inkStroke}
          stroke-width="2.4"
          stroke-linejoin="round"
          paint-order="stroke"
          font-size="9.2"
          font-weight="700"
          text-anchor="start"
          class="tabular-nums"
          style="font-family: {numFontCss};"
        >
          0
        </text>

        <!-- Center-Inner Pocket: NOS Cylinder + Flame Icon & Live % -->
        <g transform="translate(58, {CY - 12})">
          <!-- Pressurized NOS Bottle Silhouette -->
          <g
            fill={activeBarColor}
            stroke={inkStroke}
            stroke-width="1.5"
            stroke-linejoin="round"
            paint-order="stroke"
            class={boosting ? 'animate-pulse-warn' : ''}
          >
            <!-- Top valve & neck -->
            <rect x="-3.2" y="-11.5" width="6.4" height="2" rx="0.8" />
            <rect x="-1.6" y="-9.5" width="3.2" height="2.4" rx="0.5" />
            <!-- Cylinder body -->
            <path d="M-4.6 -5.2 C-4.6 -7.2 -2.6 -7.8 0 -7.8 C2.6 -7.8 4.6 -7.2 4.6 -5.2 V6.2 C4.6 7.4 3.6 8.2 2.4 8.2 H-2.4 C-3.6 8.2 -4.6 7.4 -4.6 6.2 Z" />
          </g>
          <!-- Crisp inner lightning bolt / N2O mark -->
          <path
            d="M0.9 -4.8 L-2.4 0.5 H0.1 L-0.9 5.0 L2.5 -0.6 H0.0 Z"
            fill={profile.lightSurface ? '#ffffff' : '#080c14'}
          />

          <!-- Live Nitrous Percentage Readout -->
          <text
            x="0"
            y="22"
            fill={boosting ? profile.barBoost : nitroLow ? '#ff4d5e' : inkPrimary}
            stroke={inkStroke}
            stroke-width="2.6"
            stroke-linejoin="round"
            paint-order="stroke"
            font-size="11.5"
            font-weight="800"
            text-anchor="middle"
            class="tabular-nums"
            style="font-family: {numFontCss};"
          >
            {nitroPct}%
          </text>
        </g>
      </svg>
    {/if}
  </div>
{/if}
