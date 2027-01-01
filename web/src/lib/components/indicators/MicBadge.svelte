<script lang="ts">
  import PulseIcon, { type PulseIconName } from '../icons/PulseIcon.svelte';
  import StatusShape from './StatusShape.svelte';
  import type { HudStyle, VoiceState } from '$lib/types';

  interface Props {
    voice: VoiceState;
    style?: HudStyle;
    baseColor: string;
    opacity?: number;
    ghost?: boolean;
    showRangePips?: boolean;
  }

  let {
    voice,
    style = 'minimal',
    baseColor,
    opacity = 1,
    ghost = false,
    showRangePips = false,
  }: Props = $props();

  const isRadioTalking = $derived(voice.radioActive);
  const isInCall = $derived(voice.inCall === true);
  const isCallRinging = $derived(isInCall && voice.callState === 'ringing');
  const isMuted = $derived(!voice.connected || voice.muted);
  const isTalking = $derived(!isMuted && (voice.talking || isRadioTalking));

  const ringValue = $derived.by(() => {
    if (isMuted) return 100;
    if (isInCall && !isRadioTalking) return 100;
    if (voice.modeKey === 'whisper') return 20;
    if (voice.modeKey === 'normal') return 50;
    return 100;
  });

  const activeColor = $derived.by(() => {
    if (isMuted) return '#ff4d5e';
    if (isRadioTalking) return '#ffb830';
    if (isInCall) return isTalking ? '#62f5a0' : '#38bdf8';
    if (isTalking) return '#62f5a0';
    return baseColor;
  });

  const iconName = $derived<PulseIconName>(
    isMuted ? 'mic-off' : isRadioTalking ? 'radio' : isInCall ? 'phone' : 'mic'
  );

  const pipCount = $derived(Math.min(3, Math.max(1, voice.modeIndex || 2)));
  const badgeText = $derived(
    voice.radioChannel > 0 && isRadioTalking
      ? `CH${voice.radioChannel}`
      : isInCall && !isMuted
        ? isCallRinging
          ? 'RING'
          : 'CALL'
        : ''
  );
  const compactText = $derived(
    badgeText || (isMuted ? 'OFF' : voice.modeKey === 'whisper' ? 'W' : voice.modeKey === 'shout' ? 'S' : 'N')
  );
  const inlinePips = $derived(style === 'bars' || style === 'numbers');
</script>

{#if style === 'minimal'}
  <!-- Pure icon-only mic: liquid fill height reflects Whisper (20%) / Normal (50%) / Shout (100%); only icon beats -->
  <div
    class="relative flex h-[32px] w-[32px] items-center justify-center transition-opacity duration-200 {!ghost && isTalking
      ? isRadioTalking
        ? 'animate-icon-talk-radio'
        : 'animate-icon-talk'
      : !ghost && !voice.connected
        ? 'animate-icon-crit'
        : !ghost && isCallRinging && !isMuted
          ? 'animate-pulse-warn'
          : ''}"
    style="opacity: {ghost ? opacity * 0.42 : opacity};"
  >
    <PulseIcon
      name={iconName}
      size={30}
      fillLevel={ringValue}
      color={activeColor}
      wave={isTalking}
      class="relative z-10"
    />
    {#if showRangePips}
      <div class="pointer-events-none absolute -bottom-[8px] z-10 flex items-center gap-[3px]">
        {#each [1, 2, 3] as pip}
          <span
            class="h-[3px] w-[8px] rounded-full transition-colors duration-200"
            style="background: {!isMuted && pip <= pipCount ? activeColor : 'rgba(255,255,255,0.18)'};"
          ></span>
        {/each}
      </div>
    {/if}
  </div>
{:else}
  <div class="relative flex {inlinePips ? 'flex-row items-center gap-[6px]' : 'flex-col items-center gap-[4px]'}">
    <StatusShape
      {style}
      value={ringValue}
      color={activeColor}
      opacity={opacity}
      pulse={!voice.connected || (isCallRinging && !isRadioTalking && !isMuted)}
      activeGlow={isTalking}
      radioRipple={isRadioTalking}
      sublabel={badgeText}
      sublabelPosition="top"
      displayText={compactText}
      {ghost}
    >
      {#snippet icon()}
        <PulseIcon name={iconName} size={18} />
      {/snippet}
    </StatusShape>

    <!-- Optional static voice proximity range pips (zero wave animation) -->
    {#if showRangePips}
      <div
        class="relative z-10 flex {inlinePips ? 'flex-col-reverse items-center gap-[2px]' : 'items-center gap-[3px]'} transition-opacity duration-200"
        style="opacity: {ghost ? opacity * 0.42 : opacity};"
      >
        {#each [1, 2, 3] as pip}
          <span
            class="{inlinePips ? 'h-[4px] w-[4px]' : 'h-[3px] w-[9px]'} rounded-full transition-colors duration-200"
            style="background: {!isMuted && pip <= pipCount ? activeColor : 'rgba(255,255,255,0.18)'};"
          ></span>
        {/each}
      </div>
    {/if}
  </div>
{/if}
