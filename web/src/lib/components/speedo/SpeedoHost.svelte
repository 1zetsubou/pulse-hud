<script lang="ts" module>
  import type { Component } from 'svelte';

  type SpeedoChunkKey =
    | 'lfa'
    | 's2000'
    | 'vintage'
    | 'miata'
    | 'moto_lcd'
    | 'moto_tft'
    | 'moto_round'
    | 'moto_triumph'
    | 'moto_retro'
    | 'moto_matic'
    | 'moto_pcx'
    | 'ev_sport'
    | 'ev_orb'
    | 'ev_drive'
    | 'cycle'
    | 'boat'
    | 'air';

  // Module-level cache ensures every dynamically loaded speedometer mounts synchronously after first use
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const loadedCache = new Map<SpeedoChunkKey, Component<any>>();

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const SPEEDO_LOADERS: Record<SpeedoChunkKey, () => Promise<{ default: Component<any> }>> = {
    lfa: () => import('./LfaSpeedo.svelte'),
    s2000: () => import('./S2000Speedo.svelte'),
    vintage: () => import('./VintageSpeedo.svelte'),
    miata: () => import('./MiataSpeedo.svelte'),
    moto_lcd: () => import('./MotoLcdSpeedo.svelte'),
    moto_tft: () => import('./MotoTftSpeedo.svelte'),
    moto_round: () => import('./MotoRoundSpeedo.svelte'),
    moto_triumph: () => import('./MotoTriumphSpeedo.svelte'),
    moto_retro: () => import('./MotoRetroSpeedo.svelte'),
    moto_matic: () => import('./MotoMaticSpeedo.svelte'),
    moto_pcx: () => import('./MotoPcxSpeedo.svelte'),
    ev_sport: () => import('./EvSportSpeedo.svelte'),
    ev_orb: () => import('./EvOrbSpeedo.svelte'),
    ev_drive: () => import('./EvDriveSpeedo.svelte'),
    cycle: () => import('./CycleSpeedo.svelte'),
    boat: () => import('./BoatSpeedo.svelte'),
    air: () => import('./AirSpeedo.svelte'),
  };
</script>

<script lang="ts">
  import { DEFAULT_SETTINGS, SPEEDO_MODELS_BY_TYPE } from '$lib/defaults';
  import SpeedoAuxWing from './SpeedoAuxWing.svelte';
  import type {
    ClockMode,
    CompassState,
    SpeedoConfig,
    SpeedoModelId,
    SpeedoVehicleType,
    VehicleState,
  } from '$lib/types';

  interface Props {
    vehicle: VehicleState;
    speedo?: SpeedoConfig;
    modelOverride?: SpeedoModelId;
    clockMode?: ClockMode;
    compass?: CompassState;
    accentColor?: string;
    crashSeq?: number;
    compact?: boolean;
  }

  let {
    vehicle,
    speedo = DEFAULT_SETTINGS.speedo,
    modelOverride,
    clockMode = 'game',
    compass,
    accentColor = '#2f80ff',
    crashSeq = 0,
    compact = false,
  }: Props = $props();

  const vehicleKey = $derived<SpeedoVehicleType>(
    vehicle.type === 'cycle'
      ? 'cycle'
      : vehicle.type === 'boat'
        ? 'boat'
        : vehicle.type === 'air'
          ? 'air'
          : vehicle.isElectric || vehicle.type === 'ev'
            ? 'ev'
            : vehicle.type === 'bike'
              ? 'bike'
              : 'car'
  );

  const activeModel = $derived.by<SpeedoModelId>(() => {
    if (modelOverride) return modelOverride;
    const raw = speedo.models?.[vehicleKey];
    const allowed = SPEEDO_MODELS_BY_TYPE[vehicleKey];
    if (allowed && allowed.length > 0) {
      return raw && allowed.includes(raw) ? raw : allowed[0];
    }
    return raw ?? 'lfa';
  });

  function resolveChunkKey(model: SpeedoModelId): SpeedoChunkKey {
    if (model === 'ev_dual') return 'moto_matic';
    if (model === 'ev_pcx') return 'moto_pcx';
    if (model === 'cycle_modern' || model === 'cycle_computer' || model === 'cycle_minimal') return 'cycle';
    if (model === 'boat_modern' || model === 'boat_minimal') return 'boat';
    if (model === 'air_analogue' || model === 'air_digital') return 'air';
    return model as SpeedoChunkKey;
  }

  const chunkKey = $derived(resolveChunkKey(activeModel));

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let ActiveComp = $state<Component<any> | null>(null);
  let loadedKey = $state<SpeedoChunkKey | null>(null);
  let loadToken = 0;

  $effect(() => {
    const key = chunkKey;
    const cached = loadedCache.get(key);
    if (cached) {
      ActiveComp = cached;
      loadedKey = key;
      return;
    }
    const token = ++loadToken;
    void SPEEDO_LOADERS[key]().then((mod) => {
      loadedCache.set(key, mod.default);
      if (token === loadToken) {
        ActiveComp = mod.default;
        loadedKey = key;
      }
    });
  });

  // Models that render NOS natively inside their own LCD/TFT/cowl display
  const INTEGRATED_NOS_MODELS = new Set<SpeedoModelId>([
    'moto_lcd',
    'moto_tft',
    'moto_matic',
    'moto_pcx',
    'ev_dual',
    'ev_pcx',
    'ev_sport',
    'ev_orb',
    'ev_drive',
  ]);

  // Smart Auto-Attach Adaptive Curved NOS Arc / Circular Moto Pod (Harness is natively integrated inside car & EV clusters)
  const showNitroBar = $derived(
    !compact && vehicle.type !== 'cycle' && vehicle.hasNitro === true
  );
  const showExternalNitro = $derived(showNitroBar && !INTEGRATED_NOS_MODELS.has(activeModel));
</script>

<div class="relative flex items-center justify-end">
  {#if showExternalNitro}
    <SpeedoAuxWing
      model={activeModel}
      {vehicle}
      {speedo}
      {accentColor}
      showNitro={showExternalNitro}
    />
  {/if}

  {#if ActiveComp && loadedKey === chunkKey}
    {#if activeModel === 'ev_dual'}
      <ActiveComp {vehicle} {speedo} {clockMode} {accentColor} {crashSeq} {compact} forceEv={true} />
    {:else if activeModel === 'ev_pcx'}
      <ActiveComp {vehicle} {speedo} {clockMode} {compass} {accentColor} {crashSeq} {compact} forceEv={true} />
    {:else if activeModel === 'moto_pcx'}
      <ActiveComp {vehicle} {speedo} {clockMode} {compass} {accentColor} {crashSeq} {compact} />
    {:else if chunkKey === 'cycle'}
      <ActiveComp {vehicle} {speedo} variant={activeModel} {clockMode} {accentColor} {compact} />
    {:else if chunkKey === 'boat' || chunkKey === 'air'}
      <ActiveComp {vehicle} {speedo} variant={activeModel} {accentColor} {compact} />
    {:else}
      <ActiveComp {vehicle} {speedo} {clockMode} {accentColor} {crashSeq} {compact} />
    {/if}
  {/if}
</div>
