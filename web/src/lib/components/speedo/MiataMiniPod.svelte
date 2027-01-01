<script lang="ts" module>
  let miniPodUid = 0;

  function hexValid(c?: string): string {
    return typeof c === 'string' && /^#[0-9a-fA-F]{6}$/.test(c.trim()) ? c.trim() : '';
  }

  function isLightHex(hex: string): boolean {
    const h = hex.replace('#', '');
    if (h.length !== 6) return false;
    const r = Number.parseInt(h.slice(0, 2), 16);
    const g = Number.parseInt(h.slice(2, 4), 16);
    const b = Number.parseInt(h.slice(4, 6), 16);
    return (0.299 * r + 0.587 * g + 0.114 * b) / 255 > 0.62;
  }
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import { DASH_TONE_HEX } from '$lib/components/icons/dashIcons';
  import { DEFAULT_SETTINGS, SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import type { SpeedoConfig, VehicleState } from '$lib/types';

  interface Props {
    kind: 'fuel' | 'temp';
    vehicle: VehicleState;
    speedo?: SpeedoConfig;
  }

  let { kind, vehicle, speedo = DEFAULT_SETTINGS.speedo }: Props = $props();

  const uid = `mpod-${++miniPodUid}`;
  const CX = 44;
  const CY = 44;
  const MINI_START = 210;
  const MINI_SWEEP = 120;

  let smoothVal = $state(70);
  let targetVal = 70;
  let initialized = false;
  let raf = 0;
  let lastT = 0;

  function ensureLoop() {
    if (raf) return;
    lastT = performance.now();
    const step = (now: number) => {
      const dt = Math.min(0.064, Math.max(0.001, (now - lastT) / 1000));
      lastT = now;
      smoothVal += (targetVal - smoothVal) * (1 - Math.exp(-dt * 8));
      if (Math.abs(targetVal - smoothVal) < 0.05) {
        smoothVal = targetVal;
        raf = 0;
        return;
      }
      raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
  }

  $effect(() => {
    targetVal = kind === 'fuel' ? clamp(vehicle.fuel, 0, 100) : clamp(vehicle.coolantTemp, 40, 130);
    if (!initialized) {
      initialized = true;
      smoothVal = targetVal;
      return;
    }
    ensureLoop();
  });

  onMount(() => {
    return () => {
      if (raf) {
        cancelAnimationFrame(raf);
        raf = 0;
      }
    };
  });

  function polar(r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [CX + r * Math.cos(rad), CY + r * Math.sin(rad)];
  }

  const ticks = $derived.by(() => {
    const steps = kind === 'fuel' ? 8 : 6;
    const redStart = kind === 'fuel' ? 0 : 5;
    const redEnd = kind === 'fuel' ? 1 : 6;
    return Array.from({ length: steps + 1 }, (_, i) => {
      const deg = MINI_START + (i / steps) * MINI_SWEEP;
      const isMajor = i % 2 === 0;
      const [x1, y1] = polar(isMajor ? 24.5 : 27.2, deg);
      const [x2, y2] = polar(32.0, deg);
      const isRed = i >= redStart && i <= redEnd;
      return { x1, y1, x2, y2, isMajor, isRed };
    });
  });

  const labels = $derived.by(() => {
    const raw =
      kind === 'fuel'
        ? [
            { label: 'R', deg: 212, red: true },
            { label: '2/4', deg: 270, red: false },
            { label: '4/4', deg: 328, red: false },
          ]
        : [
            { label: '120', deg: 212, red: false },
            { label: '190', deg: 270, red: false },
            { label: '260', deg: 328, red: true },
          ];
    return raw.map((item) => {
      const [x, y] = polar(19.0, item.deg);
      return { label: item.label, x, y, red: item.red };
    });
  });

  const frac = $derived(
    kind === 'fuel' ? clamp(smoothVal / 100, 0, 1) : clamp((smoothVal - 45) / 85, 0, 1)
  );
  const needleDeg = $derived(MINI_START + frac * MINI_SWEEP);

  const customNeedle = $derived(hexValid(speedo.colors?.needle));
  const customFace = $derived(hexValid(speedo.colors?.face));
  const customNumbers = $derived(hexValid(speedo.colors?.numbers));

  const finishStyle = $derived.by(() => {
    switch (speedo.finish) {
      case 'dark':
      case 'carbon':
        return { bezel: `url(#${uid}-chrome-dark)`, dial: '#07090d', light: false };
      case 'glass':
        return { bezel: `url(#${uid}-chrome)`, dial: 'rgba(7, 10, 16, 0.84)', light: false };
      case 'light':
        return { bezel: `url(#${uid}-chrome)`, dial: '#eef2f7', light: true };
      case 'frosted':
        return { bezel: `url(#${uid}-chrome)`, dial: '#e6ecf4', light: true };
      case 'wood':
        return { bezel: `url(#${uid}-chrome)`, dial: '#0c0a08', light: false };
      default:
        return { bezel: `url(#${uid}-chrome)`, dial: '#080a0e', light: false };
    }
  });

  const dialFill = $derived(customFace || finishStyle.dial);
  const dialIsLight = $derived(customFace ? isLightHex(customFace) : finishStyle.light);
  const numeralColor = $derived(customNumbers || (dialIsLight ? '#121720' : '#eef3f9'));
  const subNumColor = $derived(dialIsLight ? '#4b5563' : '#94a3b8');
  const tickColor = $derived(dialIsLight ? '#1f2937' : '#e4eaf2');
  const needleColor = $derived(customNeedle || (dialIsLight ? '#1f2937' : '#f2f5f9'));

  const numFontFamily = $derived(
    speedo.numFont === 'default'
      ? "'Pulse BarlowCondensed', 'Inter', system-ui, sans-serif"
      : (SPEEDO_FONT_CSS[speedo.numFont ?? 'default'] ?? SPEEDO_FONT_CSS.default)
  );

  const fuelCrit = $derived(kind === 'fuel' && smoothVal <= 19);
  const fuelWarn = $derived(kind === 'fuel' && smoothVal > 19 && smoothVal <= 40);
  const tempHot = $derived(kind === 'temp' && smoothVal >= 108);
  const tempWarn = $derived(kind === 'temp' && smoothVal >= 102 && smoothVal < 108);

  const captionColor = $derived(
    fuelCrit || tempHot
      ? DASH_TONE_HEX.red
      : fuelWarn || tempWarn
        ? '#facc15'
        : subNumColor
  );
</script>

<div class="inline-flex items-center justify-center select-none">
  <svg
    viewBox="0 0 88 88"
    class="block h-[72px] w-[72px] overflow-visible"
    aria-label={kind === 'fuel' ? '5-Pod Fuel Gauge' : '5-Pod Temp Gauge'}
  >
    <defs>
      <linearGradient id={`${uid}-chrome`} x1="15%" y1="6%" x2="85%" y2="94%">
        <stop offset="0%" stop-color="#f7f9fc" />
        <stop offset="22%" stop-color="#adb5c0" />
        <stop offset="48%" stop-color="#eef3f8" />
        <stop offset="74%" stop-color="#6b737f" />
        <stop offset="100%" stop-color="#d5dce5" />
      </linearGradient>

      <linearGradient id={`${uid}-chrome-dark`} x1="15%" y1="6%" x2="85%" y2="94%">
        <stop offset="0%" stop-color="#5a6370" />
        <stop offset="45%" stop-color="#252a33" />
        <stop offset="100%" stop-color="#48505d" />
      </linearGradient>

      <linearGradient id={`${uid}-chrome-inner`} x1="85%" y1="90%" x2="15%" y2="10%">
        <stop offset="0%" stop-color="#dbe2eb" />
        <stop offset="50%" stop-color="#5c6470" />
        <stop offset="100%" stop-color="#a2abb7" />
      </linearGradient>

      <radialGradient id={`${uid}-hub`} cx="38%" cy="32%" r="65%">
        <stop offset="0%" stop-color="#48505b" />
        <stop offset="58%" stop-color="#22262e" />
        <stop offset="100%" stop-color="#0f1217" />
      </radialGradient>
    </defs>

    <!-- Crisp dark hairline outer ring + deep-dish chrome bezel -->
    <circle cx={CX} cy={CY} r="42.5" fill="#07090d" />
    <circle cx={CX} cy={CY} r="41.2" fill={finishStyle.bezel} />
    <circle cx={CX} cy={CY} r="37.2" fill={`url(#${uid}-chrome-inner)`} />
    <circle cx={CX} cy={CY} r="34.8" fill={dialFill} />

    {#if speedo.ticks !== 'none'}
      {#each ticks as t}
        {#if speedo.ticks === 'all' || t.isMajor}
          <line
            x1={t.x1}
            y1={t.y1}
            x2={t.x2}
            y2={t.y2}
            stroke={t.isRed ? (fuelCrit || tempHot ? '#ff2d20' : '#ef4444') : tickColor}
            stroke-width={t.isMajor ? '1.7' : '1.0'}
            stroke-linecap="round"
          />
        {/if}
      {/each}
    {/if}

    {#each labels as lbl}
      <text
        x={lbl.x}
        y={lbl.y}
        fill={lbl.red && (fuelCrit || tempHot) ? '#ff3b30' : lbl.red && fuelWarn ? '#facc15' : numeralColor}
        font-size={kind === 'fuel' ? '7.4' : '6.8'}
        font-weight="700"
        text-anchor="middle"
        dominant-baseline="central"
        style="font-family: {numFontFamily};"
      >
        {lbl.label}
      </text>
    {/each}

    <text
      x={CX}
      y={CY + 23.5}
      fill={captionColor}
      font-size="7.6"
      font-weight="700"
      text-anchor="middle"
      letter-spacing="0.08em"
    >
      {kind === 'fuel' ? 'FUEL' : 'TEMP'}
    </text>

    <!-- Pure Mechanical Dual-Facet Pointer Needle with Billet Hub & Rotating Center Pivot Bolt -->
    <g transform={`rotate(${needleDeg} ${CX} ${CY})`}>
      <polygon
        points={`${CX - 8},${CY} ${CX - 5.8},${CY - 1.7} ${CX + 27.5},${CY - 0.65} ${CX + 28.8},${CY} ${CX + 27.5},${CY + 0.65} ${CX - 5.8},${CY + 1.7}`}
        fill={needleColor}
      />
      <polygon
        points={`${CX - 8},${CY} ${CX + 28.8},${CY} ${CX + 27.5},${CY + 0.65} ${CX - 5.8},${CY + 1.7}`}
        fill="#07090d"
        opacity="0.22"
      />
      <line x1={CX - 5.5} y1={CY} x2={CX + 27} y2={CY} stroke="#ffffff" stroke-width="0.45" opacity="0.4" />
      <circle cx={CX} cy={CY} r="9.6" fill="#07090d" />
      <circle cx={CX} cy={CY} r="9.0" fill={`url(#${uid}-chrome)`} />
      <circle cx={CX} cy={CY} r="7.7" fill={`url(#${uid}-hub)`} />
      <circle cx={CX} cy={CY} r="3.8" fill={`url(#${uid}-chrome)`} stroke="#0b0e13" stroke-width="0.55" />
      <polygon
        points={`${CX + 1.65},${CY} ${CX + 0.82},${CY + 1.43} ${CX - 0.82},${CY + 1.43} ${CX - 1.65},${CY} ${CX - 0.82},${CY - 1.43} ${CX + 0.82},${CY - 1.43}`}
        fill="#141820"
        stroke="rgba(255,255,255,0.22)"
        stroke-width="0.3"
      />
    </g>
  </svg>
</div>
