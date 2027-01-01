<script lang="ts">
  import PulseIcon from '../icons/PulseIcon.svelte';
  import { STATUS_ORDER } from '$lib/defaults';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { settingsStore } from '$lib/stores/settings.svelte';
  import type { IndicatorId } from '$lib/types';

  interface Props {
    onDone: () => void;
    onCancel: () => void;
    onOpenSettings: () => void;
    onReset: () => void;
  }

  let { onDone, onCancel, onOpenSettings, onReset }: Props = $props();
  const cfg = $derived(settingsStore.active);
  let hiddenMenuOpen = $state(false);

  const activeSpeedoVehKey = $derived<'ev' | 'bike' | 'car' | 'cycle' | 'boat' | 'air'>(
    hudStore.vehicle.type === 'cycle'
      ? 'cycle'
      : hudStore.vehicle.type === 'boat'
        ? 'boat'
        : hudStore.vehicle.type === 'air'
          ? 'air'
          : hudStore.vehicle.isElectric || hudStore.vehicle.type === 'ev'
            ? 'ev'
            : hudStore.vehicle.type === 'bike'
              ? 'bike'
              : 'car'
  );
  const activeSpeedoModel = $derived(cfg.speedo.models?.[activeSpeedoVehKey] ?? 'lfa');

  const hiddenItems = $derived.by<{ id: string; label: string }[]>(() => {
    const out: { id: string; label: string }[] = [];
    const speedoHidden = cfg.clusters.speedo.hidden === true;
    const speedoHasFuel = !speedoHidden && cfg.speedo.showFuel;
    const mapVisible = cfg.minimap.visibility !== 'hidden';

    if (!mapVisible) {
      out.push({ id: 'minimap', label: hudStore.t('editor.minimap_box') });
    }
    if (speedoHidden) {
      out.push({ id: 'cluster:speedo', label: hudStore.t('editor.cluster_speedo') });
    }
    if (!cfg.speedo.tripPops) {
      out.push({ id: 'cluster:telemetry', label: hudStore.t('editor.cluster_telemetry') });
    }
    if (!speedoHidden && activeSpeedoModel === 'miata') {
      if (!cfg.speedo.showFuel) {
        out.push({ id: 'cluster:podFuel', label: hudStore.t('editor.cluster_pod_fuel') });
      }
      if (cfg.clusters.podTemp.hidden) {
        out.push({ id: 'cluster:podTemp', label: hudStore.t('editor.cluster_pod_temp') });
      }
    }

    if (!cfg.detached) {
      if (cfg.clusters.status.hidden) {
        out.push({ id: 'cluster:status', label: hudStore.t('editor.cluster_status') });
      } else {
        for (const id of STATUS_ORDER) {
          if (id === 'stamina') continue;
          if (cfg.minimap.vitalsOnMap && mapVisible && (id === 'health' || id === 'armor')) continue;
          if (cfg.indicators[id].showMode === 'hidden') {
            out.push({ id: `item:${id}`, label: hudStore.t(`indicators.${id}`) });
          }
        }
      }
      if (cfg.indicators.mic.showMode === 'hidden') {
        out.push({ id: 'cluster:mic', label: hudStore.t('editor.cluster_mic') });
      }
      if (!speedoHasFuel && cfg.indicators.fuel.showMode === 'hidden') {
        out.push({ id: 'cluster:fuel', label: hudStore.t('editor.cluster_fuel') });
      }
    } else {
      const detachedIds: IndicatorId[] = [...STATUS_ORDER, 'mic', 'fuel'];
      for (const id of detachedIds) {
        if (id === 'stamina') continue;
        if (id === 'fuel' && speedoHasFuel) continue;
        if (cfg.minimap.vitalsOnMap && mapVisible && (id === 'health' || id === 'armor')) continue;
        if (cfg.indicators[id].showMode === 'hidden') {
          out.push({ id: `item:${id}`, label: hudStore.t(`indicators.${id}`) });
        }
      }
    }

    if (cfg.indicators.stamina.showMode === 'hidden') {
      out.push({ id: 'cluster:stamina', label: hudStore.t('editor.cluster_stamina') });
    }

    if (hudStore.playerInfo.allowed.enabled && !cfg.playerInfo.enabled) {
      out.push({ id: 'cluster:playerInfo', label: hudStore.t('editor.cluster_playerinfo') });
    }
    if (
      hudStore.playerInfo.allowed.enabled &&
      hudStore.playerInfo.allowed.weapon &&
      !cfg.playerInfo.showWeapon
    ) {
      out.push({ id: 'cluster:weapon', label: hudStore.t('editor.cluster_weapon') });
    }

    const cVis = cfg.compassBar?.visibility ?? 'foot';
    const cAlways = cfg.compassBar?.alwaysMode ?? 'auto';
    if (cVis === 'hidden' || cVis === 'vehicle' || (cVis === 'always' && cAlways === 'vehicle')) {
      out.push({ id: 'cluster:compassFoot', label: hudStore.t('editor.cluster_compass_foot') });
    }
    if (cVis === 'hidden' || cVis === 'foot' || (cVis === 'always' && cAlways === 'foot')) {
      out.push({ id: 'cluster:compass', label: hudStore.t('editor.cluster_compass_veh') });
    }

    return out;
  });
</script>

<div class="pointer-events-auto fixed left-1/2 top-4 z-50 flex w-max max-w-[calc(100vw-2rem)] -translate-x-1/2 flex-col items-center gap-1.5">
  <div
    class="flex items-center gap-1 rounded-[14px] border border-white/[0.10] p-1.5"
    style="background: rgba(11, 14, 20, 0.95);"
  >
    <div class="flex h-8 shrink-0 items-center gap-1.5 whitespace-nowrap px-2">
      <span class="h-[6px] w-[6px] rounded-full bg-cyan"></span>
      <span class="text-[12px] font-semibold tracking-tight text-ink">
        {hudStore.t('editor.toolbar_title')}
      </span>
    </div>

    <div class="mx-0.5 h-4 w-[1px] shrink-0 bg-white/[0.10]"></div>

    <div class="flex items-center gap-0.5 rounded-[10px] bg-white/[0.04] p-[2px]">
      <button
        type="button"
        onclick={() => (settingsStore.draft.snapToGrid = !cfg.snapToGrid)}
        title={hudStore.t('editor.snap_grid')}
        class="inline-flex h-7 shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[8px] px-2.5 text-[11.5px] font-medium transition-colors {cfg.snapToGrid
          ? 'bg-cyan/18 text-cyan'
          : 'text-secondary hover:bg-white/[0.07] hover:text-ink'}"
      >
        <PulseIcon name="grid" size={13} />
        <span>{hudStore.t('editor.toolbar_grid')}</span>
      </button>

      <button
        type="button"
        onclick={() => (settingsStore.draft.showGuides = !cfg.showGuides)}
        title={hudStore.t('editor.guides')}
        class="inline-flex h-7 shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[8px] px-2.5 text-[11.5px] font-medium transition-colors {cfg.showGuides
          ? 'bg-cyan/18 text-cyan'
          : 'text-secondary hover:bg-white/[0.07] hover:text-ink'}"
      >
        <PulseIcon name="guides" size={13} />
        <span>{hudStore.t('editor.toolbar_guides')}</span>
      </button>

      <button
        type="button"
        onclick={() => settingsStore.setDetached(!cfg.detached)}
        title={cfg.detached ? hudStore.t('editor.group') : hudStore.t('editor.detach')}
        class="inline-flex h-7 shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[8px] px-2.5 text-[11.5px] font-medium transition-colors {cfg.detached
          ? 'bg-warn/18 text-warn'
          : 'text-secondary hover:bg-white/[0.07] hover:text-ink'}"
      >
        {#if cfg.detached}
          <PulseIcon name="group" size={13} />
          <span>{hudStore.t('editor.toolbar_group')}</span>
        {:else}
          <PulseIcon name="detach" size={13} />
          <span>{hudStore.t('editor.toolbar_detach')}</span>
        {/if}
      </button>

      <button
        type="button"
        onclick={() => (hiddenMenuOpen = !hiddenMenuOpen)}
        title={hudStore.t('editor.hidden_title')}
        class="inline-flex h-7 shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[8px] px-2.5 text-[11.5px] font-medium transition-colors {hiddenMenuOpen
          ? 'bg-cyan/18 text-cyan'
          : hiddenItems.length > 0
            ? 'bg-warn/15 text-warn hover:bg-warn/22'
            : 'text-secondary hover:bg-white/[0.07] hover:text-ink'}"
      >
        <PulseIcon name="eye-off" size={13} />
        <span>{hudStore.t('editor.toolbar_hidden')}</span>
        {#if hiddenItems.length > 0}
          <span
            class="inline-flex min-w-[16px] items-center justify-center rounded-full px-1 font-mono text-[10px] font-bold tabular-nums {hiddenMenuOpen
              ? 'bg-cyan text-canvas'
              : 'bg-warn text-canvas'}"
          >
            {hiddenItems.length}
          </span>
        {/if}
      </button>
    </div>

    <div class="mx-0.5 h-4 w-[1px] shrink-0 bg-white/[0.10]"></div>

    <div class="flex items-center gap-0.5 rounded-[10px] bg-white/[0.04] p-[2px]">
      <button
        type="button"
        disabled={!settingsStore.canUndo}
        onclick={() => settingsStore.undo()}
        aria-label={hudStore.t('editor.undo')}
        title={hudStore.t('editor.undo')}
        class="flex h-7 w-7 shrink-0 items-center justify-center rounded-[8px] transition-colors {settingsStore.canUndo
          ? 'text-secondary hover:bg-white/[0.08] hover:text-ink'
          : 'cursor-not-allowed text-muted/40'}"
      >
        <PulseIcon name="undo" size={13} />
      </button>

      <button
        type="button"
        disabled={!settingsStore.canRedo}
        onclick={() => settingsStore.redo()}
        aria-label={hudStore.t('editor.redo')}
        title={hudStore.t('editor.redo')}
        class="flex h-7 w-7 shrink-0 items-center justify-center rounded-[8px] transition-colors {settingsStore.canRedo
          ? 'text-secondary hover:bg-white/[0.08] hover:text-ink'
          : 'cursor-not-allowed text-muted/40'}"
      >
        <PulseIcon name="redo" size={13} />
      </button>
    </div>

    <div class="mx-0.5 h-4 w-[1px] shrink-0 bg-white/[0.10]"></div>

    <button
      type="button"
      onclick={onOpenSettings}
      aria-label={hudStore.t('app.name')}
      title={hudStore.t('app.name')}
      class="flex h-8 w-8 shrink-0 items-center justify-center rounded-[10px] text-secondary transition-colors hover:bg-white/[0.08] hover:text-ink"
    >
      <PulseIcon name="sliders" size={14} />
    </button>

    <button
      type="button"
      onclick={onReset}
      aria-label={hudStore.t('app.reset_all')}
      title={hudStore.t('app.reset_all')}
      class="flex h-8 w-8 shrink-0 items-center justify-center rounded-[10px] text-muted transition-colors hover:bg-bad/15 hover:text-bad"
    >
      <PulseIcon name="reset" size={14} />
    </button>

    <div class="mx-0.5 h-4 w-[1px] shrink-0 bg-white/[0.10]"></div>

    <button
      type="button"
      onclick={onCancel}
      class="inline-flex h-8 shrink-0 items-center justify-center gap-1 whitespace-nowrap rounded-[10px] bg-white/[0.06] px-3 text-[11.5px] font-medium text-secondary transition-colors hover:bg-white/[0.12] hover:text-ink"
    >
      <span>{hudStore.t('app.cancel')}</span>
    </button>

    <button
      type="button"
      onclick={onDone}
      class="inline-flex h-8 shrink-0 items-center justify-center gap-1 whitespace-nowrap rounded-[10px] bg-cyan px-3 text-[11.5px] font-semibold text-canvas transition-colors hover:brightness-105"
    >
      <PulseIcon name="check" size={13} />
      <span>{hudStore.t('app.save')}</span>
    </button>
  </div>

  {#if hiddenMenuOpen}
    <div
      class="w-[320px] max-w-[calc(100vw-2rem)] rounded-[12px] border border-white/[0.12] p-2.5"
      style="background: rgba(11, 14, 20, 0.96);"
    >
      <div class="mb-2 flex items-center justify-between gap-2">
        <span class="flex items-center gap-1.5 text-[11.5px] font-semibold text-ink">
          <PulseIcon name="eye-off" size={12} class="text-warn" />
          {hudStore.t('editor.hidden_title')}
        </span>
        {#if hiddenItems.length > 0}
          <button
            type="button"
            onclick={() => settingsStore.restoreAllHidden()}
            class="rounded-[7px] bg-cyan/15 px-2 py-0.5 text-[10.5px] font-semibold text-cyan transition-colors hover:bg-cyan/25"
          >
            {hudStore.t('editor.show_all')}
          </button>
        {/if}
      </div>

      {#if hiddenItems.length === 0}
        <p class="rounded-[8px] bg-white/[0.03] px-2.5 py-2 text-[11px] leading-snug text-secondary">
          {hudStore.t('editor.hidden_empty')}
        </p>
      {:else}
        <div class="flex max-h-[210px] flex-col gap-1 overflow-y-auto pr-0.5">
          {#each hiddenItems as item (item.id)}
            <div class="flex items-center justify-between gap-2 rounded-[8px] border border-white/[0.06] bg-white/[0.03] px-2.5 py-1.5">
              <span class="truncate text-[11.5px] font-medium text-ink">{item.label}</span>
              <button
                type="button"
                onclick={() => settingsStore.restoreWidget(item.id)}
                class="inline-flex shrink-0 items-center gap-1 rounded-[7px] bg-cyan/18 px-2 py-0.5 text-[10.5px] font-semibold text-cyan transition-colors hover:bg-cyan hover:text-canvas"
              >
                <PulseIcon name="eye" size={11} />
                <span>{hudStore.t('editor.show_widget')}</span>
              </button>
            </div>
          {/each}
        </div>
      {/if}
    </div>
  {:else}
    <p
      class="whitespace-nowrap rounded-full border border-white/[0.08] px-3 py-1 text-[10.5px] font-medium text-secondary"
      style="background: rgba(11, 14, 20, 0.90);"
    >
      {hudStore.t('editor.hint')}
    </p>
  {/if}
</div>
