<script lang="ts">
  import PulseIcon from '../icons/PulseIcon.svelte';
  import StatusShape from './StatusShape.svelte';
  import type { FuelState, HudStyle } from '$lib/types';

  interface Props {
    fuel: FuelState;
    style?: HudStyle;
    baseColor: string;
    opacity?: number;
    ghost?: boolean;
  }

  let { fuel, style = 'minimal', baseColor, opacity = 1, ghost = false }: Props = $props();

  const level = $derived(Math.round(Math.min(100, Math.max(0, fuel.level))));
  const isCritical = $derived(level <= 12);
  const isLow = $derived(level <= 25);

  const activeColor = $derived.by(() => {
    if (isCritical) return '#ff4d5e';
    if (isLow) return '#ffb830';
    if (fuel.isElectric) return '#62f5a0';
    return baseColor;
  });

  // Trigger brief pop/glow when refueling
  let prevLevel: number | null = null;
  let gainPop = $state(false);
  let gainTimer: ReturnType<typeof setTimeout> | undefined;

  $effect(() => {
    const cur = level;
    if (prevLevel !== null && cur > prevLevel + 1) {
      gainPop = false;
      clearTimeout(gainTimer);
      queueMicrotask(() => {
        gainPop = true;
        gainTimer = setTimeout(() => {
          gainPop = false;
        }, 560);
      });
    }
    prevLevel = cur;
    return () => clearTimeout(gainTimer);
  });
</script>

{#if style === 'minimal'}
  <!-- Pure icon-only fuel: liquid wave draining; % appears only when low (<= 25%); only icon beats -->
  <div
    class="relative flex h-[32px] w-[32px] items-center justify-center transition-opacity duration-200 {gainPop
      ? 'animate-gain-pop'
      : isCritical && !ghost
        ? 'animate-icon-crit'
        : ''}"
    style="opacity: {ghost ? opacity * 0.42 : opacity};"
  >
    <PulseIcon
      name={fuel.isElectric ? 'electric' : 'fuel'}
      size={30}
      fillLevel={level}
      color={activeColor}
      wave={true}
      class="relative z-10"
    />
    {#if isLow && !ghost}
      <span
        class="pointer-events-none absolute -bottom-[11px] z-20 font-sans text-[9.5px] font-bold leading-none tabular-nums"
        style="color: {activeColor};"
      >
        {level}%
      </span>
    {/if}
  </div>
{:else}
  <StatusShape
    {style}
    value={level}
    color={activeColor}
    {opacity}
    pulse={isCritical && !ghost}
    sublabel={`${level}%`}
    displayText={`${level}%`}
    {ghost}
  >
    {#snippet icon()}
      <PulseIcon name={fuel.isElectric ? 'electric' : 'fuel'} size={18} />
    {/snippet}
  </StatusShape>
{/if}
