<script lang="ts">
  import type { Snippet } from 'svelte';
  import PulseIcon from './icons/PulseIcon.svelte';
  import { clamp } from '$lib/defaults';
  import { hudStore } from '$lib/stores/hud.svelte';
  import type { GuideLine, RectPx } from '$lib/types';

  interface Props {
    id: string;
    label: string;
    xPct: number;
    yPct: number;
    scale?: number;
    anchorCenter?: boolean;
    anchorRight?: boolean;
    verticalAnchor?: 'top' | 'center' | 'bottom';
    editable: boolean;
    locked?: boolean;
    selected?: boolean;
    snapToGrid?: boolean;
    gridSize?: number;
    showGuides?: boolean;
    siblings?: RectPx[];
    onMove: (xPct: number, yPct: number) => void;
    onScale?: (scale: number) => void;
    onHide?: () => void;
    onSelect?: (id: string) => void;
    onInteractionStart?: () => void;
    onGuides?: (guides: GuideLine[]) => void;
    onRectChange?: (rect: RectPx) => void;
    onUnmount?: (id: string) => void;
    children: Snippet;
  }

  let {
    id,
    label,
    xPct,
    yPct,
    scale = 1,
    anchorCenter = false,
    anchorRight = false,
    verticalAnchor = 'top',
    editable,
    locked = false,
    selected = false,
    snapToGrid = true,
    gridSize = 12,
    showGuides = true,
    siblings = [],
    onMove,
    onScale,
    onHide,
    onSelect,
    onInteractionStart,
    onGuides,
    onRectChange,
    onUnmount,
    children,
  }: Props = $props();

  let el: HTMLDivElement | undefined = $state();
  let dragging = $state(false);
  let resizing = $state(false);
  let hovered = $state(false);
  let dragStartX = 0;
  let dragStartY = 0;
  let origLeftPx = 0;
  let origTopPx = 0;
  let origScale = 1;
  let historyCommitted = false;

  const SNAP_TOLERANCE = 6;

  function reportRect() {
    if (!el || !onRectChange) return;
    const r = el.getBoundingClientRect();
    onRectChange({
      id,
      left: r.left,
      top: r.top,
      right: r.right,
      bottom: r.bottom,
      cx: r.left + r.width / 2,
      cy: r.top + r.height / 2,
    });
  }

  $effect(() => {
    // Re-report bounds whenever position/scale/editable changes
    void xPct;
    void yPct;
    void scale;
    void editable;
    if (el) {
      queueMicrotask(reportRect);
    }
  });

  $effect(() => {
    const widgetId = id;
    return () => {
      onUnmount?.(widgetId);
    };
  });

  function startDrag(e: PointerEvent) {
    if (!editable || e.button !== 0 || !el) return;
    e.preventDefault();
    e.stopPropagation();
    onSelect?.(id);
    if (locked) return;
    dragging = true;
    historyCommitted = false;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    dragStartX = e.clientX;
    dragStartY = e.clientY;
    const rect = el.getBoundingClientRect();
    origLeftPx = anchorRight
      ? (xPct / 100) * vw - rect.width
      : anchorCenter
        ? (xPct / 100) * vw - rect.width / 2
        : (xPct / 100) * vw;
    origTopPx =
      verticalAnchor === 'bottom'
        ? (yPct / 100) * vh - rect.height
        : verticalAnchor === 'center'
          ? (yPct / 100) * vh - rect.height / 2
          : (yPct / 100) * vh;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
  }

  function startResize(e: PointerEvent) {
    if (!editable || locked || !onScale || e.button !== 0) return;
    e.preventDefault();
    e.stopPropagation();
    onSelect?.(id);
    resizing = true;
    historyCommitted = false;
    dragStartX = e.clientX;
    dragStartY = e.clientY;
    origScale = scale;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
  }

  function handleMove(e: PointerEvent) {
    const vw = Math.max(window.innerWidth, 1);
    const vh = Math.max(window.innerHeight, 1);

    if (dragging && el) {
      if (!historyCommitted && (Math.abs(e.clientX - dragStartX) > 1 || Math.abs(e.clientY - dragStartY) > 1)) {
        historyCommitted = true;
        onInteractionStart?.();
      }
      const rect = el.getBoundingClientRect();
      let left = origLeftPx + (e.clientX - dragStartX);
      let top = origTopPx + (e.clientY - dragStartY);

      if (snapToGrid) {
        const g = Math.max(4, gridSize);
        left = Math.round(left / g) * g;
        top = Math.round(top / g) * g;
      }

      const guides: GuideLine[] = [];
      if (showGuides) {
        const cx = left + rect.width / 2;
        const cy = top + rect.height / 2;
        const midX = vw / 2;
        const midY = vh / 2;

        // Viewport center magnetic guides
        if (Math.abs(cx - midX) <= SNAP_TOLERANCE) {
          left = midX - rect.width / 2;
          guides.push({ axis: 'x', posPx: midX });
        }
        if (Math.abs(cy - midY) <= SNAP_TOLERANCE) {
          top = midY - rect.height / 2;
          guides.push({ axis: 'y', posPx: midY });
        }

        // Sibling edges and centers
        for (const s of siblings) {
          if (s.id === id) continue;
          const xTargets = [s.left, s.cx, s.right];
          const yTargets = [s.top, s.cy, s.bottom];

          for (const tx of xTargets) {
            if (Math.abs(left - tx) <= SNAP_TOLERANCE) {
              left = tx;
              guides.push({ axis: 'x', posPx: tx });
              break;
            }
            if (Math.abs(left + rect.width / 2 - tx) <= SNAP_TOLERANCE) {
              left = tx - rect.width / 2;
              guides.push({ axis: 'x', posPx: tx });
              break;
            }
            if (Math.abs(left + rect.width - tx) <= SNAP_TOLERANCE) {
              left = tx - rect.width;
              guides.push({ axis: 'x', posPx: tx });
              break;
            }
          }

          for (const ty of yTargets) {
            if (Math.abs(top - ty) <= SNAP_TOLERANCE) {
              top = ty;
              guides.push({ axis: 'y', posPx: ty });
              break;
            }
            if (Math.abs(top + rect.height / 2 - ty) <= SNAP_TOLERANCE) {
              top = ty - rect.height / 2;
              guides.push({ axis: 'y', posPx: ty });
              break;
            }
            if (Math.abs(top + rect.height - ty) <= SNAP_TOLERANCE) {
              top = ty - rect.height;
              guides.push({ axis: 'y', posPx: ty });
              break;
            }
          }
        }
      }

      left = clamp(left, 0, Math.max(0, vw - rect.width));
      top = clamp(top, 0, Math.max(0, vh - rect.height));
      onGuides?.(guides);
      const nextXPct = anchorRight
        ? ((left + rect.width) / vw) * 100
        : anchorCenter
          ? ((left + rect.width / 2) / vw) * 100
          : (left / vw) * 100;
      const nextYPct =
        verticalAnchor === 'bottom'
          ? ((top + rect.height) / vh) * 100
          : verticalAnchor === 'center'
            ? ((top + rect.height / 2) / vh) * 100
            : (top / vh) * 100;
      onMove(nextXPct, nextYPct);
    } else if (resizing && onScale) {
      if (!historyCommitted && (Math.abs(e.clientX - dragStartX) > 1 || Math.abs(e.clientY - dragStartY) > 1)) {
        historyCommitted = true;
        onInteractionStart?.();
      }
      const delta = (e.clientX - dragStartX + (e.clientY - dragStartY)) / 180;
      const next = clamp(origScale + delta, 0.6, 1.6);
      onScale(Number(next.toFixed(2)));
    }
  }

  function handleUp() {
    if (dragging || resizing) {
      dragging = false;
      resizing = false;
      onGuides?.([]);
      reportRect();
    }
  }
  const transformOriginClass = $derived(
    verticalAnchor === 'bottom'
      ? anchorRight
        ? 'origin-bottom-right'
        : anchorCenter
          ? 'origin-bottom'
          : 'origin-bottom-left'
      : verticalAnchor === 'center'
        ? anchorRight
          ? 'origin-right'
          : anchorCenter
            ? 'origin-center'
            : 'origin-left'
        : anchorRight
          ? 'origin-top-right'
          : anchorCenter
            ? 'origin-top'
            : 'origin-top-left'
  );

  const transformCss = $derived.by(() => {
    const tx = anchorRight ? '-100%' : anchorCenter ? '-50%' : '0';
    const ty = verticalAnchor === 'bottom' ? '-100%' : verticalAnchor === 'center' ? '-50%' : '0';
    if (tx === '0' && ty === '0') return `scale(${scale})`;
    return `translate(${tx}, ${ty}) scale(${scale})`;
  });
</script>

<!-- svelte-ignore a11y_no_static_element_interactions -->
<div
  bind:this={el}
  class="fixed w-max {transformOriginClass} {editable
    ? locked
      ? 'pointer-events-auto cursor-pointer'
      : 'pointer-events-auto cursor-move'
    : 'pointer-events-none'}"
  style="
    left: {xPct}vw;
    top: {yPct}vh;
    transform: {transformCss};
    z-index: {dragging || resizing ? 44 : selected && editable ? 42 : hovered && editable ? 40 : editable ? 32 : 12};
  "
  onpointerenter={() => (hovered = true)}
  onpointerleave={() => (hovered = false)}
  onpointerdown={startDrag}
  onpointermove={handleMove}
  onpointerup={handleUp}
  onpointercancel={handleUp}
>
  <!-- Keep layout box pixel-identical between Editor and Live/Saved (0px shift on save) -->
  <div class="relative flex items-center justify-center">
    {@render children()}

    {#if editable}
      <div
        class="pointer-events-auto absolute -inset-[7px] z-20 rounded-[10px] border transition-colors duration-150 {dragging || resizing || selected
          ? 'border-solid border-cyan bg-cyan/[0.10]'
          : 'border-dashed border-cyan/70 bg-cyan/[0.05]'}"
      >
        <div
          class="pointer-events-none absolute left-0 flex items-center gap-1 whitespace-nowrap {verticalAnchor === 'top' && yPct < 3.4
            ? '-bottom-[21px]'
            : '-top-[21px]'}"
        >
          <span
            class="rounded border px-1.5 py-[1px] font-sans text-[9px] font-semibold tracking-wide {selected || dragging || resizing
              ? 'border-cyan bg-cyan text-canvas'
              : 'border-cyan/30 bg-panel/95 text-cyan'}"
          >
            {label}
          </span>
          {#if dragging || resizing || selected}
            <span
              class="rounded border border-white/15 bg-panel/95 px-1.5 py-[1px] font-mono text-[8.5px] font-semibold tabular-nums text-ink"
            >
              X {xPct.toFixed(1)}% · Y {yPct.toFixed(1)}%{onScale && !locked ? ` · ${scale.toFixed(2)}×` : ''}
            </span>
          {/if}
          {#if onHide && (selected || hovered) && !dragging && !resizing}
            <button
              type="button"
              class="pointer-events-auto inline-flex h-[17px] w-[17px] items-center justify-center rounded border border-white/15 bg-panel/95 text-secondary transition-colors hover:border-bad/60 hover:bg-bad/25 hover:text-bad"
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

        {#if onScale && !locked}
          <div
            class="pointer-events-auto absolute -bottom-[5px] -right-[5px] h-[9px] w-[9px] cursor-nwse-resize rounded-[2px] border border-canvas bg-cyan"
            title="Resize"
            onpointerdown={startResize}
            onpointermove={handleMove}
            onpointerup={handleUp}
            onpointercancel={handleUp}
          ></div>
        {/if}
      </div>
    {/if}
  </div>
</div>
