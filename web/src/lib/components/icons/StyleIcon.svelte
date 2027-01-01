<script lang="ts">
  import type { HudStyle } from '$lib/types';

  interface Props {
    style: HudStyle;
    size?: number;
    class?: string;
  }

  let { style, size = 14, class: className = '' }: Props = $props();
</script>

<svg
  width={size}
  height={size}
  viewBox="0 0 16 16"
  fill="none"
  stroke="currentColor"
  stroke-width="1.4"
  stroke-linecap="round"
  stroke-linejoin="round"
  class="shrink-0 {className}"
  aria-hidden="true"
>
  {#if style === 'squircle'}
    <!-- Rounded squircle frame with inner partial arc cue -->
    <rect x="2.2" y="2.2" width="11.6" height="11.6" rx="4" opacity="0.35" />
    <path d="M8 2.2H9.8A4 4 0 0 1 13.8 6.2V9.8A4 4 0 0 1 9.8 13.8H6.2A4 4 0 0 1 2.2 9.8V8" />
    <circle cx="8" cy="8" r="1.5" fill="currentColor" stroke="none" />

  {:else if style === 'rings'}
    <!-- Circular track + 270° progress arc -->
    <circle cx="8" cy="8" r="5.6" opacity="0.32" />
    <path d="M8 2.4A5.6 5.6 0 1 1 2.4 8" stroke-width="1.65" />
    <circle cx="8" cy="8" r="1.4" fill="currentColor" stroke="none" />

  {:else if style === 'bars'}
    <!-- Horizontal rounded bar with inner fill -->
    <rect x="1.8" y="5" width="12.4" height="6" rx="2.2" />
    <line x1="4" y1="8" x2="9.4" y2="8" stroke-width="2" />

  {:else if style === 'minimal'}
    <!-- Minimal drop silhouette with low water-level line -->
    <path d="M8 2.1C8 2.1 3.6 7.1 3.6 9.8A4.4 4.4 0 0 0 12.4 9.8C12.4 7.1 8 2.1 8 2.1Z" />
    <path d="M4.2 10.6H11.8" stroke-width="1.2" opacity="0.7" />
    <path d="M4.2 10.6A4.2 4.2 0 0 0 11.8 10.6Z" fill="currentColor" stroke="none" opacity="0.45" />

  {:else if style === 'slim'}
    <!-- Small dot icon left + thin vertical meter right -->
    <circle cx="5.2" cy="8.5" r="2.2" />
    <line x1="11.2" y1="2.8" x2="11.2" y2="13.2" opacity="0.3" stroke-width="1.8" />
    <line x1="11.2" y1="6.4" x2="11.2" y2="13.2" stroke-width="1.8" />

  {:else if style === 'gauges'}
    <!-- Tall thin vertical gauge bar over base dot -->
    <line x1="8" y1="2" x2="8" y2="9.4" opacity="0.3" stroke-width="2.1" />
    <line x1="8" y1="4.8" x2="8" y2="9.4" stroke-width="2.1" />
    <circle cx="8" cy="12.8" r="1.45" fill="currentColor" stroke="none" />

  {:else if style === 'hex'}
    <!-- Crisp hexagon outline with bottom fill hint -->
    <polygon points="8,1.8 13.4,4.9 13.4,11.1 8,14.2 2.6,11.1 2.6,4.9" />
    <polygon points="3.8,9.2 12.2,9.2 12.2,10.5 8,12.9 3.8,10.5" fill="currentColor" stroke="none" opacity="0.42" />

  {:else if style === 'pills'}
    <!-- Vertical capsule pill over tiny dot -->
    <rect x="5.4" y="1.8" width="5.2" height="9" rx="2.6" />
    <line x1="8" y1="6.3" x2="8" y2="8.8" stroke-width="2.1" />
    <circle cx="8" cy="13.3" r="1.15" fill="currentColor" stroke="none" />

  {:else if style === 'iconfill'}
    <!-- Shield/icon silhouette split horizontally (top hollow, bottom filled) -->
    <path d="M8 2.1L12.7 4V7.8C12.7 10.6 10.7 12.8 8 13.9C5.3 12.8 3.3 10.6 3.3 7.8V4L8 2.1Z" />
    <path d="M3.6 8.2H12.4C12.1 10.7 10.3 12.7 8 13.7C5.7 12.7 3.9 10.7 3.6 8.2Z" fill="currentColor" stroke="none" opacity="0.52" />

  {:else if style === 'numbers'}
    <!-- Compact badge with numeral '7' cue -->
    <rect x="1.8" y="3.8" width="12.4" height="8.4" rx="2.2" />
    <circle cx="5" cy="8" r="1.2" fill="currentColor" stroke="none" opacity="0.7" />
    <path d="M8.4 6.2H11.5L9.5 10" stroke-width="1.35" />

  {:else if style === 'cells'}
    <!-- Vertical stack of discrete bar cells -->
    <rect x="4" y="2.2" width="8" height="2.2" rx="0.8" opacity="0.32" />
    <rect x="4" y="6.9" width="8" height="2.2" rx="0.8" fill="currentColor" stroke="none" opacity="0.85" />
    <rect x="4" y="11.6" width="8" height="2.2" rx="0.8" fill="currentColor" stroke="none" />

  {:else if style === 'arcs'}
    <!-- Semicircular top arc with inner dot -->
    <path d="M2.2 11.4A5.8 5.8 0 0 1 13.8 11.4" opacity="0.32" stroke-width="1.65" />
    <path d="M2.2 11.4A5.8 5.8 0 0 1 11.4 6.7" stroke-width="1.65" />
    <circle cx="8" cy="11.2" r="1.35" fill="currentColor" stroke="none" />

  {:else if style === 'tiles'}
    <!-- Rounded square tile with bottom-half fill band -->
    <rect x="2.4" y="2.4" width="11.2" height="11.2" rx="2.6" />
    <path d="M2.8 8.4H13.2V11A2.2 2.2 0 0 1 11 13.2H5A2.2 2.2 0 0 1 2.8 11V8.4Z" fill="currentColor" stroke="none" opacity="0.48" />

  {:else if style === 'dots'}
    <!-- 8 discrete radial dots (no solid ring) -->
    <circle cx="8" cy="2.3" r="1.05" fill="currentColor" stroke="none" />
    <circle cx="12" cy="4" r="1.05" fill="currentColor" stroke="none" />
    <circle cx="13.7" cy="8" r="1.05" fill="currentColor" stroke="none" />
    <circle cx="12" cy="12" r="1.05" fill="currentColor" stroke="none" />
    <circle cx="8" cy="13.7" r="1.05" fill="currentColor" stroke="none" />
    <circle cx="4" cy="12" r="1.05" fill="currentColor" stroke="none" />
    <circle cx="2.3" cy="8" r="0.95" fill="currentColor" stroke="none" opacity="0.32" />
    <circle cx="4" cy="4" r="0.95" fill="currentColor" stroke="none" opacity="0.32" />

  {:else if style === 'inspired'}
    <!-- Full-disc conic pie wedge status circle -->
    <circle cx="8" cy="8" r="5.6" opacity="0.35" />
    <path d="M8 8V2.4A5.6 5.6 0 1 1 2.4 8Z" fill="currentColor" stroke="none" opacity="0.72" />
    <circle cx="8" cy="8" r="1.6" fill="currentColor" stroke="none" />
  {/if}
</svg>
