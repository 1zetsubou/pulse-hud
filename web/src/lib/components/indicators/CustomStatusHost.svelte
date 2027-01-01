<script lang="ts">
  import PulseIcon, { type PulseIconName } from '../icons/PulseIcon.svelte';
  import StatusShape from './StatusShape.svelte';
  import type { CustomStatusItem, HudStyle } from '$lib/types';

  interface Props {
    item: CustomStatusItem;
    style?: HudStyle;
    opacity?: number;
  }

  let { item, style = 'minimal', opacity = 1 }: Props = $props();

  const ICON_ALIASES: Record<string, PulseIconName> = {
    heart: 'heart',
    health: 'heart',
    shield: 'shield',
    armor: 'shield',
    harness: 'shield',
    hunger: 'hunger',
    food: 'hunger',
    thirst: 'thirst',
    water: 'thirst',
    stress: 'stress',
    brain: 'stress',
    stamina: 'stamina',
    bolt: 'stamina',
    energy: 'stamina',
    runner: 'runner',
    oxygen: 'oxygen',
    dive: 'oxygen',
    bleed: 'bleed',
    bleeding: 'bleed',
    blood: 'bleed',
    flame: 'flame',
    fire: 'flame',
    hot: 'flame',
    pill: 'pill',
    drug: 'pill',
    drunk: 'pill',
    med: 'pill',
    buff: 'pill',
    skull: 'skull',
    poison: 'skull',
    toxic: 'skull',
    snowflake: 'snowflake',
    cold: 'snowflake',
    freeze: 'snowflake',
    star: 'star',
    vip: 'star',
    admin: 'star',
    dev: 'star',
    wrench: 'wrench',
    electric: 'electric',
    fuel: 'fuel',
    spark: 'spark',
  };

  const iconName = $derived<PulseIconName>(
    ICON_ALIASES[(item.icon || '').toLowerCase()] ?? 'spark'
  );
  const val = $derived(Math.max(0, Math.min(100, Math.round(item.value ?? 100))));
  const col = $derived(item.color || '#6be6ff');
</script>

{#if style === 'minimal'}
  <div
    class="relative flex h-[32px] w-[32px] items-center justify-center transition-opacity duration-200 {item.pulse ? 'animate-icon-crit' : ''}"
    style="opacity: {opacity};"
    title={item.label}
  >
    <PulseIcon name={iconName} size={30} fillLevel={val} color={col} wave={true} class="relative z-10" />
  </div>
{:else}
  <div title={item.label}>
    <StatusShape {style} value={val} color={col} {opacity} pulse={item.pulse === true}>
      {#snippet icon()}
        <PulseIcon name={iconName} size={18} />
      {/snippet}
    </StatusShape>
  </div>
{/if}
