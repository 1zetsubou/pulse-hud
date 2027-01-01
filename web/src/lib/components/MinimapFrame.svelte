<script lang="ts">
  import PulseIcon from './icons/PulseIcon.svelte';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { settingsStore } from '$lib/stores/settings.svelte';
  import { clamp, minimapAspect } from '$lib/defaults';
  import type { GuideLine, MinimapConfig } from '$lib/types';

  interface Props {
    minimap: MinimapConfig;
    isEditor: boolean;
    visible: boolean;
    selected?: boolean;
    suppressCompass?: boolean;
    suppressStreet?: boolean;
    onHide?: () => void;
    onSelect?: (id: string) => void;
    onInteractionStart?: () => void;
    onGuides?: (guides: GuideLine[]) => void;
    onRectChange?: (id: string, rect: { left: number; top: number; right: number; bottom: number }) => void;
    onUnmount?: (id: string) => void;
  }

  let {
    minimap,
    isEditor,
    visible,
    selected = false,
    suppressCompass = false,
    suppressStreet = false,
    onHide,
    onSelect,
    onInteractionStart,
    onGuides,
    onRectChange,
    onUnmount,
  }: Props = $props();

  let dragging = $state(false);
  let resizing = $state(false);
  let boxW = $state(200);
  let boxH = $state(200);
  let startX = 0;
  let startY = 0;
  let origX = 0;
  let origY = 0;
  let origH = 0;
  let historyCommitted = false;

  const shape = $derived(minimap.shape ?? 'circle');
  const isCircle = $derived(shape === 'circle');
  const effectiveShowCompass = $derived(minimap.showCompass && !suppressCompass);
  const effectiveShowStreet = $derived(minimap.showStreet && !suppressStreet);
  const aspect = $derived(minimapAspect(shape));
  const frameRadiusPx = $derived(clamp(Math.round(minimap.borderRadius ?? 12), 0, 24));

  const heading = $derived(hudStore.compass.heading);
  const wp = $derived(hudStore.compass);
  const showArmorArc = $derived(hudStore.vitals.armor > 0 || isEditor);
  const healthPct = $derived(clamp(hudStore.vitals.health, 0, 100));
  const armorPct = $derived(clamp(hudStore.vitals.armor, 0, 100));
  const healthLow = $derived(healthPct <= 25);
  const healthWarn = $derived(healthPct <= 50 && healthPct > 25);
  const healthColor = $derived(
    healthLow ? '#ff4d5e' : healthWarn ? '#ffb830' : settingsStore.active.indicators.health.color
  );
  const armorColor = $derived(settingsStore.active.indicators.armor.color);
  const streetLine = $derived(
    wp.street && wp.crossing && wp.crossing !== wp.street
      ? `${wp.street} / ${wp.crossing}`
      : wp.street || wp.crossing
  );
  const locationOffsetPx = $derived(
    isCircle ? (minimap.vitalsOnMap ? 36 : 22) : minimap.vitalsOnMap ? 16 : 10
  );

  // Exact SVG geometry on viewBox 0 0 260 260 (inset -17% => 134% container width):
  // aperture = 95.4..99.6 double white bezel, outward ticks end at 107.2,
  // N arrow flag orbits at r=109 (41.92%), E/S/W letters orbit cleanly outside ticks at r=115 (44.23%),
  // curved bottom vitals arcs sit cleanly outside at r=124 (zero overlap).
  const ORBIT_PCT = 41.92;
  const LETTER_ORBIT_PCT = 44.23;

  const HP_SPLIT = 'M119.19 253.53 A124 124 0 0 1 24.85 195.71';
  const AR_SPLIT = 'M140.81 253.53 A124 124 0 0 0 235.15 195.71';
  const HP_FULL = 'M35.01 209.70 A124 124 0 0 0 224.99 209.70';

  const cardinals: { label: string; deg: number; isNorth?: boolean }[] = [
    { label: 'N', deg: 0, isNorth: true },
    { label: 'E', deg: 90 },
    { label: 'S', deg: 180 },
    { label: 'W', deg: 270 },
  ];

  // 8 crisp outward compass ticks (4 cardinal + 4 intercardinal)
  const ticks = Array.from({ length: 8 }, (_, i) => {
    const deg = i * 45;
    const isMajor = i % 2 === 0;
    const rad = (deg * Math.PI) / 180;
    const r1 = 99.6;
    const r2 = isMajor ? 107.2 : 104.2;
    return {
      isMajor,
      x1: Number((130 + Math.sin(rad) * r1).toFixed(2)),
      y1: Number((130 - Math.cos(rad) * r1).toFixed(2)),
      x2: Number((130 + Math.sin(rad) * r2).toFixed(2)),
      y2: Number((130 - Math.cos(rad) * r2).toFixed(2)),
    };
  });

  function edgeStyle(degOffset: number, radiusPct = ORBIT_PCT): string {
    const rad = (((degOffset + heading) % 360) * Math.PI) / 180;
    const dx = Math.sin(rad);
    const dy = -Math.cos(rad);
    if (isCircle) {
      return `left: ${50 + dx * radiusPct}%; top: ${50 + dy * radiusPct}%;`;
    }

    // Exact ray-to-rounded-rectangle intersection matching CSS borderRadius centerline
    const w = boxW > 4 ? boxW : 200 * aspect;
    const h = boxH > 4 ? boxH : 200;
    const hw = Math.max(1, w / 2 - 0.7);
    const hh = Math.max(1, h / 2 - 0.7);
    const r = Math.min(Math.max(0, frameRadiusPx - 0.7), hw, hh);

    const ax = Math.abs(dx);
    const ay = Math.abs(dy);
    const txMax = ax > 1e-6 ? hw / ax : Infinity;
    const tyMax = ay > 1e-6 ? hh / ay : Infinity;
    const tRect = Math.min(txMax, tyMax);
    let px = ax * tRect;
    let py = ay * tRect;

    const cx = Math.max(0, hw - r);
    const cy = Math.max(0, hh - r);
    if (px > cx && py > cy) {
      const b = ax * cx + ay * cy;
      const disc = Math.max(0, b * b - (cx * cx + cy * cy - r * r));
      const tCorner = b + Math.sqrt(disc);
      px = ax * tCorner;
      py = ay * tCorner;
    }

    const x = (dx < 0 ? -1 : 1) * px;
    const y = (dy < 0 ? -1 : 1) * py;
    return `left: ${50 + (x / w) * 100}%; top: ${50 + (y / h) * 100}%;`;
  }

  function emitRect() {
    if (!onRectChange) return;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const boxH = minimap.height * vh;
    const boxW = boxH * aspect;
    onRectChange('minimap', {
      left: minimap.x * vw,
      top: minimap.y * vh,
      right: minimap.x * vw + boxW,
      bottom: minimap.y * vh + boxH,
    });
  }

  $effect(() => {
    void minimap.x;
    void minimap.y;
    void minimap.height;
    void aspect;
    void boxW;
    void boxH;
    void isEditor;
    if (visible) {
      emitRect();
    } else {
      onUnmount?.('minimap');
    }
  });

  $effect(() => {
    return () => {
      onUnmount?.('minimap');
    };
  });

  function startDrag(e: PointerEvent) {
    if (!isEditor || e.button !== 0) return;
    e.preventDefault();
    e.stopPropagation();
    onSelect?.('minimap');
    dragging = true;
    historyCommitted = false;
    startX = e.clientX;
    startY = e.clientY;
    origX = minimap.x;
    origY = minimap.y;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
  }

  function startResize(e: PointerEvent) {
    if (!isEditor || e.button !== 0) return;
    e.preventDefault();
    e.stopPropagation();
    onSelect?.('minimap');
    resizing = true;
    historyCommitted = false;
    startX = e.clientX;
    startY = e.clientY;
    origH = minimap.height;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
  }

  function handleMove(e: PointerEvent) {
    const vw = Math.max(window.innerWidth, 1);
    const vh = Math.max(window.innerHeight, 1);
    const cfg = settingsStore.active;

    if (dragging) {
      if (!historyCommitted && (Math.abs(e.clientX - startX) > 1 || Math.abs(e.clientY - startY) > 1)) {
        historyCommitted = true;
        onInteractionStart?.();
      }
      const boxH = minimap.height * vh;
      const boxW = boxH * aspect;
      let nextPxX = origX * vw + (e.clientX - startX);
      let nextPxY = origY * vh + (e.clientY - startY);
      const guides: GuideLine[] = [];

      if (cfg.snapToGrid) {
        const g = Math.max(4, cfg.gridSize);
        nextPxX = Math.round(nextPxX / g) * g;
        nextPxY = Math.round(nextPxY / g) * g;
      }

      if (cfg.showGuides) {
        const midX = vw / 2;
        const midY = vh / 2;
        if (Math.abs(nextPxX + boxW / 2 - midX) < 8) {
          nextPxX = midX - boxW / 2;
          guides.push({ axis: 'x', posPx: midX });
        }
        if (Math.abs(nextPxY + boxH / 2 - midY) < 8) {
          nextPxY = midY - boxH / 2;
          guides.push({ axis: 'y', posPx: midY });
        }
      }

      onGuides?.(guides);
      const wNorm = boxW / vw;
      const nextX = clamp(nextPxX / vw, 0, Math.max(0, 1 - wNorm));
      const nextY = clamp(nextPxY / vh, 0, Math.max(0, 1 - minimap.height));
      settingsStore.updateMinimapRect({ x: nextX, y: nextY });
      emitRect();
    } else if (resizing) {
      if (!historyCommitted && (Math.abs(e.clientX - startX) > 1 || Math.abs(e.clientY - startY) > 1)) {
        historyCommitted = true;
        onInteractionStart?.();
      }
      const delta = (e.clientX - startX + (e.clientY - startY)) / (2 * vh);
      const nextH = clamp(origH + delta, 0.10, 0.32);
      settingsStore.updateMinimapRect({ height: nextH });
      emitRect();
    }
  }

  function handleUp() {
    if (dragging || resizing) {
      dragging = false;
      resizing = false;
      onGuides?.([]);
      emitRect();
    }
  }
</script>

{#if visible}
  <!-- svelte-ignore a11y_no_static_element_interactions -->
  <div
    bind:clientWidth={boxW}
    bind:clientHeight={boxH}
    class="fixed transition-opacity duration-200 {isEditor ? 'pointer-events-auto cursor-move' : 'pointer-events-none'}"
    style="
      left: {minimap.x * 100}vw;
      top: {minimap.y * 100}vh;
      width: {minimap.height * aspect * 100}vh;
      height: {minimap.height * 100}vh;
      opacity: 1;
      z-index: {isEditor ? 35 : 5};
    "
    onpointerdown={startDrag}
    onpointermove={handleMove}
    onpointerup={handleUp}
    onpointercancel={handleUp}
  >
    {#if isCircle}
      <!-- Unified circular vector bezel + compass ticks + curved bottom vitals arcs -->
      <svg
        class="pointer-events-none absolute inset-[-17%] h-[134%] w-[134%] overflow-visible"
        viewBox="0 0 260 260"
        fill="none"
        aria-hidden="true"
      >
        {#if minimap.showFrame || isEditor}
          <g style="opacity: {isEditor ? 1 : minimap.frameOpacity};">
            <!-- Rotating outward compass tick notches (suppressed automatically when top Compass Bar is active) -->
            {#if effectiveShowCompass}
              <g style="transform-origin: 130px 130px; transform: rotate({heading}deg);">
                {#each ticks as t}
                  <line
                    x1={t.x1}
                    y1={t.y1}
                    x2={t.x2}
                    y2={t.y2}
                    stroke="rgba(13, 16, 22, 0.72)"
                    stroke-width={t.isMajor ? '3.4' : '2.8'}
                    stroke-linecap="round"
                  />
                  <line
                    x1={t.x1}
                    y1={t.y1}
                    x2={t.x2}
                    y2={t.y2}
                    stroke="rgba(247, 248, 250, 0.94)"
                    stroke-width={t.isMajor ? '1.6' : '1.2'}
                    stroke-linecap="round"
                  />
                {/each}
              </g>
            {/if}

            <!-- Crisp double white bezel ring over dark backing (flat, zero shadow) -->
            <circle cx="130" cy="130" r="97.5" stroke="rgba(13, 16, 22, 0.72)" stroke-width="5.6" />
            <circle cx="130" cy="130" r="99.6" stroke="rgba(247, 248, 250, 0.94)" stroke-width="1.3" />
            <circle
              cx="130"
              cy="130"
              r="95.4"
              stroke={isEditor ? 'rgb(var(--pulse-accent-rgb) / 0.9)' : 'rgba(247, 248, 250, 0.94)'}
              stroke-width={isEditor ? '1.6' : '1.2'}
              stroke-dasharray={isEditor ? '5 4' : 'none'}
            />
          </g>
        {/if}

        <!-- Curved bottom Health & Armor arcs hugging cleanly outside the compass ring -->
        {#if minimap.vitalsOnMap}
          {#if showArmorArc}
            <path d={HP_SPLIT} stroke="rgba(13, 16, 22, 0.78)" stroke-width="7.6" stroke-linecap="round" />
            <path d={HP_SPLIT} stroke="rgba(255, 255, 255, 0.14)" stroke-width="4.4" stroke-linecap="round" />
            <path
              d={HP_SPLIT}
              stroke={healthColor}
              stroke-width="4.4"
              stroke-linecap="round"
              pathLength="100"
              stroke-dasharray="100"
              stroke-dashoffset={100 - healthPct}
              class={healthLow && !isEditor ? 'animate-pulse-warn' : ''}
              style="transition: stroke-dashoffset 300ms cubic-bezier(0.22, 1, 0.36, 1), stroke 260ms ease;"
            />

            <path d={AR_SPLIT} stroke="rgba(13, 16, 22, 0.78)" stroke-width="7.6" stroke-linecap="round" />
            <path d={AR_SPLIT} stroke="rgba(255, 255, 255, 0.14)" stroke-width="4.4" stroke-linecap="round" />
            <path
              d={AR_SPLIT}
              stroke={armorColor}
              stroke-width="4.4"
              stroke-linecap="round"
              pathLength="100"
              stroke-dasharray="100"
              stroke-dashoffset={100 - armorPct}
              style="transition: stroke-dashoffset 300ms cubic-bezier(0.22, 1, 0.36, 1), stroke 260ms ease;"
            />
          {:else}
            <path d={HP_FULL} stroke="rgba(13, 16, 22, 0.78)" stroke-width="7.6" stroke-linecap="round" />
            <path d={HP_FULL} stroke="rgba(255, 255, 255, 0.14)" stroke-width="4.4" stroke-linecap="round" />
            <path
              d={HP_FULL}
              stroke={healthColor}
              stroke-width="4.4"
              stroke-linecap="round"
              pathLength="100"
              stroke-dasharray="100"
              stroke-dashoffset={100 - healthPct}
              class={healthLow && !isEditor ? 'animate-pulse-warn' : ''}
              style="transition: stroke-dashoffset 300ms cubic-bezier(0.22, 1, 0.36, 1), stroke 260ms ease;"
            />
          {/if}
        {/if}
      </svg>
    {:else}
      <!-- Clean flat modern Square / Rectangle frame (zero blur, zero shadow, synced borderRadius) -->
      {#if minimap.showFrame || isEditor}
        {#if !isEditor}
          <div
            class="pointer-events-none absolute inset-[-2px]"
            style="border: 2px solid rgba(13, 16, 22, 0.78); border-radius: {frameRadiusPx + 2}px; opacity: {minimap.frameOpacity};"
          ></div>
        {/if}
        <div
          class="pointer-events-none absolute inset-0"
          style="
            opacity: {isEditor ? 1 : minimap.frameOpacity};
            border-radius: {frameRadiusPx}px;
            border: {isEditor ? '1.8px dashed rgb(var(--pulse-accent-rgb) / 0.9)' : '1.4px solid rgba(255, 255, 255, 0.24)'};
          "
        ></div>
      {/if}

      <!-- Slim flat Health & Armor bars cleanly below Square / Rectangle frame (zero blur for FiveM CEF) -->
      {#if minimap.vitalsOnMap}
        <div class="pointer-events-none absolute inset-x-0 top-[calc(100%+7px)] flex gap-[5px]">
          <div
            class="relative h-[4px] flex-1 overflow-hidden rounded-full"
            style="background: rgba(13, 16, 22, 0.72);"
          >
            <div class="absolute inset-0 bg-white/[0.16]"></div>
            <div
              class="absolute inset-y-0 left-0 rounded-full {healthLow && !isEditor ? 'animate-pulse-warn' : ''}"
              style="width: {healthPct}%; background: {healthColor}; transition: width 300ms cubic-bezier(0.22, 1, 0.36, 1), background-color 260ms ease;"
            ></div>
          </div>

          {#if showArmorArc}
            <div
              class="relative h-[4px] flex-1 overflow-hidden rounded-full"
              style="background: rgba(13, 16, 22, 0.72);"
            >
              <div class="absolute inset-0 bg-white/[0.16]"></div>
              <div
                class="absolute inset-y-0 left-0 rounded-full"
                style="width: {armorPct}%; background: {armorColor}; transition: width 300ms cubic-bezier(0.22, 1, 0.36, 1), background-color 260ms ease;"
              ></div>
            </div>
          {/if}
        </div>
      {/if}
    {/if}

    <!-- Numeric real-world azimuth readout above circular compass ring (0°=N, 90°=E, 180°=S, 270°=W) -->
    {#if isCircle && effectiveShowCompass && !isEditor}
      <div
        class="pointer-events-none absolute left-1/2 -top-[28px] -translate-x-1/2 tabular-nums text-[#f7f8fa] select-none"
        style="font-family: 'Barlow Condensed Status', Inter, sans-serif; font-size: 14px; font-weight: 800; font-style: italic; line-height: 1; letter-spacing: 0.02em;"
      >
        {Math.round((((360 - heading) % 360) + 360) % 360) % 360}°
      </div>
    {/if}

    <!-- Rotating upright N arrow flag & E/S/W cardinal letters -->
    {#if effectiveShowCompass}
      <div class="pointer-events-none absolute {isCircle ? 'inset-[-17%] h-[134%] w-[134%]' : 'inset-0'}">
        {#each cardinals as c}
          {#if c.isNorth && isCircle}
            <span
              class="absolute flex h-[20px] w-[18px] -translate-x-1/2 -translate-y-1/2 items-center justify-center bg-[#f8f7f1] pb-[2px] text-canvas select-none"
              style="{edgeStyle(c.deg, ORBIT_PCT)} clip-path: polygon(0% 0%, 100% 0%, 100% 68%, 50% 100%, 0% 68%); transform: translate(-50%, -50%) rotate({heading}deg);"
            >
              <span
                class="leading-none"
                style="transform: rotate({-heading}deg); font-family: 'Barlow Condensed Status', Inter, sans-serif; font-size: 12px; font-weight: 800; font-style: italic;"
              >
                {c.label}
              </span>
            </span>
          {:else}
            <span
              class="absolute flex -translate-x-1/2 -translate-y-1/2 items-center justify-center leading-none select-none {c.isNorth
                ? 'h-[19px] w-[19px] rounded-full bg-[#f8f7f1] text-[10px] font-bold text-canvas'
                : isCircle
                  ? 'text-ink'
                  : 'h-[17px] w-[17px] rounded-full border border-white/15 bg-canvas/90 text-[9.5px] font-bold text-ink'}"
              style="{edgeStyle(c.deg, isCircle ? LETTER_ORBIT_PCT : ORBIT_PCT)}{isCircle && !c.isNorth
                ? " font-family: 'Barlow Condensed Status', Inter, sans-serif; font-size: 13.5px; font-weight: 800; font-style: italic;"
                : ''}"
            >
              {c.label}
            </span>
          {/if}
        {/each}
      </div>
    {/if}

    <!-- Purple waypoint pin riding compass orbit / box perimeter with plain frosted-ice distance badge beneath -->
    {#if minimap.showWaypointPin && wp.waypointActive && wp.waypointOffRadar}
      <div
        class="pointer-events-none absolute z-20 {isCircle ? 'inset-[-17%] h-[134%] w-[134%]' : 'inset-0'}"
        aria-hidden="true"
      >
        <span
          class="absolute flex h-[19px] w-[19px] -translate-x-1/2 -translate-y-1/2 items-center justify-center rounded-full border border-white/25 bg-canvas/90 text-[#a44cf2]"
          style={edgeStyle(wp.waypointBearing)}
        >
          <PulseIcon name="pin" size={11} />
          {#if wp.waypointDistance > 0 && !isEditor}
            <span
              class="absolute left-1/2 top-[calc(100%+3px)] -translate-x-1/2 whitespace-nowrap rounded-full border border-white/25 px-[6px] py-[2.5px] font-sans text-[9.5px] font-semibold leading-none tracking-[-0.01em] tabular-nums text-white"
              style="background: rgba(14, 22, 34, 0.86);"
            >
              {wp.waypointDistance}{wp.waypointUnit}
            </span>
          {/if}
        </span>
      </div>
    {/if}

    <!-- Compact Zone & Street Name below minimap (pure bold text, no pill, flat zero shadow) -->
    {#if effectiveShowStreet && !isEditor && (wp.zone || streetLine)}
      <div
        class="pointer-events-none absolute left-1/2 z-10 flex w-max max-w-[240px] -translate-x-1/2 flex-col items-center text-center uppercase select-none"
        style="
          top: calc(100% + {locationOffsetPx}px);
          font-family: 'Barlow Condensed Status', Inter, sans-serif;
        "
      >
        {#if wp.zone}
          <span class="max-w-full truncate text-[13.5px] font-extrabold italic leading-[1.06] tracking-[0.03em] text-[#f7f8fa]">
            {wp.zone}
          </span>
        {/if}
        {#if streetLine}
          <span class="max-w-full truncate text-[12px] font-extrabold italic leading-[1.06] tracking-[0.03em] text-[#e2e8f0]">
            {streetLine}
          </span>
        {/if}
      </div>
    {/if}

    {#if isEditor}
      <div
        class="pointer-events-none absolute inset-0 flex flex-col items-center justify-center gap-1 border {selected || dragging || resizing
          ? 'border-cyan'
          : 'border-transparent'} {isCircle ? 'rounded-full' : ''}"
        style="background: rgba(13, 16, 22, {selected || dragging || resizing ? '0.32' : '0.24'});{isCircle ? '' : ` border-radius: ${frameRadiusPx}px;`}"
      >
        <div class="flex items-center gap-1">
          <span
            class="inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[10px] font-semibold tracking-wide {selected || dragging || resizing
              ? 'border-cyan bg-cyan text-canvas'
              : 'border-cyan/30 bg-panel/90 text-cyan'}"
          >
            <PulseIcon name="pin" size={10} />
            {hudStore.t('editor.minimap_box')}
          </span>
          {#if onHide}
            <button
              type="button"
              class="pointer-events-auto inline-flex h-[19px] w-[19px] items-center justify-center rounded-full border border-white/15 bg-panel/95 text-secondary transition-colors hover:border-bad/60 hover:bg-bad/25 hover:text-bad"
              title={hudStore.t('editor.hide_widget')}
              aria-label={hudStore.t('editor.hide_widget')}
              onpointerdown={(e) => e.stopPropagation()}
              onclick={(e) => {
                e.stopPropagation();
                onHide();
              }}
            >
              <PulseIcon name="eye-off" size={10} />
            </button>
          {/if}
        </div>
        <span class="rounded-full bg-panel/85 px-2 py-0.5 font-mono text-[9px] tabular-nums text-secondary border border-white/10">
          {isCircle ? `Ø ${Math.round(minimap.height * 100)}%` : `${hudStore.t(`minimap.shape_${shape}`)} · ${Math.round(minimap.height * 100)}%`}
        </span>
        {#if dragging || resizing || selected}
          <span class="rounded-full bg-panel/95 px-2 py-0.5 font-mono text-[8.5px] font-semibold tabular-nums text-ink border border-white/15">
            X {(minimap.x * 100).toFixed(1)}% · Y {(minimap.y * 100).toFixed(1)}%
          </span>
        {/if}
      </div>

      <!-- Bottom-right proportional resize handle -->
      <div
        class="absolute -bottom-[6px] -right-[6px] z-30 h-[11px] w-[11px] cursor-nwse-resize rounded-sm border-2 border-canvas bg-cyan"
        onpointerdown={startResize}
        onpointermove={handleMove}
        onpointerup={handleUp}
        onpointercancel={handleUp}
      ></div>
    {/if}
  </div>
{/if}
