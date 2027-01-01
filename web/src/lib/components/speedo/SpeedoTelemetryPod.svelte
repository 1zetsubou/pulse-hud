<script lang="ts" module>
  let podUid = 0;
</script>

<script lang="ts">
  import { SPEEDO_FONT_CSS, clamp } from '$lib/defaults';
  import type { SpeedUnit, SpeedoNumFont, TripPopEntry } from '$lib/types';

  interface Props {
    pops: TripPopEntry[];
    unit?: SpeedUnit;
    numFont?: SpeedoNumFont;
    accentColor?: string;
    editorPreview?: boolean;
    durationMs?: number;
  }

  let {
    pops = [],
    unit = 'kmh',
    numFont = 'default',
    accentColor = '#38bdf8',
    editorPreview = false,
    durationMs = 4200,
  }: Props = $props();

  const uid = `ledpod-${++podUid}`;
  const CX = 90;
  const CY = 90;
  const SEG_COUNT = 21;
  // Upper symmetrical arch matching the classic 52mm round gauge (just above 9 o'clock -> 12 o'clock -> just above 3 o'clock)
  const START_DEG = 184;
  const END_DEG = 356;
  const SWEEP_DEG = END_DEG - START_DEG;

  const isMph = $derived(unit === 'mph');
  const unitLabel = $derived(isMph ? 'MPH' : 'KM/H');

  const fontFamily = $derived(
    numFont === 'default'
      ? "'Pulse Orbitron', 'Pulse ChakraPetch', ui-monospace, monospace"
      : (SPEEDO_FONT_CSS[numFont] ?? SPEEDO_FONT_CSS.tech)
  );

  function polar(r: number, deg: number): [number, number] {
    const rad = (deg * Math.PI) / 180;
    return [CX + r * Math.cos(rad), CY + r * Math.sin(rad)];
  }

  function segPoly(rIn: number, rOut: number, deg0: number, deg1: number): string {
    const [x0, y0] = polar(rIn, deg0);
    const [x1, y1] = polar(rOut, deg0);
    const [x2, y2] = polar(rOut, deg1);
    const [x3, y3] = polar(rIn, deg1);
    return `${x0.toFixed(2)},${y0.toFixed(2)} ${x1.toFixed(2)},${y1.toFixed(2)} ${x2.toFixed(2)},${y2.toFixed(2)} ${x3.toFixed(2)},${y3.toFixed(2)}`;
  }

  interface LedSegGeom {
    idx: number;
    points: string;
    innerHighlight: string;
    isMajor: boolean;
  }

  // Precompute 21 crisp radial LED segment polygons (with taller 0%, 50%, 100% landmark ticks like the reference gauge)
  const LED_SEGMENTS: LedSegGeom[] = Array.from({ length: SEG_COUNT }, (_, i) => {
    const step = SWEEP_DEG / SEG_COUNT;
    const isMajor = i === 0 || i === Math.floor(SEG_COUNT / 2) || i === SEG_COUNT - 1;
    const pad = isMajor ? 1.05 : 1.35;
    const d0 = START_DEG + i * step + pad;
    const d1 = START_DEG + (i + 1) * step - pad;
    const rIn = isMajor ? 49.5 : 53.0;
    const rOut = 64.5;
    return {
      idx: i,
      points: segPoly(rIn, rOut, d0, d1),
      innerHighlight: segPoly(rIn + 2.2, rOut - 2.2, d0 + 0.55, d1 - 0.55),
      isMajor,
    };
  });

  // Outer perimeter timer ring geometry
  const TIMER_R = 69.2;
  const TIMER_CIRC = Number((2 * Math.PI * TIMER_R).toFixed(2));

  // Speed-only active pop (uses latest speed pop, or clean 274 KM/H / 170 MPH preview inside Drag Editor)
  const activeSpeedPop = $derived.by(() => {
    const speedPops = pops.filter((p) => p.kind === 'top');
    const latest = speedPops.length > 0 ? speedPops[speedPops.length - 1] : null;
    if (latest) {
      return { id: latest.id, speedMs: Math.max(0, latest.value), isPreview: false };
    }
    if (editorPreview) {
      return { id: -1, speedMs: 76.12, isPreview: true };
    }
    return null;
  });

  const displaySpeed = $derived(
    activeSpeedPop ? Math.round(activeSpeedPop.speedMs * (isMph ? 2.236936 : 3.6)) : 0
  );

  const speedRatio = $derived.by(() => {
    if (!activeSpeedPop || displaySpeed <= 0) return 0;
    const maxRef = isMph ? 190 : 300;
    return clamp(displaySpeed / maxRef, 0, 1);
  });

  const litCount = $derived(displaySpeed <= 0 ? 0 : Math.round(speedRatio * SEG_COUNT));

  const statusTone = $derived(
    speedRatio >= 0.82 ? '#ff3b30' : speedRatio >= 0.58 ? '#facc15' : '#22c55e'
  );

  const renderedLeds = $derived(
    LED_SEGMENTS.map((seg) => {
      const lit = seg.idx < litCount;
      const isTip = lit && seg.idx === litCount - 1;
      let color = 'rgba(255, 255, 255, 0.11)';
      if (lit) {
        if (seg.idx >= SEG_COUNT - 4) {
          color = '#ff3b30';
        } else if (seg.idx >= SEG_COUNT - 8) {
          color = '#facc15';
        } else {
          color = accentColor;
        }
      }
      return {
        points: seg.points,
        innerHighlight: seg.innerHighlight,
        lit,
        isTip,
        color,
      };
    })
  );
</script>

{#if activeSpeedPop}
  {#key activeSpeedPop.id}
    <div class="{activeSpeedPop.isPreview ? '' : 'animate-telemetry-in'} inline-flex items-center justify-center select-none">
      <svg
        viewBox="0 0 180 180"
        class="block h-[138px] w-[138px] overflow-visible"
        aria-label="Full LED Digital Speed Pod"
      >
        <defs>
          <!-- Classic 52mm brushed silver outer bezel (matches reference gauge) -->
          <linearGradient id={`${uid}-bezel-outer`} x1="15%" y1="6%" x2="85%" y2="94%">
            <stop offset="0%" stop-color="#f3f6fa" />
            <stop offset="28%" stop-color="#c4ccd6" />
            <stop offset="52%" stop-color="#e9eef4" />
            <stop offset="78%" stop-color="#8b94a0" />
            <stop offset="100%" stop-color="#cfd6df" />
          </linearGradient>

          <!-- Inner beveled metallic ring -->
          <linearGradient id={`${uid}-bezel-inner`} x1="82%" y1="88%" x2="18%" y2="12%">
            <stop offset="0%" stop-color="#dce2ea" />
            <stop offset="45%" stop-color="#7c8591" />
            <stop offset="100%" stop-color="#b5bec9" />
          </linearGradient>

          <!-- Pure OLED black circular face -->
          <radialGradient id={`${uid}-face`} cx="50%" cy="46%" r="54%">
            <stop offset="0%" stop-color="#141820" />
            <stop offset="68%" stop-color="#080a0f" />
            <stop offset="100%" stop-color="#040508" />
          </radialGradient>

          <!-- Subtle curved upper glass dome reflection (reference signature) -->
          <linearGradient id={`${uid}-glass`} x1="50%" y1="0%" x2="50%" y2="100%">
            <stop offset="0%" stop-color="#ffffff" stop-opacity="0.14" />
            <stop offset="72%" stop-color="#ffffff" stop-opacity="0.045" />
            <stop offset="100%" stop-color="#ffffff" stop-opacity="0.01" />
          </linearGradient>

          <!-- Jewel status LED dot radial sheen -->
          <radialGradient id={`${uid}-led-dot`} cx="36%" cy="32%" r="65%">
            <stop offset="0%" stop-color="#ffffff" stop-opacity="0.92" />
            <stop offset="32%" stop-color={statusTone} />
            <stop offset="100%" stop-color={statusTone} stop-opacity="0.55" />
          </radialGradient>

          <clipPath id={`${uid}-face-clip`}>
            <circle cx={CX} cy={CY} r="72" />
          </clipPath>
        </defs>

        <!-- Outer dark hairline rim for crisp separation on bright/day scenes -->
        <circle cx={CX} cy={CY} r="88.5" fill="#090c11" />

        <!-- Metallic Silver 52mm Bezel -->
        <circle cx={CX} cy={CY} r="87" fill={`url(#${uid}-bezel-outer)`} />
        <circle cx={CX} cy={CY} r="79.5" fill={`url(#${uid}-bezel-inner)`} />
        <circle cx={CX} cy={CY} r="74.5" fill="#06080c" />

        <!-- Pure Black OLED Dial Face -->
        <circle cx={CX} cy={CY} r="72" fill={`url(#${uid}-face)`} />

        <!-- Signature Curved Upper Glass Dome Sheen -->
        <path
          d="M 16 94 Q 90 116 164 94 L 164 16 L 16 16 Z"
          fill={`url(#${uid}-glass)`}
          clip-path={`url(#${uid}-face-clip)`}
        />

        <!-- Outer Subtle Lifetime Drain Ring (live pop-up countdown) -->
        <circle
          cx={CX}
          cy={CY}
          r={TIMER_R}
          fill="none"
          stroke="rgba(255,255,255,0.06)"
          stroke-width="1.6"
        />
        {#if !activeSpeedPop.isPreview}
          <circle
            cx={CX}
            cy={CY}
            r={TIMER_R}
            fill="none"
            stroke={statusTone}
            stroke-width="1.8"
            stroke-linecap="round"
            stroke-dasharray={TIMER_CIRC}
            transform={`rotate(-90 ${CX} ${CY})`}
            class="animate-ring-drain"
            style="--ring-circ: {TIMER_CIRC}; animation-duration: {durationMs}ms;"
          />
        {/if}

        <!-- Full-LED 21-Segment Upper Radial Arch (Zero Analog Needle) -->
        {#each renderedLeds as seg}
          <polygon points={seg.points} fill={seg.color} />
          {#if seg.lit}
            <polygon
              points={seg.innerHighlight}
              fill="#ffffff"
              opacity={seg.isTip ? '0.45' : '0.18'}
            />
          {/if}
        {/each}

        <!-- Center Digital LED Speed Readout (Speed Only) -->
        <text
          x={CX}
          y="108"
          fill="#f5f9ff"
          font-size={displaySpeed >= 100 ? '35' : '38'}
          font-weight="800"
          text-anchor="middle"
          class="tabular-nums"
          style="font-family: {fontFamily}; letter-spacing: 0.02em;"
        >
          {displaySpeed}
        </text>

        <!-- Unit Label directly beneath digital speed -->
        <text
          x={CX}
          y="125"
          fill={statusTone}
          font-size="9.5"
          font-weight="700"
          text-anchor="middle"
          letter-spacing="0.16em"
          style="font-family: 'Pulse ShareTechMono', ui-monospace, monospace;"
        >
          {unitLabel}
        </text>

        <!-- Bottom Status LED Jewel (nod to reference bottom-left green LED dot) -->
        <circle cx="60" cy="138" r="5.6" fill="#0d1118" stroke="rgba(255,255,255,0.16)" stroke-width="0.9" />
        <circle cx="60" cy="138" r="4.4" fill={`url(#${uid}-led-dot)`} />
        <ellipse cx="58.6" cy="136.4" rx="1.4" ry="0.9" fill="#ffffff" opacity="0.72" />

        <!-- Bottom Caption (mirrors reference FUEL placement, clean SPEED readout) -->
        <text
          x="97"
          y="141.5"
          fill="#dce4ef"
          font-size="9.5"
          font-weight="700"
          text-anchor="middle"
          letter-spacing="0.16em"
          style="font-family: 'Pulse ShareTechMono', ui-monospace, monospace;"
        >
          {activeSpeedPop.isPreview ? 'PREVIEW' : 'SPEED'}
        </text>
      </svg>
    </div>
  {/key}
{/if}
