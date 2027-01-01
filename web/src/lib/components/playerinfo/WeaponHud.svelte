<script lang="ts">
  import PulseIcon from '$lib/components/icons/PulseIcon.svelte';
  import { clamp } from '$lib/defaults';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { hexRgba, type PlayerInfoPalette } from './palette';
  import type { PlayerInfoConfig, WeaponState } from '$lib/types';

  interface Props {
    weapon: WeaponState;
    config: PlayerInfoConfig;
    palette: PlayerInfoPalette;
    preview?: boolean;
  }

  let { weapon, config, palette, preview = false }: Props = $props();

  const isGhostPreview = $derived(!weapon.equipped && preview);
  const name = $derived(weapon.equipped ? (weapon.name || 'Weapon') : 'Carbine Rifle');
  const weaponKey = $derived(weapon.equipped ? (weapon.weaponKey || '') : 'WEAPON_CARBINERIFLE');
  const clip = $derived(weapon.equipped ? weapon.clipAmmo : 24);
  const reserve = $derived(weapon.equipped ? weapon.reserveAmmo : 120);
  const maxClip = $derived(weapon.equipped ? Math.max(weapon.maxClip, clip, 1) : 30);
  const isMelee = $derived(weapon.equipped ? weapon.isMelee : false);
  const infiniteAmmo = $derived(weapon.equipped ? weapon.infiniteAmmo : false);
  const style = $derived(config.weaponStyle || 'modern');

  let imgFailed = $state(false);
  $effect(() => {
    void weaponKey;
    imgFailed = false;
  });

  const imgSrc = $derived(weaponKey ? `./weapon-images/${weaponKey}.webp` : '');
  const hasSilhouette = $derived(Boolean(imgSrc) && !imgFailed);

  const magPct = $derived(isMelee || infiniteAmmo ? 100 : clamp((clip / maxClip) * 100, 0, 100));
  const tacticalLitSegs = $derived(isMelee || infiniteAmmo ? 10 : Math.round((magPct / 100) * 10));
  const ammoColor = $derived(
    isMelee || infiniteAmmo
      ? palette.accent
      : clip === 0
        ? palette.dirty
        : magPct <= 30
          ? palette.job
          : palette.accent
  );
  const clipTextColor = $derived(
    clip === 0 && !isMelee && !infiniteAmmo
      ? palette.dirty
      : magPct <= 30 && !isMelee && !infiniteAmmo
        ? palette.job
        : '#f4f8ff'
  );
  const isLeftAlign = $derived(config.align === 'left');

  // Crisp zero-blur Frost Ice surface fills (legible across both bright daytime sky and dark night)
  const FROST_ICE_BG =
    'linear-gradient(138deg, rgba(224, 243, 255, 0.28) 0%, rgba(176, 214, 244, 0.16) 50%, rgba(206, 232, 252, 0.24) 100%), rgba(18, 32, 48, 0.62)';
  const FROST_ICE_SOFT_BG =
    'linear-gradient(138deg, rgba(226, 244, 255, 0.24) 0%, rgba(170, 210, 242, 0.14) 55%, rgba(204, 232, 252, 0.20) 100%), rgba(18, 32, 48, 0.48)';
  const frostAccentDockBg = $derived(
    `linear-gradient(145deg, ${hexRgba(ammoColor, 0.36)} 0%, ${hexRgba(ammoColor, 0.18)} 100%)`
  );
</script>

{#snippet silhouette(tint: string, heightPx: number, maxWidthPx: number, iconSize: number)}
  {#if hasSilhouette}
    <div
      class="relative inline-flex shrink-0 items-center justify-center"
      style="height: {heightPx}px; max-width: {maxWidthPx}px;"
    >
      <img
        src={imgSrc}
        alt=""
        class="invisible block max-h-full max-w-full object-contain"
        onerror={() => (imgFailed = true)}
      />
      <div
        class="absolute inset-0"
        style="
          background-color: {tint};
          -webkit-mask: url('{imgSrc}') no-repeat center / contain;
          mask: url('{imgSrc}') no-repeat center / contain;
        "
      ></div>
    </div>
  {:else}
    <span class="flex shrink-0 items-center justify-center" style="color: {tint};">
      <PulseIcon name="crosshair" size={iconSize} />
    </span>
  {/if}
{/snippet}

{#if style === 'modern'}
  <!-- 1. MODERN CLEAN: Pure frameless floating silhouette + ammo (ZERO badge/pill background, ZERO blur) -->
  <div
    class="inline-flex w-max items-center gap-3 whitespace-nowrap px-1 py-0.5 transition-opacity"
    style="opacity: {isGhostPreview ? 0.58 : 1};"
  >
    {@render silhouette('#f4f8ff', 26, 114, 19)}

    <div class="flex min-w-[96px] flex-col justify-center gap-1 leading-none">
      <div class="max-w-[148px] truncate text-[12.5px] font-bold tracking-tight text-[#f4f8ff]">
        {name}
      </div>
      <div class="flex items-center justify-between gap-2.5">
        {#if isMelee}
          <span class="text-[10px] font-bold uppercase tracking-wider text-[#d8e8f8]">
            {hudStore.t('playerinfo.melee')}
          </span>
        {:else if infiniteAmmo}
          <span class="font-sans text-[13px] font-bold" style="color: {ammoColor};">∞</span>
        {:else}
          <span class="inline-flex items-baseline gap-1 font-sans tabular-nums">
            <span class="text-[13.5px] font-extrabold" style="color: {clipTextColor};">{clip}</span>
            <span class="text-[11px] font-semibold text-[#d2e4f6]/80">/ {reserve}</span>
          </span>
          <div class="h-[2.5px] w-[44px] overflow-hidden rounded-full bg-white/25">
            <div
              class="h-full rounded-full transition-[width,background-color] duration-150"
              style="width: {magPct}%; background: {ammoColor};"
            ></div>
          </div>
        {/if}
      </div>
    </div>
  </div>

{:else if style === 'capsule'}
  <!-- 2. FROST CAPSULE: Rounded pill with zero-blur Frost Ice fill & tinted silhouette bay -->
  <div
    class="inline-flex h-[46px] w-max items-center gap-2.5 whitespace-nowrap rounded-full pl-1.5 pr-4 transition-opacity"
    style="background: {FROST_ICE_BG}; opacity: {isGhostPreview ? 0.58 : 1};"
  >
    <div
      class="flex h-[34px] shrink-0 items-center justify-center rounded-full px-3"
      style="background: {hexRgba(ammoColor, 0.22)};"
    >
      {@render silhouette(ammoColor, 20, 92, 16)}
    </div>

    <div class="flex flex-col justify-center gap-0.5 leading-none">
      <span class="max-w-[140px] truncate text-[11.5px] font-bold text-[#f4f8ff]">{name}</span>
      {#if isMelee}
        <span class="text-[9.5px] font-semibold uppercase tracking-wider text-[#cfe3f6]">
          {hudStore.t('playerinfo.melee')}
        </span>
      {:else if infiniteAmmo}
        <span class="font-sans text-[11.5px] font-bold" style="color: {ammoColor};">∞</span>
      {:else}
        <span class="inline-flex items-baseline gap-1 font-sans tabular-nums">
          <span class="text-[12.5px] font-bold" style="color: {clipTextColor};">{clip}</span>
          <span class="text-[10px] font-medium text-[#c8ddf2]/80">/ {reserve}</span>
        </span>
      {/if}
    </div>
  </div>

{:else if style === 'tactical'}
  <!-- 3. TACTICAL HUD (Redesigned horizontal asymmetric plate): Silhouette + 10-seg bar | Big Clip/Reserve on Frost Ice (zero blur) -->
  <div
    class="inline-flex w-max items-center gap-3 whitespace-nowrap rounded-[11px] px-3.5 py-2.5 transition-opacity"
    style="background: {FROST_ICE_BG}; opacity: {isGhostPreview ? 0.58 : 1};"
  >
    <div class="flex flex-col gap-1.5 leading-none">
      <div class="flex items-center gap-2.5">
        {@render silhouette('#f4f8ff', 21, 98, 17)}
      </div>

      <div class="flex items-center justify-between gap-3">
        <span class="max-w-[116px] truncate text-[10px] font-bold uppercase tracking-[0.06em] text-[#dcebf9]">
          {name}
        </span>
      </div>

      {#if !isMelee}
        <div class="flex items-center gap-[2.5px]">
          {#each [1, 2, 3, 4, 5, 6, 7, 8, 9, 10] as seg}
            <span
              class="h-[3px] w-[9px] rounded-[1px] transition-colors duration-150"
              style="background: {seg <= tacticalLitSegs ? ammoColor : 'rgba(224, 242, 255, 0.22)'};"
            ></span>
          {/each}
        </div>
      {/if}
    </div>

    <div class="h-[34px] w-[1px] shrink-0 bg-[#dff1ff]/22"></div>

    <div class="flex min-w-[44px] flex-col items-end justify-center leading-none">
      {#if isMelee}
        <span
          class="rounded-[5px] px-1.5 py-1 text-[9.5px] font-extrabold uppercase tracking-wider"
          style="background: {hexRgba(ammoColor, 0.24)}; color: {ammoColor};"
        >
          {hudStore.t('playerinfo.melee')}
        </span>
      {:else if infiniteAmmo}
        <span class="font-sans text-[20px] font-extrabold leading-none" style="color: {ammoColor};">∞</span>
      {:else}
        <span class="font-sans text-[21px] font-extrabold leading-none tabular-nums" style="color: {clipTextColor};">
          {clip}
        </span>
        <span class="mt-0.5 font-sans text-[10px] font-semibold tabular-nums text-[#c8ddf2]/85">
          / {reserve}
        </span>
      {/if}
    </div>
  </div>

{:else if style === 'skew'}
  <!-- 4. CYBER SLANT: Angled parallelogram with semi-transparent Frost Ice silhouette cap (zero blur) -->
  <div
    class="inline-flex h-[44px] w-max -skew-x-[12deg] items-stretch overflow-hidden whitespace-nowrap rounded-[5px] transition-opacity"
    style="background: {FROST_ICE_BG}; opacity: {isGhostPreview ? 0.58 : 1};"
  >
    <div
      class="flex items-center justify-center px-3"
      style="background: {frostAccentDockBg};"
    >
      <div class="skew-x-[12deg]">
        {@render silhouette('#f4f8ff', 21, 90, 15)}
      </div>
    </div>

    <div class="w-[1px] shrink-0 bg-[#dff1ff]/20"></div>

    <div class="flex min-w-[116px] flex-col justify-center gap-1 px-3 py-1.5">
      <div class="skew-x-[12deg] flex items-baseline justify-between gap-3 leading-none">
        <span class="max-w-[132px] truncate text-[11px] font-semibold text-[#f4f8ff]">{name}</span>
        {#if isMelee}
          <span class="rounded bg-white/15 px-1.5 py-[1.5px] text-[9px] font-bold uppercase text-[#dcebf9]">
            {hudStore.t('playerinfo.melee')}
          </span>
        {:else if infiniteAmmo}
          <span class="font-sans text-[12px] font-bold" style="color: {ammoColor};">∞</span>
        {:else}
          <span class="inline-flex items-baseline gap-1 font-sans tabular-nums">
            <span class="text-[12.5px] font-bold" style="color: {clipTextColor};">{clip}</span>
            <span class="text-[10px] font-medium text-[#c8ddf2]/80">/ {reserve}</span>
          </span>
        {/if}
      </div>
      {#if !isMelee}
        <div class="h-[2.5px] w-full overflow-hidden rounded-full bg-white/20">
          <div
            class="h-full rounded-full transition-[width,background-color] duration-150"
            style="width: {magPct}%; background: {ammoColor};"
          ></div>
        </div>
      {/if}
    </div>
  </div>

{:else if style === 'split'}
  <!-- 5. FROST SPLIT: Semi-transparent colored Frost Ice silhouette dock + Frost Ice telemetry body (zero blur) -->
  <div
    class="inline-flex h-[46px] w-max items-stretch overflow-hidden whitespace-nowrap rounded-[10px] transition-opacity"
    style="background: {FROST_ICE_BG}; opacity: {isGhostPreview ? 0.58 : 1};"
  >
    <div
      class="flex items-center justify-center px-3"
      style="background: {frostAccentDockBg};"
    >
      {@render silhouette('#f4f8ff', 21, 92, 16)}
    </div>

    <div class="w-[1px] shrink-0 bg-[#dff1ff]/20"></div>

    <div class="flex min-w-[114px] flex-col justify-center gap-1 px-3 py-1.5 leading-none">
      <div class="flex items-baseline justify-between gap-3">
        <span class="max-w-[132px] truncate text-[11.5px] font-semibold text-[#f4f8ff]">{name}</span>
        {#if isMelee}
          <span class="rounded bg-white/15 px-1.5 py-[1.5px] text-[9px] font-bold uppercase text-[#dcebf9]">
            {hudStore.t('playerinfo.melee')}
          </span>
        {:else if infiniteAmmo}
          <span class="font-sans text-[12px] font-bold" style="color: {ammoColor};">∞</span>
        {:else}
          <span class="inline-flex items-baseline gap-1 font-sans tabular-nums">
            <span class="text-[12.5px] font-bold" style="color: {clipTextColor};">{clip}</span>
            <span class="text-[10px] font-medium text-[#c8ddf2]/80">/ {reserve}</span>
          </span>
        {/if}
      </div>
      {#if !isMelee}
        <div class="h-[2.5px] w-full overflow-hidden rounded-full bg-white/20">
          <div
            class="h-full rounded-full transition-[width,background-color] duration-150"
            style="width: {magPct}%; background: {ammoColor};"
          ></div>
        </div>
      {/if}
    </div>
  </div>

{:else if style === 'minimal'}
  <!-- 6. MINIMAL FROST: Sheer zero-blur Frost Ice pill with silhouette & ammo -->
  <div
    class="inline-flex h-[40px] w-max items-center gap-2.5 whitespace-nowrap rounded-full px-3.5 transition-opacity"
    style="background: {FROST_ICE_SOFT_BG}; opacity: {isGhostPreview ? 0.58 : 1};"
  >
    {@render silhouette(ammoColor, 19, 86, 15)}

    <span class="max-w-[130px] truncate text-[11.5px] font-semibold leading-none text-[#f4f8ff]">
      {name}
    </span>

    <span class="h-3.5 w-[1px] shrink-0 bg-[#dff1ff]/25"></span>

    {#if isMelee}
      <span class="text-[10px] font-bold uppercase tracking-wider text-[#dcebf9]">
        {hudStore.t('playerinfo.melee')}
      </span>
    {:else if infiniteAmmo}
      <span class="font-sans text-[12px] font-bold" style="color: {ammoColor};">∞</span>
    {:else}
      <span class="inline-flex items-baseline gap-1 font-sans leading-none tabular-nums">
        <span class="text-[12.5px] font-bold" style="color: {clipTextColor};">{clip}</span>
        <span class="text-[10.5px] font-medium text-[#c8ddf2]/80">/ {reserve}</span>
      </span>
    {/if}
  </div>

{:else}
  <!-- 7. COMPACT FROST: Slim crosshair pill on zero-blur Frost Ice fill -->
  <div
    class="inline-flex w-max items-center gap-2 whitespace-nowrap rounded-[9px] py-1.5 transition-opacity {isLeftAlign ? 'flex-row pl-1.5 pr-2.5' : 'flex-row-reverse pl-2.5 pr-1.5'}"
    style="background: {FROST_ICE_BG}; opacity: {isGhostPreview ? 0.58 : 1};"
  >
    <span
      class="flex h-6 w-6 shrink-0 items-center justify-center rounded-[6px]"
      style="background: {frostAccentDockBg}; color: #f4f8ff;"
    >
      <PulseIcon name="crosshair" size={12.5} />
    </span>
    <div class="flex min-w-[114px] flex-col gap-1">
      <div class="flex items-baseline justify-between gap-3 leading-none">
        <span class="max-w-[132px] truncate text-[11px] font-semibold text-[#f4f8ff]">{name}</span>
        {#if isMelee}
          <span class="rounded bg-white/15 px-1.5 py-[1.5px] text-[9px] font-bold uppercase text-[#dcebf9]">
            {hudStore.t('playerinfo.melee')}
          </span>
        {:else if infiniteAmmo}
          <span class="font-sans text-[12px] font-bold" style="color: {ammoColor};">∞</span>
        {:else}
          <span class="inline-flex items-baseline gap-1 font-sans tabular-nums">
            <span class="text-[12.5px] font-bold" style="color: {clipTextColor};">{clip}</span>
            <span class="text-[10px] font-medium text-[#c8ddf2]/80">/ {reserve}</span>
          </span>
        {/if}
      </div>
      {#if !isMelee}
        <div class="h-[2.5px] w-full overflow-hidden rounded-full bg-white/20">
          <div
            class="h-full rounded-full transition-[width,background-color] duration-150"
            style="width: {magPct}%; background: {ammoColor};"
          ></div>
        </div>
      {/if}
    </div>
  </div>
{/if}
