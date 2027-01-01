<script lang="ts">
  import PulseIcon from '../icons/PulseIcon.svelte';
  import { clamp } from '$lib/defaults';

  interface Props {
    value: number;
    color?: string;
    opacity?: number;
    ghost?: boolean;
  }

  let {
    value,
    color = '#f7f8fa',
    opacity = 1,
    ghost = false,
  }: Props = $props();

  const pct = $derived(clamp(value, 0, 100));
  const isLow = $derived(!ghost && pct < 20);
  const resolvedColor = $derived(
    pct < 20 ? '#ff4d5e' : pct <= 45 ? '#ffb830' : color
  );
</script>

<!-- Ultra-slim tapered sprint stamina bar (flat, zero shadows, progressive color shift) -->
<div
  class="relative h-[24px] w-[228px] select-none transition-opacity duration-200"
  style="opacity: {ghost ? opacity * 0.48 : opacity};"
  aria-label="Stamina"
>
  <!-- Tapered fading wing lines (no end dots) -->
  <div
    class="absolute left-0 top-[6px] h-[1px] w-[calc(50%-16px)]"
    style="background: linear-gradient(90deg, rgba(255, 255, 255, 0) 0%, rgba(255, 255, 255, 0.42) 100%);"
  ></div>
  <div
    class="absolute right-0 top-[6px] h-[1px] w-[calc(50%-16px)]"
    style="background: linear-gradient(270deg, rgba(255, 255, 255, 0) 0%, rgba(255, 255, 255, 0.42) 100%);"
  ></div>

  <!-- Center runner icon (beats softly only when critical < 20%) -->
  <div
    class="absolute left-1/2 top-[6px] flex -translate-x-1/2 -translate-y-1/2 items-center justify-center transition-colors duration-200"
    style="color: {resolvedColor};"
  >
    <div class={isLow ? 'animate-icon-crit' : ''}>
      <PulseIcon name="runner" size={14} />
    </div>
  </div>

  <!-- Translucent ultra-slim track readable on both dark night and bright daylight backdrops (zero blur for FiveM CEF) -->
  <div
    class="absolute inset-x-0 top-[16px] h-[4px] overflow-hidden rounded-full"
    style="background: rgba(13, 16, 22, 0.72);"
  >
    <div class="absolute inset-0 bg-white/[0.18]"></div>

    <!-- Center-anchored fill shrinking symmetrically toward the middle -->
    <div
      class="absolute inset-y-0 left-1/2 -translate-x-1/2 rounded-full"
      style="
        width: {pct}%;
        max-width: 100%;
        background: {resolvedColor};
        transition: width 180ms linear, background-color 260ms ease;
      "
    ></div>
  </div>
</div>
