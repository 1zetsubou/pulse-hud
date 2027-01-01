<script lang="ts">
  import PulseIcon from '$lib/components/icons/PulseIcon.svelte';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { contrastInk, hexRgba, type PlayerInfoPalette } from './palette';
  import type {
    BalanceDeltaEntry,
    ClockMode,
    PlayerInfoConfig,
    PlayerInfoState,
  } from '$lib/types';

  interface Props {
    info: PlayerInfoState;
    config: PlayerInfoConfig;
    clockMode: ClockMode;
    palette: PlayerInfoPalette;
    deltas: Record<'cash' | 'bank' | 'dirtyMoney', BalanceDeltaEntry | null>;
    preview?: boolean;
  }

  let { info, config, clockMode, palette, deltas, preview = false }: Props = $props();

  let realClock = $state('00:00');

  function formatRealNow(): string {
    const d = new Date();
    return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
  }

  $effect(() => {
    if (clockMode !== 'real' || !showTime) return;
    realClock = formatRealNow();
    const timer = window.setInterval(() => {
      realClock = formatRealNow();
    }, 10000);
    return () => window.clearInterval(timer);
  });

  const activeClock = $derived(clockMode === 'real' ? realClock : (info.clock || '00:00'));
  const clockParts = $derived.by(() => {
    const raw = activeClock.includes(':') ? activeClock : '00:00';
    const [hh, mm] = raw.split(':');
    return {
      hh: (hh || '00').padStart(2, '0').slice(-2),
      mm: (mm || '00').padStart(2, '0').slice(-2),
    };
  });

  const numberFormatter = $derived.by(() => {
    try {
      return new Intl.NumberFormat(info.numberFormat || 'en-US');
    } catch {
      return new Intl.NumberFormat('en-US');
    }
  });

  function formatMoney(amount: number): string {
    const val = Number.isFinite(amount) ? Math.round(amount) : 0;
    const sym = info.currency || '$';
    return `${sym}${numberFormatter.format(val)}`;
  }

  function formatDelta(amount: number): string {
    const sign = amount > 0 ? '+' : '-';
    const sym = info.currency || '$';
    return `${sign}${sym}${numberFormatter.format(Math.abs(Math.round(amount)))}`;
  }

  const showId = $derived(info.allowed.serverId && config.showServerId);
  const showTime = $derived(info.allowed.time && config.showTime);
  const showJob = $derived(info.allowed.job && config.showJob && (Boolean(info.job) || preview));
  const gangHiddenNaturally = $derived(config.hideNoGang && !info.hasGang);
  const showGang = $derived(info.allowed.gang && config.showGang && (!gangHiddenNaturally || preview));
  const showCash = $derived(info.allowed.cash && config.showCash);
  const showBank = $derived(info.allowed.bank && config.showBank);
  const dirtyHiddenNaturally = $derived(config.hideZeroDirty && info.dirtyMoney <= 0);
  const showDirty = $derived(
    info.allowed.dirtyMoney && config.showDirtyMoney && (!dirtyHiddenNaturally || preview)
  );

  const hasIdentityRow = $derived(showId || showTime || showJob || showGang);
  const hasEconomyRow = $derived(showCash || showBank || showDirty);

  const displayId = $derived(info.serverId > 0 ? info.serverId : 42);
  const displayJob = $derived(info.job || 'Civilian');
  const displayJobGrade = $derived(info.job ? info.jobGrade : '');
  const displayGang = $derived(info.hasGang ? info.gang : hudStore.t('playerinfo.no_gang'));
  const displayGangGrade = $derived(info.hasGang ? info.gangGrade : '');

  const cashDelta = $derived(config.showBalanceDelta ? deltas.cash : null);
  const bankDelta = $derived(config.showBalanceDelta ? deltas.bank : null);
  const dirtyDelta = $derived(config.showBalanceDelta ? deltas.dirtyMoney : null);

  const alignItemsClass = $derived(
    config.align === 'left'
      ? 'items-start'
      : config.align === 'center'
        ? 'items-center'
        : 'items-end'
  );

  const justifyClass = $derived(
    config.align === 'left'
      ? 'justify-start'
      : config.align === 'center'
        ? 'justify-center'
        : 'justify-end'
  );

  const isLeftAlign = $derived(config.align === 'left');

  // Auto-contrast foreground ink for solid color-filled caps
  const accentInk = $derived(contrastInk(palette.accent));
  const jobInk = $derived(contrastInk(palette.job));
  const gangInk = $derived(contrastInk(palette.gang));
  const cashInk = $derived(contrastInk(palette.cash));
  const bankInk = $derived(contrastInk(palette.bank));
  const dirtyInk = $derived(contrastInk(palette.dirty));
</script>

{#if hasIdentityRow || hasEconomyRow}
  {#if config.style === 'masonry'}
    <!-- 1. MASONRY PILLS: Dual-row frosted filled chips with tinted icon fills (zero colored outlines) -->
    <div class="flex w-max flex-col gap-1.5 whitespace-nowrap {alignItemsClass}">
      {#if hasIdentityRow}
        <div class="flex flex-nowrap items-center gap-1.5 {justifyClass}">
          {#if showId}
            <div
              class="inline-flex h-[28px] shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[9px] pl-1 pr-2.5 leading-none"
              style="background: rgba(11, 14, 20, 0.90);"
            >
              <span
                class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
                style="background: {hexRgba(palette.accent, 0.18)}; color: {palette.accent};"
              >
                <PulseIcon name="user" size={11.5} />
              </span>
              <span class="text-[9.5px] font-semibold uppercase tracking-wider text-muted">
                {hudStore.t('playerinfo.id_label')}
              </span>
              <span class="font-sans text-[12px] font-bold tabular-nums text-ink">{displayId}</span>
            </div>
          {/if}

          {#if showTime}
            <div
              class="inline-flex h-[28px] shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[9px] pl-1 pr-2.5 leading-none"
              style="background: rgba(11, 14, 20, 0.90);"
            >
              <span
                class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
                style="background: rgba(255, 255, 255, 0.08); color: #cbd5e1;"
              >
                <PulseIcon name="clock" size={11.5} />
              </span>
              <span class="inline-flex items-center font-sans text-[12px] font-semibold tabular-nums tracking-tight text-ink">
                <span>{clockParts.hh}</span><span class="animate-clock-colon inline-block -translate-y-[0.5px] px-[0.5px]">:</span><span>{clockParts.mm}</span>
              </span>
            </div>
          {/if}

          {#if showJob}
            <div
              class="inline-flex h-[28px] shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[9px] pl-1 pr-2.5 leading-none"
              style="background: rgba(11, 14, 20, 0.90);"
            >
              <span
                class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
                style="background: {hexRgba(palette.job, 0.18)}; color: {palette.job};"
              >
                <PulseIcon name="briefcase" size={11.5} />
              </span>
              <span class="text-[11.5px] font-semibold text-ink">{displayJob}</span>
              {#if displayJobGrade}
                <span class="text-[10.5px] font-medium text-secondary">· {displayJobGrade}</span>
              {/if}
              <span
                class="ml-0.5 h-[6px] w-[6px] shrink-0 rounded-full"
                style="background: {info.onDuty ? palette.cash : '#5a6475'};"
                title={info.onDuty ? hudStore.t('playerinfo.on_duty') : hudStore.t('playerinfo.off_duty')}
              ></span>
            </div>
          {/if}

          {#if showGang}
            <div
              class="inline-flex h-[28px] shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[9px] pl-1 pr-2.5 leading-none transition-opacity"
              style="background: rgba(11, 14, 20, 0.90); opacity: {gangHiddenNaturally ? 0.45 : 1};"
            >
              <span
                class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
                style="background: {hexRgba(palette.gang, 0.18)}; color: {palette.gang};"
              >
                <PulseIcon name="users" size={11.5} />
              </span>
              <span class="text-[11.5px] font-semibold text-ink">{displayGang}</span>
              {#if displayGangGrade}
                <span class="text-[10.5px] font-medium text-secondary">· {displayGangGrade}</span>
              {/if}
            </div>
          {/if}
        </div>
      {/if}

      {#if hasEconomyRow}
        <div class="flex flex-nowrap items-center gap-1.5 {justifyClass}">
          {#if showCash}
            <div
              class="inline-flex h-[28px] shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[9px] pl-1 pr-2.5 leading-none"
              style="background: rgba(11, 14, 20, 0.90);"
            >
              <span
                class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
                style="background: {hexRgba(palette.cash, 0.18)}; color: {palette.cash};"
              >
                <PulseIcon name="wallet" size={12} />
              </span>
              <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                {formatMoney(info.cash)}
              </span>
              {#if cashDelta}
                {#key cashDelta.id}
                  <span
                    class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[10px] font-bold tabular-nums"
                    style="background: {hexRgba(cashDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                  >
                    {formatDelta(cashDelta.amount)}
                  </span>
                {/key}
              {/if}
            </div>
          {/if}

          {#if showBank}
            <div
              class="inline-flex h-[28px] shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[9px] pl-1 pr-2.5 leading-none"
              style="background: rgba(11, 14, 20, 0.90);"
            >
              <span
                class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
                style="background: {hexRgba(palette.bank, 0.18)}; color: {palette.bank};"
              >
                <PulseIcon name="bank" size={12} />
              </span>
              <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                {formatMoney(info.bank)}
              </span>
              {#if bankDelta}
                {#key bankDelta.id}
                  <span
                    class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[10px] font-bold tabular-nums"
                    style="background: {hexRgba(bankDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                  >
                    {formatDelta(bankDelta.amount)}
                  </span>
                {/key}
              {/if}
            </div>
          {/if}

          {#if showDirty}
            <div
              class="inline-flex h-[28px] shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[9px] pl-1 pr-2.5 leading-none transition-opacity"
              style="background: rgba(11, 14, 20, 0.90); opacity: {dirtyHiddenNaturally ? 0.45 : 1};"
            >
              <span
                class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
                style="background: {hexRgba(palette.dirty, 0.18)}; color: {palette.dirty};"
              >
                <PulseIcon name="dirty-money" size={12.5} />
              </span>
              <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                {formatMoney(info.dirtyMoney)}
              </span>
              {#if dirtyDelta}
                {#key dirtyDelta.id}
                  <span
                    class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[10px] font-bold tabular-nums"
                    style="background: {hexRgba(dirtyDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                  >
                    {formatDelta(dirtyDelta.amount)}
                  </span>
                {/key}
              {/if}
            </div>
          {/if}
        </div>
      {/if}
    </div>

  {:else if config.style === 'stack'}
    <!-- 2. VERTICAL STACK: Pure filled vertical strips with solid color-filled icon badges (NO colored outline!) -->
    <div class="flex w-max flex-col gap-[5px] whitespace-nowrap {alignItemsClass}">
      {#if showId || showTime}
        <div
          class="inline-flex h-[28px] items-center gap-2 whitespace-nowrap rounded-[8px] leading-none {isLeftAlign ? 'pl-1 pr-2.5' : 'pl-2.5 pr-1'}"
          style="background: rgba(11, 14, 20, 0.90);"
        >
          {#if isLeftAlign && showId}
            <span
              class="flex h-[20px] items-center gap-1 rounded-[6px] px-1.5 font-sans text-[10.5px] font-bold tabular-nums"
              style="background: {palette.accent}; color: {accentInk};"
            >
              <PulseIcon name="user" size={10.5} />
              <span>{displayId}</span>
            </span>
          {/if}

          {#if showTime}
            <span class="inline-flex items-center gap-1 font-sans text-[11.5px] font-semibold tabular-nums text-ink">
              <span class="text-secondary">
                <PulseIcon name="clock" size={11} />
              </span>
              <span class="inline-flex items-center">
                <span>{clockParts.hh}</span><span class="animate-clock-colon inline-block -translate-y-[0.5px] px-[0.5px]">:</span><span>{clockParts.mm}</span>
              </span>
            </span>
          {/if}

          {#if !isLeftAlign && showId}
            <span
              class="flex h-[20px] items-center gap-1 rounded-[6px] px-1.5 font-sans text-[10.5px] font-bold tabular-nums"
              style="background: {palette.accent}; color: {accentInk};"
            >
              <PulseIcon name="user" size={10.5} />
              <span>{displayId}</span>
            </span>
          {/if}
        </div>
      {/if}

      {#if showJob}
        <div
          class="inline-flex h-[28px] items-center gap-2 whitespace-nowrap rounded-[8px] leading-none {isLeftAlign ? 'flex-row pl-1 pr-2.5' : 'flex-row-reverse pl-2.5 pr-1'}"
          style="background: rgba(11, 14, 20, 0.90);"
        >
          <span
            class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
            style="background: {palette.job}; color: {jobInk};"
          >
            <PulseIcon name="briefcase" size={11.5} />
          </span>
          <div class="inline-flex items-center gap-1.5 whitespace-nowrap">
            <span class="text-[11.5px] font-semibold text-ink">{displayJob}</span>
            {#if displayJobGrade}
              <span class="text-[10.5px] text-secondary">· {displayJobGrade}</span>
            {/if}
            <span
              class="h-[6px] w-[6px] shrink-0 rounded-full"
              style="background: {info.onDuty ? palette.cash : '#5a6475'};"
            ></span>
          </div>
        </div>
      {/if}

      {#if showGang}
        <div
          class="inline-flex h-[28px] items-center gap-2 whitespace-nowrap rounded-[8px] leading-none transition-opacity {isLeftAlign ? 'flex-row pl-1 pr-2.5' : 'flex-row-reverse pl-2.5 pr-1'}"
          style="background: rgba(11, 14, 20, 0.90); opacity: {gangHiddenNaturally ? 0.45 : 1};"
        >
          <span
            class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
            style="background: {palette.gang}; color: {gangInk};"
          >
            <PulseIcon name="users" size={11.5} />
          </span>
          <div class="inline-flex items-center gap-1.5 whitespace-nowrap">
            <span class="text-[11.5px] font-semibold text-ink">{displayGang}</span>
            {#if displayGangGrade}
              <span class="text-[10.5px] text-secondary">· {displayGangGrade}</span>
            {/if}
          </div>
        </div>
      {/if}

      {#if showCash}
        <div
          class="inline-flex h-[28px] items-center gap-2 whitespace-nowrap rounded-[8px] leading-none {isLeftAlign ? 'flex-row pl-1 pr-2.5' : 'flex-row-reverse pl-2.5 pr-1'}"
          style="background: rgba(11, 14, 20, 0.90);"
        >
          <span
            class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
            style="background: {palette.cash}; color: {cashInk};"
          >
            <PulseIcon name="wallet" size={11.5} />
          </span>
          <div class="inline-flex items-center gap-1.5 whitespace-nowrap">
            {#if cashDelta && !isLeftAlign}
              {#key cashDelta.id}
                <span
                  class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                  style="background: {hexRgba(cashDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(cashDelta.amount)}
                </span>
              {/key}
            {/if}
            <span class="text-[9px] font-semibold uppercase tracking-wider text-muted">
              {hudStore.t('playerinfo.cash_label')}
            </span>
            <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
              {formatMoney(info.cash)}
            </span>
            {#if cashDelta && isLeftAlign}
              {#key cashDelta.id}
                <span
                  class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                  style="background: {hexRgba(cashDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(cashDelta.amount)}
                </span>
              {/key}
            {/if}
          </div>
        </div>
      {/if}

      {#if showBank}
        <div
          class="inline-flex h-[28px] items-center gap-2 whitespace-nowrap rounded-[8px] leading-none {isLeftAlign ? 'flex-row pl-1 pr-2.5' : 'flex-row-reverse pl-2.5 pr-1'}"
          style="background: rgba(11, 14, 20, 0.90);"
        >
          <span
            class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
            style="background: {palette.bank}; color: {bankInk};"
          >
            <PulseIcon name="bank" size={11.5} />
          </span>
          <div class="inline-flex items-center gap-1.5 whitespace-nowrap">
            {#if bankDelta && !isLeftAlign}
              {#key bankDelta.id}
                <span
                  class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                  style="background: {hexRgba(bankDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(bankDelta.amount)}
                </span>
              {/key}
            {/if}
            <span class="text-[9px] font-semibold uppercase tracking-wider text-muted">
              {hudStore.t('playerinfo.bank_label')}
            </span>
            <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
              {formatMoney(info.bank)}
            </span>
            {#if bankDelta && isLeftAlign}
              {#key bankDelta.id}
                <span
                  class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                  style="background: {hexRgba(bankDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(bankDelta.amount)}
                </span>
              {/key}
            {/if}
          </div>
        </div>
      {/if}

      {#if showDirty}
        <div
          class="inline-flex h-[28px] items-center gap-2 whitespace-nowrap rounded-[8px] leading-none transition-opacity {isLeftAlign ? 'flex-row pl-1 pr-2.5' : 'flex-row-reverse pl-2.5 pr-1'}"
          style="background: rgba(11, 14, 20, 0.90); opacity: {dirtyHiddenNaturally ? 0.45 : 1};"
        >
          <span
            class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px]"
            style="background: {palette.dirty}; color: {dirtyInk};"
          >
            <PulseIcon name="dirty-money" size={12} />
          </span>
          <div class="inline-flex items-center gap-1.5 whitespace-nowrap">
            {#if dirtyDelta && !isLeftAlign}
              {#key dirtyDelta.id}
                <span
                  class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                  style="background: {hexRgba(dirtyDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(dirtyDelta.amount)}
                </span>
              {/key}
            {/if}
            <span class="text-[9px] font-semibold uppercase tracking-wider text-muted">
              {hudStore.t('playerinfo.dirty_label')}
            </span>
            <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
              {formatMoney(info.dirtyMoney)}
            </span>
            {#if dirtyDelta && isLeftAlign}
              {#key dirtyDelta.id}
                <span
                  class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                  style="background: {hexRgba(dirtyDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(dirtyDelta.amount)}
                </span>
              {/key}
            {/if}
          </div>
        </div>
      {/if}
    </div>

  {:else if config.style === 'card'}
    <!-- 3. GLASS DASHBOARD: Unified frosted panel with accent-tinted header fill & clean balance cells -->
    <div
      class="w-max overflow-hidden whitespace-nowrap rounded-[13px]"
      style="background: rgba(11, 14, 20, 0.92);"
    >
      {#if hasIdentityRow}
        <div
          class="flex flex-nowrap items-center gap-2.5 px-3 py-2 {justifyClass}"
          style="background: {hexRgba(palette.accent, 0.13)};"
        >
          {#if showId}
            <span
              class="inline-flex shrink-0 items-center rounded-[6px] px-1.5 py-[2.5px] font-sans text-[10.5px] font-bold tabular-nums leading-none"
              style="background: {palette.accent}; color: {accentInk};"
            >
              #{displayId}
            </span>
          {/if}

          {#if showJob}
            <span class="inline-flex shrink-0 items-center gap-1.5 leading-none">
              <span
                class="h-[6px] w-[6px] shrink-0 rounded-full"
                style="background: {info.onDuty ? palette.cash : '#5a6475'};"
              ></span>
              <span class="text-[11.5px] font-semibold text-ink">{displayJob}</span>
              {#if displayJobGrade}
                <span class="text-[10.5px] text-secondary">· {displayJobGrade}</span>
              {/if}
            </span>
          {/if}

          {#if showGang}
            <span
              class="inline-flex shrink-0 items-center gap-1 rounded-[6px] px-1.5 py-[2px] text-[10.5px] font-semibold leading-none"
              style="background: {hexRgba(palette.gang, 0.18)}; color: {palette.gang}; opacity: {gangHiddenNaturally ? 0.45 : 1};"
            >
              <PulseIcon name="users" size={11} />
              <span>{displayGang}</span>
            </span>
          {/if}

          {#if showTime}
            <span class="ml-auto inline-flex shrink-0 items-center pl-2 font-sans text-[11px] font-semibold tabular-nums leading-none text-ink/90">
              <span>{clockParts.hh}</span><span class="animate-clock-colon inline-block -translate-y-[0.5px] px-[0.5px]">:</span><span>{clockParts.mm}</span>
            </span>
          {/if}
        </div>
      {/if}

      {#if hasEconomyRow}
        <div class="flex flex-nowrap items-center gap-1 p-1.5">
          {#if showCash}
            <div
              class="flex shrink-0 items-center gap-2 rounded-[9px] px-2.5 py-1.5"
              style="background: rgba(255, 255, 255, 0.04);"
            >
              <span
                class="flex h-6 w-6 shrink-0 items-center justify-center rounded-[7px]"
                style="background: {hexRgba(palette.cash, 0.18)}; color: {palette.cash};"
              >
                <PulseIcon name="wallet" size={12.5} />
              </span>
              <div class="leading-tight">
                <div class="flex items-center gap-1">
                  <span class="text-[9px] font-semibold uppercase tracking-wider text-muted">
                    {hudStore.t('playerinfo.cash_label')}
                  </span>
                  {#if cashDelta}
                    {#key cashDelta.id}
                      <span
                        class="animate-delta-pop font-sans text-[9.5px] font-bold tabular-nums"
                        style="color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                      >
                        {formatDelta(cashDelta.amount)}
                      </span>
                    {/key}
                  {/if}
                </div>
                <div class="font-sans text-[12px] font-bold tabular-nums text-ink">
                  {formatMoney(info.cash)}
                </div>
              </div>
            </div>
          {/if}

          {#if showBank}
            <div
              class="flex shrink-0 items-center gap-2 rounded-[9px] px-2.5 py-1.5"
              style="background: rgba(255, 255, 255, 0.04);"
            >
              <span
                class="flex h-6 w-6 shrink-0 items-center justify-center rounded-[7px]"
                style="background: {hexRgba(palette.bank, 0.18)}; color: {palette.bank};"
              >
                <PulseIcon name="bank" size={12.5} />
              </span>
              <div class="leading-tight">
                <div class="flex items-center gap-1">
                  <span class="text-[9px] font-semibold uppercase tracking-wider text-muted">
                    {hudStore.t('playerinfo.bank_label')}
                  </span>
                  {#if bankDelta}
                    {#key bankDelta.id}
                      <span
                        class="animate-delta-pop font-sans text-[9.5px] font-bold tabular-nums"
                        style="color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                      >
                        {formatDelta(bankDelta.amount)}
                      </span>
                    {/key}
                  {/if}
                </div>
                <div class="font-sans text-[12px] font-bold tabular-nums text-ink">
                  {formatMoney(info.bank)}
                </div>
              </div>
            </div>
          {/if}

          {#if showDirty}
            <div
              class="flex shrink-0 items-center gap-2 rounded-[9px] px-2.5 py-1.5 transition-opacity"
              style="background: rgba(255, 255, 255, 0.04); opacity: {dirtyHiddenNaturally ? 0.45 : 1};"
            >
              <span
                class="flex h-6 w-6 shrink-0 items-center justify-center rounded-[7px]"
                style="background: {hexRgba(palette.dirty, 0.18)}; color: {palette.dirty};"
              >
                <PulseIcon name="dirty-money" size={13} />
              </span>
              <div class="leading-tight">
                <div class="flex items-center gap-1">
                  <span class="text-[9px] font-semibold uppercase tracking-wider text-muted">
                    {hudStore.t('playerinfo.dirty_label')}
                  </span>
                  {#if dirtyDelta}
                    {#key dirtyDelta.id}
                      <span
                        class="animate-delta-pop font-sans text-[9.5px] font-bold tabular-nums"
                        style="color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                      >
                        {formatDelta(dirtyDelta.amount)}
                      </span>
                    {/key}
                  {/if}
                </div>
                <div class="font-sans text-[12px] font-bold tabular-nums text-ink">
                  {formatMoney(info.dirtyMoney)}
                </div>
              </div>
            </div>
          {/if}
        </div>
      {/if}
    </div>

  {:else if config.style === 'banner'}
    <!-- 4. CINEMA RIBBON: Single-line ultra-slim top status ribbon anchored by solid accent ID block -->
    <div
      class="inline-flex h-[32px] w-max flex-nowrap items-center overflow-hidden whitespace-nowrap rounded-[9px] leading-none"
      style="background: rgba(11, 14, 20, 0.92);"
    >
      {#if showId}
        <div
          class="flex h-full shrink-0 items-center gap-1 px-2.5 font-sans text-[11.5px] font-extrabold tabular-nums"
          style="background: {palette.accent}; color: {accentInk};"
        >
          <PulseIcon name="user" size={11.5} />
          <span>{displayId}</span>
        </div>
      {/if}

      <div class="flex flex-nowrap items-center gap-3 px-3">
        {#if showJob}
          <span class="inline-flex shrink-0 items-center gap-1.5">
            <span style="color: {palette.job};">
              <PulseIcon name="briefcase" size={12} />
            </span>
            <span class="text-[11.5px] font-semibold text-ink">{displayJob}</span>
            {#if displayJobGrade}
              <span class="text-[10.5px] text-secondary">{displayJobGrade}</span>
            {/if}
            <span
              class="h-[5.5px] w-[5.5px] shrink-0 rounded-full"
              style="background: {info.onDuty ? palette.cash : '#5a6475'};"
            ></span>
          </span>
        {/if}

        {#if showGang}
          <span
            class="inline-flex shrink-0 items-center gap-1.5 transition-opacity"
            style="opacity: {gangHiddenNaturally ? 0.45 : 1};"
          >
            <span style="color: {palette.gang};">
              <PulseIcon name="users" size={12} />
            </span>
            <span class="text-[11.5px] font-semibold text-ink">{displayGang}</span>
          </span>
        {/if}

        {#if (showJob || showGang) && hasEconomyRow}
          <span class="h-3.5 w-[1px] shrink-0 bg-white/[0.12]"></span>
        {/if}

        {#if showCash}
          <span class="inline-flex shrink-0 items-center gap-1.5">
            <span style="color: {palette.cash};">
              <PulseIcon name="wallet" size={12} />
            </span>
            <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
              {formatMoney(info.cash)}
            </span>
            {#if cashDelta}
              {#key cashDelta.id}
                <span
                  class="animate-delta-pop font-sans text-[10px] font-bold tabular-nums"
                  style="color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(cashDelta.amount)}
                </span>
              {/key}
            {/if}
          </span>
        {/if}

        {#if showBank}
          <span class="inline-flex shrink-0 items-center gap-1.5">
            <span style="color: {palette.bank};">
              <PulseIcon name="bank" size={12} />
            </span>
            <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
              {formatMoney(info.bank)}
            </span>
            {#if bankDelta}
              {#key bankDelta.id}
                <span
                  class="animate-delta-pop font-sans text-[10px] font-bold tabular-nums"
                  style="color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(bankDelta.amount)}
                </span>
              {/key}
            {/if}
          </span>
        {/if}

        {#if showDirty}
          <span
            class="inline-flex shrink-0 items-center gap-1.5 transition-opacity"
            style="opacity: {dirtyHiddenNaturally ? 0.45 : 1};"
          >
            <span style="color: {palette.dirty};">
              <PulseIcon name="dirty-money" size={12.5} />
            </span>
            <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
              {formatMoney(info.dirtyMoney)}
            </span>
            {#if dirtyDelta}
              {#key dirtyDelta.id}
                <span
                  class="animate-delta-pop font-sans text-[10px] font-bold tabular-nums"
                  style="color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                >
                  {formatDelta(dirtyDelta.amount)}
                </span>
              {/key}
            {/if}
          </span>
        {/if}

        {#if showTime}
          <span class="h-3.5 w-[1px] shrink-0 bg-white/[0.12]"></span>
          <span class="inline-flex shrink-0 items-center gap-1 font-sans text-[11.5px] font-semibold tabular-nums text-secondary">
            <span>{clockParts.hh}</span><span class="animate-clock-colon inline-block -translate-y-[0.5px] px-[0.5px]">:</span><span>{clockParts.mm}</span>
          </span>
        {/if}
      </div>
    </div>

  {:else if config.style === 'skew'}
    <!-- 5. CYBER SLANT: Motorsport angled parallelogram badges with bold solid icon fill caps -->
    <div class="flex w-max flex-col gap-1.5 whitespace-nowrap {alignItemsClass}">
      {#if hasIdentityRow}
        <div class="flex flex-nowrap items-center gap-1.5 {justifyClass}">
          {#if showId}
            <div
              class="inline-flex h-[26px] shrink-0 -skew-x-[12deg] items-stretch overflow-hidden rounded-[4px]"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center px-2"
                style="background: {palette.accent}; color: {accentInk};"
              >
                <span class="skew-x-[12deg] font-sans text-[10.5px] font-extrabold uppercase tracking-wider">
                  {hudStore.t('playerinfo.id_label')}
                </span>
              </span>
              <span class="flex items-center px-2.5">
                <span class="skew-x-[12deg] font-sans text-[12px] font-bold tabular-nums text-ink">
                  {displayId}
                </span>
              </span>
            </div>
          {/if}

          {#if showJob}
            <div
              class="inline-flex h-[26px] shrink-0 -skew-x-[12deg] items-stretch overflow-hidden rounded-[4px]"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center px-2"
                style="background: {palette.job}; color: {jobInk};"
              >
                <span class="skew-x-[12deg]"><PulseIcon name="briefcase" size={11.5} /></span>
              </span>
              <span class="flex items-center gap-1.5 px-2.5">
                <span class="skew-x-[12deg] inline-flex items-center gap-1.5 text-[11.5px] font-semibold text-ink">
                  <span>{displayJob}</span>
                  {#if displayJobGrade}
                    <span class="text-[10.5px] font-medium text-secondary">{displayJobGrade}</span>
                  {/if}
                  <span
                    class="h-[5.5px] w-[5.5px] rounded-full"
                    style="background: {info.onDuty ? palette.cash : '#5a6475'};"
                  ></span>
                </span>
              </span>
            </div>
          {/if}

          {#if showGang}
            <div
              class="inline-flex h-[26px] shrink-0 -skew-x-[12deg] items-stretch overflow-hidden rounded-[4px] transition-opacity"
              style="background: rgba(11, 14, 20, 0.88); opacity: {gangHiddenNaturally ? 0.45 : 1};"
            >
              <span
                class="flex items-center px-2"
                style="background: {palette.gang}; color: {gangInk};"
              >
                <span class="skew-x-[12deg]"><PulseIcon name="users" size={11.5} /></span>
              </span>
              <span class="flex items-center px-2.5">
                <span class="skew-x-[12deg] inline-flex items-center gap-1 text-[11.5px] font-semibold text-ink">
                  <span>{displayGang}</span>
                  {#if displayGangGrade}
                    <span class="text-[10.5px] font-medium text-secondary">{displayGangGrade}</span>
                  {/if}
                </span>
              </span>
            </div>
          {/if}

          {#if showTime}
            <div
              class="inline-flex h-[26px] shrink-0 -skew-x-[12deg] items-center rounded-[4px] px-2.5"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span class="skew-x-[12deg] inline-flex items-center font-sans text-[12px] font-bold tabular-nums text-ink">
                <span>{clockParts.hh}</span><span class="animate-clock-colon inline-block -translate-y-[0.5px] px-[0.5px]">:</span><span>{clockParts.mm}</span>
              </span>
            </div>
          {/if}
        </div>
      {/if}

      {#if hasEconomyRow}
        <div class="flex flex-nowrap items-center gap-1.5 {justifyClass}">
          {#if showCash}
            <div
              class="inline-flex h-[26px] shrink-0 -skew-x-[12deg] items-stretch overflow-hidden rounded-[4px]"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center px-2"
                style="background: {palette.cash}; color: {cashInk};"
              >
                <span class="skew-x-[12deg]"><PulseIcon name="wallet" size={11.5} /></span>
              </span>
              <span class="flex items-center px-2.5">
                <span class="skew-x-[12deg] inline-flex items-center gap-1.5 font-sans text-[12px] font-bold tabular-nums text-ink">
                  <span>{formatMoney(info.cash)}</span>
                  {#if cashDelta}
                    {#key cashDelta.id}
                      <span
                        class="animate-delta-pop text-[10px]"
                        style="color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                      >
                        {formatDelta(cashDelta.amount)}
                      </span>
                    {/key}
                  {/if}
                </span>
              </span>
            </div>
          {/if}

          {#if showBank}
            <div
              class="inline-flex h-[26px] shrink-0 -skew-x-[12deg] items-stretch overflow-hidden rounded-[4px]"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center px-2"
                style="background: {palette.bank}; color: {bankInk};"
              >
                <span class="skew-x-[12deg]"><PulseIcon name="bank" size={11.5} /></span>
              </span>
              <span class="flex items-center px-2.5">
                <span class="skew-x-[12deg] inline-flex items-center gap-1.5 font-sans text-[12px] font-bold tabular-nums text-ink">
                  <span>{formatMoney(info.bank)}</span>
                  {#if bankDelta}
                    {#key bankDelta.id}
                      <span
                        class="animate-delta-pop text-[10px]"
                        style="color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                      >
                        {formatDelta(bankDelta.amount)}
                      </span>
                    {/key}
                  {/if}
                </span>
              </span>
            </div>
          {/if}

          {#if showDirty}
            <div
              class="inline-flex h-[26px] shrink-0 -skew-x-[12deg] items-stretch overflow-hidden rounded-[4px] transition-opacity"
              style="background: rgba(11, 14, 20, 0.88); opacity: {dirtyHiddenNaturally ? 0.45 : 1};"
            >
              <span
                class="flex items-center px-2"
                style="background: {palette.dirty}; color: {dirtyInk};"
              >
                <span class="skew-x-[12deg]"><PulseIcon name="dirty-money" size={12} /></span>
              </span>
              <span class="flex items-center px-2.5">
                <span class="skew-x-[12deg] inline-flex items-center gap-1.5 font-sans text-[12px] font-bold tabular-nums text-ink">
                  <span>{formatMoney(info.dirtyMoney)}</span>
                  {#if dirtyDelta}
                    {#key dirtyDelta.id}
                      <span
                        class="animate-delta-pop text-[10px]"
                        style="color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                      >
                        {formatDelta(dirtyDelta.amount)}
                      </span>
                    {/key}
                  {/if}
                </span>
              </span>
            </div>
          {/if}
        </div>
      {/if}
    </div>

  {:else if config.style === 'bento'}
    <!-- 6. BENTO GRID: Modular Apple-inspired multi-tile blocks with gradient-tinted fills -->
    <div class="flex w-max flex-col gap-1.5 whitespace-nowrap {alignItemsClass}">
      {#if hasIdentityRow}
        <div class="flex flex-nowrap items-stretch gap-1.5 {justifyClass}">
          {#if showId || showJob || showGang}
            <div
              class="flex shrink-0 items-center gap-2 rounded-[11px] px-2.5 py-2"
              style="background: linear-gradient(135deg, {hexRgba(palette.accent, 0.16)}, rgba(11, 14, 20, 0.92) 62%);"
            >
              {#if showId}
                <div
                  class="flex h-[28px] min-w-[28px] shrink-0 items-center justify-center rounded-[8px] px-1.5 font-sans text-[11.5px] font-extrabold tabular-nums"
                  style="background: {palette.accent}; color: {accentInk};"
                >
                  {displayId}
                </div>
              {/if}

              <div class="flex flex-col gap-0.5 leading-none">
                {#if showJob}
                  <div class="flex items-center gap-1.5">
                    <span class="text-[12px] font-bold text-ink">{displayJob}</span>
                    {#if displayJobGrade}
                      <span class="text-[10.5px] font-medium text-secondary">{displayJobGrade}</span>
                    {/if}
                    <span
                      class="h-[5.5px] w-[5.5px] rounded-full"
                      style="background: {info.onDuty ? palette.cash : '#5a6475'};"
                    ></span>
                  </div>
                {/if}
                {#if showGang}
                  <div
                    class="flex items-center gap-1 text-[10px] font-semibold"
                    style="color: {palette.gang}; opacity: {gangHiddenNaturally ? 0.45 : 1};"
                  >
                    <PulseIcon name="users" size={10} />
                    <span>{displayGang}{displayGangGrade ? ` · ${displayGangGrade}` : ''}</span>
                  </div>
                {/if}
              </div>
            </div>
          {/if}

          {#if showTime}
            <div
              class="flex shrink-0 flex-col items-center justify-center rounded-[11px] px-3 py-1.5 leading-none"
              style="background: rgba(11, 14, 20, 0.92);"
            >
              <span class="inline-flex items-center font-sans text-[14px] font-bold tabular-nums tracking-tight text-ink">
                <span>{clockParts.hh}</span><span class="animate-clock-colon inline-block -translate-y-[0.5px] px-[0.5px]">:</span><span>{clockParts.mm}</span>
              </span>
            </div>
          {/if}
        </div>
      {/if}

      {#if hasEconomyRow}
        <div class="flex flex-nowrap items-stretch gap-1.5 {justifyClass}">
          {#if showCash}
            <div
              class="flex min-w-[96px] shrink-0 flex-col gap-1 rounded-[11px] px-2.5 py-2 leading-none"
              style="background: linear-gradient(180deg, {hexRgba(palette.cash, 0.16)}, rgba(11, 14, 20, 0.92) 72%);"
            >
              <div class="flex items-center justify-between gap-2">
                <span class="text-[9px] font-bold uppercase tracking-wider" style="color: {palette.cash};">
                  {hudStore.t('playerinfo.cash_label')}
                </span>
                <span style="color: {palette.cash};">
                  <PulseIcon name="wallet" size={11.5} />
                </span>
              </div>
              <div class="flex items-baseline gap-1.5">
                <span class="font-sans text-[12.5px] font-bold tabular-nums text-ink">
                  {formatMoney(info.cash)}
                </span>
                {#if cashDelta}
                  {#key cashDelta.id}
                    <span
                      class="animate-delta-pop font-sans text-[9.5px] font-bold tabular-nums"
                      style="color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                    >
                      {formatDelta(cashDelta.amount)}
                    </span>
                  {/key}
                {/if}
              </div>
            </div>
          {/if}

          {#if showBank}
            <div
              class="flex min-w-[96px] shrink-0 flex-col gap-1 rounded-[11px] px-2.5 py-2 leading-none"
              style="background: linear-gradient(180deg, {hexRgba(palette.bank, 0.16)}, rgba(11, 14, 20, 0.92) 72%);"
            >
              <div class="flex items-center justify-between gap-2">
                <span class="text-[9px] font-bold uppercase tracking-wider" style="color: {palette.bank};">
                  {hudStore.t('playerinfo.bank_label')}
                </span>
                <span style="color: {palette.bank};">
                  <PulseIcon name="bank" size={11.5} />
                </span>
              </div>
              <div class="flex items-baseline gap-1.5">
                <span class="font-sans text-[12.5px] font-bold tabular-nums text-ink">
                  {formatMoney(info.bank)}
                </span>
                {#if bankDelta}
                  {#key bankDelta.id}
                    <span
                      class="animate-delta-pop font-sans text-[9.5px] font-bold tabular-nums"
                      style="color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                    >
                      {formatDelta(bankDelta.amount)}
                    </span>
                  {/key}
                {/if}
              </div>
            </div>
          {/if}

          {#if showDirty}
            <div
              class="flex min-w-[96px] shrink-0 flex-col gap-1 rounded-[11px] px-2.5 py-2 leading-none transition-opacity"
              style="background: linear-gradient(180deg, {hexRgba(palette.dirty, 0.16)}, rgba(11, 14, 20, 0.92) 72%); opacity: {dirtyHiddenNaturally ? 0.45 : 1};"
            >
              <div class="flex items-center justify-between gap-2">
                <span class="text-[9px] font-bold uppercase tracking-wider" style="color: {palette.dirty};">
                  {hudStore.t('playerinfo.dirty_label')}
                </span>
                <span style="color: {palette.dirty};">
                  <PulseIcon name="dirty-money" size={12} />
                </span>
              </div>
              <div class="flex items-baseline gap-1.5">
                <span class="font-sans text-[12.5px] font-bold tabular-nums text-ink">
                  {formatMoney(info.dirtyMoney)}
                </span>
                {#if dirtyDelta}
                  {#key dirtyDelta.id}
                    <span
                      class="animate-delta-pop font-sans text-[9.5px] font-bold tabular-nums"
                      style="color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                    >
                      {formatDelta(dirtyDelta.amount)}
                    </span>
                  {/key}
                {/if}
              </div>
            </div>
          {/if}
        </div>
      {/if}
    </div>

  {:else if config.style === 'split'}
    <!-- 7. SOLID SPLIT: High-contrast two-tone capsules (100% solid color cap + matte dark value fill) -->
    <div class="flex w-max flex-col gap-1.5 whitespace-nowrap {alignItemsClass}">
      {#if hasIdentityRow}
        <div class="flex flex-nowrap items-center gap-1.5 {justifyClass}">
          {#if showId}
            <div
              class="inline-flex h-[27px] shrink-0 items-stretch overflow-hidden rounded-[8px] leading-none"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center justify-center px-2"
                style="background: {palette.accent}; color: {accentInk};"
              >
                <PulseIcon name="user" size={12} />
              </span>
              <span class="flex items-center gap-1 px-2.5">
                <span class="text-[9.5px] font-semibold uppercase tracking-wider text-muted">
                  {hudStore.t('playerinfo.id_label')}
                </span>
                <span class="font-sans text-[12px] font-bold tabular-nums text-ink">{displayId}</span>
              </span>
            </div>
          {/if}

          {#if showTime}
            <div
              class="inline-flex h-[27px] shrink-0 items-stretch overflow-hidden rounded-[8px] leading-none"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center justify-center px-2"
                style="background: rgba(255, 255, 255, 0.14); color: #f8fafc;"
              >
                <PulseIcon name="clock" size={11.5} />
              </span>
              <span class="flex items-center px-2.5 font-sans text-[12px] font-bold tabular-nums text-ink">
                <span>{clockParts.hh}</span><span class="animate-clock-colon inline-block -translate-y-[0.5px] px-[0.5px]">:</span><span>{clockParts.mm}</span>
              </span>
            </div>
          {/if}

          {#if showJob}
            <div
              class="inline-flex h-[27px] shrink-0 items-stretch overflow-hidden rounded-[8px] leading-none"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center justify-center px-2"
                style="background: {palette.job}; color: {jobInk};"
              >
                <PulseIcon name="briefcase" size={12} />
              </span>
              <span class="flex items-center gap-1.5 px-2.5">
                <span class="text-[11.5px] font-semibold text-ink">{displayJob}</span>
                {#if displayJobGrade}
                  <span class="text-[10.5px] text-secondary">· {displayJobGrade}</span>
                {/if}
                <span
                  class="h-[6px] w-[6px] shrink-0 rounded-full"
                  style="background: {info.onDuty ? palette.cash : '#5a6475'};"
                ></span>
              </span>
            </div>
          {/if}

          {#if showGang}
            <div
              class="inline-flex h-[27px] shrink-0 items-stretch overflow-hidden rounded-[8px] leading-none transition-opacity"
              style="background: rgba(11, 14, 20, 0.88); opacity: {gangHiddenNaturally ? 0.45 : 1};"
            >
              <span
                class="flex items-center justify-center px-2"
                style="background: {palette.gang}; color: {gangInk};"
              >
                <PulseIcon name="users" size={12} />
              </span>
              <span class="flex items-center gap-1.5 px-2.5">
                <span class="text-[11.5px] font-semibold text-ink">{displayGang}</span>
                {#if displayGangGrade}
                  <span class="text-[10.5px] text-secondary">· {displayGangGrade}</span>
                {/if}
              </span>
            </div>
          {/if}
        </div>
      {/if}

      {#if hasEconomyRow}
        <div class="flex flex-nowrap items-center gap-1.5 {justifyClass}">
          {#if showCash}
            <div
              class="inline-flex h-[27px] shrink-0 items-stretch overflow-hidden rounded-[8px] leading-none"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center justify-center px-2"
                style="background: {palette.cash}; color: {cashInk};"
              >
                <PulseIcon name="wallet" size={12} />
              </span>
              <span class="flex items-center gap-1.5 px-2.5">
                <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                  {formatMoney(info.cash)}
                </span>
                {#if cashDelta}
                  {#key cashDelta.id}
                    <span
                      class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                      style="background: {hexRgba(cashDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                    >
                      {formatDelta(cashDelta.amount)}
                    </span>
                  {/key}
                {/if}
              </span>
            </div>
          {/if}

          {#if showBank}
            <div
              class="inline-flex h-[27px] shrink-0 items-stretch overflow-hidden rounded-[8px] leading-none"
              style="background: rgba(11, 14, 20, 0.88);"
            >
              <span
                class="flex items-center justify-center px-2"
                style="background: {palette.bank}; color: {bankInk};"
              >
                <PulseIcon name="bank" size={12} />
              </span>
              <span class="flex items-center gap-1.5 px-2.5">
                <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                  {formatMoney(info.bank)}
                </span>
                {#if bankDelta}
                  {#key bankDelta.id}
                    <span
                      class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                      style="background: {hexRgba(bankDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                    >
                      {formatDelta(bankDelta.amount)}
                    </span>
                  {/key}
                {/if}
              </span>
            </div>
          {/if}

          {#if showDirty}
            <div
              class="inline-flex h-[27px] shrink-0 items-stretch overflow-hidden rounded-[8px] leading-none transition-opacity"
              style="background: rgba(11, 14, 20, 0.88); opacity: {dirtyHiddenNaturally ? 0.45 : 1};"
            >
              <span
                class="flex items-center justify-center px-2"
                style="background: {palette.dirty}; color: {dirtyInk};"
              >
                <PulseIcon name="dirty-money" size={12.5} />
              </span>
              <span class="flex items-center gap-1.5 px-2.5">
                <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                  {formatMoney(info.dirtyMoney)}
                </span>
                {#if dirtyDelta}
                  {#key dirtyDelta.id}
                    <span
                      class="animate-delta-pop rounded px-1 py-[1px] font-sans text-[9.5px] font-bold tabular-nums"
                      style="background: {hexRgba(dirtyDelta.amount > 0 ? palette.cash : palette.dirty, 0.2)}; color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                    >
                      {formatDelta(dirtyDelta.amount)}
                    </span>
                  {/key}
                {/if}
              </span>
            </div>
          {/if}
        </div>
      {/if}
    </div>

  {:else}
    <!-- 8. MINIMAL BARE: Soft-fill frameless typographic capsules synced to active palette -->
    <div class="flex w-max flex-col gap-1 whitespace-nowrap {alignItemsClass}">
      {#if hasIdentityRow}
        <div
          class="inline-flex flex-nowrap items-center gap-2.5 rounded-full px-3 py-[5px] leading-none {justifyClass}"
          style="background: rgba(9, 12, 18, 0.78);"
        >
          {#if showId}
            <span
              class="inline-flex shrink-0 items-center font-sans text-[11.5px] font-bold tabular-nums"
              style="color: {palette.accent};"
            >
              #{displayId}
            </span>
          {/if}
          {#if showJob}
            <span class="inline-flex shrink-0 items-center gap-1.5 text-[11.5px] font-semibold text-ink">
              <span
                class="h-[5.5px] w-[5.5px] shrink-0 rounded-full"
                style="background: {info.onDuty ? palette.cash : '#5a6475'};"
              ></span>
              <span>{displayJob}</span>
              {#if displayJobGrade}
                <span class="font-normal text-secondary">· {displayJobGrade}</span>
              {/if}
            </span>
          {/if}
          {#if showGang}
            <span
              class="inline-flex shrink-0 items-center gap-1 text-[11px] font-medium"
              style="color: {palette.gang}; opacity: {gangHiddenNaturally ? 0.45 : 1};"
            >
              <PulseIcon name="users" size={11} />
              <span>{displayGang}</span>
            </span>
          {/if}
          {#if showTime}
            <span class="inline-flex shrink-0 items-center font-sans text-[11.5px] font-semibold tabular-nums text-secondary">
              <span>{clockParts.hh}</span><span class="animate-clock-colon inline-block -translate-y-[0.5px] px-[0.5px]">:</span><span>{clockParts.mm}</span>
            </span>
          {/if}
        </div>
      {/if}

      {#if hasEconomyRow}
        <div
          class="inline-flex flex-nowrap items-center gap-3 rounded-full px-3 py-[5px] leading-none {justifyClass}"
          style="background: rgba(9, 12, 18, 0.78);"
        >
          {#if showCash}
            <span class="inline-flex shrink-0 items-center gap-1.5">
              <span style="color: {palette.cash};">
                <PulseIcon name="wallet" size={12} />
              </span>
              <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                {formatMoney(info.cash)}
              </span>
              {#if cashDelta}
                {#key cashDelta.id}
                  <span
                    class="animate-delta-pop font-sans text-[10px] font-bold tabular-nums"
                    style="color: {cashDelta.amount > 0 ? palette.cash : palette.dirty};"
                  >
                    {formatDelta(cashDelta.amount)}
                  </span>
                {/key}
              {/if}
            </span>
          {/if}

          {#if showBank}
            <span class="inline-flex shrink-0 items-center gap-1.5">
              <span style="color: {palette.bank};">
                <PulseIcon name="bank" size={12} />
              </span>
              <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                {formatMoney(info.bank)}
              </span>
              {#if bankDelta}
                {#key bankDelta.id}
                  <span
                    class="animate-delta-pop font-sans text-[10px] font-bold tabular-nums"
                    style="color: {bankDelta.amount > 0 ? palette.cash : palette.dirty};"
                  >
                    {formatDelta(bankDelta.amount)}
                  </span>
                {/key}
              {/if}
            </span>
          {/if}

          {#if showDirty}
            <span
              class="inline-flex shrink-0 items-center gap-1.5 transition-opacity"
              style="opacity: {dirtyHiddenNaturally ? 0.45 : 1};"
            >
              <span style="color: {palette.dirty};">
                <PulseIcon name="dirty-money" size={12.5} />
              </span>
              <span class="font-sans text-[12px] font-bold tabular-nums text-ink">
                {formatMoney(info.dirtyMoney)}
              </span>
              {#if dirtyDelta}
                {#key dirtyDelta.id}
                  <span
                    class="animate-delta-pop font-sans text-[10px] font-bold tabular-nums"
                    style="color: {dirtyDelta.amount > 0 ? palette.cash : palette.dirty};"
                  >
                    {formatDelta(dirtyDelta.amount)}
                  </span>
                {/key}
              {/if}
            </span>
          {/if}
        </div>
      {/if}
    </div>
  {/if}
{/if}
