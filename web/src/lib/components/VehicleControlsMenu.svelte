<script lang="ts" module>
  function hexToRgb(hex: string): [number, number, number] {
    const clean = (hex || '').trim().replace('#', '');
    if (/^[0-9a-fA-F]{6}$/.test(clean)) {
      return [
        parseInt(clean.slice(0, 2), 16),
        parseInt(clean.slice(2, 4), 16),
        parseInt(clean.slice(4, 6), 16),
      ];
    }
    return [0, 0, 0];
  }

  function hexRgba(hex: string, alpha: number): string {
    const [r, g, b] = hexToRgb(hex);
    return `rgba(${r}, ${g}, ${b}, ${Math.max(0, Math.min(1, alpha)).toFixed(2)})`;
  }

  function darkenHex(hex: string, factor = 0.22): string {
    const [r, g, b] = hexToRgb(hex);
    const d = (v: number) => Math.max(0, Math.min(255, Math.floor(v * (1 - factor)))).toString(16).padStart(2, '0');
    return `#${d(r)}${d(g)}${d(b)}`;
  }

  function contrastInk(hex: string): string {
    const [r, g, b] = hexToRgb(hex);
    return (r * 299 + g * 587 + b * 114) / 1000 >= 128 ? '#0d1016' : '#ffffff';
  }
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import {
    mdiAirplaneLanding,
    mdiAnchor,
    mdiArrowLeftBold,
    mdiArrowRightBold,
    mdiCarConvertible,
    mdiCarCruiseControl,
    mdiCarDoor,
    mdiCarLightDimmed,
    mdiCarSeat,
    mdiHazardLights,
    mdiLightbulb,
    mdiSeatbelt,
    mdiSteering,
  } from '@mdi/js';
  import { DEFAULT_SETTINGS, clamp } from '$lib/defaults';
  import { fetchNui, isFiveM } from '$lib/nui';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { settingsStore } from '$lib/stores/settings.svelte';
  import type { VehicleControlsState, VehicleMenuConfig } from '$lib/types';

  interface Props {
    open: boolean;
    stateData: VehicleControlsState;
    config?: VehicleMenuConfig;
    inline?: boolean;
    onClose?: () => void;
    onPreviewAction?: (action: string, value?: string | number) => void;
  }

  let {
    open,
    stateData,
    config,
    inline = false,
    onClose,
    onPreviewAction,
  }: Props = $props();

  const theme = $derived(config ?? settingsStore.active.vehicleMenu ?? DEFAULT_SETTINGS.vehicleMenu);
  const bgRgba = $derived(hexRgba(theme.bgColor || '#000000', clamp(theme.bgOpacity ?? 0.55, 0.2, 1)));
  const btnBg = $derived(theme.buttonColor || '#222222');
  const btnBorder = $derived(darkenHex(btnBg, 0.22));
  const iconCol = $derived(theme.iconColor || '#ffffff');
  const badgeContrast = $derived(contrastInk(iconCol));
  const ledInactive = $derived(hexRgba(theme.inactiveColor || '#4b5563', 0.52));
  const ledOff = $derived(theme.offColor || '#ef4444');
  const ledOn = $derived(theme.onColor || '#45eb45');
  const menuScale = $derived(clamp(theme.scale ?? 1.0, 0.75, 1.35));

  type ControlIconKind =
    | 'engine'
    | 'mdi'
    | 'hood'
    | 'trunk'
    | 'door'
    | 'window'
    | 'seat';

  interface ControlButton {
    id: string;
    kind: ControlIconKind;
    mdiPath?: string;
    badgeIndex?: number; // 0 = driver steering wheel, >=1 = seat/door number (badgeIndex + 1)
    ledColor: string;
    action: string;
    value?: string | number;
    title: string;
  }

  async function triggerAction(action: string, value?: string | number) {
    if (inline) {
      onPreviewAction?.(action, value);
      return;
    }
    if (isFiveM) {
      await fetchNui('vehicleControlAction', { action, value });
      return;
    }
    hudStore.applyDevVehicleControlAction(action, value);
  }

  function handleClose() {
    onClose?.();
  }

  onMount(() => {
    if (inline) return;
    const onKeyup = (e: KeyboardEvent) => {
      if (!open || hudStore.mode !== 'normal') return;
      if (e.key === 'Escape') {
        e.preventDefault();
        handleClose();
      }
    };
    window.addEventListener('keyup', onKeyup);
    return () => window.removeEventListener('keyup', onKeyup);
  });

  // Grouped 2-row tactile button grid matching reference layout
  const groups = $derived.by<ControlButton[][]>(() => {
    const d = stateData;
    const cat = d.category;
    const result: ControlButton[][] = [];

    // Group 1: Engine Start / Stop (Driver only)
    if (!d.isPassenger) {
      result.push([
        {
          id: 'engine',
          kind: 'engine',
          ledColor: d.engineStatus ? ledOn : ledOff,
          action: 'TOGGLE_ENGINE',
          title: hudStore.t('vehcontrol.engine'),
        },
      ]);
    }

    // Group 2: Signals, Safety, Cruise, Lights, Roof / Anchor / Gear (Driver only)
    if (!d.isPassenger) {
      const mainControls: ControlButton[] = [];
      if (cat === 'land') {
        mainControls.push(
          {
            id: 'ind-left',
            kind: 'mdi',
            mdiPath: mdiArrowLeftBold,
            ledColor: d.indicatingLeft ? ledOn : ledInactive,
            action: 'INDICATE',
            value: 'left',
            title: hudStore.t('vehcontrol.left_signal'),
          },
          {
            id: 'ind-hazard',
            kind: 'mdi',
            mdiPath: mdiHazardLights,
            ledColor: d.hazards ? ledOn : ledInactive,
            action: 'INDICATE',
            value: 'hazards',
            title: hudStore.t('vehcontrol.hazards'),
          },
          {
            id: 'ind-right',
            kind: 'mdi',
            mdiPath: mdiArrowRightBold,
            ledColor: d.indicatingRight ? ledOn : ledInactive,
            action: 'INDICATE',
            value: 'right',
            title: hudStore.t('vehcontrol.right_signal'),
          }
        );
        if (!d.isBike) {
          mainControls.push({
            id: 'seatbelt',
            kind: 'mdi',
            mdiPath: mdiSeatbelt,
            ledColor: d.seatbelt ? ledOn : ledInactive,
            action: 'TOGGLE_SEATBELT',
            title: hudStore.t('vehcontrol.seatbelt'),
          });
        }
        mainControls.push({
          id: 'cruise',
          kind: 'mdi',
          mdiPath: mdiCarCruiseControl,
          ledColor: d.cruiseControl ? ledOn : ledInactive,
          action: 'TOGGLE_CRUISE_CONTROL',
          title: hudStore.t('vehcontrol.cruise'),
        });
      }

      mainControls.push(
        {
          id: 'headlights',
          kind: 'mdi',
          mdiPath: mdiCarLightDimmed,
          ledColor: d.headlights ? ledOn : ledInactive,
          action: 'TOGGLE_HEADLIGHTS',
          title: hudStore.t('vehcontrol.headlights'),
        },
        {
          id: 'interior-light',
          kind: 'mdi',
          mdiPath: mdiLightbulb,
          ledColor: d.interiorLight ? ledOn : ledInactive,
          action: 'TOGGLE_INTERIOR_LIGHT',
          title: hudStore.t('vehcontrol.interior_light'),
        }
      );

      if (d.isConvertible) {
        mainControls.push({
          id: 'convertible',
          kind: 'mdi',
          mdiPath: mdiCarConvertible,
          ledColor: d.convertibleRoofRaised ? ledOff : ledOn,
          action: 'TOGGLE_CONVERTIBLE_ROOF',
          title: hudStore.t('vehcontrol.roof'),
        });
      }

      if (cat === 'sea') {
        mainControls.push({
          id: 'anchor',
          kind: 'mdi',
          mdiPath: mdiAnchor,
          ledColor: d.anchored ? ledOn : d.anchorTooFast ? ledOff : ledInactive,
          action: 'TOGGLE_ANCHOR',
          title: hudStore.t('vehcontrol.anchor'),
        });
      }

      if (cat === 'air') {
        mainControls.push({
          id: 'landing-gear',
          kind: 'mdi',
          mdiPath: mdiAirplaneLanding,
          ledColor: d.landingGearDown ? ledOn : ledOff,
          action: 'TOGGLE_GEAR',
          title: hudStore.t('vehcontrol.landing_gear'),
        });
      }

      if (mainControls.length > 0) result.push(mainControls);
    }

    // Group 3: Bonnet (Hood = 4) & Boot (Trunk = 5) (Driver only)
    if (!d.isPassenger) {
      const lids: ControlButton[] = [];
      if (d.availableDoors[4]) {
        lids.push({
          id: 'door-hood',
          kind: 'hood',
          ledColor: d.doors[4] ? ledOn : ledInactive,
          action: 'TOGGLE_VEHICLE_DOOR',
          value: 4,
          title: hudStore.t('vehcontrol.hood'),
        });
      }
      if (d.availableDoors[5]) {
        lids.push({
          id: 'door-trunk',
          kind: 'trunk',
          ledColor: d.doors[5] ? ledOn : ledInactive,
          action: 'TOGGLE_VEHICLE_DOOR',
          value: 5,
          title: hudStore.t('vehcontrol.trunk'),
        });
      }
      if (lids.length > 0) result.push(lids);
    }

    // Group 4: Cabin Doors (0..3)
    const cabinDoors: ControlButton[] = [];
    for (let i = 0; i < 4; i++) {
      if (d.availableDoors[i]) {
        cabinDoors.push({
          id: `door-${i}`,
          kind: 'door',
          badgeIndex: i,
          ledColor: d.doors[i] ? ledOn : ledInactive,
          action: 'TOGGLE_VEHICLE_DOOR',
          value: i,
          title: `${hudStore.t('vehcontrol.door')} ${i + 1}`,
        });
      }
    }
    if (cabinDoors.length > 0) result.push(cabinDoors);

    // Group 5: Windows (0..3, land non-bike only)
    if (cat === 'land' && !d.isBike) {
      const winBtns: ControlButton[] = [];
      for (let i = 0; i < d.availableWindows.length; i++) {
        if (d.availableWindows[i]) {
          winBtns.push({
            id: `win-${i}`,
            kind: 'window',
            badgeIndex: i,
            ledColor: d.windows[i] ? ledOn : ledInactive,
            action: 'TOGGLE_VEHICLE_WINDOW',
            value: i,
            title: `${hudStore.t('vehcontrol.window')} ${i + 1}`,
          });
        }
      }
      if (winBtns.length > 0) result.push(winBtns);
    }

    // Group 6: Vehicle Seats (-1..seatsCount-2)
    const seatCount = Math.max(0, Math.min(8, d.seatsCount || 0));
    if (seatCount > 0) {
      const seatBtns: ControlButton[] = [];
      for (let i = 0; i < seatCount; i++) {
        const seatState = d.seats[i] ?? 'free';
        seatBtns.push({
          id: `seat-${i}`,
          kind: 'seat',
          badgeIndex: i,
          ledColor:
            seatState === 'in_seat'
              ? ledOn
              : seatState === 'occupied'
                ? ledOff
                : ledInactive,
          action: 'SET_VEHICLE_SEAT',
          value: i - 1,
          title: i === 0 ? hudStore.t('vehcontrol.driver_seat') : `${hudStore.t('vehcontrol.seat')} ${i + 1}`,
        });
      }
      result.push(seatBtns);
    }

    return result;
  });
</script>

{#snippet dockBody()}
  <div
    class="pointer-events-auto relative rounded-xl px-3 py-2.5 text-white"
    style="background: {bgRgba}; {inline ? '' : `transform: scale(${menuScale}); transform-origin: bottom center;`}"
  >
    <!-- Top-Right Floating ESC Close Pill (live dock only) -->
    {#if !inline}
      <button
        type="button"
        onclick={handleClose}
        class="absolute -top-[36px] right-0 flex cursor-pointer items-center gap-1.5 rounded-lg px-2.5 py-1 text-xs font-medium text-white transition-opacity hover:opacity-90"
        style="background: {bgRgba};"
      >
        <kbd
          class="rounded border-b-[2px] px-[5px] py-[1px] text-[10px] font-bold leading-none"
          style="color: {iconCol}; background: {btnBg}; border-color: {btnBorder};"
        >
          ESC
        </kbd>
        <span style="color: {iconCol};">{hudStore.t('vehcontrol.close')}</span>
      </button>
    {/if}

    <!-- Horizontal Row of 2-Row Button Groups -->
    <div class="flex items-center gap-4">
      {#each groups as grp, gIdx (gIdx)}
        <div
          class="grid shrink-0 gap-2"
          style="grid-template-columns: repeat({Math.max(1, Math.ceil(grp.length / 2))}, 55px);"
        >
          {#each grp as btn (btn.id)}
            <button
              type="button"
              title={btn.title}
              onclick={() => triggerAction(btn.action, btn.value)}
              class="flex h-[52px] w-[55px] cursor-pointer flex-col items-center justify-center gap-1 rounded-xl border-[2px] border-t-0 border-b-[5px] outline-none transition-transform active:border-t-[2px] active:border-b-[1px]"
              style="background: {btnBg}; border-color: {btnBorder};"
            >
              <div class="relative flex h-[30px] w-[30px] shrink-0 items-center justify-center">
                {#if btn.kind === 'engine'}
                  <div
                    class="flex flex-col items-center text-[8.5px] font-bold uppercase leading-[1.05]"
                    style="color: {iconCol};"
                  >
                    <span
                      class="mb-[2px] border-b pb-[1px] text-[6.5px] tracking-wider opacity-75"
                      style="border-color: {iconCol};"
                    >
                      Engine
                    </span>
                    <span>Start</span>
                    <span>Stop</span>
                  </div>
                {:else if btn.kind === 'mdi' && btn.mdiPath}
                  <svg viewBox="0 0 24 24" class="h-[22px] w-[22px]" fill={iconCol} aria-hidden="true">
                    <path d={btn.mdiPath} />
                  </svg>
                {:else if btn.kind === 'hood'}
                  <!-- Side-profile car with front hood raised -->
                  <svg viewBox="0 0 32 24" class="h-[22px] w-[28px]" fill={iconCol} aria-hidden="true">
                    <path d="M3.5 11.4 L11.4 6.4 L12.5 8.1 L4.6 13.1 Z" />
                    <path
                      d="M3 14.8 C3 13.7 3.8 12.9 4.9 12.9 L12.2 12.9 L15.5 8.1 C16.1 7.3 17 6.9 18 6.9 L24.2 6.9 C25.2 6.9 26.1 7.4 26.6 8.3 L28.7 12.1 C29.5 12.5 30 13.3 30 14.2 L30 16.5 C30 17.2 29.4 17.8 28.7 17.8 L26.5 17.8 A3.1 3.1 0 0 0 20.5 17.8 L11.5 17.8 A3.1 3.1 0 0 0 5.5 17.8 L4.1 17.8 C3.5 17.8 3 17.2 3 16.5 Z M16.4 8.8 L14.4 12.1 L20.8 12.1 L20.8 8.8 Z M22.3 8.8 L22.3 12.1 L26.5 12.1 L24.7 8.8 Z"
                    />
                    <circle cx="8.5" cy="17.8" r="2.2" />
                    <circle cx="23.5" cy="17.8" r="2.2" />
                  </svg>
                {:else if btn.kind === 'trunk'}
                  <!-- Side-profile car with rear trunk raised -->
                  <svg viewBox="0 0 32 24" class="h-[22px] w-[28px]" fill={iconCol} aria-hidden="true">
                    <path d="M23.2 11.4 L28.0 6.0 L29.5 7.3 L24.7 12.7 Z" />
                    <path
                      d="M2 14.5 C2 13.3 2.9 12.4 4.1 12.2 L9.8 11.6 L13.4 7.7 C14.1 7.0 15.0 6.6 16.0 6.6 L21.6 6.6 C22.5 6.6 23.3 7.1 23.8 7.9 L25.6 11.8 L28.4 12.4 C29.3 12.6 30 13.4 30 14.3 L30 16.5 C30 17.2 29.4 17.8 28.7 17.8 L26.5 17.8 A3.1 3.1 0 0 0 20.5 17.8 L11.5 17.8 A3.1 3.1 0 0 0 5.5 17.8 L3.3 17.8 C2.6 17.8 2 17.2 2 16.5 Z M14.4 8.6 L12.0 11.8 L18.2 11.8 L18.2 8.6 Z M19.7 8.6 L19.7 11.8 L23.5 11.8 L21.9 8.6 Z"
                    />
                    <circle cx="8.5" cy="17.8" r="2.2" />
                    <circle cx="23.5" cy="17.8" r="2.2" />
                  </svg>
                {:else if btn.kind === 'door' || btn.kind === 'window' || btn.kind === 'seat'}
                  {#if btn.kind === 'door'}
                    <svg viewBox="0 0 24 24" class="h-[22px] w-[22px]" fill={iconCol} aria-hidden="true">
                      <path d={mdiCarDoor} />
                    </svg>
                  {:else if btn.kind === 'window'}
                    <svg viewBox="0 0 24 24" class="mt-[1px] h-[20px] w-[20px]" fill={iconCol} aria-hidden="true">
                      <path d="M4 19V11.2L9.8 5H20V19H4ZM6.2 17H17.8V12.6H6.2V17ZM6.6 10.8H17.8V7H10.7L6.6 10.8Z" />
                    </svg>
                  {:else}
                    <svg viewBox="0 0 24 24" class="mt-[1px] h-[23px] w-[23px]" fill={iconCol} aria-hidden="true">
                      <path d={mdiCarSeat} />
                    </svg>
                  {/if}

                  {#if btn.badgeIndex !== undefined}
                    <span
                      class="absolute -top-[1px] -right-[6px] flex h-[13px] w-[13px] items-center justify-center rounded-full border text-[9px] font-black leading-none"
                      style="
                        border-color: {btnBorder};
                        background: {btn.badgeIndex === 0 ? btnBg : iconCol};
                        color: {btn.badgeIndex === 0 ? iconCol : badgeContrast};
                      "
                    >
                      {#if btn.badgeIndex === 0}
                        <svg viewBox="0 0 24 24" class="h-[11px] w-[11px]" fill={iconCol} aria-hidden="true">
                          <path d={mdiSteering} />
                        </svg>
                      {:else}
                        {btn.badgeIndex + 1}
                      {/if}
                    </span>
                  {/if}
                {/if}
              </div>

              <!-- Tactile Status LED Pill -->
              <div class="h-[5px] w-[12px] rounded-full transition-colors duration-150" style="background: {btn.ledColor};"></div>
            </button>
          {/each}
        </div>
      {/each}
    </div>
  </div>
{/snippet}

{#if open}
  {#if inline}
    <div class="inline-flex select-none">
      {@render dockBody()}
    </div>
  {:else}
    <div class="pointer-events-none fixed inset-x-0 bottom-4 z-40 flex justify-center select-none">
      {@render dockBody()}
    </div>
  {/if}
{/if}
