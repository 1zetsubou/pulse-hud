<script lang="ts">
  import { onMount } from 'svelte';
  import PulseIcon from '$lib/components/icons/PulseIcon.svelte';
  import type { CompassBarConfig, CompassState, SupportedLocale } from '$lib/types';

  interface Props {
    compass: CompassState;
    config: CompassBarConfig;
    mode?: 'foot' | 'vehicle';
    lang?: SupportedLocale;
    accentColor?: string;
    opacity?: number;
  }

  let {
    compass,
    config,
    mode = 'foot',
    lang = 'en',
    accentColor = '#6be6ff',
    opacity = 1,
  }: Props = $props();

  // GTA heading -> real compass bearing (0 = North, 90 = East, 180 = South, 270 = West)
  const rawBearing = $derived((((360 - (compass.heading ?? 0)) % 360) + 360) % 360);

  // Smooth unwrapped bearing interpolation (eliminates 359° -> 0° spin jump)
  let smoothBearing = $state(0);
  let targetBearing = 0;
  let initialized = false;
  let animRaf = 0;
  let animLast = 0;

  function ensureCompassLoop() {
    if (animRaf) return;
    animLast = performance.now();
    const step = (now: number) => {
      const dt = Math.min(0.064, Math.max(0.001, (now - animLast) / 1000));
      animLast = now;
      const diff = ((targetBearing - smoothBearing + 540) % 360) - 180;
      if (Math.abs(diff) < 0.02) {
        smoothBearing = targetBearing;
        animRaf = 0;
        return;
      }
      smoothBearing += diff * (1 - Math.exp(-dt * 15));
      animRaf = requestAnimationFrame(step);
    };
    animRaf = requestAnimationFrame(step);
  }

  $effect(() => {
    const next = rawBearing;
    if (!initialized) {
      initialized = true;
      smoothBearing = next;
      targetBearing = next;
      return;
    }
    const diff = ((next - targetBearing + 540) % 360) - 180;
    targetBearing = targetBearing + diff;
    ensureCompassLoop();
  });

  onMount(() => {
    return () => {
      if (animRaf) {
        cancelAnimationFrame(animRaf);
        animRaf = 0;
      }
    };
  });

  const normalizedSmooth = $derived(((smoothBearing % 360) + 360) % 360);
  const displayBearing = $derived(Math.round(normalizedSmooth) % 360);
  // Angular distance from True North (0°) so fixed 12 o'clock heading lubber mark fades out cleanly at North
  const distFromNorth = $derived(Math.min(normalizedSmooth, 360 - normalizedSmooth));
  const lubberOpacity = $derived(Math.max(0, Math.min(0.92, (distFromNorth - 2.5) / 5.5)));

  const cardinalShort = $derived.by(() => {
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'] as const;
    return dirs[Math.floor(((normalizedSmooth + 22.5) % 360) / 45)];
  });

  const COMPASS_NAMES: Record<SupportedLocale, readonly [string, string, string, string, string, string, string, string]> = {
    en: ['North', 'Northeast', 'East', 'Southeast', 'South', 'Southwest', 'West', 'Northwest'],
    id: ['Utara', 'Timur Laut', 'Timur', 'Tenggara', 'Selatan', 'Barat Daya', 'Barat', 'Barat Laut'],
    es: ['Norte', 'Noreste', 'Este', 'Sureste', 'Sur', 'Suroeste', 'Oeste', 'Noroeste'],
    'pt-br': ['Norte', 'Nordeste', 'Leste', 'Sudeste', 'Sul', 'Sudoeste', 'Oeste', 'Noroeste'],
    fr: ['Nord', 'Nord-Est', 'Est', 'Sud-Est', 'Sud', 'Sud-Ouest', 'Ouest', 'Nord-Ouest'],
    de: ['Nord', 'Nordost', 'Ost', 'Südost', 'Süd', 'Südwest', 'West', 'Nordwest'],
    tr: ['Kuzey', 'Kuzeydoğu', 'Doğu', 'Güneydoğu', 'Güney', 'Güneybatı', 'Batı', 'Kuzeybatı'],
    ru: ['Север', 'Сев.-Вост.', 'Восток', 'Юго-Вост.', 'Юг', 'Юго-Зап.', 'Запад', 'Сев.-Зап.'],
    zh: ['北', '东北', '东', '东南', '南', '西南', '西', '西北'],
    ja: ['北', '北東', '東', '南東', '南', '南西', '西', '北西'],
  };

  const cardinalFull = $derived.by(() => {
    const idx = Math.floor(((normalizedSmooth + 22.5) % 360) / 45);
    const names = COMPASS_NAMES[lang] ?? COMPASS_NAMES.en;
    return names[idx];
  });

  // ===== CIRCULAR FOOT COMPASS DIAL GEOMETRY (180 ultra-fine 2° ticks + inner rotated numerals) =====
  const CX = 92;
  const CY = 92;

  function dialPolar(deg: number, r: number): { x: number; y: number } {
    const rad = ((deg - 90) * Math.PI) / 180;
    return { x: CX + Math.cos(rad) * r, y: CY + Math.sin(rad) * r };
  }

  const ringCardinals = $derived.by(() => {
    const names = COMPASS_NAMES[lang] ?? COMPASS_NAMES.en;
    return [
      { deg: 0, text: names[0], north: true },
      { deg: 90, text: names[2], north: false },
      { deg: 180, text: names[4], north: false },
      { deg: 270, text: names[6], north: false },
    ].map((rc) => {
      const p = dialPolar(rc.deg, 57.2);
      return { ...rc, x: p.x, y: p.y };
    });
  });

  // Explicit display mode driven by HudCanvas (separate Foot Dial vs Vehicle Frosted Ice Bar positions)
  const useCircularFootDial = $derived(mode === 'foot');

  const streetText = $derived.by(() => {
    const main = (compass.street || '').trim();
    const cross = (compass.crossing || '').trim();
    if (!main && !cross) return '';
    if (config.showCrossing && cross && main) return `${main} × ${cross}`;
    return main || cross;
  });
  const zoneText = $derived((compass.zone || '').trim());

  const dialTicks = Array.from({ length: 180 }, (_, i) => {
    const deg = i * 2;
    const isNorth = deg === 0;
    const isCardinal = deg % 90 === 0;
    const isThirty = deg % 30 === 0;
    const rOut = isCardinal ? 77.5 : 76.8;
    const rIn = isCardinal ? 67.5 : isThirty ? 69.5 : 71.2;
    const p1 = dialPolar(deg, rIn);
    const p2 = dialPolar(deg, rOut);
    return { deg, x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y, isNorth, isCardinal, isThirty };
  });

  const dialDegreeNums = [30, 60, 120, 150, 210, 240, 300, 330].map((deg) => {
    const p = dialPolar(deg, 58.5);
    return { deg, x: p.x, y: p.y };
  });

  // ===== VEHICLE FROSTED ICE GLASS SURFACE (zero blur, zero shadow) =====
  const FROSTED_ICE_BG =
    'linear-gradient(138deg, rgba(226, 244, 255, 0.24) 0%, rgba(176, 214, 244, 0.12) 52%, rgba(208, 234, 252, 0.20) 100%), rgba(16, 28, 42, 0.56)';
  const FROSTED_ICE_BORDER = '1px solid rgba(226, 244, 255, 0.22)';

  // Sliding tape markers (-65°..+65° around smooth bearing, 5° resolution)
  const TAPE_LABELS: Record<number, string> = {
    0: 'N',
    45: 'NE',
    90: 'E',
    135: 'SE',
    180: 'S',
    225: 'SW',
    270: 'W',
    315: 'NW',
  };

  const tapeTicks = $derived.by(() => {
    const center = ((smoothBearing % 360) + 360) % 360;
    const base = Math.floor(center / 5) * 5;
    const out: {
      deg: number;
      xPct: number;
      label: string;
      cardinal: boolean;
      major: boolean;
      alpha: number;
    }[] = [];

    for (let step = -14; step <= 14; step++) {
      const rawDeg = base + step * 5;
      const diff = rawDeg - center;
      if (Math.abs(diff) > 66) continue;
      const norm = ((rawDeg % 360) + 360) % 360;
      const label = TAPE_LABELS[norm] ?? (norm % 30 === 0 ? String(norm) : '');
      const isCard = norm % 45 === 0;
      const isMajor = norm % 15 === 0;
      const edgeFade = Math.max(0.08, 1 - Math.pow(Math.abs(diff) / 66, 1.9));
      out.push({
        deg: norm,
        xPct: 50 + (diff / 66) * 48,
        label,
        cardinal: isCard,
        major: isMajor,
        alpha: edgeFade,
      });
    }
    return out;
  });
</script>

<!-- Moveable Compass Widget (On-Foot: Precision Circular Dial | In-Vehicle: Frosted Ice Glass Bar — zero blur, zero shadow) -->
<div class="select-none whitespace-nowrap" style="opacity: {opacity};">
  {#if useCircularFootDial}
    <!-- ON-FOOT PRECISION CIRCULAR COMPASS DIAL (Frameless, zero box, zero blur) -->
    <div class="flex flex-col items-center gap-1">
      <div class="relative h-[166px] w-[166px]">
        <svg
          viewBox="0 0 184 184"
          class="h-full w-full overflow-visible"
          style="shape-rendering: geometricPrecision;"
          aria-hidden="true"
        >
          <!-- Fixed 12 o'clock lubber heading sightline (real-world forward index; yields cleanly to North triangle at 0°) -->
          {#if lubberOpacity > 0.01}
            <polygon
              points="92,13.6 88.2,7.2 95.8,7.2"
              fill="#ffffff"
              opacity={lubberOpacity.toFixed(2)}
            />
          {/if}

          <!-- Smoothly rotating 360° real-world compass card (-azimuth: N points to True North, current heading sits at 12 o'clock) -->
          <g transform={`rotate(${(-normalizedSmooth).toFixed(3)} ${CX} ${CY})`}>
            <!-- Rigid True North (0°) apex triangle & bar centered mathematically at x = 92.0 -->
            <polygon points="92,4.2 86.5,12.2 97.5,12.2" fill="#ff4252" />
            <rect x="90.9" y="14.5" width="2.2" height="10.0" rx="0.5" fill="#ff4252" />

            {#each dialTicks as tk}
              {#if !tk.isNorth}
                <line
                  x1={tk.x1}
                  y1={tk.y1}
                  x2={tk.x2}
                  y2={tk.y2}
                  stroke={tk.isCardinal
                    ? 'rgba(255, 255, 255, 0.94)'
                    : tk.isThirty
                      ? 'rgba(255, 255, 255, 0.68)'
                      : 'rgba(255, 255, 255, 0.40)'}
                  stroke-width={tk.isCardinal ? 1.45 : tk.isThirty ? 1.05 : 0.78}
                  stroke-linecap="butt"
                />
              {/if}
            {/each}

            {#each dialDegreeNums as dn}
              <text
                x={dn.x}
                y={dn.y}
                text-anchor="middle"
                dominant-baseline="central"
                fill="rgba(220, 232, 246, 0.46)"
                font-size="8.2"
                font-weight="500"
                transform={`rotate(${dn.deg} ${dn.x.toFixed(2)} ${dn.y.toFixed(2)})`}
              >
                {dn.deg}
              </text>
            {/each}

            {#each ringCardinals as rc}
              <text
                x={rc.x}
                y={rc.y}
                text-anchor="middle"
                dominant-baseline="central"
                fill={rc.north ? '#ff4252' : 'rgba(255, 255, 255, 0.92)'}
                font-size="9.6"
                font-weight="600"
                transform={`rotate(${rc.deg} ${rc.x.toFixed(2)} ${rc.y.toFixed(2)})`}
              >
                {rc.text}
              </text>
            {/each}
          </g>
        </svg>

        <!-- Fixed crisp center degree & localized direction readout -->
        <div class="pointer-events-none absolute inset-0 flex flex-col items-center justify-center">
          {#if config.showDegrees}
            <div class="inline-flex items-start leading-none text-white">
              <span class="font-sans text-[22px] font-light leading-none tracking-tight tabular-nums">
                {displayBearing}
              </span>
              <span class="ml-[1px] mt-[1px] font-sans text-[13px] font-light leading-none text-white/90">°</span>
            </div>
          {/if}
          <span
            class="mt-1 font-sans text-[10.5px] font-medium leading-none tracking-wide"
            style="color: {displayBearing <= 22 || displayBearing >= 338 ? '#ff5a67' : 'rgba(255, 255, 255, 0.90)'};"
          >
            {cardinalFull}
          </span>
        </div>
      </div>

      {#if (config.showStreet && streetText) || (config.showZone && zoneText)}
        <div class="flex flex-col items-center gap-0.5 leading-none">
          {#if config.showStreet && streetText}
            <span class="font-sans text-[10.5px] font-bold tracking-wide text-white/95">
              {streetText}
            </span>
          {/if}
          {#if config.showZone && zoneText}
            <span class="font-sans text-[9px] font-semibold uppercase tracking-[0.14em] text-white/60">
              {zoneText}
            </span>
          {/if}
        </div>
      {/if}
    </div>

  {:else if config.style === 'minimal'}
    <!-- VEHICLE MINIMAL: Frameless floating precision typography (zero box, zero pill) -->
    <div class="inline-flex flex-col items-center gap-0.5 px-2">
      <div class="flex items-center gap-2.5 leading-none">
        {#if config.showZone && zoneText}
          <span class="font-sans text-[10px] font-semibold uppercase tracking-[0.14em] text-white/70">
            {zoneText}
          </span>
          <span class="h-3 w-[1px] bg-white/25"></span>
        {/if}

        <div class="flex items-baseline gap-1.5">
          <span class="font-sans text-[15px] font-black tracking-wider" style="color: {accentColor};">
            {cardinalShort}
          </span>
          {#if config.showDegrees}
            <span class="font-mono text-[11px] font-bold tabular-nums text-white/90">
              {String(displayBearing).padStart(3, '0')}°
            </span>
          {/if}
        </div>

        {#if config.showStreet && streetText}
          <span class="h-3 w-[1px] bg-white/25"></span>
          <span class="font-sans text-[11px] font-bold tracking-wide text-white">
            {streetText}
          </span>
        {/if}
      </div>
    </div>

  {:else if config.style === 'pill'}
    <!-- VEHICLE FROSTED ICE GLASS BAR: Clean semi-transparent Frosted Ice (no solid pill badge, zero blur) -->
    <div
      class="inline-flex items-center gap-2.5 rounded-full px-3.5 py-1.5"
      style="background: {FROSTED_ICE_BG}; border: {FROSTED_ICE_BORDER};"
    >
      <div class="flex items-baseline gap-1.5 leading-none">
        <span class="font-sans text-[13px] font-black tracking-wider" style="color: {accentColor};">
          {cardinalShort}
        </span>
        {#if config.showDegrees}
          <span class="font-mono text-[11px] font-bold tabular-nums text-white/90">
            {String(displayBearing).padStart(3, '0')}°
          </span>
        {/if}
      </div>

      {#if (config.showStreet && streetText) || (config.showZone && zoneText)}
        <span class="h-3.5 w-[1px] bg-white/20"></span>
        <div class="flex items-center gap-2 leading-none">
          {#if config.showStreet && streetText}
            <span class="font-sans text-[11px] font-bold tracking-wide text-white">
              {streetText}
            </span>
          {/if}
          {#if config.showZone && zoneText}
            <span class="font-sans text-[9.5px] font-semibold uppercase tracking-wider text-white/65">
              {zoneText}
            </span>
          {/if}
        </div>
      {/if}
    </div>

  {:else if config.style === 'tactical'}
    <!-- VEHICLE TACTICAL FROSTED ICE: Translucent Frosted Ice telemetry strip (zero blur) -->
    <div
      class="inline-flex items-center gap-3 rounded-[9px] px-3 py-1.5"
      style="background: {FROSTED_ICE_BG}; border: {FROSTED_ICE_BORDER};"
    >
      {#if config.showZone && zoneText}
        <div class="flex items-center gap-1.5">
          <span style="color: {accentColor};">
            <PulseIcon name="pin" size={11} />
          </span>
          <span class="font-mono text-[9.5px] font-bold uppercase tracking-wider text-white/80">
            {zoneText}
          </span>
        </div>
        <span class="h-4 w-[1px] bg-white/20"></span>
      {/if}

      <div class="relative flex flex-col items-center">
        <div class="flex items-center gap-1.5 leading-none">
          <span class="font-mono text-[13px] font-black tracking-wider" style="color: {accentColor};">
            {cardinalShort}
          </span>
          {#if config.showDegrees}
            <span class="font-mono text-[11px] font-bold tabular-nums text-white">
              {String(displayBearing).padStart(3, '0')}°
            </span>
          {/if}
        </div>
        <span class="mt-1 h-[2px] w-7 rounded-full" style="background: {accentColor};"></span>
      </div>

      {#if config.showStreet && streetText}
        <span class="h-4 w-[1px] bg-white/20"></span>
        <span class="font-sans text-[11px] font-bold tracking-wide text-white">
          {streetText}
        </span>
      {/if}
    </div>

  {:else}
    <!-- VEHICLE TAPE FROSTED ICE (DEFAULT): Sliding Frosted Ice Glass ruler tape (zero blur) -->
    <div class="flex flex-col items-center gap-1">
      <div
        class="relative h-[34px] w-[284px] overflow-hidden rounded-[10px]"
        style="background: {FROSTED_ICE_BG}; border: {FROSTED_ICE_BORDER};"
      >
        <!-- Center pointer chevron -->
        <div
          class="pointer-events-none absolute left-1/2 top-0 z-20 h-[5px] w-[7px] -translate-x-1/2"
          style="background: {accentColor}; clip-path: polygon(0 0, 100% 0, 50% 100%);"
        ></div>

        <!-- Sliding degree scale ticks & labels -->
        {#each tapeTicks as tk (tk.deg)}
          <div
            class="pointer-events-none absolute top-0 flex -translate-x-1/2 flex-col items-center"
            style="left: {tk.xPct.toFixed(2)}%; opacity: {tk.alpha.toFixed(2)};"
          >
            <span
              class="block w-[1px]"
              style="
                height: {tk.cardinal ? '7px' : tk.major ? '5px' : '3px'};
                background: {tk.cardinal ? accentColor : 'rgba(255, 255, 255, 0.45)'};
              "
            ></span>
            {#if tk.label}
              <span
                class="mt-0.5 leading-none tabular-nums {tk.cardinal
                  ? 'font-sans text-[11px] font-black tracking-wider'
                  : 'font-mono text-[8.5px] font-semibold'}"
                style="color: {tk.cardinal ? '#ffffff' : 'rgba(220, 236, 252, 0.72)'};"
              >
                {tk.label}
              </span>
            {/if}
          </div>
        {/each}

        {#if config.showDegrees}
          <div
            class="pointer-events-none absolute bottom-0 left-1/2 -translate-x-1/2 px-1.5 py-[1px] font-mono text-[8px] font-bold leading-none tabular-nums"
            style="color: {accentColor};"
          >
            {String(displayBearing).padStart(3, '0')}°
          </div>
        {/if}
      </div>

      {#if (config.showStreet && streetText) || (config.showZone && zoneText)}
        <div class="flex items-center gap-1.5 leading-none">
          {#if config.showStreet && streetText}
            <span class="font-sans text-[10.5px] font-bold tracking-wide text-white/95">
              {streetText}
            </span>
          {/if}
          {#if config.showStreet && streetText && config.showZone && zoneText}
            <span class="text-[9px] text-white/40">·</span>
          {/if}
          {#if config.showZone && zoneText}
            <span class="font-sans text-[9.5px] font-semibold uppercase tracking-[0.12em] text-white/70">
              {zoneText}
            </span>
          {/if}
        </div>
      {/if}
    </div>
  {/if}
</div>
