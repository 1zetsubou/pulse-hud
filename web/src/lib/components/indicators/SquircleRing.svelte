<script lang="ts">
  import type { Snippet } from 'svelte';
  import { clamp } from '$lib/defaults';

  interface Props {
    value: number;
    color: string;
    opacity?: number;
    pulse?: boolean;
    activeGlow?: boolean;
    sublabel?: string;
    sublabelPosition?: 'top' | 'bottom';
    ghost?: boolean;
    icon: Snippet;
  }

  let {
    value,
    color,
    opacity = 1,
    pulse = false,
    activeGlow = false,
    sublabel = '',
    sublabelPosition = 'bottom',
    ghost = false,
    icon,
  }: Props = $props();

  const pct = $derived(clamp(value, 0, 100));
  const dashOffset = $derived(100 - pct);
</script>

<div
  class="relative flex h-[44px] w-[44px] items-center justify-center rounded-[12px] select-none transition-colors duration-200"
  style="opacity: {ghost ? opacity * 0.42 : opacity}; color: {color};"
>
  <!-- Dark translucent squircle backdrop (zero blur for FiveM CEF FPS) -->
  <div
    class="absolute inset-0 rounded-[12px] border transition-colors duration-200"
    style="
      background: rgba(11, 14, 20, 0.86);
      border-color: rgba(255, 255, 255, 0.10);
    "
  ></div>

  <!-- Progress ring using exact pathLength=100 for uniform stroke-dashoffset -->
  <svg
    class="pointer-events-none absolute inset-0 h-full w-full"
    viewBox="0 0 44 44"
    fill="none"
    aria-hidden="true"
  >
    <rect
      x="3"
      y="3"
      width="38"
      height="38"
      rx="10"
      ry="10"
      stroke="rgba(255, 255, 255, 0.12)"
      stroke-width="2.6"
    />
    <rect
      x="3"
      y="3"
      width="38"
      height="38"
      rx="10"
      ry="10"
      stroke={color}
      stroke-width="2.8"
      stroke-linecap="round"
      pathLength="100"
      stroke-dasharray="100"
      stroke-dashoffset={dashOffset}
      style="transition: stroke-dashoffset 260ms cubic-bezier(0.22, 1, 0.36, 1), stroke 200ms ease;"
    />
  </svg>

  <!-- Only the inner icon beats when critical or talking -->
  <div class="relative z-10 flex items-center justify-center {pulse && !ghost ? 'animate-icon-crit' : activeGlow && !ghost ? 'animate-icon-talk' : ''}">
    {@render icon()}
  </div>

  {#if sublabel}
    <span
      class="pointer-events-none absolute {sublabelPosition === 'top' ? '-top-[10px]' : '-bottom-[7px]'} z-20 rounded px-1 font-sans text-[9px] font-semibold leading-[12px] tracking-tight tabular-nums text-ink whitespace-nowrap"
      style="background: rgba(13, 16, 22, 0.94); border: 1px solid rgba(255, 255, 255, 0.14);"
    >
      {sublabel}
    </span>
  {/if}
</div>
