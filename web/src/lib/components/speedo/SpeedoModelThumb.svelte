<script lang="ts">
  import type { SpeedoModelId } from '$lib/types';

  interface Props {
    model: SpeedoModelId;
    active?: boolean;
  }

  let { model, active = false }: Props = $props();

  const accent = $derived(active ? 'var(--pulse-accent, #38bdf8)' : '#94a3b8');
  const ink = $derived(active ? '#f8fafc' : '#cbd5e1');
  const dim = $derived(active ? 'rgba(255,255,255,0.22)' : 'rgba(255,255,255,0.13)');
  const shell = $derived(active ? 'rgba(255,255,255,0.08)' : 'rgba(255,255,255,0.04)');
</script>

<!-- Ultra-lightweight static schematic thumbnail (zero gradients, zero rAF, zero dynamic imports -> 0ms tab switching) -->
<svg
  viewBox="0 0 120 48"
  class="h-[46px] w-full max-w-[126px] shrink-0"
  fill="none"
  aria-hidden="true"
>
  {#if model === 'lfa'}
    <!-- Left & right satellite wings + luminous center tach ring -->
    <path d="M25 11 A26 26 0 0 0 25 37" stroke={dim} stroke-width="2.4" stroke-linecap="round" />
    <path d="M22.5 22 A26 26 0 0 0 25 37" stroke={accent} stroke-width="2.4" stroke-linecap="round" />
    <path d="M95 11 A26 26 0 0 1 95 37" stroke={dim} stroke-width="2.4" stroke-linecap="round" />
    <path d="M97.5 19 A26 26 0 0 1 95 37" stroke="#f59e0b" stroke-width="2.4" stroke-linecap="round" />
    <circle cx="60" cy="24" r="18" fill={shell} stroke={dim} stroke-width="2" />
    <path d="M45 33 A18 18 0 1 1 76 16" stroke={accent} stroke-width="2.5" stroke-linecap="round" />
    <path d="M74 12 A18 18 0 0 1 78 24" stroke="#ef4444" stroke-width="2.5" stroke-linecap="round" />
    <rect x="52" y="20" width="16" height="5.5" rx="1.5" fill={ink} />
    <rect x="56" y="28" width="8" height="2.4" rx="1" fill={accent} />

  {:else if model === 's2000'}
    <!-- Sweeping JDM segmented arch + digital bar -->
    <rect x="14" y="6" width="92" height="36" rx="10" fill={shell} stroke={dim} stroke-width="1.3" />
    <path d="M23 31 C28 15, 52 11, 88 12" stroke={dim} stroke-width="4" stroke-dasharray="4 2.2" />
    <path d="M23 31 C28 15, 50 11, 74 12" stroke="#fb923c" stroke-width="4" stroke-dasharray="4 2.2" />
    <path d="M78 12 L94 12.5" stroke="#ef4444" stroke-width="4" stroke-dasharray="4 2.2" />
    <rect x="44" y="22" width="24" height="8" rx="1.5" fill={ink} />
    <rect x="73" y="23" width="10" height="7" rx="1.5" fill={accent} />
    <rect x="24" y="35" width="72" height="2.2" rx="1" fill={dim} />

  {:else if model === 'vintage'}
    <!-- Classic 1961 round VDO chrome dial + needle + drum odometer -->
    <circle cx="60" cy="24" r="20" fill={shell} stroke={ink} stroke-width="2" />
    <circle cx="60" cy="24" r="16.5" stroke={dim} stroke-width="1.2" stroke-dasharray="1.5 3.8" />
    <rect x="51" y="31" width="18" height="4.5" rx="1" fill={dim} />
    <line x1="60" y1="24" x2="72" y2="14" stroke="#ef4444" stroke-width="2" stroke-linecap="round" />
    <circle cx="60" cy="24" r="2.6" fill={ink} />

  {:else if model === 'miata'}
    <!-- Twin 5-Pod chrome analog cluster -->
    <circle cx="15" cy="28" r="8" fill={shell} stroke={dim} stroke-width="1.4" />
    <line x1="15" y1="28" x2="19" y2="23" stroke="#ef4444" stroke-width="1.3" stroke-linecap="round" />
    <circle cx="40" cy="24" r="14.5" fill={shell} stroke={ink} stroke-width="1.6" />
    <line x1="40" y1="24" x2="49" y2="16" stroke="#ef4444" stroke-width="1.7" stroke-linecap="round" />
    <circle cx="60" cy="18" r="2" fill="#22c55e" />
    <circle cx="60" cy="24" r="2" fill={accent} />
    <circle cx="60" cy="30" r="2" fill="#f59e0b" />
    <circle cx="80" cy="24" r="14.5" fill={shell} stroke={ink} stroke-width="1.6" />
    <line x1="80" y1="24" x2="72" y2="16" stroke="#ef4444" stroke-width="1.7" stroke-linecap="round" />
    <circle cx="105" cy="28" r="8" fill={shell} stroke={dim} stroke-width="1.4" />
    <line x1="105" y1="28" x2="108" y2="23" stroke={accent} stroke-width="1.3" stroke-linecap="round" />

  {:else if model === 'moto_lcd'}
    <!-- Street LCD rectangular bevel + curved RPM + orange gear -->
    <rect x="16" y="7" width="88" height="34" rx="7" fill={shell} stroke={dim} stroke-width="1.5" />
    <path d="M23 30 Q24 14 42 13 L84 13" stroke={dim} stroke-width="3.2" stroke-linecap="round" />
    <path d="M23 30 Q24 14 42 13 L66 13" stroke={accent} stroke-width="3.2" stroke-linecap="round" />
    <rect x="38" y="21" width="24" height="8.5" rx="1.5" fill={ink} />
    <rect x="68" y="20" width="11" height="11" rx="2" fill="#f97316" />
    <path d="M88 18 L94 18 L94 33 L82 33" stroke={accent} stroke-width="2" stroke-linecap="round" stroke-linejoin="round" />

  {:else if model === 'moto_tft'}
    <!-- Wide race TFT with ascending orange ramp tach -->
    <rect x="12" y="6" width="96" height="36" rx="6" fill={shell} stroke={dim} stroke-width="1.5" />
    <path d="M19 23 L78 11 L78 18 L19 26 Z" fill="#f97316" opacity="0.88" />
    <path d="M80 11 L96 11 L96 17 L80 18 Z" fill="#ef4444" />
    <rect x="20" y="29" width="26" height="7" rx="1.5" fill={ink} />
    <rect x="52" y="27" width="11" height="10" rx="2" fill={accent} />
    <rect x="68" y="29" width="28" height="6" rx="1.5" fill={dim} />

  {:else if model === 'moto_round'}
    <!-- Round Neo-Retro Dot pod -->
    <circle cx="60" cy="24" r="20" fill={shell} stroke={dim} stroke-width="1.8" />
    <circle cx="60" cy="24" r="15.5" stroke={dim} stroke-width="3.2" stroke-dasharray="2 2.4" />
    <path d="M46 31 A15.5 15.5 0 1 1 73 15" stroke="#34d399" stroke-width="3.2" stroke-dasharray="2 2.4" />
    <rect x="51" y="20" width="18" height="6" rx="1.5" fill={ink} />
    <path d="M50 35 A12 12 0 0 0 70 35" stroke={accent} stroke-width="2" stroke-linecap="round" />

  {:else if model === 'moto_triumph'}
    <!-- Asymmetric brushed round speedo + side LCD wing -->
    <path d="M56 12 H97 C101 12 103 15 103 19 V29 C103 33 101 36 97 36 H56 Z" fill={shell} stroke={dim} stroke-width="1.4" />
    <rect x="66" y="17" width="29" height="14" rx="2" fill="#93c5fd" opacity="0.28" />
    <rect x="70" y="21" width="14" height="3" rx="1" fill={ink} />
    <rect x="70" y="26" width="20" height="2.2" rx="1" fill={accent} />
    <circle cx="42" cy="24" r="18" fill={shell} stroke={ink} stroke-width="1.8" />
    <line x1="42" y1="24" x2="52" y2="15" stroke={ink} stroke-width="1.8" stroke-linecap="round" />
    <circle cx="42" cy="24" r="2.6" fill={accent} />

  {:else if model === 'moto_retro'}
    <!-- Scrambler Glow round dial + sweep fan + lower trapezoid LCD -->
    <circle cx="60" cy="24" r="20" fill={shell} stroke={dim} stroke-width="1.8" />
    <path d="M44 26 A16 16 0 0 1 73 14 L60 24 Z" fill={accent} opacity="0.26" />
    <path d="M44 26 A16 16 0 0 1 73 14" stroke={accent} stroke-width="2.4" stroke-linecap="round" />
    <line x1="60" y1="24" x2="72" y2="15" stroke={ink} stroke-width="1.8" stroke-linecap="round" />
    <path d="M48 31 H72 L69 38 H51 Z" fill={dim} />

  {:else if model === 'moto_matic' || model === 'ev_dual'}
    <!-- Dual-screen NMAX / EV Dual hexagonal cluster -->
    <path d="M22 10 L36 6 H84 L98 10 L106 24 L98 38 L84 42 H36 L22 38 L14 24 Z" fill={shell} stroke={dim} stroke-width="1.4" />
    <rect x="34" y="10" width="52" height="9" rx="2" fill={dim} />
    <rect x="48" y="12.5" width="24" height="4" rx="1" fill={ink} />
    <rect x="30" y="22" width="60" height="16" rx="2.5" fill="rgba(0,0,0,0.28)" stroke={dim} stroke-width="1" />
    <path d="M36 33 Q42 25 60 25 Q78 25 84 33" stroke={accent} stroke-width="2.2" stroke-linecap="round" />
    <rect x="52" y="31" width="4" height="3" rx="0.8" fill={accent} />
    <rect x="58" y="31" width="4" height="3" rx="0.8" fill={accent} />
    <rect x="64" y="31" width="4" height="3" rx="0.8" fill={dim} />

  {:else if model === 'moto_pcx' || model === 'ev_pcx'}
    <!-- 5-inch RoadSync TFT with curved-to-flat ribbon + side fuel/battery card -->
    <rect x="14" y="7" width="92" height="34" rx="6" fill={shell} stroke={dim} stroke-width="1.5" />
    <path d="M22 25 Q23 13 38 13 H96" stroke={dim} stroke-width="3" stroke-linecap="round" />
    <path d="M22 25 Q23 13 38 13 H74" stroke={accent} stroke-width="3" stroke-linecap="round" />
    <rect x="20" y="28" width="12" height="9" rx="2" fill={dim} />
    <rect x="22" y="31" width="8" height="4" rx="1" fill={model === 'ev_pcx' ? '#34d399' : accent} />
    <rect x="44" y="20" width="26" height="9" rx="1.5" fill={ink} />
    <rect x="76" y="22" width="20" height="4" rx="1.2" fill={dim} />
    <rect x="76" y="29" width="14" height="4" rx="1.2" fill={accent} opacity="0.7" />

  {:else if model === 'ev_sport'}
    <!-- Panoramic EV Sport cockpit: left dial + right slope graph + wings -->
    <rect x="10" y="7" width="100" height="34" rx="8" fill={shell} stroke={dim} stroke-width="1.4" />
    <circle cx="38" cy="24" r="12" stroke={dim} stroke-width="2" />
    <path d="M28 29 A12 12 0 1 1 48 18" stroke={accent} stroke-width="2.2" stroke-linecap="round" />
    <line x1="38" y1="24" x2="45" y2="17" stroke="#ef4444" stroke-width="1.6" stroke-linecap="round" />
    <rect x="57" y="13" width="22" height="7" rx="1.5" fill={ink} />
    <path d="M57 32 L68 27 L80 25 L96 18 L96 32 Z" fill={accent} opacity="0.28" />
    <path d="M57 32 L68 27 L80 25 L96 18" stroke={accent} stroke-width="1.8" stroke-linecap="round" />

  {:else if model === 'ev_orb'}
    <!-- Circular EV Wave Orb with liquid battery fill -->
    <circle cx="60" cy="24" r="20" fill={shell} stroke={accent} stroke-width="1.8" />
    <path d="M43 31 Q52 27 60 31 Q68 35 77 31 A18 18 0 0 1 43 31 Z" fill={accent} opacity="0.32" />
    <path d="M43 31 Q52 27 60 31 Q68 35 77 31" stroke={accent} stroke-width="1.4" />
    <rect x="50" y="16" width="20" height="7" rx="1.5" fill={ink} />
    <circle cx="54" cy="37" r="1.4" fill={ink} />
    <circle cx="60" cy="37" r="1.4" fill={accent} />
    <circle cx="66" cy="37" r="1.4" fill={dim} />

  {:else if model === 'ev_drive'}
    <!-- Minimalist chamfered EV Drive OLED -->
    <path d="M22 8 H98 L108 18 V32 L98 40 H22 L12 32 V18 Z" fill={shell} stroke={dim} stroke-width="1.4" />
    <path d="M24 14 H86" stroke={dim} stroke-width="3" stroke-linecap="round" />
    <path d="M24 14 H66" stroke={accent} stroke-width="3" stroke-linecap="round" />
    <rect x="46" y="20" width="28" height="8" rx="1.5" fill={ink} />
    <path d="M28 34 H40 M45 34 H57 M62 34 H74 M79 34 H91" stroke={accent} stroke-width="2.4" stroke-linecap="round" />

  {:else if model === 'cycle_modern'}
    <!-- Frameless hairline cycle arc ring -->
    <path d="M26 35 A34 34 0 0 1 94 35" stroke={dim} stroke-width="2.2" stroke-linecap="round" />
    <path d="M26 35 A34 34 0 0 1 76 14" stroke={accent} stroke-width="3" stroke-linecap="round" />
    <rect x="49" y="22" width="22" height="8" rx="1.5" fill={ink} />
    <rect x="54" y="33" width="12" height="2.4" rx="1" fill={accent} />

  {:else if model === 'cycle_computer'}
    <!-- GPS Bike Computer screen -->
    <rect x="34" y="5" width="52" height="38" rx="7" fill={shell} stroke={dim} stroke-width="1.6" />
    <rect x="40" y="10" width="40" height="12" rx="2" fill={dim} />
    <rect x="47" y="13" width="26" height="6" rx="1.2" fill={ink} />
    <rect x="40" y="26" width="18" height="11" rx="2" fill={dim} />
    <rect x="62" y="26" width="18" height="11" rx="2" fill={dim} />
    <rect x="43" y="30" width="12" height="3" rx="1" fill={accent} />
    <rect x="65" y="30" width="12" height="3" rx="1" fill={ink} opacity="0.65" />

  {:else if model === 'cycle_minimal'}
    <!-- Ultra-clean minimal cycle readout -->
    <rect x="42" y="14" width="36" height="11" rx="2" fill={ink} />
    <rect x="48" y="29" width="24" height="3" rx="1.5" fill={accent} />
    <circle cx="34" cy="20" r="2" fill={dim} />
    <circle cx="86" cy="20" r="2" fill={dim} />

  {:else if model === 'boat_modern'}
    <!-- Circular Marine Smart Knob dial -->
    <circle cx="60" cy="24" r="20" fill={shell} stroke={dim} stroke-width="2" />
    <path d="M44 30 A17 17 0 1 1 76 18" stroke={accent} stroke-width="2.4" stroke-linecap="round" />
    <rect x="50" y="17" width="20" height="6.5" rx="1.5" fill={ink} />
    <path d="M48 31 Q54 28 60 31 Q66 34 72 31" stroke={accent} stroke-width="1.5" stroke-linecap="round" />

  {:else if model === 'boat_minimal'}
    <!-- Clean frameless marine readout + heading bar -->
    <rect x="30" y="12" width="32" height="10" rx="2" fill={ink} />
    <rect x="68" y="14" width="20" height="6" rx="1.5" fill={accent} opacity="0.8" />
    <rect x="30" y="28" width="60" height="3" rx="1.5" fill={dim} />
    <rect x="30" y="28" width="38" height="3" rx="1.5" fill={accent} />

  {:else if model === 'air_analogue'}
    <!-- Aviation Smart Knob with artificial horizon -->
    <circle cx="60" cy="24" r="20" fill={shell} stroke={dim} stroke-width="2" />
    <line x1="43" y1="25" x2="77" y2="22" stroke={accent} stroke-width="1.5" />
    <path d="M54 24 H57 L60 26.5 L63 24 H66" stroke="#f59e0b" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" />
    <rect x="52" y="12" width="16" height="4.5" rx="1" fill={ink} />
    <rect x="53" y="32" width="14" height="3" rx="1" fill={dim} />

  {:else}
    <!-- Digital EFIS Glass Cockpit (speed tape | pitch ladder | altitude tape) -->
    <rect x="14" y="6" width="92" height="36" rx="6" fill={shell} stroke={dim} stroke-width="1.4" />
    <rect x="20" y="11" width="14" height="26" rx="2" fill={dim} />
    <rect x="86" y="11" width="14" height="26" rx="2" fill={dim} />
    <line x1="42" y1="24" x2="78" y2="24" stroke={accent} stroke-width="1.6" />
    <line x1="50" y1="17" x2="70" y2="17" stroke={ink} stroke-width="1.2" opacity="0.7" />
    <line x1="50" y1="31" x2="70" y2="31" stroke={ink} stroke-width="1.2" opacity="0.7" />
    <rect x="22" y="21" width="10" height="5" rx="1" fill={ink} />
    <rect x="88" y="21" width="10" height="5" rx="1" fill={ink} />
  {/if}
</svg>
