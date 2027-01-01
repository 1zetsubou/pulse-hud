<script lang="ts">
  import { clamp } from '$lib/defaults';
  import type { VitalsState } from '$lib/types';

  interface Props {
    vitals: VitalsState;
    enabled: boolean;
    visible: boolean;
  }

  let { vitals, enabled, visible }: Props = $props();

  const active = $derived(enabled && visible);

  // Low Health <= 25% (or dead/last-stand): pulsing crimson edge
  const healthIntensity = $derived.by(() => {
    if (!active) return 0;
    if (vitals.isDead || vitals.inLastStand) return 0.42;
    const h = clamp(vitals.health, 0, 100);
    if (h > 25) return 0;
    return Number((0.14 + ((25 - h) / 25) * 0.28).toFixed(3));
  });

  // Low Underwater Oxygen <= 30%: pulsing arctic blue edge
  const oxygenIntensity = $derived.by(() => {
    if (!active || !vitals.underwater) return 0;
    const o = clamp(vitals.oxygen, 0, 100);
    if (o > 30) return 0;
    return Number((0.14 + ((30 - o) / 30) * 0.28).toFixed(3));
  });

  // High Stress >= 75%: subtle dark tense vignette
  const stressIntensity = $derived.by(() => {
    if (!active) return 0;
    const s = clamp(vitals.stress, 0, 100);
    if (s < 75) return 0;
    return Number((0.14 + ((s - 75) / 25) * 0.24).toFixed(3));
  });
</script>

<!-- Pure radial-gradient critical screen vignette (zero blur, zero CSS shadow, zero DOM cost when healthy) -->
{#if healthIntensity > 0}
  <div
    class="animate-pulse-warn pointer-events-none fixed inset-0 z-[2]"
    style="background: radial-gradient(ellipse at center, rgba(225, 34, 58, 0) 56%, rgba(225, 34, 58, {healthIntensity}) 100%);"
    aria-hidden="true"
  ></div>
{/if}

{#if oxygenIntensity > 0}
  <div
    class="animate-pulse-warn pointer-events-none fixed inset-0 z-[2]"
    style="background: radial-gradient(ellipse at center, rgba(14, 165, 233, 0) 56%, rgba(14, 165, 233, {oxygenIntensity}) 100%);"
    aria-hidden="true"
  ></div>
{/if}

{#if stressIntensity > 0}
  <div
    class="pointer-events-none fixed inset-0 z-[1] transition-opacity duration-500"
    style="background: radial-gradient(ellipse at center, rgba(12, 10, 22, 0) 52%, rgba(12, 10, 22, {stressIntensity}) 100%);"
    aria-hidden="true"
  ></div>
{/if}
