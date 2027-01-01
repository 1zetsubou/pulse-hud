<script lang="ts">
  interface Props {
    label: string;
    value: number;
    min: number;
    max: number;
    step?: number;
    displayValue?: string;
    accent?: string;
    inline?: boolean;
    hint?: string;
    onchange: (value: number) => void;
  }

  let {
    label,
    value,
    min,
    max,
    step = 1,
    displayValue = '',
    accent = 'var(--pulse-accent, #6be6ff)',
    inline = false,
    hint = '',
    onchange,
  }: Props = $props();

  const fillPct = $derived(
    max > min ? Math.min(100, Math.max(0, ((value - min) / (max - min)) * 100)) : 0
  );
</script>

{#if inline}
  <div class="flex items-center justify-between gap-4 py-1.5">
    <div class="min-w-0">
      <div class="text-[12px] font-medium text-ink">{label}</div>
      {#if hint}
        <div class="text-[10.5px] leading-tight text-muted">{hint}</div>
      {/if}
    </div>
    <div class="flex shrink-0 items-center gap-2.5">
      <div class="relative flex h-[16px] w-[148px] items-center">
        <div class="pointer-events-none h-[4px] w-full overflow-hidden rounded-full bg-white/[0.10]">
          <div
            class="h-full rounded-full transition-[background-color] duration-200"
            style="width: {fillPct}%; background: {accent};"
          ></div>
        </div>
        <input
          type="range"
          class="modern-range absolute inset-0 h-full w-full cursor-pointer appearance-none bg-transparent outline-none"
          style="--thumb-color: {accent};"
          {min}
          {max}
          {step}
          {value}
          oninput={(e) => onchange(Number((e.currentTarget as HTMLInputElement).value))}
        />
      </div>
      <span class="w-[38px] shrink-0 text-right font-sans text-[11px] font-semibold tabular-nums" style="color: {accent};">
        {displayValue || value}
      </span>
    </div>
  </div>
{:else}
  <div class="space-y-1.5 py-1">
    <div class="flex items-center justify-between gap-2 text-[11.5px]">
      <span class="font-medium text-secondary">{label}</span>
      <span class="font-sans text-[11px] font-semibold tabular-nums" style="color: {accent};">
        {displayValue || value}
      </span>
    </div>
    <div class="relative flex h-[16px] items-center">
      <div class="pointer-events-none h-[4px] w-full overflow-hidden rounded-full bg-white/[0.10]">
        <div
          class="h-full rounded-full transition-[background-color] duration-200"
          style="width: {fillPct}%; background: {accent};"
        ></div>
      </div>
      <input
        type="range"
        class="modern-range absolute inset-0 h-full w-full cursor-pointer appearance-none bg-transparent outline-none"
        style="--thumb-color: {accent};"
        {min}
        {max}
        {step}
        {value}
        oninput={(e) => onchange(Number((e.currentTarget as HTMLInputElement).value))}
      />
    </div>
  </div>
{/if}

<style>
  .modern-range::-webkit-slider-thumb {
    -webkit-appearance: none;
    appearance: none;
    width: 12px;
    height: 12px;
    border-radius: 9999px;
    background: #f7f8fa;
    border: 2px solid var(--thumb-color, var(--pulse-accent, #6be6ff));
    transition: transform 140ms cubic-bezier(0.22, 1, 0.36, 1);
  }

  .modern-range::-webkit-slider-thumb:hover {
    transform: scale(1.18);
  }

  .modern-range::-webkit-slider-thumb:active {
    transform: scale(1.06);
  }
</style>
