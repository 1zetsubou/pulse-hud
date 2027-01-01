<script lang="ts">
  import { STATUS_ORDER, clamp, minimapAspect } from '$lib/defaults';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { settingsStore } from '$lib/stores/settings.svelte';
  import DraggableWidget from './DraggableWidget.svelte';
  import CompassBar from './CompassBar.svelte';
  import MinimapFrame from './MinimapFrame.svelte';
  import CustomStatusHost from './indicators/CustomStatusHost.svelte';
  import IndicatorHost from './indicators/IndicatorHost.svelte';
  import InspiredStatus from './indicators/InspiredStatus.svelte';
  import StaminaBar from './indicators/StaminaBar.svelte';
  import MiataMiniPod from './speedo/MiataMiniPod.svelte';
  import SpeedoHost from './speedo/SpeedoHost.svelte';
  import SpeedoTelemetryPod from './speedo/SpeedoTelemetryPod.svelte';
  import PlayerInfoHud from './playerinfo/PlayerInfoHud.svelte';
  import WeaponHud from './playerinfo/WeaponHud.svelte';
  import { derivePlayerInfoPalette } from './playerinfo/palette';
  import type { ClusterId, GuideLine, IndicatorId, RectPx, StatusIndicatorId } from '$lib/types';

  let guides = $state<GuideLine[]>([]);
  let rectMap = $state<Record<string, RectPx>>({});
  let selectedId = $state<string | null>(null);
  let lastNudgeTarget = '';
  let lastNudgeAt = 0;
  let vw = $state(typeof window !== 'undefined' ? Math.max(window.innerWidth, 1) : 1920);
  let vh = $state(typeof window !== 'undefined' ? Math.max(window.innerHeight, 1) : 1080);

  const allIds: IndicatorId[] = [...STATUS_ORDER, 'mic', 'fuel'];
  const isEditor = $derived(hudStore.mode === 'editor');
  const isSettings = $derived(hudStore.mode === 'settings');
  const isInVehicle = $derived(hudStore.vehicle.inVehicle || hudStore.fuel.inVehicle);
  const cfg = $derived(settingsStore.active);
  const siblings = $derived(Object.values(rectMap));

  $effect(() => {
    if (!isEditor && selectedId !== null) {
      selectedId = null;
    }
  });

  function selectWidget(id: string) {
    selectedId = id;
  }

  function hideSelectedWidget(id: string) {
    if (settingsStore.hideWidget(id) && selectedId === id) {
      selectedId = null;
    }
  }

  function recordUndoPoint() {
    settingsStore.pushHistory();
  }

  function handleEditorKeydown(e: KeyboardEvent) {
    if (!isEditor) return;
    const tag = (e.target as HTMLElement | null)?.tagName;
    if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;

    const ctrl = e.ctrlKey || e.metaKey;
    if (ctrl && e.key.toLowerCase() === 'z') {
      e.preventDefault();
      if (e.shiftKey) {
        settingsStore.redo();
      } else {
        settingsStore.undo();
      }
      return;
    }
    if (ctrl && e.key.toLowerCase() === 'y') {
      e.preventDefault();
      settingsStore.redo();
      return;
    }

    if (!selectedId) return;
    if (e.key === 'Delete' || e.key === 'Backspace') {
      e.preventDefault();
      hideSelectedWidget(selectedId);
      return;
    }
    let dxPx = 0;
    let dyPx = 0;
    if (e.key === 'ArrowLeft') dxPx = -1;
    else if (e.key === 'ArrowRight') dxPx = 1;
    else if (e.key === 'ArrowUp') dyPx = -1;
    else if (e.key === 'ArrowDown') dyPx = 1;
    else return;

    e.preventDefault();
    const step = e.shiftKey ? 10 : 1;
    dxPx *= step;
    dyPx *= step;

    const now = performance.now();
    if (selectedId !== lastNudgeTarget || now - lastNudgeAt > 500) {
      settingsStore.pushHistory();
    }
    lastNudgeTarget = selectedId;
    lastNudgeAt = now;

    if (selectedId === 'minimap') {
      const nextX = cfg.minimap.x + dxPx / Math.max(vw, 1);
      const nextY = cfg.minimap.y + dyPx / Math.max(vh, 1);
      settingsStore.updateMinimapRect({ x: nextX, y: nextY });
      return;
    }

    const dxPct = (dxPx / Math.max(vw, 1)) * 100;
    const dyPct = (dyPx / Math.max(vh, 1)) * 100;

    if (selectedId.startsWith('cluster:')) {
      const cid = selectedId.slice('cluster:'.length) as ClusterId;
      if (cid === 'status' && isMapDocked) return;
      const cur = cfg.clusters[cid];
      if (!cur) return;
      // Materialize auto-docked positions before nudging so first arrow press never jumps
      let baseX = cur.x;
      let baseY = cur.y;
      if (cid === 'mic') {
        baseX = micPos.xPct;
        baseY = micPos.yPct;
      } else if (cid === 'fuel') {
        baseX = fuelPos.xPct;
        baseY = fuelPos.yPct;
      } else if (cid === 'weapon') {
        baseX = weaponPos.xPct;
        baseY = weaponPos.yPct;
      } else if (cid === 'podFuel') {
        baseX = podFuelPos.xPct;
        baseY = podFuelPos.yPct;
      } else if (cid === 'podTemp') {
        baseX = podTempPos.xPct;
        baseY = podTempPos.yPct;
      }
      settingsStore.updateClusterPosition(cid, baseX + dxPct, baseY + dyPct);
    } else if (selectedId.startsWith('item:')) {
      const iid = selectedId.slice('item:'.length) as IndicatorId;
      const cur = cfg.indicators[iid];
      if (!cur) return;
      settingsStore.updateIndicatorPosition(iid, cur.x + dxPct, cur.y + dyPct);
    }
  }

  function updateRect(rect: RectPx) {
    rectMap[rect.id] = rect;
  }

  function removeRect(id: string) {
    delete rectMap[id];
  }

  function updateMinimapRect(id: string, r: { left: number; top: number; right: number; bottom: number }) {
    rectMap[id] = {
      id,
      left: r.left,
      top: r.top,
      right: r.right,
      bottom: r.bottom,
      cx: (r.left + r.right) / 2,
      cy: (r.top + r.bottom) / 2,
    };
  }

  function shouldShowIndicator(id: IndicatorId): boolean {
    const ic = cfg.indicators[id];
    const mode = ic.showMode;
    if (mode === 'hidden') return false;
    if (mode === 'always') return true;
    if (mode === 'vehicle') {
      if (id === 'fuel') return isInVehicle && hudStore.fuel.show;
      return isInVehicle;
    }

    // Dynamic rules per indicator
    const v = hudStore.vitals;
    switch (id) {
      case 'health':
        return v.health < ic.threshold;
      case 'hunger':
        return v.hunger < ic.threshold;
      case 'thirst':
        return v.thirst < ic.threshold;
      case 'stamina':
        return v.underwater || v.oxygen < 99.5;
      case 'armor':
        return v.armor > ic.threshold;
      case 'stress':
        return v.stress > ic.threshold;
      case 'fuel':
        return isInVehicle && hudStore.fuel.show && hudStore.fuel.level < ic.threshold;
      case 'mic':
        return hudStore.voice.talking || hudStore.voice.radioActive || !hudStore.voice.connected || hudStore.voice.muted;
      default:
        return true;
    }
  }

  const speedoEnabled = $derived(cfg.clusters.speedo.hidden !== true);
  const speedoHasFuel = $derived(speedoEnabled && cfg.speedo.showFuel);
  const statusClusterHidden = $derived(cfg.clusters.status.hidden === true);

  const showSpeedo = $derived.by(() => {
    if (!speedoEnabled) return false;
    if (isEditor || isSettings) return true;
    if (cfg.cinematicMode || !hudStore.visible) return false;
    return isInVehicle;
  });

  const showPlayerInfo = $derived.by(() => {
    if (!hudStore.playerInfo.allowed.enabled || !cfg.playerInfo.enabled) return false;
    if (isEditor || isSettings) return true;
    if (cfg.cinematicMode || !hudStore.visible) return false;
    return true;
  });

  const showWeaponHud = $derived.by(() => {
    if (!hudStore.playerInfo.allowed.enabled || !hudStore.playerInfo.allowed.weapon) return false;
    if (!cfg.playerInfo.showWeapon) return false;
    if (isEditor || isSettings) return true;
    if (cfg.cinematicMode || !hudStore.visible) return false;
    return hudStore.weapon.equipped;
  });

  const playerInfoAnchorRight = $derived(cfg.playerInfo.align === 'right');
  const playerInfoAnchorCenter = $derived(cfg.playerInfo.align === 'center');
  const playerInfoPalette = $derived(derivePlayerInfoPalette(cfg));

  // Auto-stack untouched default Weapon widget cleanly beneath PlayerInfo at any scale/style
  const weaponIsDefault = $derived(
    Math.abs(cfg.clusters.weapon.x - 97.6) < 0.8 &&
      (Math.abs(cfg.clusters.weapon.y - 12.6) < 0.8 || Math.abs(cfg.clusters.weapon.y - 13.8) < 0.8)
  );

  const weaponPos = $derived.by(() => {
    const raw = { xPct: cfg.clusters.weapon.x, yPct: cfg.clusters.weapon.y };
    if (!weaponIsDefault) return raw;
    const piRect = rectMap['cluster:playerInfo'];
    if (!piRect) return raw;
    const xPct = playerInfoAnchorRight
      ? clamp((piRect.right / vw) * 100, 4, 98)
      : playerInfoAnchorCenter
        ? clamp((piRect.cx / vw) * 100, 4, 96)
        : clamp((piRect.left / vw) * 100, 0, 96);
    const yPct = clamp(((piRect.bottom + 8) / vh) * 100, 4, 94);
    return { xPct, yPct };
  });

  const showTelemetryPod = $derived.by(() => {
    if (!cfg.speedo.tripPops) return false;
    if (isEditor) return true;
    if (cfg.cinematicMode || !hudStore.visible) return false;
    return hudStore.tripPops.some((p) => p.kind === 'top');
  });

  const liveSpeedoPreview = $derived(isSettings ? hudStore.speedoPreview : null);

  const activeSpeedoVehKey = $derived<'ev' | 'bike' | 'car' | 'cycle' | 'boat' | 'air'>(
    liveSpeedoPreview
      ? liveSpeedoPreview.type
      : hudStore.vehicle.type === 'cycle'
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
  const activeSpeedoModel = $derived(
    liveSpeedoPreview?.model ?? cfg.speedo.models?.[activeSpeedoVehKey] ?? 'lfa'
  );
  const showMiataPods = $derived(showSpeedo && activeSpeedoModel === 'miata');

  // Single live HUD preview state while browsing Speedometer tab in Settings (zero duplicate SpeedoHost renders!)
  const speedoDisplayVehicle = $derived.by(() => {
    const base = hudStore.vehicle;
    if (!liveSpeedoPreview) return base;
    const pType = liveSpeedoPreview.type;
    const pModel = liveSpeedoPreview.model;
    const actualKey =
      base.type === 'cycle'
        ? 'cycle'
        : base.type === 'boat'
          ? 'boat'
          : base.type === 'air'
            ? 'air'
            : base.isElectric || base.type === 'ev'
              ? 'ev'
              : base.type === 'bike'
                ? 'bike'
                : 'car';
    if (base.inVehicle && actualKey === pType) {
      return base;
    }
    return {
      ...base,
      inVehicle: true,
      type: pType,
      isElectric: pType === 'ev',
      engineOn: pType !== 'cycle',
      speedMs:
        pType === 'cycle'
          ? 7.8
          : pType === 'boat'
            ? 12.8
            : pType === 'air'
              ? 51.4
              : pModel === 'ev_sport'
                ? 23.34
                : pModel === 'ev_drive'
                  ? 6.42
                  : 26.4,
      rpm: pType === 'cycle' ? 0.65 : pModel === 'ev_sport' ? 0.42 : 0.56,
      gear: pType === 'cycle' || pType === 'air' ? '' : pType === 'boat' ? 'F' : pType === 'ev' || pModel === 'moto_matic' || pModel === 'moto_pcx' ? 'D' : '3',
      fuel: pModel === 'ev_orb' ? 68 : pModel === 'ev_sport' ? 59 : pType === 'ev' ? 80 : 68,
      driveMode:
        pType === 'ev'
          ? pModel === 'ev_drive'
            ? 'ECO'
            : pModel === 'ev_sport'
              ? 'SPORT'
              : 'NORMAL'
          : pModel === 'moto_matic'
            ? 'TOWN'
            : 'SPORT',
      isCvt: pType === 'bike' && (pModel === 'moto_matic' || pModel === 'moto_pcx'),
      hasYShift: pType === 'bike' && pModel === 'moto_matic',
      yShift: (pType === 'bike' && pModel === 'moto_matic' ? 2 : 0) as 0 | 1 | 2 | 3,
      altitude: pType === 'air' ? 420 : 42,
      verticalSpeed: pType === 'air' ? 4.2 : 0,
      pitch: pType === 'air' ? 6 : 0,
      roll: pType === 'air' ? -12 : 0,
      heading: pType === 'air' ? 274 : 48,
      landingGear: true,
      anchored: false,
    };
  });

  // Auto-dock untouched default 5-Pod Fuel & Temp pods cleanly beside the frameless 3-pod core at any resolution
  const podFuelIsDefault = $derived(
    Math.abs(cfg.clusters.podFuel.x - 79.8) < 0.8 && Math.abs(cfg.clusters.podFuel.y - 94.6) < 0.8
  );
  const podTempIsDefault = $derived(
    Math.abs(cfg.clusters.podTemp.x - 79.8) < 0.8 && Math.abs(cfg.clusters.podTemp.y - 87.2) < 0.8
  );

  const podFuelPos = $derived.by(() => {
    const raw = { xPct: cfg.clusters.podFuel.x, yPct: cfg.clusters.podFuel.y };
    if (!podFuelIsDefault) return raw;
    const speedoRect = rectMap['cluster:speedo'];
    if (!speedoRect) return raw;
    return {
      xPct: clamp(((speedoRect.left - 10) / vw) * 100, 5, 96),
      yPct: clamp((speedoRect.bottom / vh) * 100, 10, 98),
    };
  });

  const podTempPos = $derived.by(() => {
    const raw = { xPct: cfg.clusters.podTemp.x, yPct: cfg.clusters.podTemp.y };
    if (!podTempIsDefault) return raw;
    const speedoRect = rectMap['cluster:speedo'];
    if (!speedoRect) return raw;
    return {
      xPct: clamp(((speedoRect.left - 10) / vw) * 100, 5, 96),
      yPct: clamp(((speedoRect.bottom - 80) / vh) * 100, 10, 98),
    };
  });

  const minimapActive = $derived(
    cfg.minimap.visibility !== 'hidden' &&
      (isEditor || isSettings || cfg.minimap.visibility === 'always' || isInVehicle)
  );

  function isRenderable(id: IndicatorId): boolean {
    if (cfg.indicators[id].showMode === 'hidden') return false;
    // Anti-duplication: hide Health & Armor in Status Bar only while Vitals-on-Map is actively visible
    if (cfg.minimap.vitalsOnMap && minimapActive && (id === 'health' || id === 'armor')) {
      return false;
    }
    // Anti-duplication: hide standalone Fuel widget in both Live & Editor while Speedometer displays Fuel
    if (id === 'fuel' && speedoHasFuel) {
      return false;
    }
    if (isEditor || isSettings) return true;
    if (cfg.cinematicMode) return false;
    return shouldShowIndicator(id);
  }

  const statusLayout = $derived(cfg.clusters.status.direction ?? 'row');
  const isMapDocked = $derived(!cfg.detached && statusLayout === 'map');
  const micInInspired = $derived(!cfg.detached && cfg.style === 'inspired' && !isMapDocked && !statusClusterHidden);

  const visibleStatusIds = $derived<StatusIndicatorId[]>(
    STATUS_ORDER.filter((id) => isRenderable(id))
  );

  const visibleCustomStatuses = $derived(
    hudStore.customStatuses.filter((item) => {
      if (isEditor || isSettings) return true;
      if (cfg.cinematicMode) return false;
      if (item.hideZero && item.value <= 0) return false;
      return true;
    })
  );

  const compassVis = $derived(cfg.compassBar?.visibility ?? 'foot');
  const compassAlwaysMode = $derived(cfg.compassBar?.alwaysMode ?? 'auto');

  const showFootCompass = $derived.by(() => {
    if (compassVis === 'hidden' || compassVis === 'vehicle') return false;
    if (compassVis === 'always' && compassAlwaysMode === 'vehicle') return false;
    if (isEditor || isSettings) return true;
    if (!hudStore.visible || cfg.cinematicMode) return false;
    if (compassVis === 'always' && compassAlwaysMode === 'foot') return true;
    return !isInVehicle;
  });

  const showVehicleCompass = $derived.by(() => {
    if (compassVis === 'hidden' || compassVis === 'foot') return false;
    if (compassVis === 'always' && compassAlwaysMode === 'foot') return false;
    if (isEditor || isSettings) return true;
    if (!hudStore.visible || cfg.cinematicMode) return false;
    if (compassVis === 'always' && compassAlwaysMode === 'vehicle') return true;
    return isInVehicle;
  });

  const showMinimapFrame = $derived.by(() => {
    if (cfg.minimap.visibility === 'hidden') return false;
    if (cfg.cinematicMode && !isEditor) return false;
    if (isEditor || isSettings) return true;
    if (!hudStore.visible) return false;
    if (cfg.minimap.visibility === 'vehicle') return isInVehicle;
    return true;
  });

  // Anti-duplication: suppress Minimap compass ring & street/zone whenever independent Compass Bar covers the current state
  const compassBarCoversCurrentState = $derived.by(() => {
    if (compassVis === 'hidden') return false;
    if (compassVis === 'always') return true;
    if (compassVis === 'foot') return !isInVehicle;
    return isInVehicle;
  });
  const suppressMinimapCompass = $derived(compassBarCoversCurrentState);
  const suppressMinimapStreet = $derived(
    compassBarCoversCurrentState &&
      (cfg.compassBar?.showStreet !== false || cfg.compassBar?.showZone !== false)
  );

  // Derive exact right clearance, bottom baseline & vertical center across circle / square / rectangle
  const mapDockMetrics = $derived.by(() => {
    const shape = cfg.minimap.shape ?? 'circle';
    const boxH = cfg.minimap.height * vh;
    const boxW = boxH * minimapAspect(shape);
    const mapLeftPx = cfg.minimap.x * vw;
    const mapRightPx = mapLeftPx + boxW;
    const mapTopPx = cfg.minimap.y * vh;
    const mapCenterYPx = mapTopPx + boxH / 2;
    const extraRightPx =
      shape === 'circle'
        ? Math.max(36, boxW * 0.14) + 16
        : cfg.minimap.showWaypointPin
          ? 34
          : 22;
    const count = Math.max(1, visibleStatusIds.length);
    const itemH = cfg.style === 'minimal' ? 32 : cfg.style === 'bars' ? 28 : 42;
    const fitGap = count > 1 ? Math.floor((boxH - count * itemH) / (count - 1)) : 0;
    return {
      xPct: clamp(((mapRightPx + extraRightPx) / vw) * 100, 0, 96),
      yPct: clamp((mapCenterYPx / vh) * 100, 6, 94),
      gap: clamp(fitGap, 4, 10),
    };
  });

  const statusVerticalAnchor = $derived<'top' | 'center' | 'bottom'>(isMapDocked ? 'center' : 'bottom');
  const statusXPct = $derived(isMapDocked ? mapDockMetrics.xPct : cfg.clusters.status.x);
  const statusYPct = $derived(
    isMapDocked
      ? mapDockMetrics.yPct
      : cfg.clusters.status.y
  );
  const statusGapPx = $derived(
    isMapDocked
      ? mapDockMetrics.gap
      : cfg.style === 'minimal'
        ? Math.max(12, cfg.clusters.status.gap ?? 8)
        : (cfg.clusters.status.gap ?? 8)
  );
  const barsGridRow = $derived(!isMapDocked && cfg.style === 'bars');

  // Auto-align untouched default Mic & Fuel into one straight bottom-anchored row (Status | Mic | Fuel) across all 15 styles
  const micIsDefault = $derived(
    Math.abs(cfg.clusters.mic.x - 23.5) < 1.5 &&
      (Math.abs(cfg.clusters.mic.y - 96.4) < 1.5 || Math.abs(cfg.clusters.mic.y - 92.2) < 1.5)
  );
  const fuelIsDefault = $derived(
    Math.abs(cfg.clusters.fuel.x - 23.5) < 1.5 &&
      (Math.abs(cfg.clusters.fuel.y - 96.4) < 1.5 || Math.abs(cfg.clusters.fuel.y - 85.4) < 1.5)
  );

  const micPos = $derived.by(() => {
    const raw = { xPct: cfg.clusters.mic.x, yPct: cfg.clusters.mic.y };
    if (!micIsDefault || micInInspired) return raw;
    const baseY = isMapDocked ? cfg.clusters.mic.y : statusYPct;
    if (isMapDocked) {
      return { xPct: cfg.clusters.status.x, yPct: baseY };
    }
    const statusRect = rectMap['cluster:status'];
    if (!statusRect || visibleStatusIds.length === 0) {
      return { xPct: cfg.clusters.status.x, yPct: baseY };
    }
    return {
      xPct: clamp(((statusRect.right + 14) / vw) * 100, 0, 96),
      yPct: baseY,
    };
  });

  const fuelPos = $derived.by(() => {
    const raw = { xPct: cfg.clusters.fuel.x, yPct: cfg.clusters.fuel.y };
    if (!fuelIsDefault) return raw;
    const baseY = isMapDocked ? 96.4 : statusYPct;
    const micVisible = !micInInspired && isRenderable('mic');
    const micRect = micVisible ? rectMap['cluster:mic'] : undefined;
    if (micRect) {
      return {
        xPct: clamp(((micRect.right + 14) / vw) * 100, 0, 96),
        yPct: baseY,
      };
    }
    if (isMapDocked) {
      return { xPct: cfg.clusters.status.x, yPct: baseY };
    }
    const statusRect = rectMap['cluster:status'];
    if (!statusRect || (visibleStatusIds.length === 0 && !micInInspired)) {
      return { xPct: cfg.clusters.status.x, yPct: baseY };
    }
    return {
      xPct: clamp(((statusRect.right + (micInInspired ? 10 : 14)) / vw) * 100, 0, 96),
      yPct: baseY,
    };
  });

  const fuelEffectiveScale = $derived(
    micInInspired && (cfg.indicators.fuel.style ?? cfg.style) === 'inspired'
      ? cfg.clusters.fuel.scale * cfg.indicators.fuel.scale * 0.8
      : cfg.clusters.fuel.scale * cfg.indicators.fuel.scale
  );

  const showStaminaBar = $derived.by(() => {
    const ic = cfg.indicators.stamina;
    if (ic.showMode === 'hidden') return false;
    if (isEditor || isSettings) return true;
    if (cfg.cinematicMode || hudStore.vitals.underwater) return false;
    if (ic.showMode === 'always') return true;
    if (ic.showMode === 'vehicle') return isInVehicle;
    return hudStore.vitals.stamina < ic.threshold;
  });

  const staminaBarPreviewValue = $derived(
    (isEditor || isSettings) && hudStore.vitals.stamina >= 100 ? 68 : hudStore.vitals.stamina
  );

  const staminaBarGhost = $derived(
    (isEditor || isSettings) && (hudStore.vitals.underwater || hudStore.vitals.stamina >= cfg.indicators.stamina.threshold)
  );

  const canvasVisible = $derived(hudStore.visible || isEditor || isSettings);
  const effectiveOpacity = $derived(cfg.cinematicMode && !isEditor ? 0 : cfg.globalOpacity);
</script>

<svelte:window bind:innerWidth={vw} bind:innerHeight={vh} onkeydown={handleEditorKeydown} />

{#if canvasVisible}
  <div
    class="pointer-events-none fixed inset-0 overflow-hidden transition-opacity duration-200"
    style="opacity: {effectiveOpacity};"
  >
    <!-- Click empty canvas to clear active editor selection -->
    {#if isEditor}
      <!-- svelte-ignore a11y_no_static_element_interactions -->
      <div
        class="pointer-events-auto fixed inset-0 z-[4]"
        onpointerdown={() => (selectedId = null)}
      ></div>
    {/if}
    <!-- Snap grid overlay (visible only while dragging in editor mode) -->
    {#if isEditor && cfg.snapToGrid}
      <div
        class="pointer-events-none fixed inset-0 z-10"
        style="
          background-image: radial-gradient(circle, rgb(var(--pulse-accent-rgb) / 0.24) 1px, transparent 1px);
          background-size: {cfg.gridSize}px {cfg.gridSize}px;
        "
      ></div>
    {/if}

    <!-- Subtle alignment guide lines while dragging -->
    {#if isEditor && cfg.showGuides && guides.length > 0}
      {#each guides as guide}
        {#if guide.axis === 'x'}
          <div
            class="pointer-events-none fixed inset-y-0 z-40 w-[1px] bg-cyan/75"
            style="left: {guide.posPx}px;"
          ></div>
        {:else}
          <div
            class="pointer-events-none fixed inset-x-0 z-40 h-[1px] bg-cyan/75"
            style="top: {guide.posPx}px;"
          ></div>
        {/if}
      {/each}
    {/if}

    <!-- Independent Moveable On-Foot Circular Compass Dial (dedicated saved position) -->
    {#if showFootCompass}
      <DraggableWidget
        id="cluster:compassFoot"
        label={hudStore.t('editor.cluster_compass_foot')}
        xPct={cfg.clusters.compassFoot.x}
        yPct={cfg.clusters.compassFoot.y}
        scale={cfg.clusters.compassFoot.scale}
        anchorCenter={true}
        verticalAnchor="top"
        editable={isEditor}
        selected={selectedId === 'cluster:compassFoot'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:compassFoot')}
        onMove={(x, y) => settingsStore.updateClusterPosition('compassFoot', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('compassFoot', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <CompassBar
          compass={hudStore.compass}
          config={cfg.compassBar}
          mode="foot"
          lang={hudStore.lang}
          accentColor={cfg.accentColor}
          opacity={cfg.clusters.compassFoot.opacity}
        />
      </DraggableWidget>
    {/if}

    <!-- Independent Moveable In-Vehicle Frosted Ice Compass Bar (dedicated saved position) -->
    {#if showVehicleCompass}
      <DraggableWidget
        id="cluster:compass"
        label={hudStore.t('editor.cluster_compass_veh')}
        xPct={cfg.clusters.compass.x}
        yPct={cfg.clusters.compass.y}
        scale={cfg.clusters.compass.scale}
        anchorCenter={true}
        verticalAnchor="top"
        editable={isEditor}
        selected={selectedId === 'cluster:compass'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:compass')}
        onMove={(x, y) => settingsStore.updateClusterPosition('compass', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('compass', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <CompassBar
          compass={hudStore.compass}
          config={cfg.compassBar}
          mode="vehicle"
          lang={hudStore.lang}
          accentColor={cfg.accentColor}
          opacity={cfg.clusters.compass.opacity}
        />
      </DraggableWidget>
    {/if}

    <!-- Bottom-center sprint stamina bar (independent draggable widget) -->
    {#if showStaminaBar}
      <DraggableWidget
        id="cluster:stamina"
        label={hudStore.t('editor.cluster_stamina')}
        xPct={cfg.clusters.stamina.x}
        yPct={cfg.clusters.stamina.y}
        scale={cfg.clusters.stamina.scale * cfg.indicators.stamina.scale}
        anchorCenter={true}
        editable={isEditor}
        selected={selectedId === 'cluster:stamina'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:stamina')}
        onMove={(x, y) => settingsStore.updateClusterPosition('stamina', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('stamina', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <StaminaBar
          value={staminaBarPreviewValue}
          color={cfg.indicators.stamina.color}
          opacity={cfg.clusters.stamina.opacity * cfg.indicators.stamina.opacity}
          ghost={staminaBarGhost}
        />
      </DraggableWidget>
    {/if}

    <!-- Minimap overlay frame synced with native GTA radar -->
    <MinimapFrame
      minimap={cfg.minimap}
      {isEditor}
      visible={showMinimapFrame}
      selected={selectedId === 'minimap'}
      suppressCompass={suppressMinimapCompass}
      suppressStreet={suppressMinimapStreet}
      onHide={() => hideSelectedWidget('minimap')}
      onSelect={selectWidget}
      onInteractionStart={recordUndoPoint}
      onGuides={(g) => (guides = g)}
      onRectChange={updateMinimapRect}
      onUnmount={removeRect}
    />

    {#if !cfg.detached}
      <!-- CLUSTERED LAYOUT MODE (default) -->
      {#if !statusClusterHidden && (visibleStatusIds.length > 0 || visibleCustomStatuses.length > 0 || (micInInspired && isRenderable('mic')) || isEditor)}
        <DraggableWidget
          id="cluster:status"
          label={hudStore.t('editor.cluster_status')}
          xPct={statusXPct}
          yPct={statusYPct}
          scale={cfg.clusters.status.scale}
          verticalAnchor={statusVerticalAnchor}
          editable={isEditor}
          locked={isMapDocked}
          selected={selectedId === 'cluster:status'}
          snapToGrid={cfg.snapToGrid}
          gridSize={cfg.gridSize}
          showGuides={cfg.showGuides}
          {siblings}
          onSelect={selectWidget}
          onInteractionStart={recordUndoPoint}
          onHide={() => hideSelectedWidget('cluster:status')}
          onMove={(x, y) => settingsStore.updateClusterPosition('status', x, y)}
          onScale={(s) => settingsStore.updateClusterScale('status', s)}
          onGuides={(g) => (guides = g)}
          onRectChange={updateRect}
        onUnmount={removeRect}
        >
          {#if cfg.style === 'inspired' && !isMapDocked}
            <div class="flex items-end gap-2" style="opacity: {cfg.clusters.status.opacity};">
              <InspiredStatus
                {cfg}
                vitals={hudStore.vitals}
                voice={hudStore.voice}
                showMic={isRenderable('mic')}
                micGhost={(isEditor || isSettings) && !shouldShowIndicator('mic')}
                showRangePips={cfg.indicators.mic.showRangePips === true}
                showStatus={(id) => isRenderable(id)}
                isGhost={(id) => (isEditor || isSettings) && !shouldShowIndicator(id)}
              />
              {#each visibleCustomStatuses as cItem (cItem.id)}
                <CustomStatusHost item={cItem} style={cfg.style} opacity={1} />
              {/each}
            </div>
          {:else}
            <div
              class={barsGridRow ? 'grid grid-cols-3 items-end' : 'flex'}
              style="
                {barsGridRow ? '' : `flex-direction: ${isMapDocked ? 'column' : 'row'}; align-items: ${isMapDocked ? 'center' : 'flex-end'};`}
                gap: {barsGridRow ? 6 : statusGapPx}px;
                opacity: {cfg.clusters.status.opacity};
              "
            >
              {#each visibleStatusIds as id (id)}
                <IndicatorHost
                  {id}
                  style={cfg.indicators[id].style ?? cfg.style}
                  color={cfg.indicators[id].color}
                  opacity={cfg.indicators[id].opacity}
                  scale={cfg.indicators[id].scale}
                  vitals={hudStore.vitals}
                  voice={hudStore.voice}
                  fuel={hudStore.fuel}
                  ghost={(isEditor || isSettings) && !shouldShowIndicator(id)}
                />
              {/each}
              {#each visibleCustomStatuses as cItem (cItem.id)}
                <CustomStatusHost item={cItem} style={cfg.style} opacity={1} />
              {/each}
            </div>
          {/if}
        </DraggableWidget>
      {/if}

      {#if !micInInspired && isRenderable('mic')}
        <DraggableWidget
          id="cluster:mic"
          label={hudStore.t('editor.cluster_mic')}
          xPct={micPos.xPct}
          yPct={micPos.yPct}
          scale={cfg.clusters.mic.scale * cfg.indicators.mic.scale}
          verticalAnchor="bottom"
          editable={isEditor}
          selected={selectedId === 'cluster:mic'}
          snapToGrid={cfg.snapToGrid}
          gridSize={cfg.gridSize}
          showGuides={cfg.showGuides}
          {siblings}
          onSelect={selectWidget}
          onInteractionStart={recordUndoPoint}
          onHide={() => hideSelectedWidget('cluster:mic')}
          onMove={(x, y) => settingsStore.updateClusterPosition('mic', x, y)}
          onScale={(s) => settingsStore.updateClusterScale('mic', s)}
          onGuides={(g) => (guides = g)}
          onRectChange={updateRect}
        onUnmount={removeRect}
        >
          <div style="opacity: {cfg.clusters.mic.opacity};">
            <IndicatorHost
              id="mic"
              style={cfg.indicators.mic.style ?? cfg.style}
              color={cfg.indicators.mic.color}
              opacity={cfg.indicators.mic.opacity}
              vitals={hudStore.vitals}
              voice={hudStore.voice}
              fuel={hudStore.fuel}
              ghost={(isEditor || isSettings) && !shouldShowIndicator('mic')}
              showRangePips={cfg.indicators.mic.showRangePips === true}
            />
          </div>
        </DraggableWidget>
      {/if}

      {#if isRenderable('fuel')}
        <DraggableWidget
          id="cluster:fuel"
          label={hudStore.t('editor.cluster_fuel')}
          xPct={fuelPos.xPct}
          yPct={fuelPos.yPct}
          scale={fuelEffectiveScale}
          verticalAnchor="bottom"
          editable={isEditor}
          selected={selectedId === 'cluster:fuel'}
          snapToGrid={cfg.snapToGrid}
          gridSize={cfg.gridSize}
          showGuides={cfg.showGuides}
          {siblings}
          onSelect={selectWidget}
          onInteractionStart={recordUndoPoint}
          onHide={() => hideSelectedWidget('cluster:fuel')}
          onMove={(x, y) => settingsStore.updateClusterPosition('fuel', x, y)}
          onScale={(s) => settingsStore.updateClusterScale('fuel', s)}
          onGuides={(g) => (guides = g)}
          onRectChange={updateRect}
        onUnmount={removeRect}
        >
          <div style="opacity: {cfg.clusters.fuel.opacity};">
            <IndicatorHost
              id="fuel"
              style={cfg.indicators.fuel.style ?? cfg.style}
              color={cfg.indicators.fuel.color}
              opacity={cfg.indicators.fuel.opacity}
              vitals={hudStore.vitals}
              voice={hudStore.voice}
              fuel={hudStore.fuel}
              ghost={(isEditor || isSettings) && !shouldShowIndicator('fuel')}
            />
          </div>
        </DraggableWidget>
      {/if}
    {:else}
      <!-- DETACHED INDIVIDUAL ICON MODE -->
      {#each allIds as id (id)}
        {#if isRenderable(id)}
          <DraggableWidget
            id={`item:${id}`}
            label={hudStore.t(`indicators.${id}`)}
            xPct={cfg.indicators[id].x}
            yPct={cfg.indicators[id].y}
            scale={cfg.indicators[id].scale}
            editable={isEditor}
            selected={selectedId === `item:${id}`}
            snapToGrid={cfg.snapToGrid}
            gridSize={cfg.gridSize}
            showGuides={cfg.showGuides}
            {siblings}
            onSelect={selectWidget}
            onInteractionStart={recordUndoPoint}
            onHide={() => hideSelectedWidget(`item:${id}`)}
            onMove={(x, y) => settingsStore.updateIndicatorPosition(id, x, y)}
            onScale={(s) => (settingsStore.draft.indicators[id].scale = s)}
            onGuides={(g) => (guides = g)}
            onRectChange={updateRect}
            onUnmount={removeRect}
          >
            <IndicatorHost
              {id}
              style={cfg.indicators[id].style ?? cfg.style}
              color={cfg.indicators[id].color}
              opacity={cfg.indicators[id].opacity}
              vitals={hudStore.vitals}
              voice={hudStore.voice}
              fuel={hudStore.fuel}
              ghost={(isEditor || isSettings) && !shouldShowIndicator(id)}
              showRangePips={id === 'mic' && cfg.indicators.mic.showRangePips === true}
            />
          </DraggableWidget>
        {/if}
      {/each}
    {/if}

    <!-- Moveable Player Info Cluster (top-right by default, supports Masonry / Stack / Card / Minimal) -->
    {#if showPlayerInfo}
      <DraggableWidget
        id="cluster:playerInfo"
        label={hudStore.t('editor.cluster_playerinfo')}
        xPct={cfg.clusters.playerInfo.x}
        yPct={cfg.clusters.playerInfo.y}
        scale={cfg.clusters.playerInfo.scale}
        anchorRight={playerInfoAnchorRight}
        anchorCenter={playerInfoAnchorCenter}
        verticalAnchor="top"
        editable={isEditor}
        selected={selectedId === 'cluster:playerInfo'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:playerInfo')}
        onMove={(x, y) => settingsStore.updateClusterPosition('playerInfo', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('playerInfo', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <div style="opacity: {cfg.clusters.playerInfo.opacity};">
          <PlayerInfoHud
            info={hudStore.playerInfo}
            config={cfg.playerInfo}
            clockMode={cfg.clockMode}
            palette={playerInfoPalette}
            deltas={hudStore.balanceDeltas}
            preview={isEditor || isSettings}
          />
        </div>
      </DraggableWidget>
    {/if}

    <!-- Moveable Active Weapon & Ammo Widget (auto-docks cleanly beneath Player Info until dragged) -->
    {#if showWeaponHud}
      <DraggableWidget
        id="cluster:weapon"
        label={hudStore.t('editor.cluster_weapon')}
        xPct={weaponPos.xPct}
        yPct={weaponPos.yPct}
        scale={cfg.clusters.weapon.scale}
        anchorRight={playerInfoAnchorRight}
        anchorCenter={playerInfoAnchorCenter}
        verticalAnchor="top"
        editable={isEditor}
        selected={selectedId === 'cluster:weapon'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:weapon')}
        onMove={(x, y) => settingsStore.updateClusterPosition('weapon', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('weapon', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <div style="opacity: {cfg.clusters.weapon.opacity};">
          <WeaponHud
            weapon={hudStore.weapon}
            config={cfg.playerInfo}
            palette={playerInfoPalette}
            preview={isEditor || isSettings}
          />
        </div>
      </DraggableWidget>
    {/if}

    <!-- Moveable LFA Speedometer Cluster (bottom-right by default) -->
    {#if showSpeedo}
      <DraggableWidget
        id="cluster:speedo"
        label={hudStore.t('editor.cluster_speedo')}
        xPct={cfg.clusters.speedo.x}
        yPct={cfg.clusters.speedo.y}
        scale={cfg.clusters.speedo.scale}
        anchorRight={true}
        verticalAnchor="bottom"
        editable={isEditor}
        selected={selectedId === 'cluster:speedo'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:speedo')}
        onMove={(x, y) => settingsStore.updateClusterPosition('speedo', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('speedo', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <div style="opacity: {cfg.clusters.speedo.opacity};">
          <SpeedoHost
            vehicle={speedoDisplayVehicle}
            speedo={cfg.speedo}
            modelOverride={liveSpeedoPreview?.model}
            clockMode={cfg.clockMode}
            compass={hudStore.compass}
            accentColor={cfg.accentColor}
            crashSeq={cfg.speedo.crashPulse ? hudStore.crashSeq : 0}
          />
        </div>
      </DraggableWidget>
    {/if}

    <!-- Independent Moveable 5-Pod Fuel & Temp Satellite Pods (active only when 5-Pod model is selected) -->
    {#if showMiataPods && cfg.speedo.showFuel}
      <DraggableWidget
        id="cluster:podFuel"
        label={hudStore.t('editor.cluster_pod_fuel')}
        xPct={podFuelPos.xPct}
        yPct={podFuelPos.yPct}
        scale={cfg.clusters.podFuel.scale}
        anchorRight={true}
        verticalAnchor="bottom"
        editable={isEditor}
        selected={selectedId === 'cluster:podFuel'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:podFuel')}
        onMove={(x, y) => settingsStore.updateClusterPosition('podFuel', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('podFuel', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <div style="opacity: {cfg.clusters.podFuel.opacity};">
          <MiataMiniPod kind="fuel" vehicle={speedoDisplayVehicle} speedo={cfg.speedo} />
        </div>
      </DraggableWidget>
    {/if}

    {#if showMiataPods && !cfg.clusters.podTemp.hidden}
      <DraggableWidget
        id="cluster:podTemp"
        label={hudStore.t('editor.cluster_pod_temp')}
        xPct={podTempPos.xPct}
        yPct={podTempPos.yPct}
        scale={cfg.clusters.podTemp.scale}
        anchorRight={true}
        verticalAnchor="bottom"
        editable={isEditor}
        selected={selectedId === 'cluster:podTemp'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:podTemp')}
        onMove={(x, y) => settingsStore.updateClusterPosition('podTemp', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('podTemp', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <div style="opacity: {cfg.clusters.podTemp.opacity};">
          <MiataMiniPod kind="temp" vehicle={speedoDisplayVehicle} speedo={cfg.speedo} />
        </div>
      </DraggableWidget>
    {/if}

    <!-- Independent Moveable Digital Pressure Telemetry Pop-up (default above speedometer, draggable in /hudedit) -->
    {#if showTelemetryPod}
      <DraggableWidget
        id="cluster:telemetry"
        label={hudStore.t('editor.cluster_telemetry')}
        xPct={cfg.clusters.telemetry.x}
        yPct={cfg.clusters.telemetry.y}
        scale={cfg.clusters.telemetry.scale}
        anchorRight={true}
        verticalAnchor="bottom"
        editable={isEditor}
        selected={selectedId === 'cluster:telemetry'}
        snapToGrid={cfg.snapToGrid}
        gridSize={cfg.gridSize}
        showGuides={cfg.showGuides}
        {siblings}
        onSelect={selectWidget}
        onInteractionStart={recordUndoPoint}
        onHide={() => hideSelectedWidget('cluster:telemetry')}
        onMove={(x, y) => settingsStore.updateClusterPosition('telemetry', x, y)}
        onScale={(s) => settingsStore.updateClusterScale('telemetry', s)}
        onGuides={(g) => (guides = g)}
        onRectChange={updateRect}
        onUnmount={removeRect}
      >
        <div style="opacity: {cfg.clusters.telemetry.opacity};">
          <SpeedoTelemetryPod
            pops={hudStore.tripPops}
            unit={cfg.speedo.unit ?? hudStore.vehicle.unit ?? 'kmh'}
            numFont={cfg.speedo.numFont}
            accentColor={cfg.accentColor}
            editorPreview={isEditor}
          />
        </div>
      </DraggableWidget>
    {/if}

    <!-- Crash impact screen-edge vignette (pure radial gradient, zero CSS shadow) -->
    {#if hudStore.crashSeq > 0 && cfg.speedo.crashPulse}
      {#key `crash-${hudStore.crashSeq}`}
        <div
          class="animate-crash-flash pointer-events-none fixed inset-0 z-30"
          style="background: radial-gradient(circle at 50% 50%, rgba(239,68,68,0) 56%, rgba(239,68,68,{(0.22 + hudStore.crashForce * 0.28).toFixed(2)}) 100%);"
        ></div>
      {/key}
    {/if}
  </div>
{/if}
