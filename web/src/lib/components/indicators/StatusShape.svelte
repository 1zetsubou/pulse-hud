<script lang="ts">
  import type { Snippet } from 'svelte';
  import { clamp } from '$lib/defaults';
  import SquircleRing from './SquircleRing.svelte';
  import type { HudStyle } from '$lib/types';

  interface Props {
    style: HudStyle;
    value: number;
    color: string;
    opacity?: number;
    pulse?: boolean;
    activeGlow?: boolean;
    radioRipple?: boolean;
    sublabel?: string;
    sublabelPosition?: 'top' | 'bottom';
    displayText?: string;
    ghost?: boolean;
    icon: Snippet;
  }

  let {
    style = 'squircle',
    value,
    color,
    opacity = 1,
    pulse = false,
    activeGlow = false,
    radioRipple = false,
    sublabel = '',
    sublabelPosition = 'bottom',
    displayText = '',
    ghost = false,
    icon,
  }: Props = $props();

  const pct = $derived(clamp(value, 0, 100));
  const dashOffset = $derived(100 - pct);
  const rounded = $derived(Math.round(pct));
  const litCells = $derived(Math.ceil(pct / 20));
  const litDots = $derived(pct <= 0 ? 0 : Math.min(10, Math.ceil(pct / 10)));
  const radialDots = Array.from({ length: 10 }, (_, idx) => {
    const angle = ((idx * 36) - 90) * (Math.PI / 180);
    return {
      idx,
      cx: Number((22 + Math.cos(angle) * 18.2).toFixed(2)),
      cy: Number((22 + Math.sin(angle) * 18.2).toFixed(2)),
    };
  });
  const effectiveOpacity = $derived(ghost ? opacity * 0.42 : opacity);
  const textLabel = $derived(displayText || sublabel || `${rounded}`);
  const showExternalSublabel = $derived(
    Boolean(sublabel) && style !== 'bars' && style !== 'numbers' && style !== 'arcs'
  );
  const sublabelOutside = $derived(
    style === 'slim' ||
      style === 'iconfill' ||
      style === 'gauges' ||
      style === 'pills' ||
      style === 'cells' ||
      style === 'inspired'
  );
  const sublabelOffsetClass = $derived(
    sublabelPosition === 'top'
      ? sublabelOutside
        ? 'bottom-[calc(100%+4px)]'
        : '-top-[10px]'
      : sublabelOutside
        ? 'top-[calc(100%+4px)]'
        : '-bottom-[7px]'
  );
  const iconAnimClass = $derived.by(() => {
    if (ghost) return '';
    if (pulse) return 'animate-icon-crit';
    if (activeGlow) return radioRipple ? 'animate-icon-talk-radio' : 'animate-icon-talk';
    return '';
  });
</script>

{#snippet innerIcon()}
  <span class="inline-flex items-center justify-center {iconAnimClass}">
    {@render icon()}
  </span>
{/snippet}

{#if style === 'squircle'}
  <SquircleRing
    value={pct}
    {color}
    {opacity}
    {pulse}
    {activeGlow}
    {sublabel}
    {sublabelPosition}
    {ghost}
    icon={innerIcon}
  />
{:else}
  <!-- Container shells stay completely still & sharp with zero outer glow/ripple; only the icon beats -->
  <div
    class="relative inline-flex items-center justify-center select-none transition-opacity duration-200"
    style="opacity: {effectiveOpacity}; color: {color};"
  >
    {#if style === 'rings'}
      <div
        class="relative flex h-[44px] w-[44px] items-center justify-center rounded-full"
        style="
          background: rgba(11, 14, 20, 0.86);
        "
      >
        <svg class="pointer-events-none absolute inset-0 h-full w-full -rotate-90" viewBox="0 0 44 44" fill="none">
          <circle cx="22" cy="22" r="18" stroke="rgba(255,255,255,0.12)" stroke-width="3" />
          <circle
            cx="22"
            cy="22"
            r="18"
            stroke={color}
            stroke-width="3.2"
            stroke-linecap="round"
            pathLength="100"
            stroke-dasharray="100"
            stroke-dashoffset={dashOffset}
            style="transition: stroke-dashoffset 260ms cubic-bezier(0.22, 1, 0.36, 1), stroke 200ms ease;"
          />
        </svg>
        <div class="relative z-10 flex items-center justify-center">{@render innerIcon()}</div>
      </div>

    {:else if style === 'bars'}
      <div
        class="flex h-[28px] w-[142px] items-center gap-2 px-2.5 border transition-colors duration-200"
        style="
          background: rgba(11, 14, 20, 0.88);
          border-color: rgba(255, 255, 255, 0.10);
          border-radius: 7px;
        "
      >
        <div class="flex shrink-0 items-center justify-center scale-[0.88]">{@render innerIcon()}</div>
        <div class="relative h-[5px] flex-1 overflow-hidden rounded-full bg-white/12">
          <div
            class="absolute inset-y-0 left-0 rounded-full transition-all duration-300"
            style="width: {pct}%; background: {color};"
          ></div>
        </div>
        <span class="w-[26px] shrink-0 text-right font-sans text-[10px] font-semibold tabular-nums text-secondary">
          {textLabel}
        </span>
      </div>

    {:else if style === 'minimal'}
      <!-- Pure icon-only draining silhouette (used in style picker preview) -->
      <div class="relative flex h-[32px] w-[32px] items-center justify-center {iconAnimClass}">
        <div class="flex items-center justify-center scale-[1.52] text-white/22">
          {@render icon()}
        </div>
        <div
          class="absolute inset-0 flex items-center justify-center scale-[1.52] transition-all duration-500"
          style="color: {color}; clip-path: inset({100 - pct}% 0 0 0);"
        >
          {@render icon()}
        </div>
      </div>

    {:else if style === 'slim'}
      <div class="flex items-center gap-[6px]">
        <div class="flex items-center justify-center scale-[1.06]">{@render innerIcon()}</div>
        <div class="relative h-[26px] w-[3px] overflow-hidden rounded-full bg-white/18">
          <div
            class="absolute inset-x-0 bottom-0 rounded-full transition-all duration-300"
            style="height: {pct}%; background: {color};"
          ></div>
        </div>
      </div>

    {:else if style === 'gauges'}
      <div class="flex flex-col items-center gap-[7px]">
        <div class="relative h-[54px] w-[4px] overflow-hidden rounded-full bg-white/18">
          <div
            class="absolute inset-x-0 bottom-0 rounded-full transition-all duration-300"
            style="height: {pct}%; background: {color};"
          ></div>
        </div>
        <div class="flex items-center justify-center scale-[0.95]">{@render innerIcon()}</div>
      </div>

    {:else if style === 'hex'}
      <div
        class="relative flex h-[48px] w-[44px] items-center justify-center transition-colors duration-200"
        style="
          clip-path: polygon(50% 0%, 100% 25%, 100% 75%, 50% 100%, 0% 75%, 0% 25%);
          background: {color}bb;
        "
      >
        <div
          class="absolute inset-[2px] overflow-hidden"
          style="
            clip-path: polygon(50% 0%, 100% 25%, 100% 75%, 50% 100%, 0% 75%, 0% 25%);
            background: rgba(13, 16, 22, 0.88);
          "
        >
          <div
            class="absolute inset-x-0 bottom-0 transition-all duration-300"
            style="height: {pct}%; background: {color}; opacity: 0.34;"
          ></div>
        </div>
        <div class="relative z-10 flex items-center justify-center">{@render innerIcon()}</div>
      </div>

    {:else if style === 'pills'}
      <div class="flex flex-col items-center gap-[6px]">
        <div
          class="relative h-[50px] w-[18px] overflow-hidden rounded-full border transition-colors duration-200"
          style="
            background: rgba(13, 16, 22, 0.80);
            border-color: rgba(255, 255, 255, 0.12);
          "
        >
          <div
            class="absolute inset-x-[3px] bottom-[3px] rounded-full transition-all duration-300"
            style="height: calc({pct}% - 6px); max-height: calc(100% - 6px); min-height: {pct > 0 ? '3px' : '0'}; background: {color};"
          ></div>
        </div>
        <div class="flex items-center justify-center scale-[0.92]">
          {@render innerIcon()}
        </div>
      </div>

    {:else if style === 'iconfill'}
      <div class="relative flex h-[32px] w-[32px] items-center justify-center {iconAnimClass}">
        <div class="flex items-center justify-center scale-[1.32] text-white/22">
          {@render icon()}
        </div>
        <div
          class="absolute inset-0 flex items-center justify-center scale-[1.32] transition-all duration-300"
          style="color: {color}; clip-path: inset({100 - pct}% 0 0 0);"
        >
          {@render icon()}
        </div>
      </div>

    {:else if style === 'numbers'}
      <div
        class="flex h-[30px] items-center gap-1.5 rounded-lg border px-2.5 transition-colors duration-200"
        style="
          background: rgba(11, 14, 20, 0.88);
          border-color: rgba(255, 255, 255, 0.10);
        "
      >
        <div class="flex items-center justify-center scale-[0.92]">{@render innerIcon()}</div>
        <span class="min-w-[22px] font-sans text-[13px] font-bold tabular-nums text-ink">
          {textLabel}
        </span>
      </div>

    {:else if style === 'cells'}
      <div class="flex flex-col items-center gap-[5px]">
        <div class="flex items-center justify-center scale-[0.96]">
          {@render innerIcon()}
        </div>
        <div
          class="flex flex-col-reverse gap-[3px] rounded-[5px] border p-[3px] transition-colors duration-200"
          style="
            background: rgba(13, 16, 22, 0.80);
            border-color: rgba(255, 255, 255, 0.10);
          "
        >
          {#each [0, 1, 2, 3, 4] as seg}
            <span
              class="block h-[5px] w-[18px] rounded-[2px] transition-colors duration-200"
              style="background: {seg < litCells ? color : 'rgba(255,255,255,0.10)'};"
            ></span>
          {/each}
        </div>
      </div>

    {:else if style === 'arcs'}
      <div class="relative flex h-[40px] w-[46px] flex-col items-center">
        <svg class="h-[26px] w-[46px] overflow-visible" viewBox="0 0 46 26" fill="none">
          <path
            d="M5 23 A18 18 0 0 1 41 23"
            stroke="rgba(255,255,255,0.14)"
            stroke-width="3.8"
            stroke-linecap="round"
          />
          <path
            d="M5 23 A18 18 0 0 1 41 23"
            stroke={color}
            stroke-width="3.8"
            stroke-linecap="round"
            pathLength="100"
            stroke-dasharray="100"
            stroke-dashoffset={dashOffset}
            style="transition: stroke-dashoffset 260ms cubic-bezier(0.22, 1, 0.36, 1), stroke 200ms ease;"
          />
        </svg>
        <div class="pointer-events-none absolute top-[11px] flex items-center justify-center scale-[0.84]">
          {@render innerIcon()}
        </div>
        <span class="mt-[1px] font-sans text-[9.5px] font-bold leading-none tabular-nums text-ink">
          {textLabel}
        </span>
      </div>

    {:else if style === 'tiles'}
      <div
        class="relative flex h-[42px] w-[42px] items-center justify-center overflow-hidden rounded-[10px] border transition-colors duration-200"
        style="
          background: rgba(13, 16, 22, 0.82);
          border-color: rgba(255, 255, 255, 0.10);
        "
      >
        <div
          class="absolute inset-x-0 bottom-0 transition-all duration-300"
          style="
            height: {pct}%;
            background: linear-gradient(0deg, {color}8c, {color}2e);
          "
        ></div>
        <div class="relative z-10 flex items-center justify-center text-white">
          {@render innerIcon()}
        </div>
      </div>

    {:else if style === 'dots'}
      <!-- True radial dots: 10 discrete dots (10% each) orbiting the icon with no solid ring -->
      <div class="relative flex h-[44px] w-[44px] items-center justify-center">
        <svg class="pointer-events-none absolute inset-0 h-full w-full" viewBox="0 0 44 44" fill="none" aria-hidden="true">
          {#each radialDots as dot}
            <circle
              cx={dot.cx}
              cy={dot.cy}
              r={dot.idx < litDots ? 2.65 : 2.1}
              fill={dot.idx < litDots ? color : 'rgba(255, 255, 255, 0.20)'}
              style="transition: fill 200ms ease, r 200ms ease;"
            />
          {/each}
        </svg>
        <div class="relative z-10 flex items-center justify-center scale-[0.92]">{@render innerIcon()}</div>
      </div>

    {:else if style === 'inspired'}
      <!-- Full-disc conic-gradient minor status circle (normal size 33px) -->
      <div
        class="relative flex h-[34px] w-[34px] items-center justify-center rounded-full"
        style="
          background: conic-gradient({color} {pct}%, rgba(13, 20, 27, 0.62) 0);
          color: #f7f8fa;
        "
      >
        {@render innerIcon()}
      </div>
    {/if}

    {#if showExternalSublabel}
      <span
        class="pointer-events-none absolute {sublabelOffsetClass} z-20 rounded px-1 font-sans text-[9px] font-semibold leading-[12px] tracking-tight tabular-nums text-ink whitespace-nowrap"
        style="background: rgba(13, 16, 22, 0.94); border: 1px solid rgba(255, 255, 255, 0.14);"
      >
        {sublabel}
      </span>
    {/if}
  </div>
{/if}
