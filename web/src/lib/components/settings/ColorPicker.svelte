<script lang="ts">
  import { COLOR_SWATCHES, clamp } from '$lib/defaults';
  import { tick } from 'svelte';

  interface Props {
    value: string;
    onchange: (color: string) => void;
    variant?: 'plus' | 'swatch';
    title?: string;
    ariaLabel?: string;
    triggerClass?: string;
  }

  let {
    value,
    onchange,
    variant = 'plus',
    title = 'Custom color',
    ariaLabel = 'Pick custom color',
    triggerClass = '',
  }: Props = $props();

  const POPOVER_W = 216;
  const POPOVER_EST_H = 248;

  let open = $state(false);
  let triggerEl: HTMLButtonElement | undefined = $state();
  let popoverEl: HTMLDivElement | undefined = $state();
  let svBoxEl: HTMLDivElement | undefined = $state();
  let hueBarEl: HTMLDivElement | undefined = $state();

  let popX = $state(0);
  let popY = $state(0);

  let h = $state(190);
  let s = $state(0.58);
  let v = $state(1);
  let hexInput = $state('#6be6ff');
  let hexInvalid = $state(false);
  let lastEmitted = '';

  let draggingSv = false;
  let draggingHue = false;

  function portal(node: HTMLElement) {
    document.body.appendChild(node);
    return () => {
      node.remove();
    };
  }

  function normalizeHex(raw: string): string | null {
    const cleaned = raw.trim().replace(/^#/, '');
    if (/^[0-9a-fA-F]{3}$/.test(cleaned)) {
      const full = cleaned
        .split('')
        .map((c) => c + c)
        .join('')
        .toLowerCase();
      return `#${full}`;
    }
    if (/^[0-9a-fA-F]{6}$/.test(cleaned)) {
      return `#${cleaned.toLowerCase()}`;
    }
    return null;
  }

  function hexToHsv(hex: string): { h: number; s: number; v: number } {
    const norm = normalizeHex(hex) ?? '#6be6ff';
    const r = parseInt(norm.slice(1, 3), 16) / 255;
    const g = parseInt(norm.slice(3, 5), 16) / 255;
    const b = parseInt(norm.slice(5, 7), 16) / 255;

    const max = Math.max(r, g, b);
    const min = Math.min(r, g, b);
    const d = max - min;

    let hue = 0;
    if (d !== 0) {
      if (max === r) hue = ((g - b) / d) % 6;
      else if (max === g) hue = (b - r) / d + 2;
      else hue = (r - g) / d + 4;
      hue *= 60;
      if (hue < 0) hue += 360;
    }

    const sat = max === 0 ? 0 : d / max;
    return { h: hue, s: sat, v: max };
  }

  function hsvToHex(hue: number, sat: number, val: number): string {
    const hh = ((hue % 360) + 360) % 360;
    const c = val * sat;
    const x = c * (1 - Math.abs(((hh / 60) % 2) - 1));
    const m = val - c;

    let r = 0;
    let g = 0;
    let b = 0;
    if (hh < 60) [r, g, b] = [c, x, 0];
    else if (hh < 120) [r, g, b] = [x, c, 0];
    else if (hh < 180) [r, g, b] = [0, c, x];
    else if (hh < 240) [r, g, b] = [0, x, c];
    else if (hh < 300) [r, g, b] = [x, 0, c];
    else [r, g, b] = [c, 0, x];

    const toHex = (n: number) =>
      Math.round(clamp((n + m) * 255, 0, 255))
        .toString(16)
        .padStart(2, '0');
    return `#${toHex(r)}${toHex(g)}${toHex(b)}`;
  }

  function syncFromProp(hex: string) {
    const norm = normalizeHex(hex) ?? '#6be6ff';
    const next = hexToHsv(norm);
    // Keep hue angle steady when picking pure white/black/gray
    if (next.s > 0.001 && next.v > 0.001) h = next.h;
    s = next.s;
    v = next.v;
    hexInput = norm.toUpperCase();
    hexInvalid = false;
    lastEmitted = norm;
  }

  $effect(() => {
    const incoming = normalizeHex(value) ?? '#6be6ff';
    if (incoming !== lastEmitted) {
      syncFromProp(incoming);
    }
  });

  function emitFromHsv() {
    const hex = hsvToHex(h, s, v);
    lastEmitted = hex;
    hexInput = hex.toUpperCase();
    hexInvalid = false;
    onchange(hex);
  }

  function reposition() {
    if (!triggerEl) return;
    const rect = triggerEl.getBoundingClientRect();
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const popH = popoverEl?.offsetHeight ?? POPOVER_EST_H;

    let x = rect.right - POPOVER_W;
    let y = rect.bottom + 6;
    if (y + popH > vh - 12 && rect.top - popH - 6 >= 12) {
      y = rect.top - popH - 6;
    }

    popX = Math.round(clamp(x, 12, Math.max(12, vw - POPOVER_W - 12)));
    popY = Math.round(clamp(y, 12, Math.max(12, vh - popH - 12)));
  }

  async function toggleOpen() {
    if (open) {
      open = false;
      return;
    }
    syncFromProp(value);
    open = true;
    reposition();
    await tick();
    reposition();
  }

  function updateSvFromClient(clientX: number, clientY: number) {
    if (!svBoxEl) return;
    const rect = svBoxEl.getBoundingClientRect();
    s = clamp((clientX - rect.left) / rect.width, 0, 1);
    v = clamp(1 - (clientY - rect.top) / rect.height, 0, 1);
    emitFromHsv();
  }

  function updateHueFromClient(clientX: number) {
    if (!hueBarEl) return;
    const rect = hueBarEl.getBoundingClientRect();
    h = clamp((clientX - rect.left) / rect.width, 0, 1) * 360;
    emitFromHsv();
  }

  function onSvDown(e: PointerEvent) {
    if (e.button !== 0) return;
    e.preventDefault();
    draggingSv = true;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    updateSvFromClient(e.clientX, e.clientY);
  }

  function onSvMove(e: PointerEvent) {
    if (!draggingSv) return;
    updateSvFromClient(e.clientX, e.clientY);
  }

  function onSvUp() {
    draggingSv = false;
  }

  function onHueDown(e: PointerEvent) {
    if (e.button !== 0) return;
    e.preventDefault();
    draggingHue = true;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    updateHueFromClient(e.clientX);
  }

  function onHueMove(e: PointerEvent) {
    if (!draggingHue) return;
    updateHueFromClient(e.clientX);
  }

  function onHueUp() {
    draggingHue = false;
  }

  function onHexInput(e: Event) {
    const raw = (e.currentTarget as HTMLInputElement).value;
    hexInput = raw;
    const norm = normalizeHex(raw);
    if (norm) {
      const next = hexToHsv(norm);
      if (next.s > 0.001 && next.v > 0.001) h = next.h;
      s = next.s;
      v = next.v;
      hexInvalid = false;
      lastEmitted = norm;
      onchange(norm);
    } else {
      hexInvalid = raw.trim().length > 0;
    }
  }

  function onHexBlur() {
    const norm = normalizeHex(hexInput);
    if (!norm) {
      hexInput = (normalizeHex(value) ?? '#6be6ff').toUpperCase();
      hexInvalid = false;
    } else {
      hexInput = norm.toUpperCase();
      hexInvalid = false;
    }
  }

  function pickSwatch(swatch: string) {
    syncFromProp(swatch);
    onchange(swatch.toLowerCase());
  }

  $effect(() => {
    if (!open) return;
    const onPointerDown = (e: PointerEvent) => {
      const t = e.target as Node;
      if (triggerEl?.contains(t) || popoverEl?.contains(t)) return;
      open = false;
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        e.preventDefault();
        e.stopPropagation();
        open = false;
      }
    };
    const onMove = () => reposition();

    window.addEventListener('pointerdown', onPointerDown, true);
    window.addEventListener('keydown', onKeyDown, true);
    window.addEventListener('resize', onMove);
    window.addEventListener('scroll', onMove, true);
    return () => {
      window.removeEventListener('pointerdown', onPointerDown, true);
      window.removeEventListener('keydown', onKeyDown, true);
      window.removeEventListener('resize', onMove);
      window.removeEventListener('scroll', onMove, true);
    };
  });

  const currentHex = $derived(hsvToHex(h, s, v));
  const pureHueHex = $derived(`hsl(${Math.round(h)}, 100%, 50%)`);
</script>

{#if variant === 'swatch'}
  <button
    bind:this={triggerEl}
    type="button"
    onclick={toggleOpen}
    aria-label={ariaLabel}
    {title}
    class="h-4 w-5 shrink-0 cursor-pointer rounded-[4px] border transition-transform hover:scale-105 {open
      ? 'border-white scale-105'
      : 'border-white/20 hover:border-white/45'} {triggerClass}"
    style="background: {value};"
  ></button>
{:else}
  <button
    bind:this={triggerEl}
    type="button"
    onclick={toggleOpen}
    aria-label={ariaLabel}
    {title}
    class="flex shrink-0 cursor-pointer items-center justify-center rounded-[5px] border font-sans text-[10px] transition-colors {open
      ? 'border-cyan/70 bg-cyan/18 text-cyan'
      : 'border-white/20 bg-white/[0.06] text-secondary hover:border-cyan/60 hover:text-ink'} {triggerClass ||
      'h-[18px] w-[24px]'}"
  >
    +
  </button>
{/if}

{#if open}
  <div
    {@attach portal}
    bind:this={popoverEl}
    class="pointer-events-auto fixed z-[90] w-[216px] select-none rounded-[12px] border border-white/[0.14] p-2.5"
    style="
      left: {popX}px;
      top: {popY}px;
      background: rgba(11, 14, 20, 0.98);
    "
  >
    <!-- Saturation / Brightness square -->
    <!-- svelte-ignore a11y_no_static_element_interactions -->
    <div
      bind:this={svBoxEl}
      onpointerdown={onSvDown}
      onpointermove={onSvMove}
      onpointerup={onSvUp}
      onpointercancel={onSvUp}
      class="relative h-[132px] w-full cursor-crosshair overflow-hidden rounded-[8px] border border-white/[0.12]"
      style="background-color: {pureHueHex};"
    >
      <div
        class="pointer-events-none absolute inset-0"
        style="background: linear-gradient(90deg, #ffffff 0%, rgba(255,255,255,0) 100%);"
      ></div>
      <div
        class="pointer-events-none absolute inset-0"
        style="background: linear-gradient(0deg, #000000 0%, rgba(0,0,0,0) 100%);"
      ></div>
      <span
        class="pointer-events-none absolute -translate-x-1/2 -translate-y-1/2 h-[13px] w-[13px] rounded-full border-2 border-white outline outline-1 outline-black/60"
        style="left: {s * 100}%; top: {(1 - v) * 100}%; background: {currentHex};"
      ></span>
    </div>

    <!-- Hue slider -->
    <!-- svelte-ignore a11y_no_static_element_interactions -->
    <div
      bind:this={hueBarEl}
      onpointerdown={onHueDown}
      onpointermove={onHueMove}
      onpointerup={onHueUp}
      onpointercancel={onHueUp}
      class="relative mt-2.5 h-[10px] w-full cursor-pointer rounded-full border border-white/[0.12]"
      style="background: linear-gradient(90deg, #ff0000 0%, #ffff00 17%, #00ff00 33%, #00ffff 50%, #0000ff 67%, #ff00ff 83%, #ff0000 100%);"
    >
      <span
        class="pointer-events-none absolute top-1/2 h-[13px] w-[13px] -translate-x-1/2 -translate-y-1/2 rounded-full border-2 border-white outline outline-1 outline-black/60"
        style="left: {(h / 360) * 100}%; background: {pureHueHex};"
      ></span>
    </div>

    <!-- Preview swatch + HEX input -->
    <div class="mt-2.5 flex items-center gap-2">
      <span
        class="h-[26px] w-[26px] shrink-0 rounded-[7px] border border-white/20"
        style="background: {currentHex};"
      ></span>
      <input
        type="text"
        value={hexInput}
        oninput={onHexInput}
        onblur={onHexBlur}
        maxlength="7"
        spellcheck="false"
        aria-label="HEX color"
        class="h-[26px] min-w-0 flex-1 rounded-[7px] border bg-white/[0.05] px-2 font-sans text-[11.5px] font-semibold uppercase tabular-nums text-ink outline-none transition-colors {hexInvalid
          ? 'border-bad/70 text-bad'
          : 'border-white/[0.12] focus:border-cyan/60'}"
      />
    </div>

    <!-- Quick preset swatches -->
    <div class="mt-2.5 flex items-center justify-between gap-1 border-t border-white/[0.07] pt-2">
      {#each COLOR_SWATCHES as swatch}
        <button
          type="button"
          aria-label={swatch}
          onclick={() => pickSwatch(swatch)}
          class="h-[18px] w-[18px] rounded-[5px] border transition-transform hover:scale-110 {currentHex.toLowerCase() === swatch.toLowerCase()
            ? 'border-2 border-white scale-105'
            : 'border-white/15'}"
          style="background: {swatch};"
        ></button>
      {/each}
    </div>
  </div>
{/if}
