<script lang="ts">
  import PulseIcon, { type PulseIconName } from '../icons/PulseIcon.svelte';
  import MicBadge from './MicBadge.svelte';
  import { clamp } from '$lib/defaults';
  import { hudStore } from '$lib/stores/hud.svelte';
  import type { HudSettings, StatusIndicatorId, VitalsState, VoiceState } from '$lib/types';

  interface Props {
    cfg: HudSettings;
    vitals: VitalsState;
    voice: VoiceState;
    showMic: boolean;
    micGhost: boolean;
    showRangePips: boolean;
    showStatus: (id: StatusIndicatorId) => boolean;
    isGhost: (id: StatusIndicatorId) => boolean;
  }

  let { cfg, vitals, voice, showMic, micGhost, showRangePips, showStatus, isGhost }: Props = $props();

  const hideVitalsOnMap = $derived(cfg.minimap.vitalsOnMap);

  // In Inspired wing mode, HEALTH & ARMOR wing plates stay permanently visible unless manually hidden or vitalsOnMap is enabled
  const showHealth = $derived(!hideVitalsOnMap && cfg.indicators.health.showMode !== 'hidden');
  const showArmor = $derived(!hideVitalsOnMap && cfg.indicators.armor.showMode !== 'hidden');
  const showHunger = $derived(showStatus('hunger'));
  const showThirst = $derived(showStatus('thirst'));
  const showStress = $derived(showStatus('stress'));
  const showOxygen = $derived(showStatus('stamina'));

  const healthPct = $derived(clamp(vitals.health, 0, 100));
  const armorPct = $derived(clamp(vitals.armor, 0, 100));
  const hungerPct = $derived(clamp(vitals.hunger, 0, 100));
  const thirstPct = $derived(clamp(vitals.thirst, 0, 100));
  const stressPct = $derived(clamp(vitals.stress, 0, 100));
  const oxygenPct = $derived(clamp(vitals.oxygen, 0, 100));

  const healthCrit = $derived(healthPct <= 25);
  const hungerCrit = $derived(hungerPct <= 25);
  const thirstCrit = $derived(thirstPct <= 25);
  const stressCrit = $derived(stressPct >= 75);
  const oxygenCrit = $derived(vitals.underwater && oxygenPct <= 25);

  const healthColor = $derived(
    healthPct <= 25 ? '#ff4d5e' : healthPct <= 50 ? '#ffb830' : cfg.indicators.health.color
  );
  const armorColor = $derived(cfg.indicators.armor.color);
  const hungerColor = $derived(
    hungerPct <= 25 ? '#ff4d5e' : hungerPct <= 50 ? '#ffb830' : cfg.indicators.hunger.color
  );
  const thirstColor = $derived(
    thirstPct <= 25 ? '#ff4d5e' : thirstPct <= 50 ? '#ffb830' : cfg.indicators.thirst.color
  );
  const stressColor = $derived(
    stressPct >= 75 ? '#ff4d5e' : stressPct >= 45 ? '#ffb830' : cfg.indicators.stress.color
  );
  const oxygenColor = $derived(
    oxygenPct <= 25 ? '#ff4d5e' : oxygenPct <= 55 ? '#ffb830' : cfg.indicators.stamina.color
  );

  // Voice ring geometry (39px outer, 3.1px border)
  const micMuted = $derived(!voice.connected || voice.muted);
  const micRadio = $derived(voice.radioActive);
  const micCall = $derived(voice.inCall === true);
  const micCallRinging = $derived(micCall && voice.callState === 'ringing');
  const micTalking = $derived(!micMuted && (voice.talking || micRadio));
  const micIdleColor = $derived(
    cfg.indicators.mic.color.toLowerCase() === '#6be6ff' ? '#fdfdfd' : cfg.indicators.mic.color
  );
  const micColor = $derived(
    micMuted
      ? '#ff4d5e'
      : micRadio
        ? '#ffb830'
        : micCall
          ? micTalking
            ? '#62f5a0'
            : '#38bdf8'
          : micTalking
            ? '#fa7474'
            : micIdleColor
  );
  const micIcon = $derived<PulseIconName>(
    micMuted ? 'mic-off' : micRadio ? 'radio' : micCall ? 'phone' : 'mic'
  );
  const micPipCount = $derived(Math.min(3, Math.max(1, voice.modeIndex || 2)));
  const micBadge = $derived(
    voice.radioChannel > 0 && micRadio
      ? `CH${voice.radioChannel}`
      : micCall && !micMuted
        ? micCallRinging
          ? 'RING'
          : 'CALL'
        : ''
  );
  const micAnimClass = $derived(
    micGhost
      ? ''
      : micTalking
        ? micRadio
          ? 'animate-icon-talk-radio'
          : 'animate-icon-talk'
        : !voice.connected
          ? 'animate-icon-crit'
          : micCallRinging && !micMuted
            ? 'animate-pulse-warn'
            : ''
  );

  function isLightColor(hex: string): boolean {
    const clean = hex.trim().replace('#', '');
    if (!/^[0-9a-fA-F]{6}$/.test(clean)) return true;
    const r = parseInt(clean.slice(0, 2), 16);
    const g = parseInt(clean.slice(2, 4), 16);
    const b = parseInt(clean.slice(4, 6), 16);
    return (r * 299 + g * 587 + b * 114) / 1000 >= 145;
  }

  const healthOnFill = $derived(isLightColor(healthColor) ? '#0d1016' : '#f7f8fa');
  const armorOnFill = $derived(isLightColor(armorColor) ? '#0d1016' : '#f7f8fa');

  const micCustomStyle = $derived(
    cfg.indicators.mic.style && cfg.indicators.mic.style !== 'inspired'
      ? cfg.indicators.mic.style
      : null
  );

  const hasLeftWing = $derived(showHealth || showHunger);
  const hasRightWing = $derived(showArmor || showThirst);
  const hasWings = $derived(hasLeftWing || hasRightWing);
  const hasMinor = $derived(showStress || showOxygen);

  function alphaOf(id: StatusIndicatorId): number {
    const base = cfg.indicators[id].opacity;
    if (id === 'health' || id === 'armor') return base;
    return isGhost(id) ? base * 0.42 : base;
  }

  function scaleStyle(id: StatusIndicatorId | 'mic'): string | undefined {
    const s = id === 'mic' ? cfg.clusters.mic.scale * cfg.indicators.mic.scale : cfg.indicators[id].scale;
    return s !== 1 ? `zoom: ${s};` : undefined;
  }

  // Scaled wing silhouette (102×30px plates, 93×5px sub-bars)
  const HEALTH_D = 'M20.3 .4 H101.4 Q101.8 .4 101.8 .8 V29.5 Q101.8 29.8 101.4 29.8 H6.6 C2.6 26.4 .4 21.9 .4 18.2 C.4 8.3 9.4 .4 20.3 .4 Z';
  const ARMOR_D = 'M.8 .4 H81.9 C92.8 .4 101.8 8.3 101.8 18.2 C101.8 21.9 99.6 26.4 95.6 29.8 H.8 Q.4 29.8 .4 29.5 V.8 Q.4 .4 .8 .4 Z';
  const HUNGER_D = 'M.8 .4 H92.2 Q92.6 .4 92.6 .8 V4.4 Q92.6 4.8 92.2 4.8 H8 C5.1 4.8 2.3 3.5 .5 1.2 Q0 .4 .8 .4 Z';
  const THIRST_D = 'M.8 .4 H92.2 Q93 .4 92.5 1.2 C90.7 3.5 87.9 4.8 85 4.8 H.8 Q.4 4.8 .4 4.4 V.8 Q.4 .4 .8 .4 Z';
</script>

<!-- Twin-wing status proportions (~27px circles, 82×24px plates) -->
<div class="flex items-start select-none" style="padding-top: 2px; zoom: 0.8;">
  {#if showMic}
    {#if micCustomStyle}
      <div class="relative mt-[2px] flex shrink-0 items-center" style={scaleStyle('mic')}>
        <MicBadge
          {voice}
          style={micCustomStyle}
          baseColor={cfg.indicators.mic.color}
          opacity={cfg.clusters.mic.opacity * cfg.indicators.mic.opacity}
          ghost={micGhost}
          {showRangePips}
        />
      </div>
    {:else}
      <div
        class="relative flex shrink-0 flex-col items-center transition-opacity duration-200"
        style="opacity: {micGhost ? cfg.clusters.mic.opacity * cfg.indicators.mic.opacity * 0.42 : cfg.clusters.mic.opacity * cfg.indicators.mic.opacity}; {scaleStyle('mic') ?? ''}"
      >
        {#if micBadge}
          <span
            class="pointer-events-none absolute -top-[14px] z-20 whitespace-nowrap rounded border border-white/[0.14] px-1 font-sans text-[8.5px] font-semibold leading-[11px] tabular-nums text-ink"
            style="background: rgba(13, 16, 22, 0.94);"
          >
            {micBadge}
          </span>
        {/if}

        <!-- Solid border ring voice circle (39px outer, 3.1px border, 17px icon) -->
        <div
          class="flex h-[39px] w-[39px] items-center justify-center rounded-full transition-colors duration-200"
          style="
            background: rgba(30, 30, 30, 0.96);
            border: 3.1px solid {micColor};
            color: {micTalking || micMuted ? micColor : micIdleColor};
          "
        >
          <span class="inline-flex {micAnimClass}">
            <PulseIcon name={micIcon} size={17} />
          </span>
        </div>

        {#if showRangePips}
          <div class="mt-[3px] flex items-center gap-[2.5px]">
            {#each [1, 2, 3] as pip}
              <span
                class="h-[2.5px] w-[7px] rounded-full transition-colors duration-200"
                style="background: {!micMuted && pip <= micPipCount ? micColor : 'rgba(255,255,255,0.20)'};"
              ></span>
            {/each}
          </div>
        {/if}
      </div>
    {/if}

    {#if hasWings || hasMinor}
      <div class="mx-[10px] mt-[8px] h-[23px] w-[1.6px] shrink-0 rounded-[1px] bg-black/50"></div>
    {/if}
  {/if}

  {#if hasWings}
    <div class="mt-[4px] flex items-start gap-[3px]">
      {#if hasLeftWing}
        <div class="flex flex-col items-end">
          {#if showHealth}
            <div
              class="relative h-[30px] w-[102px] overflow-hidden transition-opacity duration-200"
              style="
                clip-path: path('{HEALTH_D}');
                background: linear-gradient(110deg, rgba(13, 16, 19, 0.56), rgba(13, 16, 21, 0.52));
                opacity: {alphaOf('health')};
                {scaleStyle('health') ?? ''}
              "
            >
              <div
                class="absolute inset-y-0 left-0"
                style="
                  width: {healthPct}%;
                  background: {healthColor};
                  transition: width 180ms linear, background-color 220ms ease;
                "
              ></div>

              <!-- Base white text over dark unfilled portion -->
              <div class="relative z-10 flex h-full items-center gap-[4px] pl-[13px] pr-[6px]" style="color: #f7f8fa;">
                <span class="inline-flex shrink-0 {healthCrit && !isGhost('health') ? 'animate-icon-crit' : ''}">
                  <PulseIcon name="heart" size={14} />
                </span>
                <span
                  class="truncate uppercase leading-none"
                  style="font-family: 'Barlow Condensed Status', Inter, sans-serif; font-size: 19px; font-weight: 800; font-style: italic; letter-spacing: 0.01em;"
                >
                  {hudStore.t('indicators.health')}
                </span>
              </div>

              <!-- Clipped high-contrast text over filled portion -->
              <div
                class="pointer-events-none absolute inset-0 z-20 flex h-full items-center gap-[4px] pl-[13px] pr-[6px]"
                style="
                  color: {healthOnFill};
                  clip-path: inset(0 {100 - healthPct}% 0 0);
                  transition: clip-path 180ms linear, color 220ms ease;
                "
                aria-hidden="true"
              >
                <span class="inline-flex shrink-0 {healthCrit && !isGhost('health') ? 'animate-icon-crit' : ''}">
                  <PulseIcon name="heart" size={14} />
                </span>
                <span
                  class="truncate uppercase leading-none"
                  style="font-family: 'Barlow Condensed Status', Inter, sans-serif; font-size: 19px; font-weight: 800; font-style: italic; letter-spacing: 0.01em;"
                >
                  {hudStore.t('indicators.health')}
                </span>
              </div>

              <!-- Thin crisp hairline outline -->
              <svg class="pointer-events-none absolute inset-0 z-30 h-full w-full" viewBox="0 0 102 30" fill="none" aria-hidden="true">
                <path d={HEALTH_D} stroke="#20242b" stroke-width="0.8" stroke-linejoin="round" />
                <path d={HEALTH_D} stroke="rgba(253, 253, 253, 0.32)" stroke-width="0.25" stroke-linejoin="round" />
              </svg>
            </div>
          {/if}

          {#if showHunger}
            <div
              class="flex flex-col items-end {showHealth ? 'mt-[2px]' : ''} transition-opacity duration-200"
              style="opacity: {alphaOf('hunger')}; {scaleStyle('hunger') ?? ''}"
            >
              <div
                class="relative h-[5px] w-[93px] overflow-hidden"
                style="clip-path: path('{HUNGER_D}'); background: rgba(13, 16, 21, 0.56);"
              >
                <div
                  class="absolute inset-y-0 left-0"
                  style="
                    width: {hungerPct}%;
                    background: {hungerColor};
                    transition: width 180ms linear, background-color 220ms ease;
                  "
                ></div>
                <svg class="pointer-events-none absolute inset-0 h-full w-full" viewBox="0 0 93 5" fill="none" aria-hidden="true">
                  <path d={HUNGER_D} stroke="#20242b" stroke-width="0.7" stroke-linejoin="round" />
                  <path d={HUNGER_D} stroke="rgba(253, 253, 253, 0.28)" stroke-width="0.2" stroke-linejoin="round" />
                </svg>
              </div>
              <div
                class="mr-[35px] mt-[3px] flex h-[21px] w-[21px] items-center justify-center rounded-full"
                style="background: linear-gradient(135deg, rgba(13, 17, 24, 0.58), rgba(12, 15, 23, 0.56)); color: {hungerColor};"
              >
                <span class="inline-flex {hungerCrit && !isGhost('hunger') ? 'animate-icon-crit' : ''}">
                  <PulseIcon name="hunger" size={12} />
                </span>
              </div>
            </div>
          {/if}
        </div>
      {/if}

      {#if hasRightWing}
        <div class="flex flex-col items-start">
          {#if showArmor}
            <div
              class="relative h-[30px] w-[102px] overflow-hidden transition-opacity duration-200"
              style="
                clip-path: path('{ARMOR_D}');
                background: linear-gradient(110deg, rgba(13, 16, 19, 0.44), rgba(13, 16, 21, 0.40));
                opacity: {alphaOf('armor')};
                {scaleStyle('armor') ?? ''}
              "
            >
              <div
                class="absolute inset-y-0 left-0"
                style="
                  width: {armorPct}%;
                  background: {armorColor};
                  transition: width 180ms linear, background-color 220ms ease;
                "
              ></div>

              <div class="relative z-10 flex h-full items-center gap-[4px] pl-[11px] pr-[12px]" style="color: #f7f8fa;">
                <span class="inline-flex shrink-0">
                  <PulseIcon name="shield" size={14} />
                </span>
                <span
                  class="truncate uppercase leading-none"
                  style="font-family: 'Barlow Condensed Status', Inter, sans-serif; font-size: 19px; font-weight: 800; font-style: italic; letter-spacing: 0.01em;"
                >
                  {hudStore.t('indicators.armor')}
                </span>
              </div>

              <div
                class="pointer-events-none absolute inset-0 z-20 flex h-full items-center gap-[4px] pl-[11px] pr-[12px]"
                style="
                  color: {armorOnFill};
                  clip-path: inset(0 {100 - armorPct}% 0 0);
                  transition: clip-path 180ms linear, color 220ms ease;
                "
                aria-hidden="true"
              >
                <span class="inline-flex shrink-0">
                  <PulseIcon name="shield" size={14} />
                </span>
                <span
                  class="truncate uppercase leading-none"
                  style="font-family: 'Barlow Condensed Status', Inter, sans-serif; font-size: 19px; font-weight: 800; font-style: italic; letter-spacing: 0.01em;"
                >
                  {hudStore.t('indicators.armor')}
                </span>
              </div>

              <svg class="pointer-events-none absolute inset-0 z-30 h-full w-full" viewBox="0 0 102 30" fill="none" aria-hidden="true">
                <path d={ARMOR_D} stroke="#20242b" stroke-width="0.8" stroke-linejoin="round" />
                <path d={ARMOR_D} stroke="rgba(253, 253, 253, 0.32)" stroke-width="0.25" stroke-linejoin="round" />
              </svg>
            </div>
          {/if}

          {#if showThirst}
            <div
              class="flex flex-col items-start {showArmor ? 'mt-[2px]' : ''} transition-opacity duration-200"
              style="opacity: {alphaOf('thirst')}; {scaleStyle('thirst') ?? ''}"
            >
              <div
                class="relative h-[5px] w-[93px] overflow-hidden"
                style="clip-path: path('{THIRST_D}'); background: rgba(13, 16, 21, 0.56);"
              >
                <div
                  class="absolute inset-y-0 left-0"
                  style="
                    width: {thirstPct}%;
                    background: {thirstColor};
                    transition: width 180ms linear, background-color 220ms ease;
                  "
                ></div>
                <svg class="pointer-events-none absolute inset-0 h-full w-full" viewBox="0 0 93 5" fill="none" aria-hidden="true">
                  <path d={THIRST_D} stroke="#20242b" stroke-width="0.7" stroke-linejoin="round" />
                  <path d={THIRST_D} stroke="rgba(253, 253, 253, 0.28)" stroke-width="0.2" stroke-linejoin="round" />
                </svg>
              </div>
              <div
                class="ml-[35px] mt-[3px] flex h-[21px] w-[21px] items-center justify-center rounded-full"
                style="background: linear-gradient(135deg, rgba(13, 17, 24, 0.58), rgba(12, 15, 23, 0.56)); color: {thirstColor};"
              >
                <span class="inline-flex {thirstCrit && !isGhost('thirst') ? 'animate-icon-crit' : ''}">
                  <PulseIcon name="thirst" size={12} />
                </span>
              </div>
            </div>
          {/if}
        </div>
      {/if}
    </div>
  {/if}

  {#if hasMinor}
    {#if hasWings}
      <div class="mx-[10px] mt-[8px] h-[23px] w-[1.6px] shrink-0 rounded-[1px] bg-black/50"></div>
    {/if}

    <div class="mt-[3px] flex items-center gap-[8px]">
      {#if showStress}
        <!-- Full-disc conic-gradient fill stress circle (no hollow center) -->
        <div
          class="relative flex h-[33px] w-[33px] items-center justify-center rounded-full transition-opacity duration-200"
          style="
            background: conic-gradient({stressColor} {stressPct}%, rgba(48, 52, 58, 0.36) 0);
            color: #f7f8fa;
            opacity: {alphaOf('stress')};
            {scaleStyle('stress') ?? ''}
          "
        >
          <span class="inline-flex {stressCrit && !isGhost('stress') ? 'animate-icon-crit' : ''}">
            <PulseIcon name="stress" size={16} />
          </span>
        </div>
      {/if}

      {#if showOxygen}
        <!-- Full-disc conic-gradient fill oxygen circle (no hollow center) -->
        <div
          class="relative flex h-[33px] w-[33px] items-center justify-center rounded-full transition-opacity duration-200"
          style="
            background: conic-gradient({oxygenColor} {oxygenPct}%, rgba(13, 20, 27, 0.66) 0);
            color: #f7f8fa;
            opacity: {alphaOf('stamina')};
            {scaleStyle('stamina') ?? ''}
          "
        >
          <span class="inline-flex {oxygenCrit && !isGhost('stamina') ? 'animate-icon-crit' : ''}">
            <PulseIcon name="oxygen" size={16} />
          </span>
        </div>
      {/if}
    </div>
  {/if}
</div>
