<script lang="ts">
  import { onMount } from 'svelte';
  import { clamp } from '$lib/defaults';

  interface Props {
    cx: number;
    cy: number;
    r: number;
    startDeg: number;
    endDeg: number;
    nitro?: number;
    active?: boolean;
    boosting?: boolean;
    glow?: boolean;
    showLabel?: boolean;
    lightSurface?: boolean;
    strokeWidth?: number;
    labelDeg?: number;
    labelOffset?: number;
    labelAnchor?: 'start' | 'middle' | 'end';
    labelFontSize?: number;
    sweep?: 0 | 1;
  }

  let {
    cx,
    cy,
    r,
    startDeg,
    endDeg,
    nitro = 0,
    active = false,
    boosting = false,
    glow = true,
    showLabel = false,
    lightSurface = false,
    strokeWidth = 3.1,
    labelDeg,
    labelOffset = 9,
    labelAnchor = 'end',
    labelFontSize = 8.4,
    sweep = 1,
  }: Props = $props();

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
    targetNitro = clamp(nitro ?? 0, 0, 100);
    if (!active) {
      smoothNitro = targetNitro;
      return;
    }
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

  function polar(rad: number, deg: number): [number, number] {
    const a = (deg * Math.PI) / 180;
    return [cx + rad * Math.cos(a), cy + rad * Math.sin(a)];
  }

  function arcPath(rad: number, a0: number, a1: number): string {
    const [x0, y0] = polar(rad, a0);
    const [x1, y1] = polar(rad, a1);
    const large = Math.abs(a1 - a0) > 180 ? 1 : 0;
    return `M ${x0.toFixed(2)} ${y0.toFixed(2)} A ${rad} ${rad} 0 ${large} ${sweep} ${x1.toFixed(2)} ${y1.toFixed(2)}`;
  }

  const pct = $derived(Math.round(clamp(smoothNitro, 0, 100)));
  const frac = $derived(pct <= 0 ? 0 : clamp(smoothNitro / 100, 0, 1));
  const isBoost = $derived(active && boosting && pct > 0);
  const isLow = $derived(pct > 0 && pct <= 20);

  const trackD = $derived(arcPath(r, startDeg, endDeg));
  const activeD = $derived.by(() => {
    if (frac <= 0.004) return '';
    const curr = startDeg + (endDeg - startDeg) * frac;
    if (Math.abs(curr - startDeg) < 0.6) return '';
    return arcPath(r, startDeg, curr);
  });

  const activeColor = $derived(isBoost ? '#c084fc' : isLow ? '#ef4444' : '#38bdf8');
  const trackStroke = $derived(lightSurface ? 'rgba(15, 23, 42, 0.16)' : 'rgba(255, 255, 255, 0.10)');
  const labelPos = $derived(polar(r + labelOffset, labelDeg ?? (startDeg + endDeg) * 0.5));
  const labelFill = $derived(isBoost ? '#c084fc' : isLow ? '#ef4444' : lightSurface ? '#0f172a' : '#eef4fb');
  const labelHalo = $derived(lightSurface ? 'rgba(248, 250, 252, 0.88)' : 'rgba(6, 9, 16, 0.90)');
</script>

{#if active}
  <g>
    <!-- Sleek rim-hugging empty track (matches Shift Trail aesthetic) -->
    <path d={trackD} fill="none" stroke={trackStroke} stroke-width={strokeWidth} stroke-linecap="round" />

    {#if activeD}
      {#if glow}
        <path
          d={activeD}
          fill="none"
          stroke={activeColor}
          stroke-width={strokeWidth * 2.25}
          stroke-opacity={isBoost ? 0.42 : 0.26}
          stroke-linecap="round"
          class={isBoost ? 'animate-pulse-warn' : ''}
        />
      {/if}
      <path
        d={activeD}
        fill="none"
        stroke={activeColor}
        stroke-width={strokeWidth}
        stroke-linecap="round"
        class={isBoost ? 'animate-pulse-warn' : ''}
      />
    {/if}

    {#if showLabel}
      <text
        x={labelPos[0].toFixed(1)}
        y={labelPos[1].toFixed(1)}
        fill={labelFill}
        stroke={labelHalo}
        stroke-width="2.6"
        stroke-linejoin="round"
        paint-order="stroke"
        font-size={labelFontSize}
        font-weight="800"
        text-anchor={labelAnchor}
        dominant-baseline="central"
        class="tabular-nums {isBoost ? 'animate-pulse-warn' : ''}"
      >
        {isBoost ? 'BST' : 'NOS'} {pct}%
      </text>
    {/if}
  </g>
{/if}
