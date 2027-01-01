<script lang="ts">
  import PulseIcon, { type PulseIconName } from '../icons/PulseIcon.svelte';
  import StatusShape from './StatusShape.svelte';
  import MicBadge from './MicBadge.svelte';
  import FuelBadge from './FuelBadge.svelte';
  import type { FuelState, HudStyle, IndicatorId, VitalsState, VoiceState } from '$lib/types';

  interface Props {
    id: IndicatorId;
    style?: HudStyle;
    color: string;
    opacity?: number;
    scale?: number;
    vitals: VitalsState;
    voice: VoiceState;
    fuel: FuelState;
    ghost?: boolean;
    showRangePips?: boolean;
  }

  let {
    id,
    style = 'minimal',
    color,
    opacity = 1,
    scale = 1,
    vitals,
    voice,
    fuel,
    ghost = false,
    showRangePips = false,
  }: Props = $props();

  const iconName = $derived.by((): PulseIconName => {
    switch (id) {
      case 'health':
        return 'heart';
      case 'armor':
        return 'shield';
      case 'hunger':
        return 'hunger';
      case 'thirst':
        return 'thirst';
      case 'stress':
        return 'stress';
      case 'stamina':
        return 'oxygen';
      case 'mic':
        return 'mic';
      case 'fuel':
        return 'fuel';
    }
  });

  const numericValue = $derived.by(() => {
    switch (id) {
      case 'health':
        return vitals.health;
      case 'armor':
        return vitals.armor;
      case 'hunger':
        return vitals.hunger;
      case 'thirst':
        return vitals.thirst;
      case 'stress':
        return vitals.stress;
      case 'stamina':
        return vitals.oxygen;
      default:
        return 100;
    }
  });

  // Progressive dynamic color transition: full -> warn (amber) -> critical (red); inverted for stress
  const resolvedColor = $derived.by(() => {
    if (id === 'stress') {
      if (vitals.stress >= 75) return '#ff4d5e';
      if (vitals.stress >= 45) return '#ffb830';
      return color;
    }
    if (id === 'armor') {
      return color;
    }
    if (id === 'stamina') {
      if (vitals.oxygen <= 25) return '#ff4d5e';
      if (vitals.oxygen <= 55) return '#ffb830';
      return color;
    }
    if (numericValue <= 25) return '#ff4d5e';
    if (numericValue <= 50) return '#ffb830';
    return color;
  });

  const isCritical = $derived.by(() => {
    if (ghost) return false;
    if (id === 'stress') return vitals.stress >= 75;
    if (id === 'armor') return false;
    if (id === 'stamina') return vitals.underwater && vitals.oxygen <= 25;
    return numericValue <= 25;
  });

  // Track value increases to trigger a brief pop/glow feedback (eating, drinking, healing, armor)
  let prevValue: number | null = null;
  let gainPop = $state(false);
  let gainTimer: ReturnType<typeof setTimeout> | undefined;

  $effect(() => {
    const cur = numericValue;
    if (prevValue !== null && cur > prevValue + 0.5 && id !== 'stress') {
      gainPop = false;
      clearTimeout(gainTimer);
      queueMicrotask(() => {
        gainPop = true;
        gainTimer = setTimeout(() => {
          gainPop = false;
        }, 560);
      });
    }
    prevValue = cur;
    return () => clearTimeout(gainTimer);
  });

  const minimalAnimClass = $derived.by(() => {
    if (ghost) return '';
    if (gainPop) return 'animate-gain-pop';
    if (id === 'health') return vitals.health <= 25 ? 'animate-heartbeat-fast' : 'animate-heartbeat';
    if (id === 'stress' && vitals.stress >= 75) return 'animate-icon-crit';
    if (id === 'stress' && vitals.stress >= 70) return 'animate-stress-jitter';
    if (isCritical) return 'animate-icon-crit';
    return '';
  });
</script>

{#if id === 'mic'}
  <div style={scale !== 1 ? `zoom: ${scale};` : undefined}>
    <MicBadge {voice} {style} baseColor={color} {opacity} {ghost} showRangePips={showRangePips} />
  </div>
{:else if id === 'fuel'}
  <div style={scale !== 1 ? `zoom: ${scale};` : undefined}>
    <FuelBadge {fuel} {style} baseColor={color} {opacity} {ghost} />
  </div>
{:else if style === 'minimal'}
  <!-- Pure icon-only draining indicator: only the icon beats, zero outer shadow/halo -->
  <div
    class="relative flex h-[32px] w-[32px] items-center justify-center transition-opacity duration-200 {minimalAnimClass}"
    style="opacity: {ghost ? opacity * 0.42 : opacity};{scale !== 1 ? ` zoom: ${scale};` : ''}"
  >
    <PulseIcon
      name={iconName}
      size={30}
      fillLevel={numericValue}
      color={resolvedColor}
      wave={true}
      class="relative z-10"
    />
  </div>
{:else}
  <div style={scale !== 1 ? `zoom: ${scale};` : undefined}>
    <StatusShape
      {style}
      value={numericValue}
      color={resolvedColor}
      {opacity}
      pulse={isCritical}
      {ghost}
    >
      {#snippet icon()}
        <PulseIcon name={iconName} size={18} />
      {/snippet}
    </StatusShape>
  </div>
{/if}
