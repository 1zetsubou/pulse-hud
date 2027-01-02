<script lang="ts">
  import { onMount } from 'svelte';
  import PulseIcon from '$lib/components/icons/PulseIcon.svelte';
  import { HUD_STYLES, MINIMAP_SHAPES, PLAYER_INFO_ALIGNS, PLAYER_INFO_STYLES, STATUS_LAYOUTS, SUPPORTED_LOCALES, WEAPON_STYLES, getLocaleMeta, isSupportedLocale } from '$lib/defaults';
  import { resolveCvtDriveMode, resolveDriveMode, type CvtDriveModeKey, type DriveModeKey } from '$lib/speedoPhysics';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { settingsStore } from '$lib/stores/settings.svelte';
  import SliderRow from '$lib/components/settings/SliderRow.svelte';
  import ToggleRow from '$lib/components/settings/ToggleRow.svelte';
  import DashIconGallery from './DashIconGallery.svelte';
  import type { LocaleDict, SupportedLocale, UiMode, VoiceState } from '$lib/types';

  type Backdrop = 'dark' | 'night' | 'day' | 'none';
  type Lang = SupportedLocale;
  type DevTab = 'stage' | 'vitals' | 'player' | 'comms' | 'speedo';
  type SpeedoSimMode = 'off' | 'auto' | 'accel' | 'brake';

  let open = $state(false);
  let showDashGallery = $state(false);
  let langMenuOpen = $state(false);
  let langDropdownEl: HTMLDivElement | undefined = $state();
  const activeLocaleMeta = $derived(getLocaleMeta(hudStore.lang));
  let tab = $state<DevTab>('speedo');
  let backdrop = $state<Backdrop>('dark');
  let simMode = $state<SpeedoSimMode>('off');
  let simPhase = $state<'accel' | 'hold' | 'brake' | 'pause'>('accel');

  // Expandable panel layout & collapsible accordion state across every tab
  let wide = $state(false);
  let panelX = $state(16);
  let panelY = $state(16);
  let panelDragging = $state(false);
  let panelDragOX = 0;
  let panelDragOY = 0;
  let panelEl: HTMLDivElement | undefined = $state();

  type SectionKey =
    | 'stage_mode'
    | 'stage_style'
    | 'stage_compass'
    | 'vitals_sliders'
    | 'vitals_custom'
    | 'player_theme'
    | 'player_weapon'
    | 'player_economy'
    | 'comms_voice'
    | 'comms_fuel'
    | 'speedo_model'
    | 'speedo_drive'
    | 'speedo_telemetry'
    | 'speedo_toggles'
    | 'speedo_env';

  let sections = $state<Record<SectionKey, boolean>>({
    stage_mode: true,
    stage_style: true,
    stage_compass: true,
    vitals_sliders: true,
    vitals_custom: true,
    player_theme: true,
    player_weapon: true,
    player_economy: true,
    comms_voice: true,
    comms_fuel: true,
    speedo_model: true,
    speedo_drive: true,
    speedo_telemetry: true,
    speedo_toggles: true,
    speedo_env: false,
  });

  function toggleSection(key: SectionKey) {
    sections[key] = !sections[key];
  }

  function startPanelDrag(e: PointerEvent) {
    if (e.button !== 0 || (e.target as HTMLElement | null)?.closest('button,input,select')) return;
    panelDragging = true;
    panelDragOX = e.clientX - panelX;
    panelDragOY = e.clientY - panelY;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
  }

  function movePanelDrag(e: PointerEvent) {
    if (!panelDragging) return;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const pw = panelEl?.offsetWidth ?? (wide ? 456 : 360);
    const maxLeft = Math.max(8, vw - pw - 8);
    const maxTop = Math.max(8, vh - 64);
    panelX = Math.max(8, Math.min(maxLeft, e.clientX - panelDragOX));
    panelY = Math.max(8, Math.min(maxTop, e.clientY - panelDragOY));
  }

  function endPanelDrag() {
    panelDragging = false;
  }

  function resetPanelPos() {
    panelX = 16;
    panelY = 16;
  }

  const DEV_VEH_CLASSES = [
    { id: 'car', label: 'Car' },
    { id: 'ev', label: 'EV' },
    { id: 'bike', label: 'Moto' },
    { id: 'cycle', label: 'Cycle' },
    { id: 'boat', label: 'Boat' },
    { id: 'air', label: 'Air' },
  ] as const;

  type DevVehClass = (typeof DEV_VEH_CLASSES)[number]['id'];

  const activeVehClass = $derived<DevVehClass>(
    hudStore.vehicle.type === 'cycle'
      ? 'cycle'
      : hudStore.vehicle.type === 'boat'
        ? 'boat'
        : hudStore.vehicle.type === 'air'
          ? 'air'
          : hudStore.vehicle.isElectric || hudStore.vehicle.type === 'ev'
            ? 'ev'
            : hudStore.vehicle.type === 'bike'
              ? 'bike'
              : 'car'
  );

  function selectCarModel(mdl: 'lfa' | 's2000' | 'vintage' | 'miata') {
    hudStore.vehicle.inVehicle = true;
    hudStore.vehicle.type = 'car';
    hudStore.vehicle.isElectric = false;
    hudStore.fuel.isElectric = false;
    hudStore.vehicle.isCvt = false;
    hudStore.vehicle.yShift = 0;
    if (hudStore.vehicle.driveMode === 'EV' || hudStore.vehicle.driveMode === 'TOWN') {
      hudStore.vehicle.driveMode = 'NORMAL';
    }
    settingsStore.draft.speedo.models.car = mdl;
    settingsStore.saved.speedo.models.car = mdl;
  }

  function selectMotoModel(
    mdl: 'moto_lcd' | 'moto_tft' | 'moto_round' | 'moto_triumph' | 'moto_retro' | 'moto_matic' | 'moto_pcx'
  ) {
    hudStore.vehicle.inVehicle = true;
    hudStore.vehicle.type = 'bike';
    hudStore.vehicle.isElectric = false;
    hudStore.fuel.isElectric = false;
    const nextCvt = mdl === 'moto_matic' || mdl === 'moto_pcx';
    hudStore.vehicle.isCvt = nextCvt;
    if (mdl === 'moto_matic') {
      hudStore.vehicle.driveMode = resolveCvtDriveMode(hudStore.vehicle.driveMode);
      hudStore.vehicle.yShift = hudStore.vehicle.yShift ?? 0;
      hudStore.vehicle.gear = hudStore.vehicle.speedMs > 0.35 ? 'D' : 'N';
    } else if (mdl === 'moto_pcx') {
      hudStore.vehicle.yShift = 0;
      simManualYShift = false;
      hudStore.vehicle.driveMode = 'NORMAL';
      hudStore.vehicle.gear = hudStore.vehicle.speedMs > 0.35 ? 'D' : 'N';
    } else {
      hudStore.vehicle.yShift = 0;
      if (hudStore.vehicle.driveMode === 'EV' || hudStore.vehicle.driveMode === 'TOWN') {
        hudStore.vehicle.driveMode = 'NORMAL';
      }
    }
    settingsStore.draft.speedo.models.bike = mdl;
    settingsStore.saved.speedo.models.bike = mdl;
  }

  function selectEvModel(mdl: 'ev_sport' | 'ev_orb' | 'ev_drive' | 'ev_dual' | 'ev_pcx') {
    hudStore.vehicle.inVehicle = true;
    hudStore.vehicle.type = 'ev';
    hudStore.vehicle.isElectric = true;
    hudStore.fuel.isElectric = true;
    hudStore.vehicle.isCvt = false;
    hudStore.vehicle.yShift = 0;
    hudStore.vehicle.driveMode = mdl === 'ev_drive' ? 'ECO' : mdl === 'ev_sport' ? 'SPORT' : 'NORMAL';
    hudStore.vehicle.gear = hudStore.vehicle.speedMs > 0.35 ? 'D' : 'N';
    settingsStore.draft.speedo.models.ev = mdl;
    settingsStore.saved.speedo.models.ev = mdl;
  }

  function selectCycleModel(mdl: 'cycle_modern' | 'cycle_computer' | 'cycle_minimal') {
    stopSpeedoSim();
    hudStore.vehicle.inVehicle = true;
    hudStore.vehicle.type = 'cycle';
    hudStore.vehicle.isElectric = false;
    hudStore.fuel.isElectric = false;
    hudStore.vehicle.isCvt = false;
    hudStore.vehicle.engineOn = false;
    hudStore.vehicle.absActive = false;
    hudStore.vehicle.speedMs = 7.8;
    hudStore.vehicle.rpm = 0.62;
    hudStore.vehicle.altitude = 42;
    hudStore.vehicle.gear = '';
    settingsStore.draft.speedo.models.cycle = mdl;
    settingsStore.saved.speedo.models.cycle = mdl;
  }

  function selectBoatModel(mdl: 'boat_modern' | 'boat_minimal') {
    stopSpeedoSim();
    hudStore.vehicle.inVehicle = true;
    hudStore.vehicle.type = 'boat';
    hudStore.vehicle.isElectric = false;
    hudStore.fuel.isElectric = false;
    hudStore.vehicle.isCvt = false;
    hudStore.vehicle.absActive = false;
    hudStore.vehicle.speedMs = 12.8;
    hudStore.vehicle.rpm = 0.56;
    hudStore.vehicle.gear = 'F';
    hudStore.vehicle.heading = 48;
    hudStore.vehicle.engineOn = true;
    settingsStore.draft.speedo.models.boat = mdl;
    settingsStore.saved.speedo.models.boat = mdl;
  }

  function selectAirModel(mdl: 'air_analogue' | 'air_digital') {
    stopSpeedoSim();
    hudStore.vehicle.inVehicle = true;
    hudStore.vehicle.type = 'air';
    hudStore.vehicle.isElectric = false;
    hudStore.fuel.isElectric = false;
    hudStore.vehicle.isCvt = false;
    hudStore.vehicle.absActive = false;
    hudStore.vehicle.gear = '';
    hudStore.vehicle.speedMs = 51.4;
    hudStore.vehicle.rpm = 0.78;
    hudStore.vehicle.altitude = 420;
    hudStore.vehicle.verticalSpeed = 4.2;
    hudStore.vehicle.pitch = 6;
    hudStore.vehicle.roll = -12;
    hudStore.vehicle.heading = 274;
    hudStore.vehicle.engineOn = true;
    settingsStore.draft.speedo.models.air = mdl;
    settingsStore.saved.speedo.models.air = mdl;
  }

  function switchVehicleClass(cls: DevVehClass) {
    if (cls === 'car') {
      selectCarModel(settingsStore.draft.speedo.models.car as 'lfa' | 's2000' | 'vintage' | 'miata');
    } else if (cls === 'ev') {
      selectEvModel(settingsStore.draft.speedo.models.ev as 'ev_sport' | 'ev_orb' | 'ev_drive' | 'ev_dual' | 'ev_pcx');
    } else if (cls === 'bike') {
      selectMotoModel(
        settingsStore.draft.speedo.models.bike as
          | 'moto_lcd'
          | 'moto_tft'
          | 'moto_round'
          | 'moto_triumph'
          | 'moto_retro'
          | 'moto_matic'
          | 'moto_pcx'
      );
    } else if (cls === 'cycle') {
      selectCycleModel(settingsStore.draft.speedo.models.cycle as 'cycle_modern' | 'cycle_computer' | 'cycle_minimal');
    } else if (cls === 'boat') {
      selectBoatModel(settingsStore.draft.speedo.models.boat as 'boat_modern' | 'boat_minimal');
    } else {
      selectAirModel(settingsStore.draft.speedo.models.air as 'air_analogue' | 'air_digital');
    }
  }

  const compassAzimuth = $derived(
    Math.round((((360 - hudStore.compass.heading) % 360) + 360) % 360) % 360
  );
  const compassCardShort = $derived(
    (['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'] as const)[Math.floor(((compassAzimuth + 22.5) % 360) / 45)]
  );
  const activeSpeedKmh = $derived(Math.round(hudStore.vehicle.speedMs * 3.6));
  const lightLabel = $derived(hudStore.vehicle.lights === 0 ? 'Off' : hudStore.vehicle.lights === 1 ? 'Low' : 'Hi');
  const signalLabel = $derived(
    hudStore.vehicle.indicators === false
      ? 'Off'
      : hudStore.vehicle.indicators === 'left'
        ? 'L'
        : hudStore.vehicle.indicators === 'right'
          ? 'R'
          : 'Haz'
  );
  const weatherLabel = $derived(
    hudStore.vehicle.isNight
      ? 'Night'
      : hudStore.vehicle.weather === 'clear'
        ? 'Sun'
        : hudStore.vehicle.weather === 'partly_cloudy'
          ? 'Cloud'
          : hudStore.vehicle.weather === 'fog'
            ? 'Fog'
            : hudStore.vehicle.weather === 'pouring'
              ? 'Rain'
              : hudStore.vehicle.weather === 'thunder'
                ? 'Storm'
                : 'Snow'
  );
  const activeModelSummary = $derived(
    settingsStore.draft.speedo.models[activeVehClass].replace(/^(moto|ev|cycle|boat|air)_/, '').toUpperCase()
  );

  function toggleAllSectionsInCurrentTab(expand: boolean) {
    const map: Record<DevTab, SectionKey[]> = {
      stage: ['stage_mode', 'stage_style', 'stage_compass'],
      vitals: ['vitals_sliders', 'vitals_custom'],
      player: ['player_theme', 'player_weapon', 'player_economy'],
      comms: ['comms_voice', 'comms_fuel'],
      speedo: ['speedo_model', 'speedo_drive', 'speedo_telemetry', 'speedo_toggles', 'speedo_env'],
    };
    for (const k of map[tab]) {
      sections[k] = expand;
    }
  }

  const allTabSectionsExpanded = $derived.by(() => {
    const map: Record<DevTab, SectionKey[]> = {
      stage: ['stage_mode', 'stage_style', 'stage_compass'],
      vitals: ['vitals_sliders', 'vitals_custom'],
      player: ['player_theme', 'player_weapon', 'player_economy'],
      comms: ['comms_voice', 'comms_fuel'],
      speedo: ['speedo_model', 'speedo_drive', 'speedo_telemetry', 'speedo_toggles', 'speedo_env'],
    };
    return map[tab].every((k) => sections[k]);
  });

  // Real close-ratio 6-speed gearbox (mechanical wheel-speed <-> RPM coupling)
  const GEAR_RATIOS = [0, 4.1, 2.55, 1.72, 1.24, 0.95, 0.76];
  const SIM_DRIVE_PROFILES: Record<
    DriveModeKey,
    {
      powerMult: number;
      topSpeedMs: number;
      upshiftRpm: number;
      fuelMult: number;
      brakeRate: number;
      downshiftMinInterval: number;
      downshiftThresh: number[];
    }
  > = {
    ECO: {
      powerMult: 0.78,
      topSpeedMs: 59.0,
      upshiftRpm: 0.78,
      fuelMult: 0.78,
      brakeRate: 8.4,
      downshiftMinInterval: 0.42,
      downshiftThresh: [0, 0, 0.34, 0.38, 0.42, 0.46, 0.5],
    },
    NORMAL: {
      powerMult: 1.0,
      topSpeedMs: 68.5,
      upshiftRpm: 0.88,
      fuelMult: 1.0,
      brakeRate: 9.4,
      downshiftMinInterval: 0.38,
      downshiftThresh: [0, 0, 0.38, 0.44, 0.48, 0.53, 0.56],
    },
    SPORT: {
      powerMult: 1.18,
      topSpeedMs: 76.0,
      upshiftRpm: 0.945,
      fuelMult: 1.25,
      brakeRate: 10.4,
      downshiftMinInterval: 0.36,
      downshiftThresh: [0, 0, 0.43, 0.49, 0.53, 0.58, 0.61],
    },
    RACE: {
      powerMult: 1.34,
      topSpeedMs: 82.0,
      upshiftRpm: 0.96,
      fuelMult: 1.55,
      brakeRate: 11.2,
      downshiftMinInterval: 0.34,
      downshiftThresh: [0, 0, 0.46, 0.52, 0.57, 0.62, 0.65],
    },
    EV: {
      powerMult: 1.26,
      topSpeedMs: 72.0,
      upshiftRpm: 0.99,
      fuelMult: 0.85,
      brakeRate: 9.8,
      downshiftMinInterval: 0.4,
      downshiftThresh: [0, 0, 0.3, 0.3, 0.3, 0.3, 0.3],
    },
    TOWN: {
      powerMult: 0.88,
      topSpeedMs: 31.1,
      upshiftRpm: 0.99,
      fuelMult: 0.8,
      brakeRate: 6.2,
      downshiftMinInterval: 0.5,
      downshiftThresh: [0, 0, 0.3, 0.3, 0.3, 0.3, 0.3],
    },
  };

  const CVT_SIM_PROFILES: Record<
    CvtDriveModeKey,
    {
      powerMult: number;
      topSpeedMs: number;
      fuelMult: number;
      clutchBite: number;
      bandSpan: number;
      cruiseFloor: number;
      brakeRate: number;
    }
  > = {
    TOWN: {
      powerMult: 0.88,
      topSpeedMs: 31.1, // ~112 km/h relaxed city commuting
      fuelMult: 0.8,
      clutchBite: 0.27,
      bandSpan: 0.37,
      cruiseFloor: 0.28,
      brakeRate: 6.2,
    },
    SPORT: {
      powerMult: 1.14,
      topSpeedMs: 37.8, // ~136 km/h responsive sport touring
      fuelMult: 1.3,
      clutchBite: 0.35,
      bandSpan: 0.45,
      cruiseFloor: 0.4,
      brakeRate: 7.4,
    },
  };

  const CVT_YSHIFT_STEPS = [
    { powerBonus: 0, topBonusPct: 0, fuelBonus: 0, rpmBoost: 0, engineBrake: 0 },
    { powerBonus: 0.05, topBonusPct: 0.02, fuelBonus: 0.08, rpmBoost: 0.08, engineBrake: 0.8 },
    { powerBonus: 0.1, topBonusPct: 0.04, fuelBonus: 0.16, rpmBoost: 0.16, engineBrake: 1.65 },
    { powerBonus: 0.16, topBonusPct: 0.07, fuelBonus: 0.25, rpmBoost: 0.24, engineBrake: 2.65 },
  ];

  const isNmaxYecvt = $derived(
    hudStore.vehicle.type === 'bike' &&
      !hudStore.vehicle.isElectric &&
      settingsStore.draft.speedo.models.bike === 'moto_matic'
  );
  const isPcxCvt = $derived(
    hudStore.vehicle.type === 'bike' &&
      !hudStore.vehicle.isElectric &&
      settingsStore.draft.speedo.models.bike === 'moto_pcx'
  );
  const isEvPreview = $derived(hudStore.vehicle.isElectric || hudStore.vehicle.type === 'ev');
  const isCyclePreview = $derived(hudStore.vehicle.type === 'cycle');
  const isBoatPreview = $derived(hudStore.vehicle.type === 'boat');
  const isAirPreview = $derived(hudStore.vehicle.type === 'air');
  const isMaticCvt = $derived(
    !isEvPreview &&
      !isCyclePreview &&
      !isBoatPreview &&
      !isAirPreview &&
      (isNmaxYecvt || isPcxCvt || hudStore.vehicle.isCvt === true)
  );

  let simRaf = 0;
  let simLast = 0;
  let simGear = 0;
  let simRpm = 0;
  let simClutchTimer = 0;
  let simDownshiftCooldown = 0;
  let simHoldTimer = 0;
  let simLimitHold = 0;
  let simTopPopped = false;
  let simLastMode: DriveModeKey = 'NORMAL';
  let simCoastElapsed = 0;
  let simManualYShift = false;

  function activeSimDriveMode(): DriveModeKey {
    if (isMaticCvt) return resolveCvtDriveMode(hudStore.vehicle.driveMode);
    return resolveDriveMode(hudStore.vehicle.driveMode, hudStore.vehicle.isElectric);
  }

  function cvtPulleyRpm(spdMs: number, mode: CvtDriveModeKey, yShiftLvl: number, throttleOpen: boolean): number {
    const prof = CVT_SIM_PROFILES[mode];
    const ys = CVT_YSHIFT_STEPS[Math.max(0, Math.min(3, yShiftLvl))] ?? CVT_YSHIFT_STEPS[0];
    const maxSpd = prof.topSpeedMs * (1 + ys.topBonusPct);
    const spdFrac = Math.max(0, Math.min(1, spdMs / maxSpd));
    if (throttleOpen) {
      // Smooth continuous takeoff from exact 0.0 -> centrifugal bite -> roller plateau -> VVA -> soft ceiling
      const launch = Math.min(1, spdMs / 5.5);
      const rollerSweep = prof.bandSpan * (0.2 * launch + 0.8 * Math.sqrt(spdFrac));
      const topClimb = spdFrac * (mode === 'SPORT' ? 0.19 : 0.16);
      return Math.min(0.97, prof.clutchBite * launch + rollerSweep + topClimb + ys.rpmBoost * launch);
    }
    if (spdMs <= 0.4) return 0;
    return Math.min(0.92, spdFrac * prof.cruiseFloor + (spdMs > 3.5 ? ys.rpmBoost * 0.85 : 0));
  }

  function wheelCoupledRpm(spdMs: number, gear: number, mode: DriveModeKey, isElectric = false): number {
    if (spdMs <= 0.02) return 0;
    if (mode === 'EV' || isElectric) {
      const topEv = mode === 'SPORT' ? 76.0 : mode === 'ECO' ? 58.0 : SIM_DRIVE_PROFILES.EV.topSpeedMs;
      return Math.max(0, Math.min(0.96, (spdMs / topEv) * 0.94));
    }
    if (gear < 1 || gear > 6) return 0;
    const raw = (spdMs / 76.0) * (GEAR_RATIOS[gear] / GEAR_RATIOS[6]) * 0.92;
    return Math.max(0, Math.min(0.98, raw));
  }

  function stopSpeedoSim() {
    simMode = 'off';
    if (simRaf) {
      cancelAnimationFrame(simRaf);
      simRaf = 0;
    }
    hudStore.vehicle.absActive = false;
  }

  function resetSpeedoIdle() {
    stopSpeedoSim();
    simGear = 0;
    simRpm = 0;
    simClutchTimer = 0;
    simDownshiftCooldown = 0;
    const v = hudStore.vehicle;
    v.inVehicle = true;
    v.speedMs = 0;
    v.rpm = 0;
    v.gear = v.type === 'cycle' || v.type === 'air' ? '' : 'N';
    v.yShift = 0;
    simManualYShift = false;
    v.absActive = false;
    v.doorOpen = false;
    if (v.type === 'air') {
      v.pitch = 0;
      v.roll = 0;
      v.verticalSpeed = 0;
      v.altitude = 0;
      v.landingGear = true;
    }
    v.coolantTemp = 78;
    v.oilTemp = 74;
    v.oilPressure = 2.1;
  }

  function startSpeedoSim(mode: Exclude<SpeedoSimMode, 'off'>) {
    if (simMode === mode) {
      stopSpeedoSim();
      return;
    }
    simMode = mode;
    hudStore.vehicle.inVehicle = true;
    hudStore.vehicle.engineOn = hudStore.vehicle.type !== 'cycle';
    hudStore.vehicle.doorOpen = false;
    hudStore.vehicle.handbrake = false;
    hudStore.vehicle.absActive = false;

    const dm = activeSimDriveMode();
    const curSpeed = hudStore.vehicle.speedMs;

    if (hudStore.vehicle.type === 'cycle') {
      hudStore.vehicle.engineOn = false;
      hudStore.vehicle.gear = '';
      if (mode === 'brake' && curSpeed < 4) {
        hudStore.vehicle.speedMs = 12.6;
        hudStore.vehicle.rpm = 0.78;
      }
      simRpm = hudStore.vehicle.rpm;
      simGear = 0;
    } else if (hudStore.vehicle.type === 'boat') {
      if (mode === 'brake' && curSpeed < 6) {
        hudStore.vehicle.anchored = false;
        hudStore.vehicle.speedMs = 24.5;
        hudStore.vehicle.rpm = 0.88;
        hudStore.vehicle.gear = 'F';
      }
      simRpm = hudStore.vehicle.rpm;
      simGear = 0;
    } else if (hudStore.vehicle.type === 'air') {
      hudStore.vehicle.gear = '';
      if (mode === 'brake' && curSpeed < 12) {
        const isHeli = hudStore.vehicle.airKind === 'heli';
        hudStore.vehicle.speedMs = isHeli ? 52.0 : 74.0;
        hudStore.vehicle.altitude = Math.max(hudStore.vehicle.altitude ?? 0, 260);
        hudStore.vehicle.rpm = 0.88;
        hudStore.vehicle.pitch = isHeli ? -5.5 : 1.5;
        hudStore.vehicle.roll = 0;
        hudStore.vehicle.landingGear = isHeli;
      }
      simRpm = hudStore.vehicle.rpm;
      simGear = 0;
    } else if (isMaticCvt) {
      const cvtMode = isPcxCvt ? 'TOWN' : resolveCvtDriveMode(dm);
      const ys = isNmaxYecvt ? (hudStore.vehicle.yShift ?? 0) : 0;
      const ysStep = CVT_YSHIFT_STEPS[ys] ?? CVT_YSHIFT_STEPS[0];
      const maxSpd = (isPcxCvt ? 34.4 : CVT_SIM_PROFILES[cvtMode].topSpeedMs) * (1 + ysStep.topBonusPct);
      if (isNmaxYecvt) hudStore.vehicle.driveMode = cvtMode;
      else hudStore.vehicle.yShift = 0;
      if (mode === 'brake' && curSpeed < 8) {
        const startSpd = maxSpd * 0.92;
        const startYs = (isNmaxYecvt ? (cvtMode === 'SPORT' ? 2 : 1) : 0) as 0 | 1 | 2 | 3;
        hudStore.vehicle.speedMs = Math.round(startSpd * 100) / 100;
        if (isNmaxYecvt && !simManualYShift) hudStore.vehicle.yShift = startYs;
        simRpm = cvtPulleyRpm(startSpd, cvtMode, isNmaxYecvt ? (hudStore.vehicle.yShift ?? startYs) : 0, false);
        hudStore.vehicle.rpm = simRpm;
        hudStore.vehicle.gear = 'D';
      } else {
        simRpm = curSpeed > 0.5 ? cvtPulleyRpm(curSpeed, cvtMode, ys, mode !== 'brake') : 0;
      }
      simGear = curSpeed > 0.35 ? 1 : 0;
    } else {
      const isEvRun = hudStore.vehicle.isElectric || hudStore.vehicle.type === 'ev';
      const evSub = (hudStore.vehicle.driveMode || 'NORMAL').toUpperCase();
      const prof = isEvRun
        ? {
            ...SIM_DRIVE_PROFILES.EV,
            powerMult: evSub === 'SPORT' ? 1.42 : evSub === 'ECO' ? 0.94 : 1.22,
            topSpeedMs: evSub === 'SPORT' ? 76.0 : evSub === 'ECO' ? 58.0 : 69.0,
          }
        : SIM_DRIVE_PROFILES[dm];
      if (mode === 'brake' && curSpeed < 10) {
        // Seed highway speed in top gear so sequential downshifts 6 -> 1 -> N showcase every throttle blip cleanly
        const startSpd = prof.topSpeedMs * 0.92;
        hudStore.vehicle.speedMs = Math.round(startSpd * 100) / 100;
        simGear = dm === 'EV' || isEvRun ? 1 : 6;
        simRpm = wheelCoupledRpm(startSpd, simGear, dm, isEvRun);
        hudStore.vehicle.rpm = simRpm;
        hudStore.vehicle.gear = isEvRun ? 'D' : String(simGear);
      } else {
        const parsed = Number.parseInt(hudStore.vehicle.gear, 10);
        simGear =
          dm === 'EV' || isEvRun
            ? curSpeed > 0.5
              ? 1
              : 0
            : Number.isFinite(parsed) && parsed >= 1 && parsed <= 6
              ? parsed
              : curSpeed > 1
                ? 1
                : 0;
        simRpm = simGear > 0 ? wheelCoupledRpm(curSpeed, simGear, dm, isEvRun) : 0;
      }
    }

    simPhase = mode === 'brake' ? 'brake' : 'accel';
    simClutchTimer = 0;
    simDownshiftCooldown = 0;
    simHoldTimer = 0;
    simLimitHold = 0;
    simTopPopped = false;
    simLastMode = dm;
    simCoastElapsed = 0;
    simLast = performance.now();

    if (simRaf) cancelAnimationFrame(simRaf);

    const tick = (now: number) => {
      if (simMode === 'off') {
        simRaf = 0;
        return;
      }
      const dt = Math.min(0.05, Math.max(0.001, (now - simLast) / 1000));
      simLast = now;

      const v = hudStore.vehicle;
      const dmNow = activeSimDriveMode();

      if (dmNow !== simLastMode) {
        simLastMode = dmNow;
        simLimitHold = 0;
        simTopPopped = false;
      }

      // ===== 1. REAL-WORLD BICYCLE PHYSICS (Human Pedaling + Rolling/Aero Drag + Freewheel Braking — ZERO GEARS) =====
      if (v.type === 'cycle') {
        const topSpd = 14.2; // ~51 km/h brisk road-bike sprint
        let spd = v.speedMs;

        if (simPhase === 'accel') {
          const aeroDrag = spd * spd * 0.0044;
          const rollingDrag = 0.14;
          const humanTorque = 3.15 * (1 - 0.34 * (spd / topSpd));
          const accelRate = Math.max(0.32, humanTorque - rollingDrag - aeroDrag);
          spd = Math.min(topSpd, spd + accelRate * dt);
          const targetCad = Math.min(0.92, 0.32 + (spd / topSpd) * 0.54 + Math.sin(now / 190) * 0.02);
          simRpm += (targetCad - simRpm) * (1 - Math.exp(-dt * 6.5));

          if (spd >= topSpd - 0.04) {
            spd = topSpd;
            simLimitHold += dt;
            if (simMode === 'auto' && simLimitHold >= 0.85) {
              simPhase = 'hold';
              simHoldTimer = 0.75;
            }
          } else {
            simLimitHold = 0;
          }
        } else if (simPhase === 'hold') {
          simHoldTimer -= dt;
          const targetCad = 0.82 + Math.sin(now / 210) * 0.02;
          simRpm += (targetCad - simRpm) * (1 - Math.exp(-dt * 5.0));
          if (simHoldTimer <= 0) simPhase = 'brake';
        } else if (simPhase === 'brake') {
          // Freewheel hub immediately disengages -> pedaling cadence drops to 0 while rim/disc brakes slow the bike
          simRpm += (0 - simRpm) * (1 - Math.exp(-dt * 12));
          if (simRpm < 0.006) simRpm = 0;
          const brakeDecel = 4.8 + spd * spd * 0.0045;
          spd = Math.max(0, spd - brakeDecel * dt);
          if (spd <= 0.12) {
            spd = 0;
            simRpm = 0;
            if (simMode === 'auto') {
              simPhase = 'pause';
              simHoldTimer = 0.9;
            } else {
              v.speedMs = 0;
              v.rpm = 0;
              v.gear = '';
              stopSpeedoSim();
              return;
            }
          }
        } else if (simPhase === 'pause') {
          spd = 0;
          simRpm = 0;
          simHoldTimer -= dt;
          if (simHoldTimer <= 0) simPhase = 'accel';
        }

        const kmStep = (spd * dt) / 1000;
        v.speedMs = Math.round(spd * 100) / 100;
        v.rpm = Math.round(Math.max(0, Math.min(1, simRpm)) * 1000) / 1000;
        v.gear = '';
        v.engineOn = false;
        v.absActive = false;
        v.tripKm = v.tripKm + kmStep;
        v.odoKm = v.odoKm + kmStep;
        v.altitude = Math.max(4, Math.round((34 + Math.sin(now / 2400) * 14) * 10) / 10);
        simRaf = requestAnimationFrame(tick);
        return;
      }

      // ===== 2. REAL-WORLD WATERCRAFT PHYSICS (Direct-Drive Propeller + Hydrodynamic Planing & Water Drag — ZERO CAR GEARS) =====
      if (v.type === 'boat') {
        const topSpd = 27.2; // ~98 km/h / ~53 knots offshore speedboat
        let spd = v.speedMs;

        if (v.anchored) {
          // Anchor tether arrests hull drift smoothly to 0
          spd = Math.max(0, spd - (4.2 + spd * 0.6) * dt);
          simRpm += (0 - simRpm) * (1 - Math.exp(-dt * 8));
          if (spd < 0.05) spd = 0;
          if (simRpm < 0.006) simRpm = 0;
        } else if (simPhase === 'accel') {
          // Continuous marine propeller spool + hydrodynamic bow-rise -> on-plane acceleration curve
          const targetProp = Math.min(0.95, 0.28 + (spd / topSpd) * 0.66);
          simRpm += (targetProp - simRpm) * (1 - Math.exp(-dt * 4.2));
          const planingBonus = spd > 5.5 && spd < 18.0 ? 1.28 : 1.0;
          const propThrust = (4.8 * Math.max(0.32, simRpm)) * planingBonus;
          const hullWaterDrag = spd * spd * 0.0046 + spd * 0.042;
          const accelRate = Math.max(0.45, propThrust - hullWaterDrag);
          spd = Math.min(topSpd, spd + accelRate * dt);

          if (spd >= topSpd - 0.05) {
            spd = topSpd;
            simLimitHold += dt;
            if (simMode === 'auto' && simLimitHold >= 0.85) {
              simPhase = 'hold';
              simHoldTimer = 0.9;
            }
          } else {
            simLimitHold = 0;
          }
        } else if (simPhase === 'hold') {
          simHoldTimer -= dt;
          // Gentle ocean swell variation on plane
          const swell = Math.sin(now / 620) * 0.14;
          spd = Math.max(0, Math.min(topSpd, topSpd - 0.2 + swell));
          simRpm += (0.92 - simRpm) * (1 - Math.exp(-dt * 4.0));
          if (simHoldTimer <= 0) simPhase = 'brake';
        } else if (simPhase === 'brake') {
          // Throttle cut -> NO wheel brakes; quadratic water hull drag drops boat off-plane smoothly into idle glide
          simRpm += (0 - simRpm) * (1 - Math.exp(-dt * 4.8));
          if (simRpm < 0.006) simRpm = 0;
          const waterDrag = spd * spd * 0.0115 + spd * 0.18 + 0.65;
          spd = Math.max(0, spd - waterDrag * dt);

          if (spd <= 0.18) {
            spd = 0;
            simRpm = 0;
            if (simMode === 'auto') {
              simPhase = 'pause';
              simHoldTimer = 0.95;
            } else {
              v.speedMs = 0;
              v.rpm = 0;
              v.gear = 'N';
              stopSpeedoSim();
              return;
            }
          }
        } else if (simPhase === 'pause') {
          spd = 0;
          simRpm = 0;
          simHoldTimer -= dt;
          if (simHoldTimer <= 0) simPhase = 'accel';
        }

        const kmStep = (spd * dt) / 1000;
        v.speedMs = Math.round(spd * 100) / 100;
        v.rpm = Math.round(Math.max(0, Math.min(0.98, simRpm)) * 1000) / 1000;
        v.gear = spd > 0.35 ? 'F' : 'N';
        v.absActive = false;
        v.tripKm = v.tripKm + kmStep;
        v.odoKm = v.odoKm + kmStep;
        if (spd > 0.5) {
          v.heading = Math.round((((v.heading ?? 48) + dt * 7.2) % 360) * 10) / 10;
        }
        const boatBurn = (0.07 + v.rpm * 0.48) * dt;
        const nextFuel = v.fuel <= 5 ? 100 : Math.max(5, v.fuel - boatBurn);
        v.fuel = Math.round(nextFuel * 10) / 10;
        hudStore.fuel.level = Math.round(v.fuel);
        simRaf = requestAnimationFrame(tick);
        return;
      }

      // ===== 3. REAL-WORLD AVIATION PHYSICS (Plane Turbine/Aerodynamics & Helicopter Collective/Cyclic — ZERO CAR GEARS) =====
      if (v.type === 'air') {
        const isHeli = v.airKind === 'heli';
        const topSpd = isHeli ? 60.0 : 84.0; // Heli ~216 km/h, Plane ~302 km/h
        let spd = v.speedMs;
        let alt = v.altitude ?? 0;
        let pitch = v.pitch ?? 0;
        let roll = v.roll ?? 0;
        let vs = v.verticalSpeed ?? 0;
        const tSec = now / 1000;

        if (simPhase === 'accel') {
          if (isHeli) {
            // Helicopter: governed main rotor spool -> vertical lift -> cyclic nose-down forward acceleration
            simRpm += (0.93 - simRpm) * (1 - Math.exp(-dt * 2.8));
            const rotorReady = Math.max(0, (simRpm - 0.35) / 0.58);
            const drag = spd * spd * 0.00215 + spd * 0.015;
            const thrust = 9.4 * rotorReady;
            spd = Math.min(topSpd, spd + Math.max(0.4, thrust - drag) * dt);

            const targetPitch = spd < 3 ? 0 : -(4.2 + (1 - spd / topSpd) * 5.8);
            const targetRoll = alt > 25 ? Math.sin(tSec * 0.58) * 16 : 0;
            const targetVs = alt < 360 ? 5.8 * rotorReady : Math.sin(tSec * 0.7) * 1.4;
            pitch += (targetPitch - pitch) * (1 - Math.exp(-dt * 3.8));
            roll += (targetRoll - roll) * (1 - Math.exp(-dt * 3.2));
            vs += (targetVs - vs) * (1 - Math.exp(-dt * 3.5));
            alt = Math.max(0, alt + vs * dt * 2.2);
            v.landingGear = true;
          } else {
            // Fixed-wing plane: continuous turbine spool -> takeoff roll -> rotation & climb -> banked cruise
            simRpm += (0.96 - simRpm) * (1 - Math.exp(-dt * 2.4));
            const drag = spd * spd * 0.00128 + spd * 0.012;
            const thrust = 11.4 * Math.max(0.25, simRpm);
            spd = Math.min(topSpd, spd + Math.max(0.55, thrust - drag) * dt);

            const airborne = spd >= 25.0 || alt > 2.0;
            if (!airborne) {
              pitch += (0 - pitch) * (1 - Math.exp(-dt * 6));
              roll += (0 - roll) * (1 - Math.exp(-dt * 6));
              vs += (0 - vs) * (1 - Math.exp(-dt * 6));
              v.landingGear = true;
            } else {
              const climbing = alt < 440;
              const targetPitch = climbing ? 8.8 - (spd / topSpd) * 3.4 : 1.8;
              const targetRoll = alt > 55 ? Math.sin(tSec * 0.52) * 18 : 0;
              const targetVs = climbing ? Math.max(1.5, (spd * Math.sin((pitch * Math.PI) / 180)) * 0.85) : Math.sin(tSec * 0.65) * 1.1;
              pitch += (targetPitch - pitch) * (1 - Math.exp(-dt * 3.2));
              roll += (targetRoll - roll) * (1 - Math.exp(-dt * 2.8));
              vs += (targetVs - vs) * (1 - Math.exp(-dt * 3.2));
              alt = Math.max(0, alt + vs * dt * 2.4);
              v.landingGear = alt < 60 && spd < 44;
            }
          }

          if (spd >= topSpd - 0.08) {
            spd = topSpd;
            simLimitHold += dt;
            if (simMode === 'auto' && simLimitHold >= 0.9) {
              simPhase = 'hold';
              simHoldTimer = 1.0;
            }
          } else {
            simLimitHold = 0;
          }
        } else if (simPhase === 'hold') {
          simHoldTimer -= dt;
          const targetPitch = isHeli ? -4.8 : 1.4;
          const targetRoll = Math.sin(tSec * 0.58) * 16;
          pitch += (targetPitch - pitch) * (1 - Math.exp(-dt * 3.0));
          roll += (targetRoll - roll) * (1 - Math.exp(-dt * 3.0));
          vs += (0 - vs) * (1 - Math.exp(-dt * 3.5));
          alt = Math.max(10, alt + vs * dt * 2.0);
          if (simHoldTimer <= 0) simPhase = 'brake';
        } else if (simPhase === 'brake') {
          if (isHeli) {
            // Helicopter cyclic flare (nose UP) to bleed forward airspeed into hover, then gentle vertical touchdown
            roll += (0 - roll) * (1 - Math.exp(-dt * 4.0));
            if (spd > 2.2) {
              simRpm += (0.78 - simRpm) * (1 - Math.exp(-dt * 2.5));
              const aeroFlareBrake = 7.2 + spd * spd * 0.0022;
              spd = Math.max(0, spd - aeroFlareBrake * dt);
              const flarePitch = 8.5 * Math.min(1, spd / 22);
              pitch += (flarePitch - pitch) * (1 - Math.exp(-dt * 4.0));
              const targetVs = alt > 20 ? -4.2 : -1.8;
              vs += (targetVs - vs) * (1 - Math.exp(-dt * 3.0));
              alt = Math.max(0, alt + vs * dt * 2.4);
            } else {
              spd = 0;
              pitch += (0 - pitch) * (1 - Math.exp(-dt * 5.0));
              if (alt > 0.6) {
                simRpm += (0.68 - simRpm) * (1 - Math.exp(-dt * 3.0));
                const sink = -Math.min(5.2, Math.max(1.6, alt * 0.14));
                vs += (sink - vs) * (1 - Math.exp(-dt * 4.0));
                alt = Math.max(0, alt + vs * dt * 3.2);
              } else {
                alt = 0;
                vs = 0;
                simRpm += (0 - simRpm) * (1 - Math.exp(-dt * 5.0));
              }
            }
            v.landingGear = true;
          } else {
            // Fixed-wing plane: throttle cut -> aerodynamic glide descent -> approach gear deploy -> flare -> runway brake
            simRpm += (0 - simRpm) * (1 - Math.exp(-dt * 2.8));
            roll += (0 - roll) * (1 - Math.exp(-dt * 4.2));
            const onGround = alt <= 0.6;
            if (!onGround) {
              const glideDrag = 5.4 + spd * spd * 0.0019;
              spd = Math.max(18.0, spd - glideDrag * dt);
              const flaring = alt < 18;
              const targetPitch = flaring ? 3.2 : -5.6;
              const targetVs = flaring ? -2.2 : -7.4;
              pitch += (targetPitch - pitch) * (1 - Math.exp(-dt * 3.8));
              vs += (targetVs - vs) * (1 - Math.exp(-dt * 3.6));
              alt = Math.max(0, alt + vs * dt * 3.2);
              v.landingGear = spd < 48 || alt < 130;
            } else {
              alt = 0;
              vs = 0;
              v.landingGear = true;
              pitch += (0 - pitch) * (1 - Math.exp(-dt * 7.0));
              const runwayBrake = 10.2 + spd * 0.15;
              spd = Math.max(0, spd - runwayBrake * dt);
            }
          }

          if (spd <= 0.2 && alt <= 0.6) {
            spd = 0;
            alt = 0;
            vs = 0;
            pitch = 0;
            roll = 0;
            simRpm = 0;
            if (simMode === 'auto') {
              simPhase = 'pause';
              simHoldTimer = 1.0;
            } else {
              v.speedMs = 0;
              v.altitude = 0;
              v.verticalSpeed = 0;
              v.pitch = 0;
              v.roll = 0;
              v.rpm = 0;
              v.gear = '';
              stopSpeedoSim();
              return;
            }
          }
        } else if (simPhase === 'pause') {
          spd = 0;
          alt = 0;
          vs = 0;
          pitch = 0;
          roll = 0;
          simRpm = 0;
          simHoldTimer -= dt;
          if (simHoldTimer <= 0) simPhase = 'accel';
        }

        const kmStep = (spd * dt) / 1000;
        v.speedMs = Math.round(spd * 100) / 100;
        v.rpm = Math.round(Math.max(0, Math.min(0.98, simRpm)) * 1000) / 1000;
        v.gear = '';
        v.absActive = false;
        v.altitude = Math.max(0, Math.round(alt * 10) / 10);
        v.verticalSpeed = Math.round(vs * 10) / 10;
        v.pitch = Math.round(pitch * 10) / 10;
        v.roll = Math.round(roll * 10) / 10;
        // Coordinated aerodynamic bank-to-turn heading sweep
        if (Math.abs(roll) > 0.4 && spd > 2) {
          v.heading = Math.round(((((v.heading ?? 270) + dt * roll * 0.72) % 360) + 360) % 360 * 10) / 10;
        }
        v.tripKm = v.tripKm + kmStep;
        v.odoKm = v.odoKm + kmStep;
        const airBurn = (0.08 + v.rpm * 0.52) * dt;
        const nextFuel = v.fuel <= 5 ? 100 : Math.max(5, v.fuel - airBurn);
        v.fuel = Math.round(nextFuel * 10) / 10;
        hudStore.fuel.level = Math.round(v.fuel);
        simRaf = requestAnimationFrame(tick);
        return;
      }

      // ===== DEDICATED CONTINUOUS CVT / ROLLER / YECVT SIMULATION (ZERO STEPPED GEAR SHIFTS!) =====
      if (isMaticCvt) {
        const cvtMode = isPcxCvt ? 'TOWN' : resolveCvtDriveMode(dmNow);
        let ysLvl = (isNmaxYecvt ? Math.max(0, Math.min(3, Math.round(v.yShift ?? 0))) : 0) as 0 | 1 | 2 | 3;
        if (!isNmaxYecvt && (v.yShift ?? 0) !== 0) v.yShift = 0;
        const prof = isPcxCvt
          ? { ...CVT_SIM_PROFILES.TOWN, powerMult: 1.0, topSpeedMs: 34.4, fuelMult: 0.86 }
          : CVT_SIM_PROFILES[cvtMode];
        const ys = CVT_YSHIFT_STEPS[ysLvl] ?? CVT_YSHIFT_STEPS[0];
        const topSpd = prof.topSpeedMs * (1 + ys.topBonusPct);
        let spd = v.speedMs;

        if (simPhase === 'accel') {
          simCoastElapsed = 0;
          // Auto-YECVT kickdown ONLY on NMAX Turbo (Honda PCX 160 runs pure mechanical V-Matic CVT without Y-Shift!)
          if (isNmaxYecvt && !simManualYShift) {
            const spdKmh = spd * 3.6;
            const autoYs: 0 | 1 | 2 | 3 =
              cvtMode === 'SPORT'
                ? spdKmh >= 92
                  ? 3
                  : spdKmh >= 50
                    ? 2
                    : spdKmh >= 16
                      ? 1
                      : 0
                : spdKmh >= 84
                  ? 2
                  : spdKmh >= 44
                    ? 1
                    : 0;
            if (autoYs !== ysLvl) {
              ysLvl = autoYs;
              v.yShift = autoYs;
            }
          }
          const ysEff = CVT_YSHIFT_STEPS[ysLvl] ?? CVT_YSHIFT_STEPS[0];
          const topSpdEff = prof.topSpeedMs * (1 + ysEff.topBonusPct);
          const vvaBoost = simRpm >= 0.62 ? 1.07 : 1.0;
          const basePull = 6.6 * (prof.powerMult + ysEff.powerBonus) * vvaBoost;
          const aeroDrag = spd * spd * 0.00145;
          const accelRate = Math.max(0.95, basePull * (1 - 0.56 * (spd / topSpdEff)) - aeroDrag);
          spd = Math.min(topSpdEff, spd + accelRate * dt);
          const targetRpm = cvtPulleyRpm(spd, cvtMode, ysLvl, true);
          simRpm += (targetRpm - simRpm) * (1 - Math.exp(-dt * (cvtMode === 'SPORT' ? 6.8 : 4.6)));
          v.absActive = false;

          if (spd >= topSpdEff - 0.05) {
            spd = topSpdEff;
            simLimitHold += dt;
            if (!simTopPopped && simLimitHold >= 0.65) {
              simTopPopped = true;
              if (settingsStore.draft.speedo.tripPops) {
                hudStore.pushTripPop('top', spd);
              }
            }
            if (simMode === 'auto' && simLimitHold >= 0.65) {
              simPhase = 'hold';
              simHoldTimer = 0.85;
            }
          } else {
            simLimitHold = 0;
          }
        } else if (simPhase === 'hold') {
          simCoastElapsed = 0;
          simHoldTimer -= dt;
          spd = Math.min(spd, topSpd);
          const targetRpm = cvtPulleyRpm(spd, cvtMode, ysLvl, true);
          simRpm += (targetRpm - simRpm) * (1 - Math.exp(-dt * 5.0));
          v.absActive = false;
          if (simHoldTimer <= 0) {
            simPhase = 'brake';
          }
        } else if (simPhase === 'brake') {
          // Smooth CVT belt back-shift + progressive YECVT Y-Shift engine braking stepping 3 -> 2 -> 1 -> 0
          if (ysLvl > 0) {
            simCoastElapsed += dt;
            if (simManualYShift) {
              if (simCoastElapsed >= 3.0 || spd < 0.85) {
                ysLvl = 0;
                v.yShift = 0;
                simManualYShift = false;
                simCoastElapsed = 0;
              }
            } else {
              const spdKmh = spd * 3.6;
              const decelYs: 0 | 1 | 2 | 3 = spdKmh < 12 ? 0 : spdKmh < 45 ? 1 : spdKmh < 88 ? 2 : 3;
              const nextYs = Math.min(ysLvl, decelYs) as 0 | 1 | 2 | 3;
              if (nextYs !== ysLvl) {
                ysLvl = nextYs;
                v.yShift = nextYs;
              }
            }
          }
          const ysNow = CVT_YSHIFT_STEPS[ysLvl] ?? CVT_YSHIFT_STEPS[0];
          const decelRate = prof.brakeRate + ysNow.engineBrake;
          spd = Math.max(0, spd - decelRate * dt);
          v.absActive = spd > 15 && cvtMode === 'SPORT';

          if (spd <= 0.4) {
            spd = 0;
            simRpm = 0;
            v.absActive = false;
            v.yShift = 0;
            simManualYShift = false;
            if (simMode === 'auto') {
              simPhase = 'pause';
              simHoldTimer = 0.95;
            } else {
              v.speedMs = 0;
              v.rpm = 0;
              v.gear = 'N';
              stopSpeedoSim();
              return;
            }
          } else {
            const targetRpm = cvtPulleyRpm(spd, cvtMode, ysLvl, false);
            simRpm += (targetRpm - simRpm) * (1 - Math.exp(-dt * (cvtMode === 'SPORT' ? 6.0 : 4.2)));
          }
        } else if (simPhase === 'pause') {
          spd = 0;
          simRpm += (0 - simRpm) * (1 - Math.exp(-dt * 10));
          if (simRpm < 0.004) simRpm = 0;
          simHoldTimer -= dt;
          if (simHoldTimer <= 0) {
            simPhase = 'accel';
          }
        }

        const kmStep = (spd * dt) / 1000;
        v.speedMs = Math.round(spd * 100) / 100;
        v.rpm = Math.round(Math.max(0, Math.min(0.97, simRpm)) * 1000) / 1000;
        v.gear = spd > 0.35 ? 'D' : 'N';
        v.tripKm = v.tripKm + kmStep;
        v.odoKm = v.odoKm + kmStep;

        const fuelMult = prof.fuelMult + (CVT_YSHIFT_STEPS[ysLvl]?.fuelBonus ?? 0);
        const fuelDrain = (0.09 + v.rpm * 0.62) * fuelMult * dt;
        const nextFuel = v.fuel <= 5 ? 100 : Math.max(5, v.fuel - fuelDrain);
        v.fuel = Math.round(nextFuel * 10) / 10;
        hudStore.fuel.level = Math.round(v.fuel);

        const targetCool = spd > 0.5 ? 82 + v.rpm * 14 : 76;
        v.coolantTemp = Math.round((v.coolantTemp + (targetCool - v.coolantTemp) * dt * 0.6) * 10) / 10;
        simRaf = requestAnimationFrame(tick);
        return;
      }

      const isEvTick = v.isElectric || v.type === 'ev';
      const evSubNow = (v.driveMode || 'NORMAL').toUpperCase();
      const profNow = isEvTick
        ? {
            ...SIM_DRIVE_PROFILES.EV,
            powerMult: evSubNow === 'SPORT' ? 1.42 : evSubNow === 'ECO' ? 0.94 : 1.22,
            topSpeedMs: evSubNow === 'SPORT' ? 76.0 : evSubNow === 'ECO' ? 58.0 : 69.0,
            fuelMult: evSubNow === 'SPORT' ? 1.05 : evSubNow === 'ECO' ? 0.65 : 0.85,
          }
        : SIM_DRIVE_PROFILES[dmNow];
      let spd = v.speedMs;

      if (simClutchTimer > 0) simClutchTimer = Math.max(0, simClutchTimer - dt);
      if (simDownshiftCooldown > 0) simDownshiftCooldown = Math.max(0, simDownshiftCooldown - dt);

      if (simPhase === 'accel') {
        if (simGear === 0) {
          simGear = 1;
          simLimitHold = 0;
          simTopPopped = false;
        }
        if (dmNow === 'EV' || isEvTick) simGear = 1;

        const targetEngagedRpm = wheelCoupledRpm(spd, simGear, dmNow, isEvTick);

        if (simClutchTimer > 0 && dmNow !== 'EV' && !isEvTick) {
          // Clutch disengaged during upshift: forward speed coasts smoothly, RPM drops to next gear ratio
          spd = Math.max(0, spd - 0.55 * dt);
          const clutchAim = Math.max(0.16, targetEngagedRpm - 0.025);
          simRpm += (clutchAim - simRpm) * (1 - Math.exp(-dt * 16));
        } else {
          // Torque curve scaled by active Drive Mode (ECO < NORMAL < SPORT < RACE)
          const torqueCurve =
            dmNow === 'EV' || isEvTick
              ? 0.92 - 0.18 * (spd / profNow.topSpeedMs)
              : 0.65 + 0.35 * Math.sin(Math.min(1, simRpm) * Math.PI);
          const gearPull =
            dmNow === 'EV' || isEvTick
              ? 9.2 * profNow.powerMult
              : (3.0 + GEAR_RATIOS[simGear] * 2.1) * profNow.powerMult;
          const aeroDrag = spd * spd * 0.00052;
          const accelRate = Math.max(2.0, gearPull * torqueCurve - aeroDrag);
          spd = Math.min(profNow.topSpeedMs, spd + accelRate * dt);
          simRpm = wheelCoupledRpm(spd, simGear, dmNow, isEvTick);

          // Automatic upshift 1 -> 6 at mode-dependent shift point (ECO early, RACE redline)
          if (dmNow !== 'EV' && !isEvTick && simGear < 6 && simRpm >= profNow.upshiftRpm) {
            simGear += 1;
            simClutchTimer = dmNow === 'RACE' ? 0.17 : dmNow === 'SPORT' ? 0.22 : 0.26;
          }
        }

        v.absActive = false;

        // Only record & display the Full-LED Speed Pod once speed truly hits its ceiling & stops climbing
        if (spd >= profNow.topSpeedMs - 0.05) {
          spd = profNow.topSpeedMs;
          simRpm = dmNow === 'EV' || isEvTick ? 0.94 : Math.max(simRpm, profNow.upshiftRpm + 0.01);
          simLimitHold += dt;
          if (!simTopPopped && simLimitHold >= 0.65) {
            simTopPopped = true;
            if (settingsStore.draft.speedo.tripPops) {
              hudStore.pushTripPop('top', spd);
            }
          }
          if (simMode === 'auto' && simLimitHold >= 0.65) {
            simPhase = 'hold';
            simHoldTimer = 0.85;
          }
        } else {
          simLimitHold = 0;
        }
      } else if (simPhase === 'hold') {
        simHoldTimer -= dt;
        spd = Math.min(spd, profNow.topSpeedMs);
        simRpm = dmNow === 'EV' || isEvTick ? 0.94 : Math.max(wheelCoupledRpm(spd, simGear, dmNow, false), profNow.upshiftRpm + 0.01);
        v.absActive = false;
        if (simHoldTimer <= 0) {
          simPhase = 'brake';
        }
      } else if (simPhase === 'brake') {
        // Realistic progressive braking + regenerative/engine braking
        const engineBrake = dmNow === 'EV' || isEvTick ? 1.45 : simGear > 0 ? GEAR_RATIOS[simGear] * 0.42 : 0;
        const speedBandFactor = spd > 42 ? 1.08 : spd > 18 ? 0.92 : 0.78;
        const decelRate = profNow.brakeRate * speedBandFactor + engineBrake;
        spd = Math.max(0, spd - decelRate * dt);
        v.absActive = spd > 14 && (dmNow === 'SPORT' || dmNow === 'RACE' || evSubNow === 'SPORT');

        const engagedRpm = wheelCoupledRpm(spd, simGear, dmNow, isEvTick);

        // Sequential downshifts 6 -> 5 -> 4 -> 3 -> 2 -> 1 (petrol only; EV uses smooth single-gear regen!)
        if (dmNow !== 'EV' && !isEvTick && simGear > 1 && simDownshiftCooldown <= 0) {
          const thresh = profNow.downshiftThresh[simGear] ?? 0.46;
          const nextGear = simGear - 1;
          if (engagedRpm <= thresh && wheelCoupledRpm(spd, nextGear, dmNow, false) <= 0.88) {
            simGear = nextGear;
            simDownshiftCooldown = profNow.downshiftMinInterval;
          }
        }

        if (spd <= 0.55) {
          spd = 0;
          simGear = 0;
          simRpm = 0;
          v.absActive = false;
          if (simMode === 'auto') {
            simPhase = 'pause';
            simHoldTimer = 0.95;
          } else {
            v.speedMs = 0;
            v.rpm = 0;
            v.gear = 'N';
            stopSpeedoSim();
            return;
          }
        } else {
          // On EV braking, drop power smoothly toward 0 so regenerative braking indicators illuminate cleanly!
          const targetRpm = isEvTick ? engagedRpm * 0.12 : engagedRpm;
          simRpm += (targetRpm - simRpm) * (1 - Math.exp(-dt * (isEvTick ? 8.5 : 16)));
        }
      } else if (simPhase === 'pause') {
        spd = 0;
        simGear = 0;
        simRpm += (0 - simRpm) * (1 - Math.exp(-dt * 12));
        if (simRpm < 0.004) simRpm = 0;
        simHoldTimer -= dt;
        if (simHoldTimer <= 0) {
          simPhase = 'accel';
        }
      }

      // Live trip, odometer, mode-scaled fuel/battery consumption, coolant, oil temp & oil pressure
      const kmStep = (spd * dt) / 1000;
      v.speedMs = Math.round(spd * 100) / 100;
      v.rpm = Math.round(Math.max(0, Math.min(0.98, simRpm)) * 1000) / 1000;
      v.gear = simGear === 0 ? 'N' : isEvTick ? 'D' : String(simGear);
      v.tripKm = v.tripKm + kmStep;
      v.odoKm = v.odoKm + kmStep;

      const fuelDrain = (0.12 + v.rpm * 0.78) * profNow.fuelMult * dt;
      const nextFuel = v.fuel <= 5 ? 100 : Math.max(5, v.fuel - fuelDrain);
      v.fuel = Math.round(nextFuel * 10) / 10;
      hudStore.fuel.level = Math.round(v.fuel);

      const targetCool = simGear > 0 ? 84 + v.rpm * 16 : 78;
      const targetOilT = simGear > 0 ? 86 + v.rpm * 36 : 74;
      v.coolantTemp = Math.round((v.coolantTemp + (targetCool - v.coolantTemp) * dt * 0.7) * 10) / 10;
      v.oilTemp = Math.round((v.oilTemp + (targetOilT - v.oilTemp) * dt * 0.6) * 10) / 10;
      v.oilPressure = Math.round((1.7 + v.rpm * 5.2) * 10) / 10;

      simRaf = requestAnimationFrame(tick);
    };

    simRaf = requestAnimationFrame(tick);
  }

  const voiceModes: { key: VoiceState['modeKey']; index: number; label: string; pct: string }[] = [
    { key: 'whisper', index: 1, label: 'Whisper', pct: '20%' },
    { key: 'normal', index: 2, label: 'Normal', pct: '50%' },
    { key: 'shout', index: 3, label: 'Shout', pct: '100%' },
  ];

  const backdrops: { id: Backdrop; label: string; swatch: string }[] = [
    { id: 'dark', label: 'Dark', swatch: 'linear-gradient(135deg, #0b0e14, #171d29)' },
    { id: 'night', label: 'Night', swatch: 'linear-gradient(135deg, #070b14, #1d3557)' },
    { id: 'day', label: 'Day', swatch: 'linear-gradient(180deg, #68a7d8, #a9d1ec 55%, #5b6369)' },
    { id: 'none', label: 'Clear', swatch: 'repeating-conic-gradient(#262c38 0% 25%, #181c24 0% 50%) 50% / 8px 8px' },
  ];

  const tabs: { id: DevTab; label: string }[] = [
    { id: 'stage', label: 'Stage' },
    { id: 'vitals', label: 'Vitals' },
    { id: 'player', label: 'Player' },
    { id: 'comms', label: 'Comms' },
    { id: 'speedo', label: 'Speedo' },
  ];

  const DEV_JOBS = [
    { job: 'LSPD', grade: 'Sergeant', onDuty: true },
    { job: 'EMS', grade: 'Paramedic', onDuty: true },
    { job: 'Mechanic', grade: 'Master Tech', onDuty: true },
    { job: 'Civilian', grade: 'Unemployed', onDuty: false },
  ] as const;

  const DEV_WEAPONS = [
    { equipped: true, hash: -2084633992, weaponKey: 'WEAPON_CARBINERIFLE', name: 'Carbine Rifle', clipAmmo: 24, reserveAmmo: 120, maxClip: 30, isMelee: false, infiniteAmmo: false },
    { equipped: true, hash: 1593441988, weaponKey: 'WEAPON_COMBATPISTOL', name: 'Combat Pistol', clipAmmo: 12, reserveAmmo: 48, maxClip: 12, isMelee: false, infiniteAmmo: false },
    { equipped: true, hash: 487013001, weaponKey: 'WEAPON_PUMPSHOTGUN', name: 'Pump Shotgun', clipAmmo: 6, reserveAmmo: 24, maxClip: 8, isMelee: false, infiniteAmmo: false },
    { equipped: true, hash: 205991906, weaponKey: 'WEAPON_HEAVYSNIPER', name: 'Heavy Sniper', clipAmmo: 4, reserveAmmo: 18, maxClip: 6, isMelee: false, infiniteAmmo: false },
    { equipped: true, hash: 324215364, weaponKey: 'WEAPON_MICROSMG', name: 'Micro SMG', clipAmmo: 14, reserveAmmo: 96, maxClip: 16, isMelee: false, infiniteAmmo: false },
    { equipped: true, hash: -538741184, weaponKey: 'WEAPON_SWITCHBLADE', name: 'Switchblade', clipAmmo: 0, reserveAmmo: 0, maxClip: 0, isMelee: true, infiniteAmmo: false },
    { equipped: false, hash: 0, weaponKey: '', name: '', clipAmmo: 0, reserveAmmo: 0, maxClip: 0, isMelee: false, infiniteAmmo: false },
  ] as const;

  let devJobIdx = $state(0);
  let devWeaponIdx = $state(0);

  function cycleDevJob() {
    devJobIdx = (devJobIdx + 1) % DEV_JOBS.length;
    const next = DEV_JOBS[devJobIdx];
    hudStore.updatePlayerInfo({ job: next.job, jobGrade: next.grade, onDuty: next.onDuty }, true);
  }

  function cycleDevWeapon() {
    devWeaponIdx = (devWeaponIdx + 1) % DEV_WEAPONS.length;
    hudStore.weapon = { ...DEV_WEAPONS[devWeaponIdx] };
  }

  function adjustDevMoney(kind: 'cash' | 'bank' | 'dirtyMoney', delta: number) {
    const nextVal = Math.max(0, hudStore.playerInfo[kind] + delta);
    hudStore.updatePlayerInfo({ [kind]: nextVal });
  }

  function fireDevShot() {
    if (!hudStore.weapon.equipped || hudStore.weapon.isMelee || hudStore.weapon.infiniteAmmo) return;
    if (hudStore.weapon.clipAmmo > 0) {
      hudStore.weapon.clipAmmo -= 1;
    } else if (hudStore.weapon.reserveAmmo > 0) {
      const load = Math.min(hudStore.weapon.maxClip || 30, hudStore.weapon.reserveAmmo);
      hudStore.weapon.clipAmmo = load;
      hudStore.weapon.reserveAmmo -= load;
    }
  }

  const devLocaleModules = import.meta.glob('../../../../../locales/*.json');

  async function fetchDevLocale(nextLang: Lang): Promise<LocaleDict | null> {
    try {
      const loader =
        devLocaleModules[`../../../../../locales/${nextLang}.json`] ??
        devLocaleModules['../../../../../locales/en.json'];
      if (!loader) return null;
      const mod = (await loader()) as { default?: LocaleDict };
      return mod.default ?? null;
    } catch {
      return null;
    }
  }

  async function loadLocale(nextLang: Lang) {
    langMenuOpen = false;
    settingsStore.draft.locale = nextLang;
    await hudStore.switchLanguage(nextLang);
  }

  function setMode(mode: UiMode) {
    if (hudStore.mode === 'normal' && mode !== 'normal') {
      settingsStore.beginEdit();
    }
    hudStore.mode = mode;
  }

  function toggleCinematic() {
    const next = !settingsStore.draft.cinematicMode;
    settingsStore.draft.cinematicMode = next;
    settingsStore.saved.cinematicMode = next;
    hudStore.cinematic = next;
    if (hudStore.mode !== 'normal') hudStore.mode = 'normal';
  }

  function applyPreset(preset: 'full' | 'low' | 'critical' | 'diver') {
    if (preset === 'full') {
      hudStore.vitals = { ...hudStore.vitals, health: 100, armor: 80, hunger: 95, thirst: 92, stress: 8, stamina: 100, oxygen: 100, underwater: false };
      hudStore.fuel.level = 92;
    } else if (preset === 'low') {
      hudStore.vitals = { ...hudStore.vitals, health: 42, armor: 25, hunger: 38, thirst: 34, stress: 54, stamina: 56, oxygen: 100, underwater: false };
      hudStore.fuel.level = 24;
    } else if (preset === 'critical') {
      hudStore.vitals = { ...hudStore.vitals, health: 16, armor: 0, hunger: 12, thirst: 10, stress: 88, stamina: 15, oxygen: 100, underwater: false };
      hudStore.fuel.inVehicle = true;
      hudStore.fuel.show = true;
      hudStore.fuel.level = 8;
    } else {
      hudStore.vitals = { ...hudStore.vitals, health: 78, armor: 0, hunger: 70, thirst: 82, stress: 32, stamina: 100, oxygen: 22, underwater: true };
    }
  }

  function handleShortcut(event: KeyboardEvent) {
    if (event.target instanceof HTMLInputElement || event.target instanceof HTMLTextAreaElement) return;
    if (event.key === '`' || event.key === 'F2') {
      event.preventDefault();
      open = !open;
    }
  }

  const healthColor = $derived(hudStore.vitals.health <= 25 ? '#ff4d5e' : hudStore.vitals.health <= 50 ? '#ffb830' : settingsStore.active.indicators.health.color);
  const hungerColor = $derived(hudStore.vitals.hunger <= 25 ? '#ff4d5e' : hudStore.vitals.hunger <= 50 ? '#ffb830' : settingsStore.active.indicators.hunger.color);
  const thirstColor = $derived(hudStore.vitals.thirst <= 25 ? '#ff4d5e' : hudStore.vitals.thirst <= 50 ? '#ffb830' : settingsStore.active.indicators.thirst.color);
  const stressColor = $derived(hudStore.vitals.stress >= 75 ? '#ff4d5e' : hudStore.vitals.stress >= 45 ? '#ffb830' : settingsStore.active.indicators.stress.color);
  const staminaColor = $derived(
    hudStore.vitals.underwater
      ? (hudStore.vitals.oxygen <= 25 ? '#ff4d5e' : hudStore.vitals.oxygen <= 55 ? '#ffb830' : settingsStore.active.indicators.stamina.color)
      : (hudStore.vitals.stamina < 20 ? '#ff4d5e' : hudStore.vitals.stamina <= 45 ? '#ffb830' : settingsStore.active.indicators.stamina.color)
  );
  const fuelColor = $derived(hudStore.fuel.level <= 12 ? '#ff4d5e' : hudStore.fuel.level <= 25 ? '#ffb830' : hudStore.fuel.isElectric ? '#62f5a0' : settingsStore.active.indicators.fuel.color);

  const backdropStyle = $derived.by(() => {
    switch (backdrop) {
      case 'night':
        return 'background: radial-gradient(circle at 72% 24%, rgba(56,189,248,0.16), transparent 42%), radial-gradient(circle at 18% 72%, rgba(255,184,48,0.12), transparent 36%), linear-gradient(180deg, #070b14 0%, #0f172a 54%, #181c28 100%);';
      case 'day':
        return 'background: linear-gradient(180deg, #68a7d8 0%, #a9d1ec 46%, #7c877c 47%, #525962 100%);';
      case 'none':
        return 'background: transparent;';
      default:
        return 'background-color: #0b0e14; background-image: radial-gradient(circle at 50% 35%, rgb(var(--pulse-accent-rgb) / 0.05), transparent 55%), linear-gradient(rgba(255,255,255,0.028) 1px, transparent 1px), linear-gradient(90deg, rgba(255,255,255,0.028) 1px, transparent 1px); background-size: 100% 100%, 40px 40px, 40px 40px;';
    }
  });

  onMount(() => {
    const onPointerDown = (e: PointerEvent) => {
      if (langMenuOpen && langDropdownEl && !langDropdownEl.contains(e.target as Node)) {
        langMenuOpen = false;
      }
    };
    window.addEventListener('keydown', handleShortcut);
    window.addEventListener('pointerdown', onPointerDown);
    hudStore.registerDevLocaleLoader(fetchDevLocale);
    const savedLoc = settingsStore.saved.locale;
    const initialLang: Lang = isSupportedLocale(savedLoc) ? savedLoc : 'id';
    void hudStore.switchLanguage(initialLang);
    return () => {
      window.removeEventListener('keydown', handleShortcut);
      window.removeEventListener('pointerdown', onPointerDown);
      stopSpeedoSim();
    };
  });
</script>

<!-- Full-viewport dev backdrop -->
<div class="pointer-events-none fixed inset-0 z-0 transition-all duration-300" style={backdropStyle}></div>

{#if showDashGallery}
  <DashIconGallery onClose={() => (showDashGallery = false)} />
{/if}

<!-- Reusable Expandable Accordion Header Snippet -->
{#snippet accordionHeader(key: SectionKey, title: string, summary: string)}
  <button
    type="button"
    onclick={() => toggleSection(key)}
    class="flex w-full items-center justify-between gap-2 px-3 py-2 text-left transition-colors hover:bg-white/[0.03]"
  >
    <span class="text-[10.5px] font-semibold uppercase tracking-[0.07em] text-secondary">
      {title}
    </span>
    <div class="flex items-center gap-1.5">
      {#if summary}
        <span class="rounded-md bg-white/[0.06] px-1.5 py-[1px] font-mono text-[9.5px] font-semibold tabular-nums text-cyan">
          {summary}
        </span>
      {/if}
      <span
        class="inline-flex text-muted transition-transform duration-150"
        style="transform: rotate({sections[key] ? 180 : 0}deg);"
      >
        <PulseIcon name="chevron-down" size={12} />
      </span>
    </div>
  </button>
{/snippet}

<!-- Reusable Clean Chip Toggle Pill (Label + crisp status dot/switch inside one capsule — zero column confusion) -->
{#snippet chipToggle(label: string, active: boolean, tone: 'cyan' | 'ok' | 'warn' | 'bad', onclick: () => void)}
  <button
    type="button"
    {onclick}
    class="flex items-center justify-between gap-1.5 rounded-[9px] border px-2.5 py-1.5 text-[10.5px] font-semibold transition-colors {active
      ? tone === 'ok'
        ? 'border-ok/35 bg-ok/14 text-ok'
        : tone === 'warn'
          ? 'border-warn/40 bg-warn/15 text-warn'
          : tone === 'bad'
            ? 'border-bad/40 bg-bad/15 text-bad'
            : 'border-cyan/35 bg-cyan/14 text-cyan'
      : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.07] hover:text-ink'}"
  >
    <span class="truncate">{label}</span>
    <span
      class="relative inline-flex h-[13px] w-[22px] shrink-0 items-center rounded-full transition-colors {active
        ? tone === 'ok'
          ? 'bg-ok'
          : tone === 'warn'
            ? 'bg-warn'
            : tone === 'bad'
              ? 'bg-bad'
              : 'bg-cyan'
        : 'bg-white/[0.14]'}"
    >
      <span
        class="inline-block h-[9px] w-[9px] rounded-full bg-canvas transition-transform {active
          ? 'translate-x-[11px]'
          : 'translate-x-[2px]'}"
      ></span>
    </span>
  </button>
{/snippet}

<!-- Cohesive top-left launcher pill -->
{#if !open}
  <button
    type="button"
    onclick={() => (open = true)}
    class="fixed left-4 top-4 z-[70] inline-flex items-center gap-2 rounded-full border border-white/[0.12] px-3.5 py-2 text-[11.5px] font-medium text-ink transition-colors hover:border-white/25 hover:bg-card"
    style="background: rgba(11, 14, 20, 0.94);"
    title="Open Dev Studio (` or F2)"
  >
    <span class="h-[6px] w-[6px] rounded-full bg-ok"></span>
    <span>Pulse Studio</span>
    <span class="rounded bg-white/[0.08] px-1.5 py-[1px] font-sans text-[9.5px] text-muted">DEV</span>
  </button>
{:else}
  <!-- Overhauled Draggable, Width-Expandable, Scroll-Safe Dev Studio Panel -->
  <div
    bind:this={panelEl}
    class="fixed z-[65] flex max-h-[calc(100vh-2rem)] flex-col overflow-hidden rounded-[16px] border border-white/[0.11] transition-[width] duration-200 {wide ? 'w-[464px]' : 'w-[388px]'}"
    style="
      left: {panelX}px;
      top: {panelY}px;
      background: rgba(10, 13, 19, 0.95);
    "
  >
    <!-- Draggable Sticky Header (double-click resets position) -->
    <!-- svelte-ignore a11y_no_static_element_interactions -->
    <div
      class="flex shrink-0 cursor-move items-center justify-between gap-2 border-b border-white/[0.06] px-3 py-2.5 select-none"
      onpointerdown={startPanelDrag}
      onpointermove={movePanelDrag}
      onpointerup={endPanelDrag}
      onpointercancel={endPanelDrag}
      ondblclick={resetPanelPos}
      title="Drag to move · Double-click to reset position"
    >
      <div class="flex min-w-0 items-center gap-2">
        <span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-lg bg-cyan/14 text-cyan">
          <PulseIcon name="wrench" size={13} />
        </span>
        <div class="flex min-w-0 items-center gap-1.5">
          <span class="whitespace-nowrap text-[12px] font-semibold tracking-tight text-ink">Pulse Studio</span>
          <span class="shrink-0 rounded bg-cyan/15 px-1 py-[1px] font-mono text-[8px] font-bold text-cyan">DEV</span>
        </div>
      </div>

      <div class="flex shrink-0 items-center gap-1">
        <button
          type="button"
          onclick={() => toggleAllSectionsInCurrentTab(!allTabSectionsExpanded)}
          class="flex h-6 items-center gap-1 rounded-lg border border-white/[0.07] bg-white/[0.05] px-1.5 text-[9.5px] font-semibold text-secondary transition-colors hover:bg-white/[0.10] hover:text-ink"
          title={allTabSectionsExpanded ? 'Collapse all sections' : 'Expand all sections'}
        >
          <span>{allTabSectionsExpanded ? 'Fold' : 'Unfold'}</span>
        </button>
        <button
          type="button"
          onclick={() => (wide = !wide)}
          class="flex h-6 w-6 items-center justify-center rounded-lg border border-white/[0.07] bg-white/[0.05] text-secondary transition-colors hover:bg-white/[0.10] hover:text-ink {wide ? 'border-cyan/40 bg-cyan/14 text-cyan' : ''}"
          title={wide ? 'Compact panel width' : 'Expand panel width'}
          aria-label="Toggle panel width"
        >
          <PulseIcon name="sidebar" size={12} />
        </button>
        <button
          type="button"
          onclick={() => {
            if (hudStore.mode !== 'normal') setMode('normal');
            hudStore.vehicleControlsOpen = !hudStore.vehicleControlsOpen;
            if (hudStore.vehicleControlsOpen) {
              hudStore.vehicle.inVehicle = true;
              hudStore.syncDevVehicleControlsFromVehicle();
            }
          }}
          class="flex h-6 items-center rounded-lg border px-1.5 text-[9.5px] font-semibold transition-colors {hudStore.vehicleControlsOpen
            ? 'border-ok/45 bg-ok/16 text-ok'
            : 'border-white/[0.07] bg-white/[0.05] text-secondary hover:bg-white/[0.10] hover:text-ink'}"
          title="Toggle Vehicle Control Menu (F6)"
        >
          Car
        </button>
        <button
          type="button"
          onclick={() => (showDashGallery = true)}
          class="flex h-6 items-center rounded-lg border border-white/[0.07] bg-white/[0.05] px-1.5 text-[9.5px] font-semibold text-cyan transition-colors hover:border-cyan/40 hover:bg-cyan/15"
          title="Preview Dashboard Icons"
        >
          Icons
        </button>
        <div bind:this={langDropdownEl} class="relative shrink-0">
          <button
            type="button"
            onclick={() => (langMenuOpen = !langMenuOpen)}
            aria-label="Dev Preview Language"
            title={`Language: ${activeLocaleMeta.nativeName}`}
            class="flex h-6 items-center gap-1 rounded-lg border px-1.5 font-sans text-[9.5px] font-semibold uppercase transition-colors {langMenuOpen
              ? 'border-cyan/50 bg-cyan/15 text-cyan'
              : 'border-white/[0.08] bg-white/[0.05] text-ink hover:bg-white/[0.10]'}"
          >
            <span>{activeLocaleMeta.shortLabel}</span>
            <PulseIcon
              name="chevron-down"
              size={10}
              class="text-muted transition-transform duration-150 {langMenuOpen ? 'rotate-180 text-cyan' : ''}"
            />
          </button>

          {#if langMenuOpen}
            <div
              class="pulse-scroll absolute right-0 top-[calc(100%+5px)] z-50 max-h-[260px] w-[196px] overflow-y-auto rounded-[10px] border border-white/[0.12] p-1"
              style="background: rgba(11, 14, 20, 0.98);"
            >
              {#each SUPPORTED_LOCALES as loc (loc.code)}
                <button
                  type="button"
                  onclick={() => loadLocale(loc.code)}
                  class="flex w-full items-center justify-between gap-2 rounded-[7px] px-2 py-[5px] text-left transition-colors {hudStore.lang === loc.code
                    ? 'bg-cyan/18 text-cyan'
                    : 'text-secondary hover:bg-white/[0.07] hover:text-ink'}"
                >
                  <span class="flex min-w-0 items-center gap-2">
                    <span
                      class="inline-flex w-[36px] shrink-0 items-center justify-center rounded-[5px] py-[1px] font-mono text-[9px] font-bold uppercase tracking-wide {hudStore.lang === loc.code
                        ? 'bg-cyan/22 text-cyan'
                        : 'bg-white/[0.06] text-muted'}"
                    >
                      {loc.shortLabel}
                    </span>
                    <span class="truncate text-[11px] font-medium">{loc.nativeName}</span>
                  </span>
                  {#if hudStore.lang === loc.code}
                    <PulseIcon name="check" size={11} class="shrink-0 text-cyan" />
                  {/if}
                </button>
              {/each}
            </div>
          {/if}
        </div>
        <button
          type="button"
          onclick={() => (open = false)}
          aria-label="Close Dev Studio"
          class="flex h-6 w-6 items-center justify-center rounded-lg text-muted transition-colors hover:bg-white/[0.08] hover:text-ink"
        >
          <PulseIcon name="close" size={13} />
        </button>
      </div>
    </div>

    <!-- Sticky Segmented Tab Bar -->
    <div class="shrink-0 px-3.5 pb-2 pt-2.5">
      <div class="grid grid-cols-5 rounded-xl bg-white/[0.05] p-[3px]">
        {#each tabs as item}
          <button
            type="button"
            onclick={() => (tab = item.id)}
            class="rounded-[9px] py-1.5 text-[11px] font-semibold transition-colors {tab === item.id
              ? 'bg-white/[0.15] text-ink'
              : 'text-muted hover:text-secondary'}"
          >
            {item.label}
          </button>
        {/each}
      </div>
    </div>

    <!-- Scroll-Safe Main Body with Expandable Accordion Cards -->
    <div class="pulse-scroll min-h-0 flex-1 space-y-2 overflow-y-auto px-3.5 pb-3 pt-0.5">
      {#if tab === 'stage'}
        <!-- STAGE 1: Mode & Backdrop -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('stage_mode', 'Mode & Backdrop', `${hudStore.mode} · ${backdrop}`)}
          {#if sections.stage_mode}
            <div class="space-y-2.5 px-3 pb-3 pt-1">
              <div class="grid grid-cols-4 gap-1.5">
                <button
                  type="button"
                  onclick={() => {
                    settingsStore.draft.cinematicMode = false;
                    hudStore.cinematic = false;
                    setMode('normal');
                  }}
                  class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {hudStore.mode === 'normal' && !settingsStore.draft.cinematicMode
                    ? 'border-cyan/40 bg-cyan/15 text-cyan'
                    : 'border-white/[0.07] bg-white/[0.03] text-secondary hover:bg-white/[0.07]'}"
                >
                  Live
                </button>
                <button
                  type="button"
                  onclick={() => setMode('settings')}
                  class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {hudStore.mode === 'settings'
                    ? 'border-cyan/40 bg-cyan/15 text-cyan'
                    : 'border-white/[0.07] bg-white/[0.03] text-secondary hover:bg-white/[0.07]'}"
                >
                  Settings
                </button>
                <button
                  type="button"
                  onclick={() => setMode('editor')}
                  class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {hudStore.mode === 'editor'
                    ? 'border-cyan/40 bg-cyan/15 text-cyan'
                    : 'border-white/[0.07] bg-white/[0.03] text-secondary hover:bg-white/[0.07]'}"
                >
                  Editor
                </button>
                <button
                  type="button"
                  onclick={toggleCinematic}
                  class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {settingsStore.draft.cinematicMode
                    ? 'border-warn/45 bg-warn/15 text-warn'
                    : 'border-white/[0.07] bg-white/[0.03] text-secondary hover:bg-white/[0.07]'}"
                >
                  Cinema
                </button>
              </div>

              <!-- Car Control Menu Preview Bar (F6) -->
              <div class="grid grid-cols-3 gap-1.5">
                <button
                  type="button"
                  onclick={() => {
                    if (hudStore.mode !== 'normal') setMode('normal');
                    hudStore.vehicleControlsOpen = !hudStore.vehicleControlsOpen;
                    if (hudStore.vehicleControlsOpen) {
                      hudStore.vehicle.inVehicle = true;
                      hudStore.syncDevVehicleControlsFromVehicle();
                    }
                  }}
                  class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {hudStore.vehicleControlsOpen
                    ? 'border-ok/45 bg-ok/15 text-ok'
                    : 'border-white/[0.07] bg-white/[0.03] text-secondary hover:bg-white/[0.07]'}"
                >
                  Car Menu (F6)
                </button>
                <button
                  type="button"
                  onclick={() => {
                    hudStore.vehicleControls.isConvertible = !hudStore.vehicleControls.isConvertible;
                  }}
                  class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {hudStore.vehicleControls.isConvertible
                    ? 'border-cyan/40 bg-cyan/15 text-cyan'
                    : 'border-white/[0.07] bg-white/[0.03] text-secondary hover:bg-white/[0.07]'}"
                >
                  Convertible
                </button>
                <button
                  type="button"
                  onclick={() => {
                    const nextPass = !hudStore.vehicleControls.isPassenger;
                    hudStore.vehicleControls.isPassenger = nextPass;
                    hudStore.vehicleControls.seats = nextPass
                      ? ['occupied', 'in_seat', 'free', 'free']
                      : ['in_seat', 'occupied', 'free', 'free'];
                    hudStore.syncDevVehicleControlsFromVehicle();
                  }}
                  class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {hudStore.vehicleControls.isPassenger
                    ? 'border-warn/45 bg-warn/15 text-warn'
                    : 'border-white/[0.07] bg-white/[0.03] text-secondary hover:bg-white/[0.07]'}"
                >
                  Passenger
                </button>
              </div>

              <div class="grid grid-cols-4 gap-1.5">
                {#each backdrops as bg}
                  <button
                    type="button"
                    onclick={() => (backdrop = bg.id)}
                    class="flex flex-col items-center gap-1 rounded-lg border p-1 transition-colors {backdrop === bg.id
                      ? 'border-cyan/50 bg-white/[0.07]'
                      : 'border-white/[0.07] bg-white/[0.02] hover:bg-white/[0.05]'}"
                  >
                    <span class="h-4 w-full rounded-[5px] border border-white/10" style="background: {bg.swatch};"></span>
                    <span class="text-[9.5px] font-medium {backdrop === bg.id ? 'text-ink' : 'text-muted'}">{bg.label}</span>
                  </button>
                {/each}
              </div>
            </div>
          {/if}
        </div>

        <!-- STAGE 2: Status Style & Minimap -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('stage_style', 'Status & Minimap', `${settingsStore.draft.style} · ${settingsStore.draft.minimap.shape}`)}
          {#if sections.stage_style}
            <div class="space-y-2.5 px-3 pb-3 pt-1">
              <div class="grid {wide ? 'grid-cols-5' : 'grid-cols-3'} gap-1">
                {#each HUD_STYLES as st}
                  <button
                    type="button"
                    onclick={() => {
                      settingsStore.draft.style = st;
                      settingsStore.saved.style = st;
                    }}
                    class="rounded-md py-1 text-[10px] font-medium capitalize transition-colors {settingsStore.draft.style === st
                      ? 'bg-ink font-semibold text-canvas'
                      : 'bg-white/[0.05] text-secondary hover:bg-white/[0.10] hover:text-ink'}"
                  >
                    {st}
                  </button>
                {/each}
              </div>

              <div class="grid grid-cols-2 gap-2">
                <div class="grid grid-cols-2 rounded-lg bg-white/[0.05] p-[2px]">
                  {#each STATUS_LAYOUTS as lay}
                    <button
                      type="button"
                      onclick={() => {
                        settingsStore.draft.detached = false;
                        settingsStore.draft.clusters.status.direction = lay;
                      }}
                      class="rounded-md py-1 text-[10px] font-semibold capitalize transition-colors {(settingsStore.draft.clusters.status.direction ?? 'row') === lay
                        ? 'bg-white/[0.16] text-ink'
                        : 'text-muted hover:text-secondary'}"
                    >
                      {lay}
                    </button>
                  {/each}
                </div>
                <div class="grid grid-cols-3 rounded-lg bg-white/[0.05] p-[2px]">
                  {#each MINIMAP_SHAPES as shape}
                    <button
                      type="button"
                      onclick={() => settingsStore.setMinimapShape(shape)}
                      class="rounded-md py-1 text-[10px] font-semibold capitalize transition-colors {(settingsStore.draft.minimap.shape ?? 'circle') === shape
                        ? 'bg-white/[0.16] text-ink'
                        : 'text-muted hover:text-secondary'}"
                    >
                      {shape === 'rectangle' ? 'Rect' : shape === 'circle' ? 'Circ' : 'Sqr'}
                    </button>
                  {/each}
                </div>
              </div>
            </div>
          {/if}
        </div>

        <!-- STAGE 3: Compass & Street Bar -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('stage_compass', 'Compass & Street Bar', `${String(compassAzimuth).padStart(3, '0')}° ${compassCardShort}`)}
          {#if sections.stage_compass}
            <div class="space-y-2.5 px-3 pb-3 pt-1">
              <SliderRow
                label="Compass Azimuth"
                value={compassAzimuth}
                min={0}
                max={359}
                displayValue={`${String(compassAzimuth).padStart(3, '0')}° ${compassCardShort}`}
                onchange={(v) => (hudStore.compass.heading = (360 - v) % 360)}
              />

              <div class="grid grid-cols-4 rounded-lg bg-white/[0.05] p-[2px] text-[10px]">
                {#each ([['Always', 'always'], ['Foot', 'foot'], ['Veh', 'vehicle'], ['Off', 'hidden']] as const) as [lbl, vis]}
                  <button
                    type="button"
                    onclick={() => {
                      settingsStore.draft.compassBar.visibility = vis;
                      settingsStore.saved.compassBar.visibility = vis;
                      if (vis === 'foot') {
                        stopSpeedoSim();
                        hudStore.vehicle.inVehicle = false;
                        hudStore.fuel.inVehicle = false;
                      } else if (vis === 'vehicle') {
                        hudStore.vehicle.inVehicle = true;
                        hudStore.fuel.inVehicle = true;
                      }
                    }}
                    class="rounded-md py-1 font-semibold transition-colors {settingsStore.draft.compassBar.visibility === vis
                      ? 'bg-cyan/20 text-cyan'
                      : 'text-muted hover:text-ink'}"
                  >
                    {lbl}
                  </button>
                {/each}
              </div>

              {#if settingsStore.draft.compassBar.visibility === 'always'}
                <div class="flex items-center gap-1.5 text-[10px]">
                  <div class="grid flex-1 grid-cols-3 rounded-lg bg-white/[0.05] p-[2px]">
                    {#each ([['auto', 'Auto'], ['foot', 'Dial'], ['vehicle', 'Bar']] as const) as [am, albl]}
                      <button
                        type="button"
                        onclick={() => {
                          settingsStore.draft.compassBar.alwaysMode = am;
                          settingsStore.saved.compassBar.alwaysMode = am;
                        }}
                        class="rounded-md py-1 font-semibold transition-colors {(settingsStore.draft.compassBar.alwaysMode ?? 'auto') === am
                          ? 'bg-cyan/20 text-cyan'
                          : 'text-muted hover:text-ink'}"
                      >
                        {albl}
                      </button>
                    {/each}
                  </div>
                  <button
                    type="button"
                    onclick={() => {
                      const next = !hudStore.vehicle.inVehicle;
                      if (!next) stopSpeedoSim();
                      hudStore.vehicle.inVehicle = next;
                      hudStore.fuel.inVehicle = next;
                    }}
                    class="rounded-lg border border-white/[0.08] bg-white/[0.05] px-2.5 py-1 font-semibold text-ink transition-colors hover:bg-white/[0.11]"
                    title="Toggle On-Foot vs In-Vehicle simulation"
                  >
                    {hudStore.vehicle.inVehicle ? 'In Veh' : 'On Foot'}
                  </button>
                </div>
              {/if}

              <div class="grid grid-cols-4 rounded-lg bg-white/[0.05] p-[2px]">
                {#each ([['tape', 'Tape'], ['minimal', 'Min'], ['pill', 'Frost'], ['tactical', 'Tact']] as const) as [cs, clbl]}
                  <button
                    type="button"
                    onclick={() => {
                      settingsStore.draft.compassBar.style = cs;
                      settingsStore.saved.compassBar.style = cs;
                    }}
                    class="rounded-md py-1 text-[10px] font-semibold transition-colors {settingsStore.draft.compassBar.style === cs
                      ? 'bg-white/[0.16] text-ink'
                      : 'text-muted hover:text-secondary'}"
                  >
                    {clbl}
                  </button>
                {/each}
              </div>
            </div>
          {/if}
        </div>

      {:else if tab === 'vitals'}
        <!-- VITALS 1: Core Sliders -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('vitals_sliders', 'Live Vitals', `HP ${hudStore.vitals.health} · AR ${hudStore.vitals.armor}`)}
          {#if sections.vitals_sliders}
            <div class="grid grid-cols-2 gap-2 px-3 pb-3 pt-1">
              <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                <SliderRow label="Health" value={hudStore.vitals.health} min={0} max={100} accent={healthColor} displayValue={`${hudStore.vitals.health}%`} onchange={(v) => (hudStore.vitals.health = v)} />
              </div>
              <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                <SliderRow label="Armor" value={hudStore.vitals.armor} min={0} max={100} accent={settingsStore.active.indicators.armor.color} displayValue={`${hudStore.vitals.armor}%`} onchange={(v) => (hudStore.vitals.armor = v)} />
              </div>
              <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                <SliderRow label="Hunger" value={hudStore.vitals.hunger} min={0} max={100} accent={hungerColor} displayValue={`${hudStore.vitals.hunger}%`} onchange={(v) => (hudStore.vitals.hunger = v)} />
              </div>
              <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                <SliderRow label="Thirst" value={hudStore.vitals.thirst} min={0} max={100} accent={thirstColor} displayValue={`${hudStore.vitals.thirst}%`} onchange={(v) => (hudStore.vitals.thirst = v)} />
              </div>
              <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                <SliderRow label="Stress" value={hudStore.vitals.stress} min={0} max={100} accent={stressColor} displayValue={`${hudStore.vitals.stress}%`} onchange={(v) => (hudStore.vitals.stress = v)} />
              </div>
              <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                <SliderRow
                  label={hudStore.vitals.underwater ? 'Oxygen' : 'Stamina'}
                  value={hudStore.vitals.underwater ? hudStore.vitals.oxygen : hudStore.vitals.stamina}
                  min={0}
                  max={100}
                  accent={staminaColor}
                  displayValue={`${hudStore.vitals.underwater ? hudStore.vitals.oxygen : hudStore.vitals.stamina}%`}
                  onchange={(v) => {
                    if (hudStore.vitals.underwater) hudStore.vitals.oxygen = v;
                    else hudStore.vitals.stamina = v;
                  }}
                />
              </div>
            </div>
          {/if}
        </div>

        <!-- VITALS 2: Custom Status API Tester -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('vitals_custom', 'Custom Status API', `${hudStore.customStatuses.length} active`)}
          {#if sections.vitals_custom}
            <div class="grid grid-cols-4 gap-1.5 px-3 pb-3 pt-1 text-[10px]">
              {#each ([
                { id: 'bleed', label: 'Bleeding', icon: 'bleed', value: 70, color: '#ff4d5e', pulse: true },
                { id: 'buff', label: 'Adrenaline', icon: 'pill', value: 85, color: '#a855f7', pulse: false },
                { id: 'cold', label: 'Hypothermia', icon: 'snowflake', value: 45, color: '#38bdf8', pulse: false },
              ] as const) as sample}
                <button
                  type="button"
                  onclick={() => {
                    const has = hudStore.customStatuses.some((c) => c.id === sample.id);
                    if (has) {
                      hudStore.setCustomStatuses(hudStore.customStatuses.filter((c) => c.id !== sample.id));
                    } else {
                      hudStore.setCustomStatuses([...hudStore.customStatuses, { ...sample }]);
                    }
                  }}
                  class="rounded-lg border py-1.5 font-semibold capitalize transition-colors {hudStore.customStatuses.some((c) => c.id === sample.id)
                    ? 'border-cyan/40 bg-cyan/18 text-cyan'
                    : 'border-white/[0.06] bg-white/[0.04] text-secondary hover:bg-white/[0.09] hover:text-ink'}"
                >
                  {hudStore.customStatuses.some((c) => c.id === sample.id) ? '✓ ' : '+ '}{sample.id}
                </button>
              {/each}
              <button
                type="button"
                disabled={hudStore.customStatuses.length === 0}
                onclick={() => hudStore.setCustomStatuses([])}
                class="rounded-lg border py-1.5 font-semibold transition-colors {hudStore.customStatuses.length > 0
                  ? 'border-bad/35 bg-bad/14 text-bad hover:bg-bad/24'
                  : 'cursor-not-allowed border-white/[0.05] bg-white/[0.02] text-muted/50'}"
              >
                Clear
              </button>
            </div>
          {/if}
        </div>

      {:else if tab === 'comms'}
        <!-- COMMS 1: Voice & Radio -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader(
            'comms_voice',
            'Voice & Radio',
            `${hudStore.voice.modeKey}${hudStore.voice.radioChannel > 0 ? ` · CH${hudStore.voice.radioChannel}` : ''}${hudStore.voice.inCall ? (hudStore.voice.callState === 'ringing' ? ' · RING' : ' · CALL') : ''}`
          )}
          {#if sections.comms_voice}
            <div class="space-y-2.5 px-3 pb-3 pt-1">
              <div class="grid grid-cols-3 rounded-lg bg-white/[0.05] p-[2px]">
                {#each voiceModes as vm}
                  <button
                    type="button"
                    onclick={() => {
                      hudStore.voice.modeKey = vm.key;
                      hudStore.voice.modeIndex = vm.index;
                    }}
                    class="flex flex-col items-center rounded-md py-1 leading-tight transition-colors {hudStore.voice.modeKey === vm.key
                      ? 'bg-white/[0.16] text-ink'
                      : 'text-muted hover:text-secondary'}"
                  >
                    <span class="text-[10.5px] font-semibold">{vm.label}</span>
                    <span class="font-mono text-[8.5px] tabular-nums opacity-70">{vm.pct}</span>
                  </button>
                {/each}
              </div>

              <div class="grid {wide ? 'grid-cols-3' : 'grid-cols-2'} gap-1.5">
                {@render chipToggle('Talking', hudStore.voice.talking, 'ok', () => (hudStore.voice.talking = !hudStore.voice.talking))}
                {@render chipToggle('Radio TX', hudStore.voice.radioActive, 'warn', () => (hudStore.voice.radioActive = !hudStore.voice.radioActive))}
                {@render chipToggle(
                  hudStore.voice.inCall
                    ? hudStore.voice.callState === 'ringing'
                      ? 'Call: Ring'
                      : 'Call: Active'
                    : 'Phone Call',
                  hudStore.voice.inCall === true,
                  'cyan',
                  () => {
                    if (!hudStore.voice.inCall) {
                      hudStore.voice.inCall = true;
                      hudStore.voice.callState = 'ringing';
                      hudStore.voice.callChannel = 1001;
                    } else if (hudStore.voice.callState === 'ringing') {
                      hudStore.voice.callState = 'active';
                    } else {
                      hudStore.voice.inCall = false;
                      hudStore.voice.callState = 'idle';
                      hudStore.voice.callChannel = 0;
                    }
                  }
                )}
                {@render chipToggle('Muted', hudStore.voice.muted, 'bad', () => (hudStore.voice.muted = !hudStore.voice.muted))}
                {@render chipToggle('Range Pips', settingsStore.draft.indicators.mic.showRangePips === true, 'cyan', () => {
                  settingsStore.draft.indicators.mic.showRangePips = !(settingsStore.draft.indicators.mic.showRangePips === true);
                })}
                {@render chipToggle('3D Ring', settingsStore.draft.indicators.mic.voiceRing !== false, 'cyan', () => {
                  settingsStore.draft.indicators.mic.voiceRing = !(settingsStore.draft.indicators.mic.voiceRing !== false);
                })}
              </div>

              <div class="flex items-center justify-between rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                <span class="text-[11px] font-medium text-secondary">Radio Channel</span>
                <div class="flex items-center rounded-lg bg-white/[0.07] p-[2px]">
                  <button
                    type="button"
                    onclick={() => (hudStore.voice.radioChannel = Math.max(0, hudStore.voice.radioChannel - 1))}
                    class="flex h-5 w-6 items-center justify-center rounded text-secondary hover:bg-white/[0.12] hover:text-ink"
                  >−</button>
                  <input
                    type="number"
                    min="0"
                    max="999"
                    value={hudStore.voice.radioChannel}
                    oninput={(e) => (hudStore.voice.radioChannel = Math.max(0, Number((e.currentTarget as HTMLInputElement).value) || 0))}
                    class="w-[42px] bg-transparent text-center font-mono text-[11px] font-bold tabular-nums text-cyan outline-none"
                  />
                  <button
                    type="button"
                    onclick={() => (hudStore.voice.radioChannel = Math.min(999, hudStore.voice.radioChannel + 1))}
                    class="flex h-5 w-6 items-center justify-center rounded text-secondary hover:bg-white/[0.12] hover:text-ink"
                  >+</button>
                </div>
              </div>
            </div>
          {/if}
        </div>

        <!-- COMMS 2: Standalone Fuel Control -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('comms_fuel', 'Fuel / Battery', `${Math.round(hudStore.fuel.level)}%${hudStore.fuel.isElectric ? ' EV' : ''}`)}
          {#if sections.comms_fuel}
            <div class="px-3 pb-3 pt-1">
              <SliderRow
                label="Vehicle Fuel"
                value={hudStore.fuel.level}
                min={0}
                max={100}
                accent={fuelColor}
                displayValue={`${hudStore.fuel.level}%`}
                onchange={(v) => {
                  hudStore.fuel.level = v;
                  hudStore.vehicle.fuel = v;
                }}
              />
            </div>
          {/if}
        </div>

      {:else if tab === 'player'}
        <!-- PLAYER 1: Info Theme & Alignment -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('player_theme', 'Player Info Theme', `${settingsStore.draft.playerInfo.style} · ${settingsStore.draft.playerInfo.align}`)}
          {#if sections.player_theme}
            <div class="space-y-2.5 px-3 pb-3 pt-1">
              <div class="grid grid-cols-3 rounded-lg bg-white/[0.05] p-[2px]">
                {#each PLAYER_INFO_ALIGNS as al}
                  <button
                    type="button"
                    onclick={() => settingsStore.setPlayerInfoAlign(al)}
                    class="rounded-md py-1 text-[10px] font-semibold capitalize transition-colors {settingsStore.draft.playerInfo.align === al
                      ? 'bg-cyan/20 text-cyan'
                      : 'text-muted hover:text-ink'}"
                  >
                    {al}
                  </button>
                {/each}
              </div>
              <div class="grid grid-cols-4 gap-1.5">
                {#each PLAYER_INFO_STYLES as st}
                  <button
                    type="button"
                    onclick={() => (settingsStore.draft.playerInfo.style = st)}
                    class="rounded-lg border py-1.5 text-[10px] font-semibold capitalize transition-colors {settingsStore.draft.playerInfo.style === st
                      ? 'border-cyan/40 bg-cyan/18 text-cyan'
                      : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.08] hover:text-ink'}"
                  >
                    {st}
                  </button>
                {/each}
              </div>
            </div>
          {/if}
        </div>

        <!-- PLAYER 2: Weapon HUD Theme -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('player_weapon', 'Weapon HUD Theme', settingsStore.draft.playerInfo.weaponStyle)}
          {#if sections.player_weapon}
            <div class="grid grid-cols-4 gap-1.5 px-3 pb-3 pt-1">
              {#each WEAPON_STYLES as ws}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.playerInfo.weaponStyle = ws)}
                  class="truncate rounded-lg border px-1.5 py-1.5 text-[10px] font-semibold capitalize transition-colors {settingsStore.draft.playerInfo.weaponStyle === ws
                    ? 'border-cyan/40 bg-cyan/18 text-cyan'
                    : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.08] hover:text-ink'}"
                >
                  {ws}
                </button>
              {/each}
            </div>
          {/if}
        </div>

        <!-- PLAYER 3: Economy, Job & Gang -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('player_economy', 'Economy & Identity', `${hudStore.playerInfo.job}`)}
          {#if sections.player_economy}
            <div class="space-y-2.5 px-3 pb-3 pt-1">
              <div class="grid grid-cols-3 gap-1.5 text-[10px]">
                <button
                  type="button"
                  onclick={() => adjustDevMoney('cash', 500)}
                  class="rounded-lg border border-ok/25 bg-ok/12 py-1.5 font-semibold text-ok hover:bg-ok/20"
                >
                  +500 Cash
                </button>
                <button
                  type="button"
                  onclick={() => adjustDevMoney('bank', 2500)}
                  class="rounded-lg border border-cyan/25 bg-cyan/12 py-1.5 font-semibold text-cyan hover:bg-cyan/20"
                >
                  +2.5k Bank
                </button>
                <button
                  type="button"
                  onclick={() => adjustDevMoney('dirtyMoney', 1200)}
                  class="rounded-lg border border-bad/25 bg-bad/12 py-1.5 font-semibold text-bad hover:bg-bad/20"
                >
                  +1.2k Dirty
                </button>
                <button
                  type="button"
                  onclick={() => adjustDevMoney('cash', -250)}
                  class="rounded-lg border border-white/[0.06] bg-white/[0.04] py-1.5 font-medium text-secondary hover:bg-bad/15 hover:text-bad"
                >
                  −250 Cash
                </button>
                <button
                  type="button"
                  onclick={() => adjustDevMoney('bank', -1000)}
                  class="rounded-lg border border-white/[0.06] bg-white/[0.04] py-1.5 font-medium text-secondary hover:bg-bad/15 hover:text-bad"
                >
                  −1k Bank
                </button>
                <button
                  type="button"
                  onclick={() => hudStore.updatePlayerInfo({ dirtyMoney: 0 })}
                  class="rounded-lg border border-white/[0.06] bg-white/[0.04] py-1.5 font-medium text-secondary hover:bg-white/[0.10] hover:text-ink"
                >
                  Dirty = 0
                </button>
              </div>

              <div class="grid grid-cols-4 gap-1.5 text-[10px]">
                <button
                  type="button"
                  onclick={cycleDevJob}
                  class="truncate rounded-lg border border-white/[0.07] bg-white/[0.05] px-1.5 py-1.5 font-semibold text-ink hover:bg-white/[0.11]"
                >
                  {hudStore.playerInfo.job}
                </button>
                <button
                  type="button"
                  onclick={() => hudStore.updatePlayerInfo({ onDuty: !hudStore.playerInfo.onDuty }, true)}
                  class="rounded-lg border py-1.5 font-semibold transition-colors {hudStore.playerInfo.onDuty
                    ? 'border-ok/35 bg-ok/15 text-ok'
                    : 'border-white/[0.06] bg-white/[0.04] text-muted hover:text-ink'}"
                >
                  {hudStore.playerInfo.onDuty ? 'On Duty' : 'Off Duty'}
                </button>
                <button
                  type="button"
                  onclick={() => {
                    const nextGang = !hudStore.playerInfo.hasGang;
                    hudStore.updatePlayerInfo(
                      nextGang
                        ? { hasGang: true, gang: 'Ballas', gangGrade: 'Enforcer' }
                        : { hasGang: false, gang: '', gangGrade: '' },
                      true
                    );
                  }}
                  class="rounded-lg border py-1.5 font-semibold transition-colors {hudStore.playerInfo.hasGang
                    ? 'border-cyan/35 bg-cyan/14 text-cyan'
                    : 'border-white/[0.06] bg-white/[0.04] text-muted hover:text-ink'}"
                >
                  {hudStore.playerInfo.hasGang ? 'Gang ON' : 'No Gang'}
                </button>
                <button
                  type="button"
                  onclick={() => {
                    const isRp = hudStore.playerInfo.currency === 'Rp ';
                    hudStore.updatePlayerInfo(
                      isRp
                        ? { currency: '$', numberFormat: 'en-US' }
                        : { currency: 'Rp ', numberFormat: 'id-ID' },
                      true
                    );
                  }}
                  class="rounded-lg border border-white/[0.07] bg-white/[0.05] py-1.5 font-semibold text-cyan hover:bg-cyan/18"
                >
                  {hudStore.playerInfo.currency === 'Rp ' ? 'Rp' : '$ USD'}
                </button>
              </div>
            </div>
          {/if}
        </div>

      {:else}
        <!-- SPEEDO TAB: Clean Class Selector + 5 Expandable Sections -->
        <!-- SPEEDO 1: Vehicle Class & Model -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('speedo_model', 'Vehicle & Model', `${activeVehClass.toUpperCase()} · ${activeModelSummary}`)}
          {#if sections.speedo_model}
            <div class="space-y-2.5 px-3 pb-3 pt-1">
              <!-- 6-class picker: shows only active class's models cleanly underneath -->
              <div class="grid grid-cols-6 rounded-lg bg-white/[0.05] p-[2px]">
                {#each DEV_VEH_CLASSES as vc}
                  <button
                    type="button"
                    onclick={() => switchVehicleClass(vc.id)}
                    class="rounded-md py-1.5 text-[10px] font-semibold transition-colors {activeVehClass === vc.id
                      ? vc.id === 'ev'
                        ? 'bg-ok/22 text-ok'
                        : 'bg-cyan/22 text-cyan'
                      : 'text-muted hover:text-ink'}"
                  >
                    {vc.label}
                  </button>
                {/each}
              </div>

              <!-- Active class model cards -->
              <div class="grid {activeVehClass === 'bike' ? 'grid-cols-4' : activeVehClass === 'car' ? 'grid-cols-4' : activeVehClass === 'ev' ? 'grid-cols-5' : activeVehClass === 'cycle' ? 'grid-cols-3' : 'grid-cols-2'} gap-1.5">
                {#if activeVehClass === 'car'}
                  {#each [['LFA', 'lfa'], ['S2000', 's2000'], ['VDO', 'vintage'], ['5-Pod', 'miata']] as const as [lbl, mdl]}
                    <button
                      type="button"
                      onclick={() => selectCarModel(mdl)}
                      class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {settingsStore.draft.speedo.models.car === mdl
                        ? 'border-cyan/45 bg-cyan/16 text-cyan'
                        : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.08] hover:text-ink'}"
                    >
                      {lbl}
                    </button>
                  {/each}
                {:else if activeVehClass === 'bike'}
                  {#each [['LCD', 'moto_lcd'], ['TFT', 'moto_tft'], ['Dot', 'moto_round'], ['Cafe', 'moto_triumph'], ['Glow', 'moto_retro'], ['NMAX', 'moto_matic'], ['PCX', 'moto_pcx']] as const as [lbl, mdl]}
                    <button
                      type="button"
                      onclick={() => selectMotoModel(mdl)}
                      class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {settingsStore.draft.speedo.models.bike === mdl
                        ? 'border-cyan/45 bg-cyan/16 text-cyan'
                        : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.08] hover:text-ink'}"
                    >
                      {lbl}
                    </button>
                  {/each}
                {:else if activeVehClass === 'ev'}
                  {#each [['Sport', 'ev_sport'], ['Orb', 'ev_orb'], ['Drive', 'ev_drive'], ['Dual', 'ev_dual'], ['PCX', 'ev_pcx']] as const as [lbl, mdl]}
                    <button
                      type="button"
                      onclick={() => selectEvModel(mdl)}
                      class="rounded-lg border py-1.5 text-[10px] font-semibold transition-colors {settingsStore.draft.speedo.models.ev === mdl
                        ? 'border-ok/45 bg-ok/16 text-ok'
                        : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.08] hover:text-ink'}"
                    >
                      {lbl}
                    </button>
                  {/each}
                {:else if activeVehClass === 'cycle'}
                  {#each [['Arc Ring', 'cycle_modern'], ['GPS Comp', 'cycle_computer'], ['Minimal', 'cycle_minimal']] as const as [lbl, mdl]}
                    <button
                      type="button"
                      onclick={() => selectCycleModel(mdl)}
                      class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {settingsStore.draft.speedo.models.cycle === mdl
                        ? 'border-cyan/45 bg-cyan/16 text-cyan'
                        : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.08] hover:text-ink'}"
                    >
                      {lbl}
                    </button>
                  {/each}
                {:else if activeVehClass === 'boat'}
                  {#each [['Smart Knob', 'boat_modern'], ['Minimal', 'boat_minimal']] as const as [lbl, mdl]}
                    <button
                      type="button"
                      onclick={() => selectBoatModel(mdl)}
                      class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {settingsStore.draft.speedo.models.boat === mdl
                        ? 'border-cyan/45 bg-cyan/16 text-cyan'
                        : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.08] hover:text-ink'}"
                    >
                      {lbl}
                    </button>
                  {/each}
                {:else}
                  {#each [['Smart Knob', 'air_analogue'], ['EFIS Glass', 'air_digital']] as const as [lbl, mdl]}
                    <button
                      type="button"
                      onclick={() => selectAirModel(mdl)}
                      class="rounded-lg border py-1.5 text-[10.5px] font-semibold transition-colors {settingsStore.draft.speedo.models.air === mdl
                        ? 'border-cyan/45 bg-cyan/16 text-cyan'
                        : 'border-white/[0.06] bg-white/[0.03] text-secondary hover:bg-white/[0.08] hover:text-ink'}"
                    >
                      {lbl}
                    </button>
                  {/each}
                {/if}
              </div>

              <!-- Quick Unit + Class-Specific Option Row -->
              <div class="flex items-center justify-between gap-2 text-[10px]">
                <div class="inline-flex rounded-lg bg-white/[0.05] p-[2px]">
                  {#each ['kmh', 'mph'] as const as u}
                    <button
                      type="button"
                      onclick={() => {
                        settingsStore.draft.speedo.unit = u;
                        hudStore.vehicle.unit = u;
                      }}
                      class="rounded-md px-2.5 py-1 font-semibold uppercase transition-colors {settingsStore.draft.speedo.unit === u
                        ? 'bg-cyan/20 text-cyan'
                        : 'text-muted hover:text-ink'}"
                    >
                      {u}
                    </button>
                  {/each}
                </div>

                {#if activeVehClass === 'cycle'}
                  <button
                    type="button"
                    onclick={() => {
                      const cur = settingsStore.draft.speedo.tftTheme ?? 'auto';
                      settingsStore.draft.speedo.tftTheme = cur === 'day' ? 'night' : 'day';
                    }}
                    class="rounded-lg border px-2.5 py-1 font-semibold {(settingsStore.draft.speedo.tftTheme ?? 'auto') === 'day'
                      ? 'border-warn/40 bg-warn/16 text-warn'
                      : 'border-white/[0.07] bg-white/[0.05] text-secondary hover:text-ink'}"
                  >
                    Screen: {(settingsStore.draft.speedo.tftTheme ?? 'auto') === 'day' ? 'Light' : 'Dark'}
                  </button>
                {:else if activeVehClass === 'air'}
                  <div class="inline-flex rounded-lg bg-white/[0.05] p-[2px]">
                    {#each ([['plane', 'Plane'], ['heli', 'Heli']] as const) as [ak, albl]}
                      <button
                        type="button"
                        onclick={() => (hudStore.vehicle.airKind = ak)}
                        class="rounded-md px-2.5 py-1 font-semibold transition-colors {(hudStore.vehicle.airKind ?? 'plane') === ak
                          ? 'bg-cyan/20 text-cyan'
                          : 'text-muted hover:text-ink'}"
                      >
                        {albl}
                      </button>
                    {/each}
                  </div>
                {:else if activeVehClass === 'boat'}
                  <div class="inline-flex rounded-lg bg-white/[0.05] p-[2px]">
                    {#each ['F', 'N', 'R'] as const as lv}
                      <button
                        type="button"
                        onclick={() => {
                          stopSpeedoSim();
                          hudStore.vehicle.gear = lv;
                          if (lv === 'N') hudStore.vehicle.speedMs = 0;
                          else if (hudStore.vehicle.speedMs < 1) hudStore.vehicle.speedMs = lv === 'R' ? 3.5 : 10.5;
                        }}
                        class="rounded-md px-2.5 py-1 font-semibold transition-colors {hudStore.vehicle.gear === lv
                          ? 'bg-cyan/20 text-cyan'
                          : 'text-muted hover:text-ink'}"
                      >
                        {lv}
                      </button>
                    {/each}
                  </div>
                {:else if isEvPreview || isPcxCvt}
                  <div class="inline-flex rounded-lg bg-white/[0.05] p-[2px]">
                    {#each ([['Auto', 'auto'], ['Day', 'day'], ['Night', 'night']] as const) as [lbl, tm]}
                      <button
                        type="button"
                        onclick={() => (settingsStore.draft.speedo.tftTheme = tm)}
                        class="rounded-md px-2 py-1 font-semibold transition-colors {(settingsStore.draft.speedo.tftTheme ?? 'auto') === tm
                          ? 'bg-cyan/20 text-cyan'
                          : 'text-muted hover:text-ink'}"
                      >
                        {lbl}
                      </button>
                    {/each}
                  </div>
                {:else}
                  <span class="rounded-md bg-white/[0.04] px-2 py-1 font-mono text-[9.5px] font-semibold text-muted">
                    {hudStore.vehicle.gear || 'N'} · {(hudStore.vehicle.rpm * 10).toFixed(1)}k RPM
                  </span>
                {/if}
              </div>
            </div>
          {/if}
        </div>

        <!-- SPEEDO 2: Drive Mode & Real-World Drivetrain -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader(
            'speedo_drive',
            'Drive Mode & Physics',
            isCyclePreview ? 'PEDAL' : isBoatPreview ? 'MARINE' : isAirPreview ? (hudStore.vehicle.airKind === 'heli' ? 'ROTOR' : 'TURBINE') : hudStore.vehicle.driveMode
          )}
          {#if sections.speedo_drive}
            <div class="space-y-2 px-3 pb-3 pt-1 text-[10.5px]">
              {#if isEvPreview}
                <div class="grid grid-cols-3 rounded-lg bg-white/[0.05] p-[2px]">
                  {#each ['ECO', 'NORMAL', 'SPORT'] as const as em}
                    <button
                      type="button"
                      onclick={() => (hudStore.vehicle.driveMode = em)}
                      class="rounded-md py-1.5 font-semibold transition-colors {(hudStore.vehicle.driveMode === 'EV' ? 'NORMAL' : hudStore.vehicle.driveMode) === em
                        ? em === 'ECO'
                          ? 'bg-ok/20 text-ok'
                          : em === 'SPORT'
                            ? 'bg-bad/22 text-bad'
                            : 'bg-cyan/20 text-cyan'
                        : 'text-muted hover:text-ink'}"
                    >
                      {em}
                    </button>
                  {/each}
                </div>
              {:else if isNmaxYecvt}
                <div class="grid grid-cols-2 rounded-lg bg-white/[0.05] p-[2px]">
                  {#each ['TOWN', 'SPORT'] as const as cm}
                    <button
                      type="button"
                      onclick={() => (hudStore.vehicle.driveMode = cm)}
                      class="rounded-md py-1.5 font-semibold transition-colors {resolveCvtDriveMode(hudStore.vehicle.driveMode) === cm
                        ? cm === 'SPORT'
                          ? 'bg-warn/20 text-warn'
                          : 'bg-cyan/20 text-cyan'
                        : 'text-muted hover:text-ink'}"
                    >
                      {cm === 'TOWN' ? 'T-Mode (Town)' : 'S-Mode (Sport)'}
                    </button>
                  {/each}
                </div>
                <div class="grid grid-cols-4 rounded-lg bg-white/[0.05] p-[2px] text-[10px]">
                  {#each ([0, 1, 2, 3] as const) as ys}
                    <button
                      type="button"
                      onclick={() => {
                        const prev = hudStore.vehicle.yShift ?? 0;
                        hudStore.vehicle.yShift = ys;
                        simManualYShift = ys > 0;
                        if (simMode === 'off') {
                          const delta = (ys - prev) * 0.08;
                          hudStore.vehicle.rpm = Math.round(Math.max(0, Math.min(0.96, hudStore.vehicle.rpm + delta)) * 1000) / 1000;
                        }
                      }}
                      class="rounded-md py-1 font-semibold transition-colors {(hudStore.vehicle.yShift ?? 0) === ys
                        ? ys === 0
                          ? 'bg-white/[0.16] text-ink'
                          : ys === 3
                            ? 'bg-bad/25 text-bad'
                            : 'bg-cyan/22 text-cyan'
                        : 'text-muted hover:text-ink'}"
                    >
                      {ys === 0 ? 'Auto Y0' : `Y-Shift ${ys}`}
                    </button>
                  {/each}
                </div>
              {:else if isPcxCvt}
                <div class="flex items-center justify-between rounded-lg bg-white/[0.04] px-2.5 py-1.5 text-[10px]">
                  <span class="font-semibold text-secondary">eSP+ V-Matic CVT (ISS · HSTC)</span>
                  <span class="font-mono text-[9px] font-bold text-cyan">AUTO CVT</span>
                </div>
              {:else if isCyclePreview}
                <div class="flex items-center justify-between rounded-lg bg-white/[0.04] px-2.5 py-1.5 text-[10px]">
                  <span class="font-semibold text-secondary">Human Pedal · Freewheel</span>
                  <span class="font-mono text-[9px] font-bold text-cyan">NO GEARS</span>
                </div>
              {:else if isBoatPreview}
                <div class="flex items-center justify-between rounded-lg bg-white/[0.04] px-2.5 py-1.5 text-[10px]">
                  <span class="font-semibold text-secondary">Hydrodynamic Direct Drive</span>
                  <span class="font-mono text-[9px] font-bold text-cyan">F / N / R</span>
                </div>
              {:else if isAirPreview}
                <div class="flex items-center justify-between rounded-lg bg-white/[0.04] px-2.5 py-1.5 text-[10px]">
                  <span class="font-semibold text-secondary">
                    {hudStore.vehicle.airKind === 'heli' ? 'Governed Rotor · Collective' : 'Continuous Turbine · Aero'}
                  </span>
                  <span class="font-mono text-[9px] font-bold text-cyan">NO GEARS</span>
                </div>
              {:else}
                <div class="grid grid-cols-4 rounded-lg bg-white/[0.05] p-[2px]">
                  {#each ['ECO', 'NORMAL', 'SPORT', 'RACE'] as const as dm}
                    <button
                      type="button"
                      onclick={() => {
                        hudStore.vehicle.driveMode = dm;
                        hudStore.vehicle.isElectric = false;
                        hudStore.fuel.isElectric = false;
                        hudStore.vehicle.isCvt = false;
                        hudStore.vehicle.yShift = 0;
                        if (hudStore.vehicle.type === 'ev') hudStore.vehicle.type = 'car';
                      }}
                      class="rounded-md py-1.5 font-semibold transition-colors {hudStore.vehicle.driveMode === dm
                        ? dm === 'ECO'
                          ? 'bg-ok/20 text-ok'
                          : dm === 'RACE'
                            ? 'bg-bad/22 text-bad'
                            : dm === 'SPORT'
                              ? 'bg-warn/20 text-warn'
                              : 'bg-cyan/20 text-cyan'
                        : 'text-muted hover:text-ink'}"
                    >
                      {dm}
                    </button>
                  {/each}
                </div>
              {/if}
            </div>
          {/if}
        </div>

        <!-- SPEEDO 3: Contextual Telemetry Sliders -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('speedo_telemetry', 'Telemetry & Gauges', `${activeSpeedKmh} km/h`)}
          {#if sections.speedo_telemetry}
            <div class="space-y-2 px-3 pb-3 pt-1">
              <SliderRow
                label={isAirPreview ? 'Airspeed' : 'Speed'}
                value={activeSpeedKmh}
                min={0}
                max={isCyclePreview ? 60 : isBoatPreview ? 120 : isAirPreview ? 360 : 340}
                displayValue={`${activeSpeedKmh} km/h`}
                onchange={(v) => {
                  stopSpeedoSim();
                  hudStore.vehicle.speedMs = v / 3.6;
                  if (isCyclePreview) {
                    hudStore.vehicle.rpm = v <= 0 ? 0 : hudStore.vehicle.rpm > 0.03 ? hudStore.vehicle.rpm : Math.min(0.88, v / 55);
                  } else if (isBoatPreview) {
                    if (v <= 0) hudStore.vehicle.gear = 'N';
                    else if (hudStore.vehicle.gear !== 'R') hudStore.vehicle.gear = 'F';
                  }
                }}
              />

              {#if isCyclePreview}
                <div class="grid grid-cols-2 gap-2">
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Pedal Effort"
                      value={Math.round(hudStore.vehicle.rpm * 100)}
                      min={0}
                      max={100}
                      displayValue={hudStore.vehicle.rpm <= 0.03 ? 'Coast' : `${Math.round(hudStore.vehicle.rpm * 100)}%`}
                      onchange={(v) => {
                        stopSpeedoSim();
                        hudStore.vehicle.rpm = v / 100;
                      }}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Altitude"
                      value={Math.round(hudStore.vehicle.altitude ?? 0)}
                      min={0}
                      max={500}
                      displayValue={`${Math.round(hudStore.vehicle.altitude ?? 0)} m`}
                      onchange={(v) => (hudStore.vehicle.altitude = v)}
                    />
                  </div>
                </div>
              {:else if isBoatPreview}
                <div class="grid grid-cols-2 gap-2">
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Fuel"
                      value={Math.round(hudStore.vehicle.fuel)}
                      min={0}
                      max={100}
                      displayValue={`${Math.round(hudStore.vehicle.fuel)}%`}
                      onchange={(v) => {
                        hudStore.vehicle.fuel = v;
                        hudStore.fuel.level = v;
                      }}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Heading"
                      value={Math.round(hudStore.vehicle.heading ?? 0)}
                      min={0}
                      max={359}
                      displayValue={`${String(Math.round(hudStore.vehicle.heading ?? 0)).padStart(3, '0')}°`}
                      onchange={(v) => (hudStore.vehicle.heading = v)}
                    />
                  </div>
                </div>
              {:else if isAirPreview}
                <div class="grid grid-cols-2 gap-2">
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Altitude"
                      value={Math.round(hudStore.vehicle.altitude ?? 0)}
                      min={0}
                      max={1200}
                      displayValue={`${Math.round(hudStore.vehicle.altitude ?? 0)} m`}
                      onchange={(v) => {
                        stopSpeedoSim();
                        hudStore.vehicle.altitude = v;
                      }}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Heading"
                      value={Math.round(hudStore.vehicle.heading ?? 0)}
                      min={0}
                      max={359}
                      displayValue={`${String(Math.round(hudStore.vehicle.heading ?? 0)).padStart(3, '0')}°`}
                      onchange={(v) => (hudStore.vehicle.heading = v)}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Pitch"
                      value={Math.round(hudStore.vehicle.pitch ?? 0)}
                      min={-45}
                      max={45}
                      displayValue={`${(hudStore.vehicle.pitch ?? 0) >= 0 ? '+' : ''}${Math.round(hudStore.vehicle.pitch ?? 0)}°`}
                      onchange={(v) => {
                        stopSpeedoSim();
                        hudStore.vehicle.pitch = v;
                      }}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Roll"
                      value={Math.round(hudStore.vehicle.roll ?? 0)}
                      min={-60}
                      max={60}
                      displayValue={`${(hudStore.vehicle.roll ?? 0) >= 0 ? '+' : ''}${Math.round(hudStore.vehicle.roll ?? 0)}°`}
                      onchange={(v) => {
                        stopSpeedoSim();
                        hudStore.vehicle.roll = v;
                      }}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="V/S"
                      value={Math.round((hudStore.vehicle.verticalSpeed ?? 0) * 10)}
                      min={-150}
                      max={150}
                      displayValue={`${(hudStore.vehicle.verticalSpeed ?? 0) >= 0 ? '+' : ''}${(hudStore.vehicle.verticalSpeed ?? 0).toFixed(1)}`}
                      onchange={(v) => {
                        stopSpeedoSim();
                        hudStore.vehicle.verticalSpeed = v / 10;
                      }}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Fuel"
                      value={Math.round(hudStore.vehicle.fuel)}
                      min={0}
                      max={100}
                      displayValue={`${Math.round(hudStore.vehicle.fuel)}%`}
                      onchange={(v) => {
                        hudStore.vehicle.fuel = v;
                        hudStore.fuel.level = v;
                      }}
                    />
                  </div>
                </div>
              {:else}
                <div class="grid grid-cols-2 gap-2">
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="RPM"
                      value={Math.round(hudStore.vehicle.rpm * 100)}
                      min={0}
                      max={100}
                      displayValue={`${(hudStore.vehicle.rpm * 10).toFixed(1)}k`}
                      onchange={(v) => {
                        stopSpeedoSim();
                        hudStore.vehicle.rpm = v / 100;
                      }}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Fuel"
                      value={Math.round(hudStore.vehicle.fuel)}
                      min={0}
                      max={100}
                      displayValue={`${Math.round(hudStore.vehicle.fuel)}%`}
                      onchange={(v) => {
                        hudStore.vehicle.fuel = v;
                        hudStore.fuel.level = v;
                      }}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Coolant"
                      value={Math.round(hudStore.vehicle.coolantTemp)}
                      min={40}
                      max={130}
                      displayValue={`${Math.round(hudStore.vehicle.coolantTemp)}°C`}
                      onchange={(v) => (hudStore.vehicle.coolantTemp = v)}
                    />
                  </div>
                  <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                    <SliderRow
                      label="Oil Temp"
                      value={Math.round(hudStore.vehicle.oilTemp)}
                      min={40}
                      max={160}
                      displayValue={`${Math.round(hudStore.vehicle.oilTemp)}°C`}
                      onchange={(v) => (hudStore.vehicle.oilTemp = v)}
                    />
                  </div>
                </div>
              {/if}
            </div>
          {/if}
        </div>

        <!-- SPEEDO 4: Clean Capsule Toggles (Fixes broken grid-cols-3 label/switch mismatch!) -->
        {#if !isCyclePreview}
          <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
            {@render accordionHeader('speedo_toggles', 'Status & Warnings', hudStore.vehicle.engineOn ? 'ENG ON' : 'ENG OFF')}
            {#if sections.speedo_toggles}
              <div class="grid {wide ? 'grid-cols-3' : 'grid-cols-2'} gap-1.5 px-3 pb-3 pt-1">
                {#if isBoatPreview}
                  {@render chipToggle('Engine', hudStore.vehicle.engineOn, 'ok', () => (hudStore.vehicle.engineOn = !hudStore.vehicle.engineOn))}
                  {@render chipToggle('Anchor', hudStore.vehicle.anchored === true, 'cyan', () => (hudStore.vehicle.anchored = !hudStore.vehicle.anchored))}
                  {@render chipToggle('NOS', hudStore.vehicle.hasNitro === true, 'cyan', () => {
                    const next = !hudStore.vehicle.hasNitro;
                    hudStore.vehicle.hasNitro = next;
                    if (next && (hudStore.vehicle.nitro ?? 0) <= 0) hudStore.vehicle.nitro = 78;
                    if (!next) hudStore.vehicle.nitroActive = false;
                  })}
                  {#if hudStore.vehicle.hasNitro}
                    {@render chipToggle('Boost', hudStore.vehicle.nitroActive === true, 'cyan', () => (hudStore.vehicle.nitroActive = !hudStore.vehicle.nitroActive))}
                    {@render chipToggle('NOS %', settingsStore.draft.speedo.showNitroLabel === true, 'cyan', () => (settingsStore.draft.speedo.showNitroLabel = !settingsStore.draft.speedo.showNitroLabel))}
                  {/if}
                  {@render chipToggle('Car Menu', hudStore.vehicleControlsOpen, 'ok', () => {
                    if (hudStore.mode !== 'normal') setMode('normal');
                    hudStore.vehicleControlsOpen = !hudStore.vehicleControlsOpen;
                    if (hudStore.vehicleControlsOpen) hudStore.syncDevVehicleControlsFromVehicle();
                  })}
                  {@render chipToggle('Engine!', hudStore.vehicle.engineHealth < 650, 'bad', () => (hudStore.vehicle.engineHealth = hudStore.vehicle.engineHealth < 650 ? 960 : 250))}
                {:else if isAirPreview}
                  {@render chipToggle('Engine', hudStore.vehicle.engineOn, 'ok', () => (hudStore.vehicle.engineOn = !hudStore.vehicle.engineOn))}
                  {@render chipToggle(hudStore.vehicle.airKind === 'heli' ? 'Rotor' : 'Gear', hudStore.vehicle.landingGear !== false, 'ok', () => (hudStore.vehicle.landingGear = hudStore.vehicle.landingGear === false))}
                  {@render chipToggle('NOS', hudStore.vehicle.hasNitro === true, 'cyan', () => {
                    const next = !hudStore.vehicle.hasNitro;
                    hudStore.vehicle.hasNitro = next;
                    if (next && (hudStore.vehicle.nitro ?? 0) <= 0) hudStore.vehicle.nitro = 78;
                    if (!next) hudStore.vehicle.nitroActive = false;
                  })}
                  {#if hudStore.vehicle.hasNitro}
                    {@render chipToggle('Boost', hudStore.vehicle.nitroActive === true, 'cyan', () => (hudStore.vehicle.nitroActive = !hudStore.vehicle.nitroActive))}
                    {@render chipToggle('NOS %', settingsStore.draft.speedo.showNitroLabel === true, 'cyan', () => (settingsStore.draft.speedo.showNitroLabel = !settingsStore.draft.speedo.showNitroLabel))}
                  {/if}
                  {@render chipToggle('Car Menu', hudStore.vehicleControlsOpen, 'ok', () => {
                    if (hudStore.mode !== 'normal') setMode('normal');
                    hudStore.vehicleControlsOpen = !hudStore.vehicleControlsOpen;
                    if (hudStore.vehicleControlsOpen) hudStore.syncDevVehicleControlsFromVehicle();
                  })}
                  <button
                    type="button"
                    onclick={() => {
                      stopSpeedoSim();
                      hudStore.vehicle.airKind = 'plane';
                      hudStore.vehicle.altitude = 180;
                      hudStore.vehicle.speedMs = 9.5;
                      hudStore.vehicle.pitch = 16;
                      hudStore.vehicle.verticalSpeed = -6.5;
                    }}
                    class="rounded-[9px] border border-bad/40 bg-bad/15 px-2.5 py-1.5 text-[10.5px] font-semibold text-bad transition-colors hover:bg-bad/25"
                  >
                    Trigger Stall
                  </button>
                  {@render chipToggle('Engine!', hudStore.vehicle.engineHealth < 650, 'bad', () => (hudStore.vehicle.engineHealth = hudStore.vehicle.engineHealth < 650 ? 960 : 250))}
                {:else}
                  {#if hudStore.vehicle.type !== 'bike'}
                    {@render chipToggle('Door', hudStore.vehicle.doorOpen, 'warn', () => (hudStore.vehicle.doorOpen = !hudStore.vehicle.doorOpen))}
                    {@render chipToggle('Belt', hudStore.vehicle.seatbelt, 'cyan', () => {
                      const next = !hudStore.vehicle.seatbelt;
                      hudStore.vehicle.seatbelt = next;
                      if (!next) {
                        hudStore.vehicle.harness = false;
                        hudStore.vehicle.harnessDurability = 0;
                      }
                    })}
                    {@render chipToggle('Harness', hudStore.vehicle.harness === true, 'warn', () => {
                      const next = !hudStore.vehicle.harness;
                      hudStore.vehicle.harness = next;
                      hudStore.vehicle.harnessDurability = next ? 85 : 0;
                      if (next) hudStore.vehicle.seatbelt = true;
                    })}
                    {@render chipToggle('Handbrake', hudStore.vehicle.handbrake, 'bad', () => (hudStore.vehicle.handbrake = !hudStore.vehicle.handbrake))}
                  {/if}
                  {@render chipToggle('Cruise', hudStore.vehicle.cruise, 'ok', () => (hudStore.vehicle.cruise = !hudStore.vehicle.cruise))}
                  {@render chipToggle('ABS', hudStore.vehicle.absActive, 'warn', () => (hudStore.vehicle.absActive = !hudStore.vehicle.absActive))}
                  {@render chipToggle('NOS', hudStore.vehicle.hasNitro === true, 'cyan', () => {
                    const next = !hudStore.vehicle.hasNitro;
                    hudStore.vehicle.hasNitro = next;
                    if (next && (hudStore.vehicle.nitro ?? 0) <= 0) hudStore.vehicle.nitro = 78;
                    if (!next) hudStore.vehicle.nitroActive = false;
                  })}
                  {#if hudStore.vehicle.hasNitro}
                    {@render chipToggle('Boost', hudStore.vehicle.nitroActive === true, 'cyan', () => (hudStore.vehicle.nitroActive = !hudStore.vehicle.nitroActive))}
                    {@render chipToggle('NOS %', settingsStore.draft.speedo.showNitroLabel === true, 'cyan', () => (settingsStore.draft.speedo.showNitroLabel = !settingsStore.draft.speedo.showNitroLabel))}
                  {/if}
                  {@render chipToggle('Car Menu', hudStore.vehicleControlsOpen, 'ok', () => {
                    if (hudStore.mode !== 'normal') setMode('normal');
                    hudStore.vehicleControlsOpen = !hudStore.vehicleControlsOpen;
                    if (hudStore.vehicleControlsOpen) hudStore.syncDevVehicleControlsFromVehicle();
                  })}
                  {@render chipToggle('Engine!', hudStore.vehicle.engineHealth < 650, 'bad', () => {
                    const damaged = hudStore.vehicle.engineHealth >= 650;
                    hudStore.vehicle.engineHealth = damaged ? 250 : 960;
                    hudStore.vehicle.oilPressure = damaged ? 1.1 : 4.2;
                  })}
                {/if}
              </div>

              {#if hudStore.vehicle.hasNitro || hudStore.vehicle.harness}
                <div class="grid {hudStore.vehicle.hasNitro && hudStore.vehicle.harness ? 'grid-cols-2' : 'grid-cols-1'} gap-2 px-3 pb-3">
                  {#if hudStore.vehicle.hasNitro}
                    <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                      <SliderRow
                        label="NOS Level"
                        value={Math.round(hudStore.vehicle.nitro ?? 0)}
                        min={0}
                        max={100}
                        displayValue={`${Math.round(hudStore.vehicle.nitro ?? 0)}%`}
                        onchange={(v) => {
                          hudStore.vehicle.nitro = v;
                          if (v <= 0) hudStore.vehicle.nitroActive = false;
                        }}
                      />
                    </div>
                  {/if}
                  {#if hudStore.vehicle.harness}
                    <div class="rounded-lg bg-white/[0.03] px-2.5 py-1.5">
                      <SliderRow
                        label="Harness"
                        value={Math.round(hudStore.vehicle.harnessDurability ?? 100)}
                        min={0}
                        max={100}
                        displayValue={`${Math.round(hudStore.vehicle.harnessDurability ?? 100)}%`}
                        onchange={(v) => (hudStore.vehicle.harnessDurability = v)}
                      />
                    </div>
                  {/if}
                </div>
              {/if}
            {/if}
          </div>
        {/if}

        <!-- SPEEDO 5: Expandable Lights, Signals, Clock & Weather (collapsed by default to stay super clean) -->
        <div class="overflow-hidden rounded-xl border border-white/[0.07] bg-white/[0.025]">
          {@render accordionHeader('speedo_env', 'Lights, Clock & Weather', `${lightLabel} · ${signalLabel} · ${weatherLabel}`)}
          {#if sections.speedo_env}
            <div class="space-y-2 px-3 pb-3 pt-1 text-[10px]">
              <div class="grid grid-cols-3 gap-1.5">
                <div class="grid grid-cols-3 rounded-lg bg-white/[0.05] p-[2px]">
                  {#each [0, 1, 2] as l}
                    <button
                      type="button"
                      onclick={() => (hudStore.vehicle.lights = l as 0 | 1 | 2)}
                      class="rounded-md py-1 font-semibold transition-colors {hudStore.vehicle.lights === l ? 'bg-cyan/20 text-cyan' : 'text-muted hover:text-ink'}"
                    >
                      {l === 0 ? 'Off' : l === 1 ? 'Low' : 'Hi'}
                    </button>
                  {/each}
                </div>
                <div class="grid grid-cols-4 rounded-lg bg-white/[0.05] p-[2px]">
                  {#each [['Off', false], ['L', 'left'], ['R', 'right'], ['H', 'hazard']] as const as [lbl, val]}
                    <button
                      type="button"
                      onclick={() => (hudStore.vehicle.indicators = val)}
                      class="rounded-md py-1 font-semibold transition-colors {hudStore.vehicle.indicators === val ? 'bg-ok/20 text-ok' : 'text-muted hover:text-ink'}"
                    >
                      {lbl}
                    </button>
                  {/each}
                </div>
                <div class="grid grid-cols-2 rounded-lg bg-white/[0.05] p-[2px]">
                  {#each [['Game', 'game'], ['Real', 'real']] as const as [lbl, val]}
                    <button
                      type="button"
                      onclick={() => (settingsStore.draft.clockMode = val)}
                      class="rounded-md py-1 font-semibold transition-colors {(settingsStore.draft.clockMode ?? 'game') === val ? 'bg-cyan/20 text-cyan' : 'text-muted hover:text-ink'}"
                    >
                      {lbl}
                    </button>
                  {/each}
                </div>
              </div>

              <div class="grid grid-cols-7 rounded-lg bg-white/[0.05] p-[2px]">
                {#each [
                  ['Sun', 'clear', false],
                  ['Night', 'clear', true],
                  ['Cloud', 'partly_cloudy', false],
                  ['Fog', 'fog', false],
                  ['Rain', 'pouring', false],
                  ['Storm', 'thunder', false],
                  ['Snow', 'snow', false],
                ] as const as [lbl, w, night]}
                  <button
                    type="button"
                    onclick={() => {
                      hudStore.vehicle.weather = w;
                      hudStore.vehicle.isNight = night;
                    }}
                    class="rounded-md py-1 font-semibold transition-colors {hudStore.vehicle.weather === w && Boolean(hudStore.vehicle.isNight) === night
                      ? 'bg-cyan/20 text-cyan'
                      : 'text-muted hover:text-ink'}"
                  >
                    {lbl}
                  </button>
                {/each}
              </div>
            </div>
          {/if}
        </div>
      {/if}
    </div>

    <!-- Sticky Pinned Action Footer -->
    <div class="flex shrink-0 items-center justify-between gap-2 border-t border-white/[0.06] bg-white/[0.03] px-3.5 py-2.5">
      {#if tab === 'stage'}
        <div class="flex-1">
          <ToggleRow
            label="Vitals on Map"
            checked={settingsStore.draft.minimap.vitalsOnMap}
            onchange={(v) => (settingsStore.draft.minimap.vitalsOnMap = v)}
          />
        </div>
      {:else if tab === 'vitals'}
        <div class="flex items-center gap-1">
          <button
            type="button"
            onclick={() => applyPreset('full')}
            class="rounded-md bg-ok/15 px-2 py-1 text-[10px] font-semibold text-ok transition hover:bg-ok/25"
          >
            Full
          </button>
          <button
            type="button"
            onclick={() => applyPreset('low')}
            class="rounded-md bg-warn/15 px-2 py-1 text-[10px] font-semibold text-warn transition hover:bg-warn/25"
          >
            Low
          </button>
          <button
            type="button"
            onclick={() => applyPreset('critical')}
            class="rounded-md bg-bad/15 px-2 py-1 text-[10px] font-semibold text-bad transition hover:bg-bad/25"
          >
            Crit
          </button>
          <button
            type="button"
            onclick={() => applyPreset('diver')}
            class="rounded-md bg-cyan/15 px-2 py-1 text-[10px] font-semibold text-cyan transition hover:bg-cyan/25"
          >
            Dive
          </button>
        </div>

        <button
          type="button"
          onclick={() => (hudStore.vitals.underwater = !hudStore.vitals.underwater)}
          class="inline-flex items-center gap-1.5 rounded-lg px-2.5 py-1 text-[10.5px] font-medium transition-all {hudStore.vitals.underwater
            ? 'bg-cyan/20 text-cyan'
            : 'bg-white/[0.06] text-secondary hover:bg-white/[0.11] hover:text-ink'}"
        >
          <PulseIcon name="oxygen" size={12} />
          <span>{hudStore.vitals.underwater ? 'Dive ON' : 'Underwater'}</span>
        </button>
      {:else if tab === 'player'}
        <div class="flex flex-1 items-center justify-between gap-1.5">
          <button
            type="button"
            onclick={cycleDevWeapon}
            class="rounded-lg bg-white/[0.07] px-2.5 py-1 text-[10px] font-semibold text-ink transition hover:bg-white/[0.14]"
          >
            {hudStore.weapon.equipped ? hudStore.weapon.name : 'Unarmed'}
          </button>
          <div class="flex items-center gap-1">
            <button
              type="button"
              onclick={fireDevShot}
              class="rounded-lg bg-warn/18 px-2 py-1 text-[10px] font-semibold text-warn transition hover:bg-warn/28"
            >
              Fire -1
            </button>
            <button
              type="button"
              onclick={() => {
                if (hudStore.weapon.equipped && !hudStore.weapon.isMelee) {
                  hudStore.weapon.clipAmmo = hudStore.weapon.maxClip || 30;
                  hudStore.weapon.reserveAmmo = 120;
                }
              }}
              class="rounded-lg bg-cyan/18 px-2 py-1 text-[10px] font-semibold text-cyan transition hover:bg-cyan/28"
            >
              Reload
            </button>
          </div>
        </div>
      {:else if tab === 'speedo'}
        <div class="flex flex-1 items-center justify-between gap-1.5">
          <div class="flex items-center gap-1">
            <button
              type="button"
              onclick={() => startSpeedoSim('auto')}
              class="rounded-lg px-2 py-1 text-[10px] font-semibold transition {simMode === 'auto'
                ? 'bg-cyan/25 text-cyan'
                : 'bg-white/[0.07] text-secondary hover:bg-white/[0.14] hover:text-ink'}"
              title={isCyclePreview
                ? 'Loop sepeda: Kayuh halus lalu freewheel & rem'
                : isBoatPreview
                  ? 'Loop kapal: Throttle planing lalu cut throttle (hambatan air)'
                  : isAirPreview
                    ? 'Loop aviasi: Takeoff/terbang kontinu lalu approach & mendarat'
                    : isMaticCvt
                      ? 'Loop otomatis CVT: Gas roller halus lalu rem engine brake'
                      : 'Loop otomatis: Gas naik gigi 1-6 lalu rem turun gigi 6-1'}
            >
              {simMode === 'auto' ? `Auto (${simPhase === 'brake' ? '▼' : '▲'})` : 'Auto Loop'}
            </button>
            <button
              type="button"
              onclick={() => startSpeedoSim('accel')}
              class="rounded-lg px-2 py-1 text-[10px] font-semibold transition {simMode === 'accel'
                ? 'bg-ok/25 text-ok'
                : 'bg-white/[0.07] text-secondary hover:bg-white/[0.14] hover:text-ink'}"
              title={isCyclePreview
                ? 'Kayuh sepeda kontinu (bebas gigi, hambatan angin)'
                : isBoatPreview
                  ? 'Throttle kapal kontinu (hydrodynamic planing, tanpa gigi mobil)'
                  : isAirPreview
                    ? 'Throttle pesawat/heli kontinu (turbin/rotor, tanpa gigi mobil)'
                    : isMaticCvt
                      ? 'Gas CVT otomatis (roller/pulley kontinu + VVA, tanpa pindah gigi)'
                      : 'Gas otomatis & naik gigi 1 -> 6'}
            >
              {isCyclePreview ? 'Kayuh ▲' : isBoatPreview || isAirPreview ? 'Thrust ▲' : 'Gas ▲'}
            </button>
            <button
              type="button"
              onclick={() => startSpeedoSim('brake')}
              class="rounded-lg px-2 py-1 text-[10px] font-semibold transition {simMode === 'brake'
                ? 'bg-warn/25 text-warn'
                : 'bg-white/[0.07] text-secondary hover:bg-white/[0.14] hover:text-ink'}"
              title={isCyclePreview
                ? 'Freewheel (0 RPM) & pengereman sepeda halus'
                : isBoatPreview
                  ? 'Tutup throttle kapal (melambat alami oleh drag air)'
                  : isAirPreview
                    ? 'Tutup throttle & approach mendarat (flare/glide alami)'
                    : isMaticCvt
                      ? 'Rem CVT otomatis + Y-Shift engine brake & freewheel kopling sentrifugal'
                      : 'Rem otomatis & turun gigi rev-match 6 -> 1 -> N'}
            >
              {isBoatPreview ? 'Cut ▼' : isAirPreview ? 'Land ▼' : 'Rem ▼'}
            </button>
          </div>
          <div class="flex items-center gap-1">
            <button
              type="button"
              onclick={() => {
                const samples = [48.5, 62.5, 76.2];
                const cur = hudStore.tripPops.find((p) => p.kind === 'top')?.value ?? 0;
                const idx = samples.findIndex((v) => Math.abs(v - cur) < 1);
                const next = samples[(idx + 1) % samples.length];
                hudStore.pushTripPop('top', next);
              }}
              class="rounded-lg bg-cyan/15 px-2 py-1 text-[10px] font-semibold text-cyan transition hover:bg-cyan/25"
              title="Test Full-LED Round Speed Pod Pop-up"
            >
              Pop
            </button>
            <button
              type="button"
              onclick={() => hudStore.triggerCrash(0.85)}
              class="rounded-lg bg-bad/15 px-2 py-1 text-[10px] font-semibold text-bad transition hover:bg-bad/25"
              title="Test Crash Pulse"
            >
              Hit
            </button>
            <button
              type="button"
              onclick={resetSpeedoIdle}
              class="rounded-lg bg-white/[0.07] px-2 py-1 text-[10px] font-semibold text-secondary transition hover:bg-white/[0.14] hover:text-ink"
              title="Berhenti & kembali ke Idle (N)"
            >
              Idle
            </button>
          </div>
        </div>
      {:else}
        <div class="flex items-center gap-1.5">
          <button
            type="button"
            onclick={() => {
              const next = !hudStore.fuel.inVehicle;
              hudStore.fuel.inVehicle = next;
              hudStore.fuel.show = next;
            }}
            class="rounded-lg px-2.5 py-1 text-[10.5px] font-medium transition-all {hudStore.fuel.inVehicle
              ? 'bg-cyan/20 text-cyan'
              : 'bg-white/[0.06] text-secondary hover:bg-white/[0.11]'}"
          >
            Car {hudStore.fuel.inVehicle ? 'ON' : 'OFF'}
          </button>
          <button
            type="button"
            onclick={() => (hudStore.fuel.isElectric = !hudStore.fuel.isElectric)}
            class="rounded-lg px-2.5 py-1 text-[10.5px] font-medium transition-all {hudStore.fuel.isElectric
              ? 'bg-ok/20 text-ok'
              : 'bg-white/[0.06] text-secondary hover:bg-white/[0.11]'}"
          >
            EV
          </button>
        </div>

        <div class="flex items-center gap-1">
          {#each [10, 25, 64, 100] as presetFuel}
            <button
              type="button"
              onclick={() => {
                hudStore.fuel.inVehicle = true;
                hudStore.fuel.show = true;
                hudStore.fuel.level = presetFuel;
              }}
              class="rounded-md bg-white/[0.06] px-1.5 py-1 font-sans text-[9.5px] font-medium tabular-nums text-secondary transition hover:bg-white/[0.12] hover:text-ink"
            >
              {presetFuel}%
            </button>
          {/each}
        </div>
      {/if}
    </div>
  </div>
{/if}
