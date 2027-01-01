<script lang="ts">
  interface Props {
    label: string;
    description?: string;
    checked: boolean;
    disabled?: boolean;
    onchange: (value: boolean) => void;
  }

  let { label, description = '', checked, disabled = false, onchange }: Props = $props();
</script>

<div class="flex items-center justify-between gap-3 py-1.5 {disabled ? 'opacity-45' : ''}">
  <div class="min-w-0">
    <div class="text-[12.5px] font-medium text-ink">{label}</div>
    {#if description}
      <div class="text-[11px] leading-tight text-muted">{description}</div>
    {/if}
  </div>
  <button
    type="button"
    role="switch"
    aria-label={label}
    aria-checked={disabled ? false : checked}
    {disabled}
    onclick={() => {
      if (!disabled) onchange(!checked);
    }}
    class="relative h-[22px] w-[40px] shrink-0 rounded-full border transition-colors duration-200 {disabled
      ? 'cursor-not-allowed border-white/10 bg-white/[0.06]'
      : checked
        ? 'border-cyan/60 bg-cyan/25'
        : 'border-white/15 bg-white/10'}"
  >
    <span
      class="block h-[16px] w-[16px] rounded-full transition-transform duration-200 {!disabled && checked
        ? 'translate-x-[20px] bg-cyan'
        : 'translate-x-[2px] bg-muted'}"
    ></span>
  </button>
</div>
