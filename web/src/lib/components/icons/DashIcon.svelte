<script lang="ts">
  import {
    DASH_ICONS,
    DASH_ICON_OFF_COLOR,
    DASH_TONE_HEX,
    type DashIconName,
    type DashIconTone,
  } from './dashIcons';

  interface Props {
    name: DashIconName;
    size?: number;
    /** Active (lit) uses semantic tone color; inactive dims to translucent white. */
    active?: boolean;
    /** Optional explicit color override when active. */
    color?: string;
    /** Optional semantic tone override ('red' | 'amber' | 'green' | 'blue' | 'white'). */
    tone?: DashIconTone;
    /** Optional dim color override when active is false. */
    dimColor?: string;
    /** Adds a crisp vector dark hairline behind the glyph for frameless readability over bright game backgrounds. */
    outline?: boolean;
    class?: string;
    title?: string;
  }

  let {
    name,
    size = 20,
    active = true,
    color,
    tone,
    dimColor = DASH_ICON_OFF_COLOR,
    outline = false,
    class: className = '',
    title,
  }: Props = $props();

  const meta = $derived(DASH_ICONS[name]);
  const resolvedColor = $derived.by(() => {
    if (!active) return dimColor;
    if (color) return color;
    const t = tone ?? meta.tone;
    return DASH_TONE_HEX[t];
  });
</script>

<!-- Automotive dashboard icon sourced from Material Design Icons (@mdi/js, Apache-2.0) -->
<svg
  xmlns="http://www.w3.org/2000/svg"
  width={size}
  height={size}
  viewBox="0 0 24 24"
  fill="currentColor"
  class="block shrink-0 transition-colors duration-150 {className}"
  style="color: {resolvedColor};"
  aria-hidden={title ? undefined : 'true'}
  aria-label={title}
  role={title ? 'img' : undefined}
>
  {#if title}
    <title>{title}</title>
  {/if}
  <path
    d={meta.path}
    stroke={outline ? 'rgba(6, 9, 16, 0.78)' : undefined}
    stroke-width={outline ? 1.8 : undefined}
    stroke-linejoin={outline ? 'round' : undefined}
    paint-order={outline ? 'stroke' : undefined}
  />
</svg>
