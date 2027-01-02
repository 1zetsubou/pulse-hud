<script lang="ts">
  import { onMount, untrack, type Component } from 'svelte';
  import {
    playBlinkerTick,
    playDoorOpenAlarm,
    playLowFuelBeep,
    playSeatbeltToggle,
    playStallWarning,
    startSeatbeltAlarm,
    stopSeatbeltAlarm,
  } from '$lib/audio';
  import { isSupportedLocale } from '$lib/defaults';
  import { fetchNui, isFiveM } from '$lib/nui';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { settingsStore } from '$lib/stores/settings.svelte';
  import HudCanvas from '$lib/components/HudCanvas.svelte';
  import CinematicBars from '$lib/components/CinematicBars.svelte';
  import ScreenVignette from '$lib/components/ScreenVignette.svelte';
  import type {
    CompassState,
    CustomStatusItem,
    FuelState,
    HudSettings,
    KeybindEntry,
    LocaleDict,
    MinimapRect,
    PlayerInfoState,
    UiMode,
    VehicleControlsState,
    VehicleState,
    VitalsState,
    VoiceState,
    WeaponState,
  } from '$lib/types';

  let DevPreviewComp = $state<Component | null>(null);
  // Lazy-loaded heavy UI chunks (cuts initial FiveM NUI startup JS drastically)
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let EditorToolbarComp = $state<Component<any> | null>(null);
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let SettingsModalComp = $state<Component<any> | null>(null);
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let VehicleControlsComp = $state<Component<any> | null>(null);

  $effect(() => {
    if (hudStore.mode === 'editor' && !EditorToolbarComp) {
      void import('$lib/components/settings/EditorToolbar.svelte').then((m) => {
        EditorToolbarComp = m.default;
      });
    } else if (hudStore.mode === 'settings' && !SettingsModalComp) {
      void import('$lib/components/settings/SettingsModal.svelte').then((m) => {
        SettingsModalComp = m.default;
      });
    }
  });

  $effect(() => {
    if (hudStore.vehicleControlsOpen && !VehicleControlsComp) {
      void import('$lib/components/VehicleControlsMenu.svelte').then((m) => {
        VehicleControlsComp = m.default;
      });
    }
  });

  $effect(() => {
    if (!isFiveM && hudStore.vehicleControlsOpen) {
      hudStore.syncDevVehicleControlsFromVehicle();
    }
  });

  interface NuiEnvelope {
    action?: string;
    data?: Record<string, unknown>;
  }

  function handleMessage(event: MessageEvent<NuiEnvelope>) {
    const payload = event.data;
    if (!payload || typeof payload.action !== 'string') return;
    const data = payload.data ?? {};

    switch (payload.action) {
      case 'hud:init': {
        const initLang = isSupportedLocale(data.lang) ? data.lang : undefined;
        if (data.locale) {
          hudStore.setLocale(data.locale as LocaleDict, initLang);
        } else if (initLang) {
          hudStore.lang = initLang;
        }
        if (data.settings) {
          settingsStore.hydrate(
            data.settings as Partial<HudSettings>,
            data.defaultMinimap as MinimapRect | undefined
          );
        }
        if (typeof data.fuelProvider === 'string') {
          hudStore.fuelProvider = data.fuelProvider;
        }
        if (typeof data.vvaRpmThreshold === 'number' && Number.isFinite(data.vvaRpmThreshold)) {
          hudStore.vvaRpmThreshold = Math.max(0.2, Math.min(0.95, data.vvaRpmThreshold));
        }
        if (typeof data.inVehicle === 'boolean') {
          hudStore.fuel.inVehicle = data.inVehicle;
          hudStore.vehicle.inVehicle = data.inVehicle;
        }
        break;
      }
      case 'hud:updateVitals': {
        Object.assign(hudStore.vitals, data as Partial<VitalsState>);
        break;
      }
      case 'hud:updateVoice': {
        Object.assign(hudStore.voice, data as Partial<VoiceState>);
        break;
      }
      case 'hud:updateFuel': {
        const fuel = data as Partial<FuelState>;
        Object.assign(hudStore.fuel, fuel);
        if (typeof fuel.provider === 'string') {
          hudStore.fuelProvider = fuel.provider;
        }
        break;
      }
      case 'hud:updateCompass': {
        Object.assign(hudStore.compass, data as Partial<CompassState>);
        break;
      }
      case 'hud:updateVehicle': {
        const nextVeh = data as Partial<VehicleState>;
        Object.assign(hudStore.vehicle, nextVeh);
        if (nextVeh.inVehicle === false) {
          hudStore.vehicleControls.doors = [false, false, false, false, false, false];
        }
        break;
      }
      case 'hud:updatePlayerInfo': {
        hudStore.updatePlayerInfo(data as Partial<PlayerInfoState> & { suppressDelta?: boolean });
        break;
      }
      case 'hud:updateWeapon': {
        Object.assign(hudStore.weapon, data as Partial<WeaponState>);
        break;
      }
      case 'hud:updateCustomStatuses': {
        const items = (data as { items?: CustomStatusItem[] }).items;
        hudStore.setCustomStatuses(Array.isArray(items) ? items : []);
        break;
      }
      case 'hud:vehicleCrash': {
        if (settingsStore.active.speedo.crashPulse) {
          hudStore.triggerCrash(Number(data.force ?? 0.7));
        }
        break;
      }
      case 'hud:tripPop': {
        if (settingsStore.active.speedo.tripPops && data.kind === 'top') {
          hudStore.pushTripPop('top', Number(data.value ?? 0));
        }
        break;
      }
      case 'hud:setVisible': {
        hudStore.visible = Boolean(data.visible);
        break;
      }
      case 'hud:setMode': {
        const nextMode = (data.mode as UiMode) || 'normal';
        if (hudStore.mode === 'normal' && nextMode !== 'normal') {
          settingsStore.beginEdit();
        }
        hudStore.mode = nextMode;
        break;
      }
      case 'hud:setCinematic': {
        hudStore.cinematic = Boolean(data.enabled);
        settingsStore.draft.cinematicMode = Boolean(data.enabled);
        settingsStore.saved.cinematicMode = Boolean(data.enabled);
        break;
      }
      case 'hud:applySettings': {
        if (data.settings) {
          settingsStore.hydrate(
            data.settings as Partial<HudSettings>,
            data.defaultMinimap as MinimapRect | undefined
          );
        }
        break;
      }
      case 'hud:setLocale': {
        const nextLang = isSupportedLocale(data.lang) ? data.lang : undefined;
        hudStore.setLocale((data.locale as LocaleDict) ?? null, nextLang);
        break;
      }
      case 'hud:setVehicleControls': {
        hudStore.vehicleControlsOpen = Boolean(data.open);
        break;
      }
      case 'hud:updateVehicleControls': {
        Object.assign(hudStore.vehicleControls, data as Partial<VehicleControlsState>);
        break;
      }
      case 'hud:playSound': {
        const au = settingsStore.active.audio;
        if (!au?.enabled || !hudStore.visible || hudStore.mode !== 'normal') break;
        const kind = data.kind;
        const peer = data.peer === true;
        if (au.seatbelt && (kind === 'seatbeltOn' || kind === 'seatbeltOff')) {
          playSeatbeltToggle(kind === 'seatbeltOn', au.volume, peer);
        }
        break;
      }
      case 'hud:updateKeybinds': {
        const items = (data as { items?: KeybindEntry[] }).items;
        if (Array.isArray(items)) {
          hudStore.setKeybinds(items);
        }
        break;
      }
    }
  }

  async function closeVehicleControls() {
    hudStore.vehicleControlsOpen = false;
    if (isFiveM) {
      await fetchNui('closeVehicleControls');
    }
  }

  async function saveAndClose() {
    await settingsStore.commit();
    hudStore.mode = 'normal';
    await fetchNui('close');
  }

  async function cancelAndClose() {
    settingsStore.cancelEdit();
    const savedLoc = settingsStore.saved.locale;
    if (savedLoc === 'auto' || savedLoc !== hudStore.lang) {
      void hudStore.switchLanguage(savedLoc);
    }
    hudStore.mode = 'normal';
    await fetchNui('close');
  }

  async function switchMode(mode: UiMode) {
    hudStore.mode = mode;
    await fetchNui('setMode', { mode });
    if (mode === 'settings' && isFiveM) {
      await fetchNui('previewCinematic', { enabled: settingsStore.draft.cinematicMode });
    }
  }

  async function resetAll() {
    await settingsStore.resetAll();
  }

  function handleKeydown(event: KeyboardEvent) {
    if (event.key === 'Escape' && hudStore.mode !== 'normal') {
      event.preventDefault();
      void cancelAndClose();
      return;
    }
    if (!isFiveM && event.key === 'F6' && hudStore.mode === 'normal') {
      event.preventDefault();
      hudStore.vehicleControlsOpen = !hudStore.vehicleControlsOpen;
      if (hudStore.vehicleControlsOpen) {
        hudStore.syncDevVehicleControlsFromVehicle();
      }
    }
  }

  onMount(() => {
    window.addEventListener('message', handleMessage);
    window.addEventListener('keydown', handleKeydown);

    if (isFiveM) {
      void fetchNui('ready');
    } else {
      // Load saved preview layout from localStorage if available & set mock state
      settingsStore.loadDevStorage();
      hudStore.visible = true;
      hudStore.fuelProvider = 'ox_fuel';
      hudStore.fuel.inVehicle = true;
      hudStore.fuel.show = true;
      hudStore.fuel.level = 64;
      hudStore.vehicle = {
        inVehicle: true,
        type: 'car',
        speedMs: 0,
        rpm: 0,
        gear: 'N',
        fuel: 14,
        isElectric: false,
        engineOn: true,
        engineHealth: 960,
        coolantTemp: 72,
        oilTemp: 62,
        oilPressure: 2.2,
        ambientTemp: 24,
        weather: 'clear',
        isNight: false,
        handbrake: false,
        seatbelt: true,
        cruise: false,
        lights: 1,
        indicators: false,
        doorOpen: false,
        absActive: false,
        driveMode: 'SPORT',
        isCvt: false,
        hasYShift: false,
        yShift: 0,
        airKind: 'plane',
        altitude: 420,
        verticalSpeed: 4.2,
        pitch: 6,
        roll: -12,
        heading: 274,
        landingGear: true,
        anchored: false,
        tripKm: 774.7,
        odoKm: 779,
        clock: '22:25',
        unit: 'kmh',
      };
      hudStore.vitals.health = 88;
      hudStore.vitals.armor = 45;
      hudStore.vitals.stress = 28;
      hudStore.vitals.stamina = 72;
      hudStore.vitals.oxygen = 100;
      hudStore.voice.talking = true;
      hudStore.voice.modeIndex = 2;
      hudStore.voice.modeKey = 'normal';
      hudStore.voice.radioChannel = 12;
      hudStore.compass = {
        heading: 24,
        waypointActive: true,
        waypointDistance: 420,
        waypointUnit: 'm',
        waypointBearing: 52,
        waypointOffRadar: true,
        zone: 'GRAND SENORA DESERT',
        street: 'ROUTE 68',
        crossing: '',
      };
      hudStore.updatePlayerInfo(
        {
          serverId: 42,
          job: 'LSPD',
          jobGrade: 'Sergeant',
          onDuty: true,
          gang: 'Ballas',
          gangGrade: 'Enforcer',
          hasGang: true,
          cash: 14850,
          bank: 248500,
          dirtyMoney: 3200,
          clock: '22:25',
          currency: '$',
          numberFormat: 'en-US',
        },
        true
      );
      hudStore.weapon = {
        equipped: true,
        hash: -2084633992,
        weaponKey: 'WEAPON_CARBINERIFLE',
        name: 'Carbine Rifle',
        clipAmmo: 24,
        reserveAmmo: 120,
        maxClip: 30,
        isMelee: false,
        infiniteAmmo: false,
      };
      // Show Vehicle Control Menu (Car Menu) immediately in browser DevPreview for manual review
      hudStore.vehicle.hasNitro = true;
      hudStore.vehicle.nitro = 78;
      hudStore.vehicle.harness = true;
      hudStore.vehicle.harnessDurability = 85;
      hudStore.vehicleControlsOpen = true;
      hudStore.syncDevVehicleControlsFromVehicle();

      if (import.meta.env.DEV) {
        void import('$lib/components/dev/DevPreview.svelte').then((mod) => {
          DevPreviewComp = mod.default;
        });
      }
    }

    return () => {
      window.removeEventListener('message', handleMessage);
      window.removeEventListener('keydown', handleKeydown);
    };
  });

  const letterboxActive = $derived(
    (hudStore.mode === 'normal' || hudStore.mode === 'settings') &&
      settingsStore.active.cinematicMode &&
      settingsStore.active.cinematicLetterbox &&
      (hudStore.visible || hudStore.mode === 'settings')
  );

  function hexToRgbChannels(hex: string): string {
    const clean = hex.trim().replace('#', '');
    if (!/^[0-9a-fA-F]{6}$/.test(clean)) return '107 230 255';
    const r = parseInt(clean.slice(0, 2), 16);
    const g = parseInt(clean.slice(2, 4), 16);
    const b = parseInt(clean.slice(4, 6), 16);
    return `${r} ${g} ${b}`;
  }

  $effect(() => {
    const accent = settingsStore.active.accentColor || '#6be6ff';
    document.documentElement.style.setProperty('--pulse-accent', accent);
    document.documentElement.style.setProperty('--pulse-accent-rgb', hexToRgbChannels(accent));
  });

  // ===== Lightweight Synthesized WebAudio Feedback Loops (zero external files, zero idle cost) =====
  // Derived primitive booleans ensure $effects ONLY re-run on actual false <-> true state transitions (prevents 60ms re-trigger spam!)
  const blinkerAudioActive = $derived(
    Boolean(
      settingsStore.active.audio?.enabled &&
        settingsStore.active.audio.blinker &&
        hudStore.visible &&
        hudStore.mode === 'normal' &&
        hudStore.vehicle.inVehicle &&
        hudStore.vehicle.indicators
    )
  );

  // 1. Mechanical turn-signal / hazard relay tick-tock
  $effect(() => {
    if (!blinkerAudioActive) return;

    let phase = true;
    playBlinkerTick(true, untrack(() => settingsStore.active.audio.volume));
    const id = window.setInterval(() => {
      phase = !phase;
      playBlinkerTick(phase, settingsStore.active.audio.volume);
    }, 420);
    return () => window.clearInterval(id);
  });

  // 2a. Mechanical buckle/unbuckle latch click on seatbelt state transitions inside cars/EVs
  const seatbeltInCar = $derived(
    hudStore.vehicle.inVehicle && (hudStore.vehicle.type === 'car' || hudStore.vehicle.type === 'ev')
  );
  const seatbeltCurrent = $derived(hudStore.vehicle.seatbelt);
  let lastTrackedSeatbelt: boolean | null = null;
  let lastTrackedInCar = false;
  $effect(() => {
    const inCarLike = seatbeltInCar;
    const sb = seatbeltCurrent;
    if (!inCarLike) {
      lastTrackedInCar = false;
      lastTrackedSeatbelt = null;
      return;
    }
    if (!lastTrackedInCar) {
      lastTrackedInCar = true;
      lastTrackedSeatbelt = sb;
      return;
    }
    if (lastTrackedSeatbelt !== null && sb !== lastTrackedSeatbelt) {
      lastTrackedSeatbelt = sb;
      const au = untrack(() => settingsStore.active.audio);
      if (au?.enabled && au.seatbelt && untrack(() => hudStore.visible && hudStore.mode === 'normal')) {
        playSeatbeltToggle(sb, au.volume);
      }
    }
  });

  // 2b. Authentic car dashboard seatbelt unbuckled alarm (carseatbeltalarm.mp3 seamless loop)
  const seatbeltAlarmTier = $derived.by<'off' | 'idle' | 'driving'>(() => {
    const au = settingsStore.active.audio;
    const v = hudStore.vehicle;
    if (
      !au?.enabled ||
      !au.seatbelt ||
      !hudStore.visible ||
      hudStore.mode !== 'normal' ||
      !v.inVehicle ||
      (v.type !== 'car' && v.type !== 'ev') ||
      !v.engineOn ||
      v.seatbelt ||
      v.harness === true
    ) {
      return 'off';
    }
    return v.speedMs > 1.4 ? 'driving' : 'idle';
  });

  const seatbeltAlarmOn = $derived(seatbeltAlarmTier !== 'off');
  const seatbeltAlarmUrgent = $derived(seatbeltAlarmTier === 'driving');
  let alarmArmed = $state(false);

  $effect(() => {
    if (!seatbeltAlarmOn) {
      alarmArmed = false;
      stopSeatbeltAlarm();
      return;
    }

    // Short grace (620ms) so unbuckle snap (seatbelt.mp3) finishes cleanly before carseatbeltalarm.mp3 begins
    const startId = window.setTimeout(() => {
      alarmArmed = true;
      startSeatbeltAlarm(
        untrack(() => settingsStore.active.audio.volume),
        untrack(() => seatbeltAlarmUrgent)
      );
    }, 620);

    return () => {
      window.clearTimeout(startId);
      alarmArmed = false;
      stopSeatbeltAlarm();
    };
  });

  // Smoothly update volume/urgency while carseatbeltalarm.mp3 is already looping (zero audio restart)
  $effect(() => {
    if (!alarmArmed || !seatbeltAlarmOn) return;
    startSeatbeltAlarm(settingsStore.active.audio.volume, seatbeltAlarmUrgent);
  });

  // 2c. Distinct driving Door-Ajar warning alarm (triggers when driving > 5 km/h with any door open)
  const doorOpenAlarmActive = $derived(
    Boolean(
      settingsStore.active.audio?.enabled &&
        settingsStore.active.audio.doorOpen !== false &&
        hudStore.visible &&
        hudStore.mode === 'normal' &&
        hudStore.vehicle.inVehicle &&
        (hudStore.vehicle.type === 'car' || hudStore.vehicle.type === 'ev') &&
        hudStore.vehicle.engineOn &&
        hudStore.vehicle.speedMs > 1.4 &&
        (hudStore.vehicle.doorOpen ||
          (hudStore.vehicleControlsOpen && hudStore.vehicleControls.doors.some(Boolean)))
    )
  );

  $effect(() => {
    if (!doorOpenAlarmActive) return;

    // Offset slightly if seatbelt alarm is active simultaneously so the two tones never clip together
    const staggerMs = untrack(() => seatbeltAlarmTier !== 'off') ? 260 : 0;
    let repeatId = 0;
    const startId = window.setTimeout(() => {
      playDoorOpenAlarm(settingsStore.active.audio.volume);
      repeatId = window.setInterval(() => {
        playDoorOpenAlarm(settingsStore.active.audio.volume);
      }, 1200);
    }, staggerMs);

    return () => {
      window.clearTimeout(startId);
      if (repeatId) window.clearInterval(repeatId);
    };
  });

  // 3. One-shot subtle low-fuel dashboard chime upon entering critical fuel (<= 15%)
  const lowFuelReset = $derived(
    !hudStore.vehicle.inVehicle || hudStore.vehicle.type === 'cycle' || hudStore.vehicle.fuel > 18
  );
  const lowFuelTrigger = $derived(
    Boolean(
      settingsStore.active.audio?.enabled &&
        settingsStore.active.audio.lowFuel &&
        hudStore.visible &&
        hudStore.mode === 'normal' &&
        hudStore.vehicle.inVehicle &&
        hudStore.vehicle.type !== 'cycle' &&
        hudStore.vehicle.engineOn &&
        hudStore.vehicle.fuel > 0 &&
        hudStore.vehicle.fuel <= 15
    )
  );
  let lowFuelAlerted = false;
  $effect(() => {
    if (lowFuelReset) {
      lowFuelAlerted = false;
      return;
    }
    if (lowFuelTrigger && !lowFuelAlerted) {
      lowFuelAlerted = true;
      playLowFuelBeep(untrack(() => settingsStore.active.audio.volume));
    }
  });

  // 4. Cockpit aviation stall caution dual-pulse tone
  const stallAudioActive = $derived.by(() => {
    const au = settingsStore.active.audio;
    const v = hudStore.vehicle;
    if (!au?.enabled || !au.stall || !hudStore.visible || hudStore.mode !== 'normal' || !v.inVehicle || v.type !== 'air') {
      return false;
    }
    const altM = Math.max(0, v.altitude ?? 0);
    const isHeli = v.airKind === 'heli';
    return (altM > 12 && !v.engineOn) || (!isHeli && altM > 22 && v.speedMs < 14 && v.speedMs > 1.5);
  });

  $effect(() => {
    if (!stallAudioActive) return;

    playStallWarning(untrack(() => settingsStore.active.audio.volume));
    const id = window.setInterval(() => {
      playStallWarning(settingsStore.active.audio.volume);
    }, 1350);
    return () => window.clearInterval(id);
  });
</script>

{#if DevPreviewComp}
  <DevPreviewComp />
{/if}

<ScreenVignette
  vitals={hudStore.vitals}
  enabled={settingsStore.active.vignette !== false}
  visible={hudStore.visible && hudStore.mode === 'normal' && !settingsStore.active.cinematicMode}
/>
<CinematicBars active={letterboxActive} />
<HudCanvas />

{#if hudStore.vehicleControlsOpen && hudStore.mode === 'normal' && VehicleControlsComp}
  <VehicleControlsComp
    open={hudStore.vehicleControlsOpen}
    stateData={hudStore.vehicleControls}
    onClose={closeVehicleControls}
  />
{/if}

{#if hudStore.mode === 'editor' && EditorToolbarComp}
  <EditorToolbarComp
    onDone={saveAndClose}
    onCancel={cancelAndClose}
    onOpenSettings={() => switchMode('settings')}
    onReset={resetAll}
  />
{:else if hudStore.mode === 'settings' && SettingsModalComp}
  <SettingsModalComp
    onSave={saveAndClose}
    onCancel={cancelAndClose}
    onOpenEditor={() => switchMode('editor')}
    onReset={resetAll}
  />
{/if}
