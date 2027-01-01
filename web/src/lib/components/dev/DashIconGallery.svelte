<script lang="ts">
  import DashIcon from '$lib/components/icons/DashIcon.svelte';
  import PulseIcon from '$lib/components/icons/PulseIcon.svelte';
  import { DASH_ICON_LIST, DASH_TONE_HEX, type DashIconName, type DashIconTone } from '$lib/components/icons/dashIcons';

  interface Props {
    onClose: () => void;
  }

  let { onClose }: Props = $props();

  type FilterTone = 'all' | DashIconTone;

  let query = $state('');
  let toneFilter = $state<FilterTone>('all');
  let activeState = $state(true);
  let iconSize = $state<18 | 28 | 40>(28);
  let copiedName = $state<string | null>(null);
  let copyTimer = 0;

  const toneCounts = $derived.by(() => {
    const counts: Record<FilterTone, number> = {
      all: DASH_ICON_LIST.length,
      red: 0,
      amber: 0,
      green: 0,
      blue: 0,
      white: 0,
    };
    for (const item of DASH_ICON_LIST) {
      counts[item.tone] += 1;
    }
    return counts;
  });

  const filtered = $derived.by(() => {
    const q = query.trim().toLowerCase();
    return DASH_ICON_LIST.filter((item) => {
      if (toneFilter !== 'all' && item.tone !== toneFilter) return false;
      if (!q) return true;
      return item.name.toLowerCase().includes(q) || item.label.toLowerCase().includes(q);
    });
  });

  const filterTabs: { id: FilterTone; label: string }[] = [
    { id: 'all', label: 'All' },
    { id: 'red', label: 'Red' },
    { id: 'amber', label: 'Amber' },
    { id: 'green', label: 'Green' },
    { id: 'blue', label: 'Blue' },
    { id: 'white', label: 'White' },
  ];

  async function copyIconName(name: DashIconName) {
    try {
      await navigator.clipboard.writeText(name);
    } catch {
      // Clipboard API may be unavailable on non-HTTPS previews
    }
    copiedName = name;
    if (copyTimer) window.clearTimeout(copyTimer);
    copyTimer = window.setTimeout(() => {
      copiedName = null;
    }, 1100);
  }

  function handleKey(event: KeyboardEvent) {
    if (event.key === 'Escape') {
      event.stopPropagation();
      onClose();
    }
  }
</script>

<svelte:window onkeydown={handleKey} />

<div
  class="fixed inset-0 z-[80] flex items-center justify-center p-6"
  style="background: rgba(5, 7, 11, 0.78);"
>
  <div
    class="flex h-[82vh] w-full max-w-[960px] flex-col overflow-hidden rounded-[18px] border border-white/[0.10]"
    style="background: rgba(11, 14, 20, 0.96);"
  >
    <!-- Header -->
    <div class="flex flex-wrap items-center justify-between gap-3 border-b border-white/[0.07] px-5 py-3.5">
      <div class="flex items-center gap-2.5">
        <span class="flex h-7 w-7 items-center justify-center rounded-lg bg-white/[0.08] text-cyan">
          <DashIcon name="check-engine" size={16} active />
        </span>
        <div>
          <div class="flex items-center gap-2">
            <h2 class="text-[13.5px] font-semibold tracking-tight text-ink">Dashboard Icons</h2>
            <span class="rounded bg-cyan/15 px-1.5 py-[1px] text-[10px] font-semibold tabular-nums text-cyan">
              {filtered.length} / {DASH_ICON_LIST.length}
            </span>
          </div>
          <p class="text-[10.5px] text-muted">Material Design Icons (@mdi/js · Apache-2.0) · klik ikon untuk salin nama</p>
        </div>
      </div>

      <div class="flex items-center gap-2">
        <input
          type="text"
          bind:value={query}
          placeholder="Cari ikon..."
          class="h-7 w-[170px] rounded-lg border border-white/[0.10] bg-white/[0.04] px-2.5 text-[11.5px] text-ink placeholder:text-muted outline-none transition-colors focus:border-cyan/50"
        />

        <!-- ON / OFF live state toggle -->
        <button
          type="button"
          onclick={() => (activeState = !activeState)}
          class="inline-flex h-7 items-center gap-1.5 rounded-lg border px-2.5 text-[11px] font-semibold transition-colors {activeState
            ? 'border-ok/40 bg-ok/15 text-ok'
            : 'border-white/[0.10] bg-white/[0.04] text-muted hover:text-ink'}"
        >
          <span class="h-1.5 w-1.5 rounded-full {activeState ? 'bg-ok' : 'bg-white/30'}"></span>
          {activeState ? 'ON' : 'OFF'}
        </button>

        <!-- Size switch -->
        <div class="inline-flex h-7 items-center rounded-lg bg-white/[0.06] p-[2px]">
          {#each [18, 28, 40] as const as sz}
            <button
              type="button"
              onclick={() => (iconSize = sz)}
              class="rounded-md px-2 py-0.5 text-[10.5px] font-semibold tabular-nums transition-colors {iconSize === sz
                ? 'bg-cyan/20 text-cyan'
                : 'text-muted hover:text-ink'}"
            >
              {sz}
            </button>
          {/each}
        </div>

        <button
          type="button"
          onclick={onClose}
          aria-label="Close Dashboard Icons"
          class="flex h-7 w-7 items-center justify-center rounded-lg text-muted transition-colors hover:bg-white/[0.08] hover:text-ink"
        >
          <PulseIcon name="close" size={14} />
        </button>
      </div>
    </div>

    <!-- Tone filter bar -->
    <div class="flex flex-wrap items-center gap-1.5 border-b border-white/[0.06] px-5 py-2.5">
      {#each filterTabs as ft}
        <button
          type="button"
          onclick={() => (toneFilter = ft.id)}
          class="inline-flex items-center gap-1.5 rounded-lg border px-2.5 py-1 text-[11px] font-medium transition-colors {toneFilter === ft.id
            ? 'border-cyan/50 bg-cyan/15 text-ink'
            : 'border-white/[0.07] bg-white/[0.03] text-secondary hover:bg-white/[0.06] hover:text-ink'}"
        >
          {#if ft.id !== 'all'}
            <span class="h-2 w-2 rounded-full" style="background: {DASH_TONE_HEX[ft.id]};"></span>
          {/if}
          <span>{ft.label}</span>
          <span class="text-[10px] tabular-nums text-muted">{toneCounts[ft.id]}</span>
        </button>
      {/each}
    </div>

    <!-- Icon grid -->
    <div class="pulse-scroll flex-1 overflow-y-auto px-5 py-4">
      {#if filtered.length === 0}
        <div class="flex h-40 items-center justify-center text-[12px] text-muted">
          Tidak ada ikon yang cocok dengan "{query}".
        </div>
      {:else}
        <div class="grid grid-cols-4 gap-2 sm:grid-cols-6 md:grid-cols-8">
          {#each filtered as item (item.name)}
            <button
              type="button"
              onclick={() => copyIconName(item.name)}
              title={`${item.name} — ${item.label} (${item.source})`}
              class="group relative flex flex-col items-center justify-between gap-2 rounded-xl border px-2 py-3 transition-colors {copiedName === item.name
                ? 'border-ok/60 bg-ok/15'
                : 'border-white/[0.07] bg-white/[0.025] hover:border-white/[0.18] hover:bg-white/[0.06]'}"
            >
              <div class="flex h-[44px] items-center justify-center">
                <DashIcon name={item.name} size={iconSize} active={activeState} />
              </div>
              <span class="w-full truncate text-center text-[9.5px] font-medium leading-tight {copiedName === item.name ? 'text-ok' : 'text-secondary group-hover:text-ink'}">
                {copiedName === item.name ? 'Copied!' : item.name}
              </span>
            </button>
          {/each}
        </div>
      {/if}
    </div>
  </div>
</div>
