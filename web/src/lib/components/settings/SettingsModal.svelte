<script lang="ts" module>
  let savedPos: { x: number; y: number } | null = null;
  let savedSidebarExpanded = true;
  let savedWide = false;
  let savedTab: 'layout' | 'indicators' | 'playerinfo' | 'speedo' | 'vehcontrol' | 'minimap' | 'visual' | 'colors' = 'layout';
</script>

<script lang="ts">
  import { onMount } from 'svelte';
  import { playAudioSample, playSeatbeltToggle, stopAudioSamples, type PulseAudioSample } from '$lib/audio';
  import { fetchNui, isFiveM } from '$lib/nui';
  import PulseIcon, { type PulseIconName } from '../icons/PulseIcon.svelte';
  import StyleIcon from '../icons/StyleIcon.svelte';
  import {
    ALL_INDICATORS,
    COLOR_PALETTES,
    COLOR_SWATCHES,
    DEFAULT_SETTINGS,
    HUD_STYLES,
    MINIMAP_SHAPES,
    PLAYER_INFO_ALIGNS,
    PLAYER_INFO_STYLES,
    SPEEDO_FINISHES,
    SPEEDO_FONT_CSS,
    SPEEDO_MODELS_BY_TYPE,
    SPEEDO_NEEDLES,
    SPEEDO_NUM_FONTS,
    SPEEDO_TFT_THEMES,
    SPEEDO_TICKS,
    SPEEDO_VEHICLE_TYPES,
    SUPPORTED_LOCALES,
    WEAPON_STYLES,
    clamp,
    getLocaleMeta,
  } from '$lib/defaults';
  import { hudStore } from '$lib/stores/hud.svelte';
  import { settingsStore } from '$lib/stores/settings.svelte';
  import StatusShape from '../indicators/StatusShape.svelte';
  import SpeedoModelThumb from '../speedo/SpeedoModelThumb.svelte';
  import VehicleControlsMenu from '../VehicleControlsMenu.svelte';
  import { derivePlayerInfoPalette, hexRgba } from '../playerinfo/palette';
  import ToggleRow from './ToggleRow.svelte';
  import SliderRow from './SliderRow.svelte';
  import ColorPicker from './ColorPicker.svelte';
  import type {
    IndicatorId,
    MinimapVisibility,
    PaletteCategory,
    ShowMode,
    SpeedoColorsConfig,
    SpeedoVehicleType,
    StatusLayout,
    SupportedLocale,
    VehicleControlsState,
    VehicleMenuConfig,
  } from '$lib/types';

  interface Props {
    onSave: () => void;
    onCancel: () => void;
    onOpenEditor: () => void;
    onReset: () => void;
  }

  let { onSave, onCancel, onOpenEditor, onReset }: Props = $props();

  type TabId = 'layout' | 'indicators' | 'playerinfo' | 'speedo' | 'vehcontrol' | 'minimap' | 'visual' | 'colors';

  let activeTab = $state<TabId>(savedTab);
  let selectedIndicator = $state<IndicatorId>('hunger');
  let speedoVehTab = $state<SpeedoVehicleType>('car');
  let vehPreviewPreset = $state<'car' | 'boat' | 'air' | 'passenger'>('car');
  let vehPreviewHostW = $state(0);
  let vehPreviewDockW = $state(0);
  let vehPreviewDockH = $state(0);
  const vehPreviewScale = $derived(
    vehPreviewHostW > 0 && vehPreviewDockW > 0
      ? Math.min(0.88, Math.max(0.35, (vehPreviewHostW - 26) / vehPreviewDockW))
      : 0.62
  );
  let vehPreviewState = $state<VehicleControlsState>({
    category: 'land',
    isBike: false,
    isPassenger: false,
    engineStatus: true,
    headlights: true,
    highBeams: false,
    interiorLight: false,
    indicatingLeft: false,
    indicatingRight: false,
    hazards: false,
    seatbelt: true,
    cruiseControl: false,
    doors: [false, false, false, false, false, false],
    availableDoors: [true, true, true, true, true, true],
    windows: [false, false, false, false],
    availableWindows: [true, true, true, true],
    seats: ['in_seat', 'occupied', 'free', 'free'],
    seatsCount: 4,
    isConvertible: true,
    convertibleRoofRaised: true,
    anchored: false,
    anchorTooFast: false,
    landingGearDown: true,
  });

  function selectVehPreviewPreset(preset: 'car' | 'boat' | 'air' | 'passenger') {
    vehPreviewPreset = preset;
    if (preset === 'car') {
      vehPreviewState = {
        ...vehPreviewState,
        category: 'land',
        isBike: false,
        isPassenger: false,
        availableDoors: [true, true, true, true, true, true],
        availableWindows: [true, true, true, true],
        seats: ['in_seat', 'occupied', 'free', 'free'],
        seatsCount: 4,
        isConvertible: true,
      };
    } else if (preset === 'boat') {
      vehPreviewState = {
        ...vehPreviewState,
        category: 'sea',
        isBike: false,
        isPassenger: false,
        availableDoors: [false, false, false, false, false, false],
        availableWindows: [],
        seats: ['in_seat', 'free', 'free', 'free'],
        seatsCount: 4,
        isConvertible: false,
        anchorTooFast: false,
      };
    } else if (preset === 'air') {
      vehPreviewState = {
        ...vehPreviewState,
        category: 'air',
        isBike: false,
        isPassenger: false,
        availableDoors: [true, true, false, false, false, false],
        availableWindows: [],
        seats: ['in_seat', 'occupied', 'free', 'free'],
        seatsCount: 4,
        isConvertible: false,
      };
    } else {
      vehPreviewState = {
        ...vehPreviewState,
        category: 'land',
        isBike: false,
        isPassenger: true,
        availableDoors: [false, true, false, false, false, false],
        availableWindows: [false, true, false, false],
        seats: ['occupied', 'in_seat', 'free', 'free'],
        seatsCount: 4,
        isConvertible: false,
      };
    }
  }

  function handleVehPreviewAction(action: string, value?: string | number) {
    const vc = vehPreviewState;
    switch (action) {
      case 'TOGGLE_ENGINE':
        vc.engineStatus = !vc.engineStatus;
        break;
      case 'INDICATE':
        if (value === 'left') {
          vc.indicatingLeft = !vc.indicatingLeft;
          vc.indicatingRight = false;
          vc.hazards = false;
        } else if (value === 'right') {
          vc.indicatingRight = !vc.indicatingRight;
          vc.indicatingLeft = false;
          vc.hazards = false;
        } else {
          vc.hazards = !vc.hazards;
          vc.indicatingLeft = false;
          vc.indicatingRight = false;
        }
        break;
      case 'TOGGLE_SEATBELT':
        vc.seatbelt = !vc.seatbelt;
        if (cfg.audio.enabled && cfg.audio.seatbelt) {
          playSeatbeltToggle(vc.seatbelt, cfg.audio.volume);
        }
        break;
      case 'TOGGLE_CRUISE_CONTROL':
        vc.cruiseControl = !vc.cruiseControl;
        break;
      case 'TOGGLE_HEADLIGHTS':
        vc.headlights = !vc.headlights;
        break;
      case 'TOGGLE_INTERIOR_LIGHT':
        vc.interiorLight = !vc.interiorLight;
        break;
      case 'TOGGLE_CONVERTIBLE_ROOF':
        vc.convertibleRoofRaised = !vc.convertibleRoofRaised;
        break;
      case 'TOGGLE_ANCHOR':
        vc.anchored = !vc.anchored;
        break;
      case 'TOGGLE_GEAR':
        vc.landingGearDown = !vc.landingGearDown;
        break;
      case 'TOGGLE_VEHICLE_DOOR': {
        const i = Number(value);
        if (Number.isInteger(i) && i >= 0 && i < vc.doors.length) vc.doors[i] = !vc.doors[i];
        break;
      }
      case 'TOGGLE_VEHICLE_WINDOW': {
        const i = Number(value);
        if (Number.isInteger(i) && i >= 0 && i < vc.windows.length) vc.windows[i] = !vc.windows[i];
        break;
      }
      case 'SET_VEHICLE_SEAT': {
        const idx = Number(value) + 1;
        if (Number.isInteger(idx) && idx >= 0 && idx < vc.seatsCount && vc.seats[idx] === 'free') {
          vc.seats = vc.seats.map((s, i) => (i === idx ? 'in_seat' : s === 'in_seat' ? 'free' : s));
        }
        break;
      }
    }
  }

  function resetVehicleMenuStyle() {
    settingsStore.draft.vehicleMenu = { ...DEFAULT_SETTINGS.vehicleMenu };
  }

  const vehMenuColorItems: { key: Exclude<keyof VehicleMenuConfig, 'scale' | 'bgOpacity'>; labelKey: string }[] = [
    { key: 'bgColor', labelKey: 'vehcontrol.bg_color' },
    { key: 'buttonColor', labelKey: 'vehcontrol.btn_color' },
    { key: 'iconColor', labelKey: 'vehcontrol.icon_color' },
    { key: 'inactiveColor', labelKey: 'vehcontrol.inactive_color' },
    { key: 'offColor', labelKey: 'vehcontrol.off_color' },
    { key: 'onColor', labelKey: 'vehcontrol.on_color' },
  ];
  const carControlLiveKey = $derived(
    hudStore.keybinds.find((kb) => kb.id === 'vehicleControls')?.key || ''
  );
  let paletteFilter = $state<'all' | PaletteCategory>('all');
  let palettePage = $state(0);
  const PALETTES_PER_PAGE = 10;
  let styleMenuOpen = $state(false);
  let langMenuOpen = $state(false);
  let visualLangMenuOpen = $state(false);
  let sidebarExpanded = $state(savedSidebarExpanded);
  let wide = $state(savedWide);
  let trafficHover = $state(false);

  let modalEl: HTMLDivElement | undefined = $state();
  let styleDropdownEl: HTMLDivElement | undefined = $state();
  let langDropdownEl: HTMLDivElement | undefined = $state();
  let visualLangDropdownEl: HTMLDivElement | undefined = $state();
  let posX = $state(savedPos?.x ?? 0);
  let posY = $state(savedPos?.y ?? 0);
  let dragging = $state(false);
  let dragStartX = 0;
  let dragStartY = 0;
  let origX = 0;
  let origY = 0;

  const cfg = $derived(settingsStore.active);
  const selCfg = $derived(cfg.indicators[selectedIndicator]);
  const speedoHasFuelActive = $derived(cfg.clusters.speedo.hidden !== true && cfg.speedo.showFuel);
  const compassFootEnabled = $derived.by(() => {
    const vis = cfg.compassBar?.visibility ?? 'foot';
    const am = cfg.compassBar?.alwaysMode ?? 'auto';
    return vis === 'foot' || (vis === 'always' && am !== 'vehicle');
  });
  const compassVehEnabled = $derived.by(() => {
    const vis = cfg.compassBar?.visibility ?? 'foot';
    const am = cfg.compassBar?.alwaysMode ?? 'auto';
    return vis === 'vehicle' || (vis === 'always' && am !== 'foot');
  });
  const hudModuleItems = $derived.by<
    { id: string; label: string; icon: PulseIconName; enabled: boolean; note?: string; disabled?: boolean }[]
  >(() => {
    const list: { id: string; label: string; icon: PulseIconName; enabled: boolean; note?: string; disabled?: boolean }[] = [
      {
        id: 'cluster:status',
        label: hudStore.t('editor.cluster_status'),
        icon: 'heart',
        enabled: cfg.clusters.status.hidden !== true,
      },
      {
        id: 'cluster:mic',
        label: hudStore.t('editor.cluster_mic'),
        icon: 'mic',
        enabled: cfg.indicators.mic.showMode !== 'hidden',
      },
      {
        id: 'cluster:stamina',
        label: hudStore.t('editor.cluster_stamina'),
        icon: 'runner',
        enabled: cfg.indicators.stamina.showMode !== 'hidden',
      },
      {
        id: 'cluster:speedo',
        label: hudStore.t('editor.cluster_speedo'),
        icon: 'gauge',
        enabled: cfg.clusters.speedo.hidden !== true,
      },
      {
        id: 'minimap',
        label: hudStore.t('editor.minimap_box'),
        icon: 'map',
        enabled: cfg.minimap.visibility !== 'hidden',
      },
      {
        id: 'cluster:telemetry',
        label: hudStore.t('editor.cluster_telemetry'),
        icon: 'spark',
        enabled: cfg.speedo.tripPops,
      },
      {
        id: 'cluster:compassFoot',
        label: hudStore.t('editor.cluster_compass_foot'),
        icon: 'compass',
        enabled: compassFootEnabled,
      },
      {
        id: 'cluster:compass',
        label: hudStore.t('editor.cluster_compass_veh'),
        icon: 'compass',
        enabled: compassVehEnabled,
      },
      {
        id: 'cluster:fuel',
        label: hudStore.t('editor.cluster_fuel'),
        icon: 'fuel',
        enabled: !speedoHasFuelActive && cfg.indicators.fuel.showMode !== 'hidden',
        note: speedoHasFuelActive ? hudStore.t('editor.auto_speedo_fuel') : undefined,
        disabled: speedoHasFuelActive,
      },
    ];
    if (hudStore.playerInfo.allowed.enabled) {
      list.splice(5, 0, {
        id: 'cluster:playerInfo',
        label: hudStore.t('editor.cluster_playerinfo'),
        icon: 'user',
        enabled: cfg.playerInfo.enabled,
      });
      if (hudStore.playerInfo.allowed.weapon) {
        list.splice(6, 0, {
          id: 'cluster:weapon',
          label: hudStore.t('editor.cluster_weapon'),
          icon: 'crosshair',
          enabled: cfg.playerInfo.showWeapon,
        });
      }
    }
    if (cfg.speedo.models.car === 'miata' && cfg.clusters.speedo.hidden !== true) {
      list.push({
        id: 'cluster:podTemp',
        label: hudStore.t('editor.cluster_pod_temp'),
        icon: 'gauge',
        enabled: cfg.clusters.podTemp.hidden !== true,
      });
    }
    return list;
  });
  const hasAnyDisabledModule = $derived(hudModuleItems.some((m) => !m.enabled && !m.disabled));

  function toggleHudModule(id: string, currentlyEnabled: boolean) {
    if (currentlyEnabled) {
      settingsStore.hideWidget(id);
    } else {
      settingsStore.restoreWidget(id);
    }
  }
  const piPalette = $derived(derivePlayerInfoPalette(cfg));
  const availableSpeedoModels = $derived(SPEEDO_MODELS_BY_TYPE[speedoVehTab] ?? []);
  const selectedSpeedoModel = $derived(
    availableSpeedoModels.includes(cfg.speedo.models[speedoVehTab])
      ? cfg.speedo.models[speedoVehTab]
      : (availableSpeedoModels[0] ?? 'lfa')
  );
  const speedoSupportsGlow = $derived(
    availableSpeedoModels.length > 0 &&
      selectedSpeedoModel !== 'vintage' &&
      selectedSpeedoModel !== 'miata' &&
      speedoVehTab !== 'cycle' &&
      speedoVehTab !== 'boat' &&
      speedoVehTab !== 'air'
  );
  const speedoHasNeedle = $derived(
    availableSpeedoModels.length > 0 &&
      speedoVehTab !== 'cycle' &&
      speedoVehTab !== 'boat' &&
      speedoVehTab !== 'air' &&
      selectedSpeedoModel !== 'moto_lcd' &&
      selectedSpeedoModel !== 'moto_tft' &&
      selectedSpeedoModel !== 'moto_round' &&
      selectedSpeedoModel !== 'moto_matic' &&
      selectedSpeedoModel !== 'moto_pcx' &&
      selectedSpeedoModel !== 'ev_orb' &&
      selectedSpeedoModel !== 'ev_drive' &&
      selectedSpeedoModel !== 'ev_dual' &&
      selectedSpeedoModel !== 'ev_pcx'
  );
  const speedoSupportsTftTheme = $derived(
    availableSpeedoModels.length > 0 &&
      (selectedSpeedoModel === 'moto_pcx' ||
        selectedSpeedoModel === 'ev_pcx' ||
        selectedSpeedoModel === 'moto_matic' ||
        selectedSpeedoModel === 'ev_dual' ||
        selectedSpeedoModel === 'ev_sport' ||
        selectedSpeedoModel === 'ev_orb' ||
        selectedSpeedoModel === 'ev_drive' ||
        selectedSpeedoModel === 'moto_tft' ||
        selectedSpeedoModel === 'cycle_computer')
  );
  const targetWidth = $derived(wide ? 880 : 740);

  const activePaletteId = $derived.by(() => {
    const curAccent = (cfg.accentColor || '#6be6ff').toLowerCase();
    for (const p of COLOR_PALETTES) {
      if (p.accent.toLowerCase() !== curAccent) continue;
      const allMatch = (Object.keys(p.indicators) as IndicatorId[]).every(
        (id) => cfg.indicators[id].color.toLowerCase() === p.indicators[id].toLowerCase()
      );
      if (allMatch) return p.id;
    }
    return null;
  });

  const paletteTabs: { id: 'all' | PaletteCategory; labelKey: string }[] = [
    { id: 'all', labelKey: 'colors.cat_all' },
    { id: 'rp', labelKey: 'colors.cat_rp' },
    { id: 'neon', labelKey: 'colors.cat_neon' },
    { id: 'pastel', labelKey: 'colors.cat_pastel' },
  ];

  const filteredPalettes = $derived(
    paletteFilter === 'all'
      ? COLOR_PALETTES
      : COLOR_PALETTES.filter((p) => p.category === paletteFilter)
  );

  const totalPalettePages = $derived(Math.max(1, Math.ceil(filteredPalettes.length / PALETTES_PER_PAGE)));
  const pagedPalettes = $derived(
    filteredPalettes.slice(palettePage * PALETTES_PER_PAGE, (palettePage + 1) * PALETTES_PER_PAGE)
  );

  function setPaletteFilter(next: 'all' | PaletteCategory) {
    paletteFilter = next;
    palettePage = 0;
  }

  const indicatorIcons: Record<IndicatorId, PulseIconName> = {
    health: 'heart',
    armor: 'shield',
    hunger: 'hunger',
    thirst: 'thirst',
    stress: 'stress',
    stamina: 'runner',
    mic: 'mic',
    fuel: 'fuel',
  };

  const tabs: { id: TabId; labelKey: string; icon: PulseIconName }[] = [
    { id: 'layout', labelKey: 'tabs.layout', icon: 'layout' },
    { id: 'indicators', labelKey: 'tabs.indicators', icon: 'sliders' },
    { id: 'playerinfo', labelKey: 'tabs.playerinfo', icon: 'user' },
    { id: 'speedo', labelKey: 'tabs.speedo', icon: 'gauge' },
    { id: 'vehcontrol', labelKey: 'tabs.vehcontrol', icon: 'car' },
    { id: 'minimap', labelKey: 'tabs.minimap', icon: 'map' },
    { id: 'visual', labelKey: 'tabs.visual', icon: 'eye' },
    { id: 'colors', labelKey: 'tabs.colors', icon: 'palette' },
  ];

  const speedoVehIcons: Record<SpeedoVehicleType, PulseIconName> = {
    car: 'car',
    ev: 'electric',
    bike: 'bike',
    cycle: 'cycle',
    boat: 'boat',
    air: 'plane',
  };

  const speedoPartColorItems: { key: keyof SpeedoColorsConfig; labelKey: string; icon: PulseIconName }[] = [
    { key: 'needle', labelKey: 'speedo.pc_needle', icon: 'gauge' },
    { key: 'face', labelKey: 'speedo.pc_face', icon: 'layout' },
    { key: 'numbers', labelKey: 'speedo.pc_numbers', icon: 'sliders' },
    { key: 'glow', labelKey: 'speedo.pc_glow', icon: 'electric' },
  ];

  // Sync the single live HUD speedometer preview whenever browsing the Speedometer tab (zero lag in modal!)
  $effect(() => {
    if (activeTab === 'speedo' && availableSpeedoModels.length > 0) {
      hudStore.speedoPreview = { type: speedoVehTab, model: selectedSpeedoModel };
    } else {
      hudStore.speedoPreview = null;
    }
  });

  const activeTabMeta = $derived(tabs.find((t) => t.id === activeTab) ?? tabs[0]);

  const showModes: { value: ShowMode; labelKey: string }[] = [
    { value: 'always', labelKey: 'show_modes.always' },
    { value: 'dynamic', labelKey: 'show_modes.dynamic' },
    { value: 'vehicle', labelKey: 'show_modes.vehicle' },
    { value: 'hidden', labelKey: 'show_modes.hidden' },
  ];

  const minimapModes: { value: MinimapVisibility; labelKey: string }[] = [
    { value: 'always', labelKey: 'minimap.always' },
    { value: 'vehicle', labelKey: 'minimap.vehicle' },
    { value: 'hidden', labelKey: 'minimap.hidden' },
  ];

  const layoutOptions: { value: StatusLayout; labelKey: string }[] = [
    { value: 'row', labelKey: 'fields.row' },
    { value: 'map', labelKey: 'fields.map_dock' },
  ];

  function shortIndicatorLabel(id: IndicatorId): string {
    if (id === 'stamina') return hudStore.t('editor.cluster_stamina');
    return hudStore.t(`indicators.${id}`);
  }

  function computeDefaultPos(): { x: number; y: number } {
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const w = Math.min(targetWidth, vw - 24);
    const h = Math.min(540, Math.round(vh * 0.82));
    const rightMargin = Math.max(24, Math.round(vw * 0.045));
    return {
      x: Math.round(clamp(vw - w - rightMargin, 12, Math.max(12, vw - w - 12))),
      y: Math.round(clamp((vh - h) / 2, 12, Math.max(12, vh - h - 12))),
    };
  }

  function clampCurrentPos(overrideWidth?: number) {
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const rectW = Math.min(overrideWidth ?? modalEl?.offsetWidth ?? targetWidth, vw - 24);
    const rectH = modalEl?.offsetHeight ?? Math.min(540, Math.round(vh * 0.82));
    posX = Math.round(clamp(posX, 12, Math.max(12, vw - rectW - 12)));
    posY = Math.round(clamp(posY, 12, Math.max(12, vh - rectH - 12)));
    savedPos = { x: posX, y: posY };
  }

  function resetPosition() {
    const def = computeDefaultPos();
    posX = def.x;
    posY = def.y;
    savedPos = { x: posX, y: posY };
  }

  function toggleSidebar() {
    sidebarExpanded = !sidebarExpanded;
    savedSidebarExpanded = sidebarExpanded;
  }

  function toggleWide() {
    wide = !wide;
    savedWide = wide;
    clampCurrentPos(wide ? 880 : 740);
  }

  function selectTab(id: TabId) {
    activeTab = id;
    savedTab = id;
    styleMenuOpen = false;
    langMenuOpen = false;
    visualLangMenuOpen = false;
  }

  function selectIndicator(id: IndicatorId) {
    selectedIndicator = id;
    styleMenuOpen = false;
  }

  function setIndicatorStyle(id: IndicatorId, style?: string) {
    if (!style || style === 'global') {
      delete settingsStore.draft.indicators[id].style;
    } else {
      settingsStore.draft.indicators[id].style = style as typeof settingsStore.draft.style;
    }
    styleMenuOpen = false;
  }

  const activeLocaleMeta = $derived(getLocaleMeta(hudStore.lang));

  async function switchUiLang(next: SupportedLocale) {
    langMenuOpen = false;
    visualLangMenuOpen = false;
    settingsStore.draft.locale = next;
    await hudStore.switchLanguage(next);
  }

  function startDrag(e: PointerEvent) {
    if (e.button !== 0) return;
    if ((e.target as HTMLElement).closest('button, input, label, select, a')) return;
    e.preventDefault();
    dragging = true;
    dragStartX = e.clientX;
    dragStartY = e.clientY;
    origX = posX;
    origY = posY;
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
  }

  function handleDragMove(e: PointerEvent) {
    if (!dragging) return;
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const rectW = modalEl?.offsetWidth ?? Math.min(targetWidth, vw - 24);
    const rectH = modalEl?.offsetHeight ?? Math.min(540, Math.round(vh * 0.82));
    posX = Math.round(clamp(origX + (e.clientX - dragStartX), 12, Math.max(12, vw - rectW - 12)));
    posY = Math.round(clamp(origY + (e.clientY - dragStartY), 12, Math.max(12, vh - rectH - 12)));
    savedPos = { x: posX, y: posY };
  }

  function endDrag() {
    dragging = false;
  }

  const DRIVE_MODE_OPTIONS = ['ECO', 'NORMAL', 'SPORT', 'RACE'] as const;
  const EV_DRIVE_MODE_OPTIONS = ['ECO', 'NORMAL', 'SPORT'] as const;
  const CVT_DRIVE_MODE_OPTIONS = ['TOWN', 'SPORT'] as const;
  const YSHIFT_OPTIONS = [0, 1, 2, 3] as const;

  const isMotorizedRoadVeh = $derived(
    hudStore.vehicle.inVehicle &&
      (hudStore.vehicle.type === 'car' ||
        hudStore.vehicle.type === 'ev' ||
        hudStore.vehicle.type === 'bike')
  );
  const isCvtVeh = $derived(
    isMotorizedRoadVeh && !hudStore.vehicle.isElectric && hudStore.vehicle.isCvt === true
  );
  const hasYShiftVeh = $derived(isCvtVeh && hudStore.vehicle.hasYShift === true);
  const isEvVeh = $derived(
    isMotorizedRoadVeh && (hudStore.vehicle.isElectric || hudStore.vehicle.type === 'ev')
  );
  const driveModeOptions = $derived<readonly string[]>(
    isEvVeh ? EV_DRIVE_MODE_OPTIONS : isCvtVeh ? CVT_DRIVE_MODE_OPTIONS : DRIVE_MODE_OPTIONS
  );
  const activeDriveMode = $derived.by(() => {
    const raw = (hudStore.vehicle.driveMode || (isCvtVeh ? 'TOWN' : 'NORMAL')).toUpperCase();
    if (isEvVeh) {
      if (raw === 'ECO' || raw === 'NORMAL' || raw === 'SPORT') return raw;
      return raw === 'RACE' ? 'SPORT' : 'NORMAL';
    }
    if (isCvtVeh) {
      return raw === 'SPORT' || raw === 'RACE' ? 'SPORT' : 'TOWN';
    }
    if (raw === 'ECO' || raw === 'NORMAL' || raw === 'SPORT' || raw === 'RACE') return raw;
    return 'NORMAL';
  });
  const activeDriveDescKey = $derived(
    isCvtVeh && activeDriveMode === 'SPORT'
      ? 'drivemode.sport_cvt_desc'
      : `drivemode.${activeDriveMode.toLowerCase()}_desc`
  );
  const activeYShift = $derived(clamp(Math.round(hudStore.vehicle.yShift ?? 0), 0, 3));

  const SPEEDO_FINISH_SWATCH: Record<string, string> = {
    default: 'linear-gradient(135deg, #2b323d, #11151c)',
    dark: '#0a0c10',
    glass: 'linear-gradient(135deg, rgba(190,210,235,0.45), rgba(15,20,30,0.8))',
    light: '#e5ebf2',
    carbon: 'repeating-linear-gradient(45deg, #161a22 0 2px, #252b37 2px 4px)',
    brushed: 'linear-gradient(135deg, #737d8c, #2f3640, #8a94a3)',
    frosted: 'linear-gradient(135deg, #d7e0ec, #9fb0c6)',
    neon: 'linear-gradient(135deg, #141924, #38bdf8)',
    wood: 'linear-gradient(135deg, #704327, #3d2212)',
  };

  function numFontPreviewPx(nf: string): string {
    switch (nf) {
      case 'pixel':
        return '7.5px';
      case 'extended':
        return '9px';
      case 'wide':
        return '9.5px';
      case 'terminal':
        return '13.5px';
      case 'poster':
      case 'condensed':
        return '12.5px';
      default:
        return '11px';
    }
  }

  function clockFontPreviewPx(cf: string): string {
    switch (cf) {
      case 'pixel':
        return '7.5px';
      case 'extended':
        return '9px';
      case 'wide':
        return '10px';
      case 'terminal':
        return '14px';
      default:
        return '11.5px';
    }
  }

  async function selectDriveMode(mode: string) {
    if (isFiveM) {
      await fetchNui('setDriveMode', { mode });
    } else {
      hudStore.vehicle.driveMode = mode;
      if (!hudStore.vehicle.isElectric && hudStore.vehicle.type !== 'ev') {
        hudStore.vehicle.isElectric = false;
      }
    }
  }

  async function selectYShift(level: 0 | 1 | 2 | 3) {
    if (isFiveM) {
      await fetchNui('setYShift', { level });
    } else {
      hudStore.vehicle.yShift = level;
    }
  }

  onMount(() => {
    // Auto-select the player's current vehicle class tab when opening Settings inside a vehicle
    if (hudStore.vehicle.inVehicle) {
      const vt = hudStore.vehicle.type;
      speedoVehTab =
        vt === 'cycle'
          ? 'cycle'
          : vt === 'boat'
            ? 'boat'
            : vt === 'air'
              ? 'air'
              : hudStore.vehicle.isElectric || vt === 'ev'
                ? 'ev'
                : vt === 'bike'
                  ? 'bike'
                  : 'car';
    }
    if (savedPos) {
      posX = savedPos.x;
      posY = savedPos.y;
      clampCurrentPos();
    } else {
      resetPosition();
    }
    const onResize = () => clampCurrentPos();
    const onPointerDown = (e: PointerEvent) => {
      const target = e.target as Node;
      if (styleMenuOpen && styleDropdownEl && !styleDropdownEl.contains(target)) {
        styleMenuOpen = false;
      }
      if (langMenuOpen && langDropdownEl && !langDropdownEl.contains(target)) {
        langMenuOpen = false;
      }
      if (visualLangMenuOpen && visualLangDropdownEl && !visualLangDropdownEl.contains(target)) {
        visualLangMenuOpen = false;
      }
    };
    window.addEventListener('resize', onResize);
    window.addEventListener('pointerdown', onPointerDown);
    return () => {
      hudStore.speedoPreview = null;
      stopAudioSamples();
      window.removeEventListener('resize', onResize);
      window.removeEventListener('pointerdown', onPointerDown);
    };
  });
</script>

<!-- macOS System Settings style floating window: inline compact rows, expandable sidebar, moveable, zero heavy shadows -->
<div
  bind:this={modalEl}
  class="pointer-events-auto fixed z-50 flex h-[min(540px,82vh)] max-w-[calc(100vw-24px)] overflow-hidden rounded-[16px] border border-white/[0.10] transition-[width] duration-200 ease-[cubic-bezier(0.22,1,0.36,1)] {dragging ? 'select-none' : ''}"
  style="
    left: {posX}px;
    top: {posY}px;
    width: {targetWidth}px;
    background: rgba(11, 14, 20, 0.95);
  "
>
  <!-- Expandable macOS sidebar -->
  <aside
    class="flex shrink-0 flex-col border-r border-white/[0.08] transition-[width] duration-200 ease-[cubic-bezier(0.22,1,0.36,1)]"
    style="
      width: {sidebarExpanded ? '186px' : '56px'};
      background: rgba(8, 10, 15, 0.72);
    "
  >
    <!-- Top sidebar brand header: cyan sidebar-toggle icon (replaces eye icon) + Pulse HUD title -->
    <!-- svelte-ignore a11y_no_static_element_interactions -->
    <div
      class="flex h-[46px] shrink-0 cursor-move items-center border-b border-white/[0.07] {sidebarExpanded ? 'gap-2.5 px-3' : 'justify-center px-1'}"
      onpointerdown={startDrag}
      onpointermove={handleDragMove}
      onpointerup={endDrag}
      onpointercancel={endDrag}
      ondblclick={resetPosition}
    >
      <button
        type="button"
        onclick={toggleSidebar}
        aria-label={sidebarExpanded ? 'Collapse Sidebar' : 'Expand Sidebar'}
        title={sidebarExpanded ? 'Collapse Sidebar' : 'Expand Sidebar'}
        class="flex h-7 w-7 shrink-0 items-center justify-center rounded-[8px] bg-cyan/18 text-cyan transition-colors hover:bg-cyan/28"
      >
        <PulseIcon name="sidebar" size={14} />
      </button>
      {#if sidebarExpanded}
        <div class="min-w-0">
          <div class="truncate text-[12.5px] font-semibold leading-tight text-ink">{hudStore.t('app.name')}</div>
          <div class="truncate text-[10px] leading-tight text-muted">{hudStore.t('app.subtitle')}</div>
        </div>
      {/if}
    </div>

    <nav class="pulse-scroll flex-1 space-y-1 overflow-y-auto px-2 py-2">
      {#each tabs as tab}
        <button
          type="button"
          onclick={() => selectTab(tab.id)}
          title={hudStore.t(tab.labelKey)}
          class="flex w-full items-center rounded-[9px] transition-colors {sidebarExpanded
            ? 'gap-2.5 px-2.5 py-[7px] text-left'
            : 'justify-center py-[6px]'} {activeTab === tab.id
            ? 'bg-white/[0.11] text-ink'
            : 'text-secondary hover:bg-white/[0.06] hover:text-ink'}"
        >
          <span
            class="flex shrink-0 items-center justify-center transition-colors {sidebarExpanded ? 'h-[22px] w-[22px] rounded-[6px]' : 'h-[28px] w-[28px] rounded-[8px]'} {activeTab === tab.id
              ? 'bg-cyan text-canvas'
              : 'bg-white/[0.08] text-secondary'}"
          >
            <PulseIcon name={tab.icon} size={sidebarExpanded ? 13 : 15} />
          </span>
          {#if sidebarExpanded}
            <span class="truncate text-[12.5px] font-medium">{hudStore.t(tab.labelKey)}</span>
          {/if}
        </button>
      {/each}
    </nav>

    <div class="border-t border-white/[0.07] px-2 py-2">
      <button
        type="button"
        onclick={onOpenEditor}
        title={hudStore.t('app.open_editor')}
        class="flex w-full items-center rounded-[9px] transition-colors {sidebarExpanded
          ? 'gap-2.5 bg-cyan/12 px-2.5 py-[7px] text-left text-cyan hover:bg-cyan/20'
          : 'justify-center py-[6px] text-cyan hover:bg-cyan/15'}"
      >
        <span
          class="flex shrink-0 items-center justify-center bg-cyan/20 text-cyan {sidebarExpanded
            ? 'h-[22px] w-[22px] rounded-[6px]'
            : 'h-[28px] w-[28px] rounded-[8px]'}"
        >
          <PulseIcon name="move" size={sidebarExpanded ? 13 : 15} />
        </span>
        {#if sidebarExpanded}
          <span class="truncate text-[12.5px] font-semibold">{hudStore.t('editor.toolbar_title')}</span>
        {/if}
      </button>
    </div>

    {#if sidebarExpanded}
      <div class="flex items-center justify-between gap-2 border-t border-white/[0.07] px-3.5 py-2.5 text-[10.5px]">
        <span class="truncate text-muted">Fuel Bridge</span>
        <span class="truncate font-semibold text-ok">{hudStore.fuelProvider}</span>
      </div>
    {/if}
  </aside>

  <!-- Main right preferences pane -->
  <section class="relative flex min-w-0 flex-1 flex-col">
    <!-- Moveable unified titlebar with right-aligned window traffic lights -->
    <!-- svelte-ignore a11y_no_static_element_interactions -->
    <header
      class="flex h-[46px] shrink-0 cursor-move items-center justify-between border-b border-white/[0.07] px-4"
      onpointerdown={startDrag}
      onpointermove={handleDragMove}
      onpointerup={endDrag}
      onpointercancel={endDrag}
      ondblclick={resetPosition}
    >
      <div class="flex min-w-0 items-center gap-2.5">
        <span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-[7px] bg-cyan/15 text-cyan">
          <PulseIcon name={activeTabMeta.icon} size={13} />
        </span>
        <h1 class="truncate text-[13.5px] font-semibold tracking-tight text-ink">
          {hudStore.t(activeTabMeta.labelKey)}
        </h1>
      </div>

      <!-- Right header controls: compact AAA language dropdown + traffic lights -->
      <div class="flex shrink-0 items-center gap-3">
        <div bind:this={langDropdownEl} class="relative shrink-0">
          <button
            type="button"
            onclick={() => {
              langMenuOpen = !langMenuOpen;
              visualLangMenuOpen = false;
            }}
            title={`${hudStore.t('fields.language')}: ${activeLocaleMeta.nativeName}`}
            class="inline-flex h-[24px] items-center gap-1.5 rounded-[8px] border px-2 font-sans text-[10.5px] font-semibold transition-colors {langMenuOpen
              ? 'border-cyan/50 bg-cyan/14 text-cyan'
              : 'border-white/[0.08] bg-white/[0.04] text-ink hover:border-white/20 hover:bg-white/[0.08]'}"
          >
            <span class="text-cyan">
              <PulseIcon name="globe" size={12} />
            </span>
            <span class="uppercase tracking-wide">{activeLocaleMeta.shortLabel}</span>
            <PulseIcon
              name="chevron-down"
              size={11}
              class="text-muted transition-transform duration-150 {langMenuOpen ? 'rotate-180 text-cyan' : ''}"
            />
          </button>

          {#if langMenuOpen}
            <div
              class="pulse-scroll absolute right-0 top-[calc(100%+6px)] z-50 max-h-[280px] w-[214px] overflow-y-auto rounded-[11px] border border-white/[0.12] p-1"
              style="background: rgba(11, 14, 20, 0.98);"
            >
              {#each SUPPORTED_LOCALES as loc (loc.code)}
                <button
                  type="button"
                  onclick={() => switchUiLang(loc.code)}
                  class="flex w-full items-center justify-between gap-2 rounded-[7px] px-2 py-[6px] text-left transition-colors {hudStore.lang === loc.code
                    ? 'bg-cyan/18 text-cyan'
                    : 'text-secondary hover:bg-white/[0.07] hover:text-ink'}"
                >
                  <span class="flex min-w-0 items-center gap-2">
                    <span
                      class="inline-flex w-[38px] shrink-0 items-center justify-center rounded-[5px] py-[1px] font-mono text-[9.5px] font-bold uppercase tracking-wide {hudStore.lang === loc.code
                        ? 'bg-cyan/22 text-cyan'
                        : 'bg-white/[0.06] text-muted'}"
                    >
                      {loc.shortLabel}
                    </span>
                    <span class="truncate text-[11.5px] font-medium">{loc.nativeName}</span>
                  </span>
                  {#if hudStore.lang === loc.code}
                    <PulseIcon name="check" size={12} class="shrink-0 text-cyan" />
                  {/if}
                </button>
              {/each}
            </div>
          {/if}
        </div>

        <div class="h-3.5 w-[1px] bg-white/[0.09]"></div>

        <!-- Functional traffic lights (Wide / Sidebar / Close) -->
        <!-- svelte-ignore a11y_no_static_element_interactions -->
        <div
          class="flex shrink-0 items-center gap-[8px]"
          onmouseenter={() => (trafficHover = true)}
          onmouseleave={() => (trafficHover = false)}
        >
          <button
            type="button"
            onclick={toggleWide}
            aria-label="Toggle Window Width"
            title="Compact / Wide Window"
            class="flex h-[12px] w-[12px] items-center justify-center rounded-full bg-[#28c840] text-[#054410] transition-transform hover:scale-105"
          >
            {#if trafficHover}
              <svg viewBox="0 0 10 10" class="h-[6.5px] w-[6.5px]" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round">
                <path d="M2.2 5H7.8M5 2.2V7.8" />
              </svg>
            {/if}
          </button>

          <button
            type="button"
            onclick={toggleSidebar}
            aria-label="Toggle Sidebar"
            title="Collapse / Expand Sidebar"
            class="flex h-[12px] w-[12px] items-center justify-center rounded-full bg-[#febc2e] text-[#5c3d00] transition-transform hover:scale-105"
          >
            {#if trafficHover}
              <svg viewBox="0 0 10 10" class="h-[6.5px] w-[6.5px]" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round">
                <path d="M2.2 5H7.8" />
              </svg>
            {/if}
          </button>

          <button
            type="button"
            onclick={onCancel}
            aria-label={hudStore.t('app.close')}
            title={`${hudStore.t('app.close')} (ESC)`}
            class="flex h-[12px] w-[12px] items-center justify-center rounded-full bg-[#ff5f57] text-[#4d0000] transition-transform hover:scale-105"
          >
            {#if trafficHover}
              <svg viewBox="0 0 10 10" class="h-[6.5px] w-[6.5px]" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round">
                <path d="M2.5 2.5L7.5 7.5M7.5 2.5L2.5 7.5" />
              </svg>
            {/if}
          </button>
        </div>
      </div>
    </header>

    <!-- Scrollable settings content using compact macOS inline grouped rows -->
    <div class="pulse-scroll flex-1 overflow-y-auto px-5 pb-16 pt-4 space-y-3">
      {#if activeTab === 'layout'}
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="flex items-center justify-between gap-4 py-2.5">
            <div class="min-w-0">
              <div class="text-[12px] font-medium text-ink">{hudStore.t('fields.direction')}</div>
              <div class="text-[10.5px] text-muted">{hudStore.t('editor.cluster_status')}</div>
            </div>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each layoutOptions as opt}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.clusters.status.direction = opt.value)}
                  class="whitespace-nowrap rounded-[6px] px-3 py-1 text-[11px] font-medium transition-colors {(cfg.clusters.status.direction ?? 'row') === opt.value
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(opt.labelKey)}
                </button>
              {/each}
            </div>
          </div>

          <SliderRow
            inline={true}
            label={`${hudStore.t('editor.cluster_status')} — ${hudStore.t('fields.scale')}`}
            value={cfg.clusters.status.scale}
            min={0.6}
            max={1.6}
            step={0.05}
            displayValue={`${Math.round(cfg.clusters.status.scale * 100)}%`}
            onchange={(v) => settingsStore.updateClusterScale('status', v)}
          />

          <div class="flex items-center justify-between gap-4 py-2.5">
            <div class="text-[12px] font-medium text-ink">{hudStore.t('editor.toolbar_title')}</div>
            <button
              type="button"
              onclick={onOpenEditor}
              class="inline-flex h-7 shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[8px] border border-cyan/40 bg-cyan/15 px-3 text-[11px] font-semibold text-cyan transition-colors hover:bg-cyan/22"
            >
              <PulseIcon name="move" size={12} />
              {hudStore.t('app.open_editor')}
            </button>
          </div>
        </div>

        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <ToggleRow
            label={hudStore.t('editor.detach')}
            description={hudStore.t('editor.detach_desc')}
            checked={cfg.detached}
            onchange={(v) => settingsStore.setDetached(v)}
          />
          <ToggleRow
            label={hudStore.t('editor.snap_grid')}
            description={hudStore.t('editor.grid_desc')}
            checked={cfg.snapToGrid}
            onchange={(v) => (settingsStore.draft.snapToGrid = v)}
          />
          {#if cfg.snapToGrid}
            <SliderRow
              inline={true}
              label={hudStore.t('editor.grid_size')}
              value={cfg.gridSize}
              min={4}
              max={40}
              step={2}
              displayValue={`${cfg.gridSize}px`}
              onchange={(v) => (settingsStore.draft.gridSize = v)}
            />
          {/if}
          <ToggleRow
            label={hudStore.t('editor.guides')}
            description={hudStore.t('editor.guides_desc')}
            checked={cfg.showGuides}
            onchange={(v) => (settingsStore.draft.showGuides = v)}
          />
        </div>

        <!-- Master HUD Elements Visibility Switchboard (synced 1:1 with Layout Editor & anti-duplication) -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="flex items-center justify-between gap-3">
            <div class="min-w-0">
              <div class="text-[12px] font-medium text-ink">{hudStore.t('editor.elements_title')}</div>
              <div class="text-[10.5px] leading-snug text-muted">{hudStore.t('editor.elements_desc')}</div>
            </div>
            {#if hasAnyDisabledModule}
              <button
                type="button"
                onclick={() => settingsStore.restoreAllHidden()}
                class="inline-flex h-7 shrink-0 items-center gap-1 whitespace-nowrap rounded-[8px] bg-cyan/16 px-2.5 text-[10.5px] font-semibold text-cyan transition-colors hover:bg-cyan/24"
              >
                <PulseIcon name="eye" size={12} />
                <span>{hudStore.t('editor.show_all')}</span>
              </button>
            {/if}
          </div>

          <div class="grid gap-1.5 {wide ? 'grid-cols-3' : 'grid-cols-2'}">
            {#each hudModuleItems as mod (mod.id)}
              <button
                type="button"
                disabled={mod.disabled}
                onclick={() => toggleHudModule(mod.id, mod.enabled)}
                title={mod.disabled ? hudStore.t('editor.fuel_dedupe_note') : undefined}
                class="flex items-center justify-between gap-2 rounded-[9px] border px-2.5 py-2 text-left transition-colors {mod.disabled
                  ? 'cursor-not-allowed border-white/[0.06] bg-white/[0.02] text-muted opacity-65'
                  : mod.enabled
                    ? 'border-cyan/35 bg-cyan/10 text-ink hover:bg-cyan/15'
                    : 'border-white/[0.07] bg-white/[0.02] text-secondary hover:border-white/15 hover:text-ink'}"
              >
                <span class="flex min-w-0 items-center gap-2">
                  <span
                    class="flex h-[20px] w-[20px] shrink-0 items-center justify-center rounded-[6px] {mod.disabled
                      ? 'bg-white/[0.06] text-muted'
                      : mod.enabled
                        ? 'bg-cyan/20 text-cyan'
                        : 'bg-white/[0.06] text-muted'}"
                  >
                    <PulseIcon name={mod.icon} size={11} />
                  </span>
                  <span class="min-w-0">
                    <span class="block truncate text-[11px] font-medium leading-tight">{mod.label}</span>
                    {#if mod.note}
                      <span class="block truncate text-[9.5px] leading-tight text-cyan/80">{mod.note}</span>
                    {/if}
                  </span>
                </span>
                <span
                  class="flex h-[18px] w-[18px] shrink-0 items-center justify-center rounded-[5px] {mod.disabled
                    ? 'bg-white/[0.06] text-muted'
                    : mod.enabled
                      ? 'bg-cyan/22 text-cyan'
                      : 'bg-bad/15 text-bad'}"
                >
                  <PulseIcon name={mod.enabled ? 'eye' : 'eye-off'} size={11} />
                </span>
              </button>
            {/each}
          </div>
        </div>

      {:else if activeTab === 'indicators'}
        <!-- Compact 8-indicator chip selector + single macOS grouped inspector card (zero scroll, zero stretched controls) -->
        <div class="grid grid-cols-4 gap-1.5">
          {#each ALL_INDICATORS as id}
            <button
              type="button"
              onclick={() => selectIndicator(id)}
              class="flex items-center justify-between gap-1.5 rounded-[10px] border px-2.5 py-2 text-left transition-colors {selectedIndicator === id
                ? 'border-cyan/50 bg-cyan/14 text-ink'
                : 'border-white/[0.08] bg-white/[0.03] text-secondary hover:bg-white/[0.06] hover:text-ink'}"
            >
              <span class="flex min-w-0 items-center gap-1.5">
                <span class="flex h-4 w-4 shrink-0 items-center justify-center" style="color: {cfg.indicators[id].color};">
                  <PulseIcon name={indicatorIcons[id]} size={13} />
                </span>
                <span class="truncate text-[11px] font-medium">{shortIndicatorLabel(id)}</span>
              </span>
              {#if cfg.indicators[id].showMode === 'hidden'}
                <span class="h-1.5 w-1.5 shrink-0 rounded-full bg-bad"></span>
              {:else if cfg.indicators[id].style}
                <span class="h-1.5 w-1.5 shrink-0 rounded-full bg-cyan"></span>
              {/if}
            </button>
          {/each}
        </div>

        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03]">
          <!-- Selected indicator header strip -->
          <div class="flex items-center justify-between border-b border-white/[0.07] px-3.5 py-2.5">
            <div class="flex items-center gap-2">
              <span class="flex h-5 w-5 items-center justify-center" style="color: {selCfg.color};">
                <PulseIcon name={indicatorIcons[selectedIndicator]} size={15} />
              </span>
              <span class="text-[12.5px] font-semibold text-ink">{hudStore.t(`indicators.${selectedIndicator}`)}</span>
            </div>
            <div class="flex items-center gap-1.5">
              {#if selCfg.style}
                <span class="rounded bg-cyan/15 px-1.5 py-[1px] text-[10px] font-medium text-cyan">
                  {hudStore.t(`fields.style_${selCfg.style}`)}
                </span>
              {/if}
              <span class="rounded bg-white/[0.07] px-1.5 py-[1px] text-[10px] text-muted">
                {hudStore.t(`show_modes.${selCfg.showMode}`)}
              </span>
            </div>
          </div>

          <div class="px-3.5 py-1 divide-y divide-white/[0.06]">
            <!-- Visibility (compact right-aligned segmented control) -->
            <div class="space-y-1.5 py-2.5">
              <div class="flex items-center justify-between gap-3">
                <span class="shrink-0 text-[12px] font-medium text-ink">{hudStore.t('show_modes.label')}</span>
                <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
                  {#each showModes as mode}
                    <button
                      type="button"
                      onclick={() => (settingsStore.draft.indicators[selectedIndicator].showMode = mode.value)}
                      class="whitespace-nowrap rounded-[6px] px-2 py-1 text-[10.5px] font-medium transition-colors {selCfg.showMode === mode.value
                        ? 'bg-cyan/20 text-cyan'
                        : 'text-secondary hover:text-ink'}"
                    >
                      {hudStore.t(mode.labelKey)}
                    </button>
                  {/each}
                </div>
              </div>
              {#if selectedIndicator === 'fuel' && speedoHasFuelActive}
                <div class="text-[10.5px] leading-snug text-cyan/85">
                  {hudStore.t('editor.fuel_dedupe_note')}
                </div>
              {/if}
            </div>

            <!-- Style Override (compact right-aligned frosted dropdown with custom style icons) -->
            <div class="relative flex items-center justify-between gap-3 py-2.5">
              <div class="min-w-0">
                <div class="text-[12px] font-medium text-ink">{hudStore.t('fields.style_override')}</div>
                {#if !cfg.detached && (cfg.clusters.status.direction ?? 'row') === 'row' && cfg.style === 'inspired' && selectedIndicator !== 'mic' && selectedIndicator !== 'fuel'}
                  <div class="text-[10px] leading-tight text-muted">{hudStore.t('fields.style_inspired_note')}</div>
                {/if}
              </div>
              <div bind:this={styleDropdownEl} class="relative shrink-0">
                <button
                  type="button"
                  onclick={() => (styleMenuOpen = !styleMenuOpen)}
                  class="flex h-[30px] w-[206px] items-center justify-between gap-2 rounded-[8px] border px-2.5 text-[11px] font-medium transition-colors {styleMenuOpen
                    ? 'border-cyan/50 bg-white/[0.08] text-ink'
                    : 'border-white/[0.10] bg-white/[0.04] text-ink hover:border-white/20 hover:bg-white/[0.07]'}"
                >
                  <span class="flex min-w-0 items-center gap-2">
                    <StyleIcon
                      style={selCfg.style ?? cfg.style}
                      size={14}
                      class={selCfg.style ? 'text-cyan' : 'text-secondary'}
                    />
                    <span class="truncate">
                      {#if selCfg.style}
                        {hudStore.t(`fields.style_${selCfg.style}`)}
                      {:else}
                        {hudStore.t('fields.style_follow_global')} ({hudStore.t(`fields.style_${cfg.style}`)})
                      {/if}
                    </span>
                  </span>
                  <PulseIcon
                    name="chevron-down"
                    size={12}
                    class="shrink-0 text-muted transition-transform duration-150 {styleMenuOpen ? 'rotate-180 text-cyan' : ''}"
                  />
                </button>

                {#if styleMenuOpen}
                  <div
                    class="pulse-scroll absolute right-0 top-[calc(100%+4px)] z-40 max-h-[172px] w-[206px] overflow-y-auto rounded-[10px] border border-white/[0.12] p-1"
                    style="background: rgba(11, 14, 20, 0.98);"
                  >
                    <button
                      type="button"
                      onclick={() => setIndicatorStyle(selectedIndicator, 'global')}
                      class="flex w-full items-center justify-between gap-2 rounded-[7px] px-2 py-[5px] text-left text-[11px] transition-colors {!selCfg.style
                        ? 'bg-cyan/18 font-semibold text-cyan'
                        : 'text-secondary hover:bg-white/[0.07] hover:text-ink'}"
                    >
                      <span class="flex min-w-0 items-center gap-2">
                        <StyleIcon
                          style={cfg.style}
                          size={14}
                          class={!selCfg.style ? 'text-cyan' : 'text-secondary'}
                        />
                        <span class="truncate">
                          {hudStore.t('fields.style_follow_global')} ({hudStore.t(`fields.style_${cfg.style}`)})
                        </span>
                      </span>
                      {#if !selCfg.style}
                        <PulseIcon name="check" size={12} class="shrink-0" />
                      {/if}
                    </button>

                    <div class="my-1 h-[1px] bg-white/[0.07]"></div>

                    {#each HUD_STYLES as styleId}
                      <button
                        type="button"
                        onclick={() => setIndicatorStyle(selectedIndicator, styleId)}
                        class="flex w-full items-center justify-between gap-2 rounded-[7px] px-2 py-[5px] text-left text-[11px] transition-colors {selCfg.style === styleId
                          ? 'bg-cyan/18 font-semibold text-cyan'
                          : 'text-secondary hover:bg-white/[0.07] hover:text-ink'}"
                      >
                        <span class="flex min-w-0 items-center gap-2">
                          <StyleIcon
                            style={styleId}
                            size={14}
                            class={selCfg.style === styleId ? 'text-cyan' : 'text-secondary'}
                          />
                          <span class="truncate">{hudStore.t(`fields.style_${styleId}`)}</span>
                        </span>
                        {#if selCfg.style === styleId}
                          <PulseIcon name="check" size={12} class="shrink-0" />
                        {/if}
                      </button>
                    {/each}
                  </div>
                {/if}
              </div>
            </div>

            {#if selCfg.showMode === 'dynamic' && selectedIndicator !== 'mic'}
              <SliderRow
                inline={true}
                label={hudStore.t('fields.threshold')}
                hint={selectedIndicator === 'armor' || selectedIndicator === 'stress'
                  ? hudStore.t('fields.threshold_hint_high')
                  : hudStore.t('fields.threshold_hint_low')}
                value={selCfg.threshold}
                min={0}
                max={100}
                step={1}
                displayValue={`${selCfg.threshold}%`}
                onchange={(v) => (settingsStore.draft.indicators[selectedIndicator].threshold = v)}
              />
            {/if}

            <SliderRow
              inline={true}
              label={hudStore.t('fields.scale')}
              value={selCfg.scale}
              min={0.6}
              max={1.6}
              step={0.05}
              displayValue={`${Math.round(selCfg.scale * 100)}%`}
              onchange={(v) => (settingsStore.draft.indicators[selectedIndicator].scale = v)}
            />

            <SliderRow
              inline={true}
              label={hudStore.t('fields.opacity')}
              value={selCfg.opacity}
              min={0.2}
              max={1.0}
              step={0.05}
              displayValue={`${Math.round(selCfg.opacity * 100)}%`}
              onchange={(v) => (settingsStore.draft.indicators[selectedIndicator].opacity = v)}
            />

            <!-- Compact inline color swatches -->
            <div class="flex items-center justify-between gap-3 py-2.5">
              <div class="flex items-center gap-2">
                <span class="text-[12px] font-medium text-ink">{hudStore.t('fields.color')}</span>
                <span class="text-[10.5px] uppercase tabular-nums text-muted">{selCfg.color}</span>
              </div>
              <div class="flex shrink-0 items-center gap-1">
                {#each COLOR_SWATCHES as swatch}
                  <button
                    type="button"
                    aria-label={swatch}
                    onclick={() => (settingsStore.draft.indicators[selectedIndicator].color = swatch)}
                    class="h-[18px] w-[18px] rounded-[5px] border transition-transform hover:scale-110 {selCfg.color.toLowerCase() === swatch.toLowerCase()
                      ? 'border-2 border-white scale-110'
                      : 'border-white/15'}"
                    style="background: {swatch};"
                  ></button>
                {/each}
                <ColorPicker
                  value={selCfg.color}
                  onchange={(c) => (settingsStore.draft.indicators[selectedIndicator].color = c)}
                  variant="plus"
                  title="Custom color"
                  ariaLabel="Custom indicator color"
                />
              </div>
            </div>

            {#if selectedIndicator === 'mic'}
              <ToggleRow
                label={hudStore.t('voice.range_pips')}
                description={hudStore.t('voice.range_pips_desc')}
                checked={cfg.indicators.mic.showRangePips === true}
                onchange={(v) => (settingsStore.draft.indicators.mic.showRangePips = v)}
              />
              <ToggleRow
                label={hudStore.t('voice.ring_3d')}
                description={hudStore.t('voice.ring_3d_desc')}
                checked={cfg.indicators.mic.voiceRing !== false}
                onchange={(v) => (settingsStore.draft.indicators.mic.voiceRing = v)}
              />
            {/if}
          </div>
        </div>

      {:else if activeTab === 'playerinfo'}
        <!-- Master toggle + subtitle -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <ToggleRow
            label={hudStore.t('playerinfo.enabled')}
            description={hudStore.t('playerinfo.enabled_desc')}
            checked={cfg.playerInfo.enabled}
            onchange={(v) => (settingsStore.draft.playerInfo.enabled = v)}
          />

          <div class="flex items-center justify-between gap-4 py-2.5">
            <div class="min-w-0">
              <div class="text-[12px] font-medium text-ink">{hudStore.t('playerinfo.align')}</div>
              <div class="truncate text-[10.5px] text-muted">{hudStore.t('playerinfo.subtitle')}</div>
            </div>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each PLAYER_INFO_ALIGNS as al}
                <button
                  type="button"
                  onclick={() => settingsStore.setPlayerInfoAlign(al)}
                  class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[11px] font-medium transition-colors {cfg.playerInfo.align === al
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(`playerinfo.align_${al}`)}
                </button>
              {/each}
            </div>
          </div>
        </div>

        <!-- 8 Distinct UI Themes Gallery (live synced to Colors menu) -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="flex items-center justify-between gap-2">
            <span class="text-[12px] font-medium text-ink">{hudStore.t('playerinfo.style')}</span>
            <span class="text-[10px] font-medium text-muted">{PLAYER_INFO_STYLES.length}</span>
          </div>

          <div class="grid gap-2 {wide ? 'grid-cols-4' : 'grid-cols-2'}">
            {#each PLAYER_INFO_STYLES as st}
              <button
                type="button"
                onclick={() => (settingsStore.draft.playerInfo.style = st)}
                class="flex flex-col gap-2 rounded-[11px] border p-2.5 text-left transition-colors {cfg.playerInfo.style === st
                  ? 'border-cyan/55 bg-cyan/12 text-ink'
                  : 'border-white/[0.08] bg-white/[0.02] text-secondary hover:border-white/20 hover:bg-white/[0.05]'}"
              >
                <!-- Live Color-Synced Mini UI Thumbnail per Theme -->
                <div
                  class="flex h-[54px] w-full items-center justify-center overflow-hidden rounded-[8px] px-2"
                  style="background: rgba(7, 10, 15, 0.72);"
                >
                  {#if st === 'masonry'}
                    <div class="flex flex-col items-end gap-1">
                      <div class="flex items-center gap-1">
                        <span class="inline-flex h-[14px] items-center gap-1 rounded-[4px] bg-[#141924] pl-[2px] pr-1.5">
                          <span class="h-[10px] w-[10px] rounded-[3px]" style="background: {hexRgba(piPalette.accent, 0.35)};"></span>
                          <span class="h-[4px] w-3 rounded-full bg-white/75"></span>
                        </span>
                        <span class="inline-flex h-[14px] items-center gap-1 rounded-[4px] bg-[#141924] pl-[2px] pr-1.5">
                          <span class="h-[10px] w-[10px] rounded-[3px]" style="background: {hexRgba(piPalette.job, 0.35)};"></span>
                          <span class="h-[4px] w-5 rounded-full bg-white/75"></span>
                        </span>
                      </div>
                      <div class="flex items-center gap-1">
                        <span class="inline-flex h-[14px] items-center gap-1 rounded-[4px] bg-[#141924] pl-[2px] pr-1.5">
                          <span class="h-[10px] w-[10px] rounded-[3px]" style="background: {hexRgba(piPalette.cash, 0.35)};"></span>
                          <span class="h-[4px] w-5 rounded-full bg-white/75"></span>
                        </span>
                        <span class="inline-flex h-[14px] items-center gap-1 rounded-[4px] bg-[#141924] pl-[2px] pr-1.5">
                          <span class="h-[10px] w-[10px] rounded-[3px]" style="background: {hexRgba(piPalette.bank, 0.35)};"></span>
                          <span class="h-[4px] w-6 rounded-full bg-white/75"></span>
                        </span>
                      </div>
                    </div>
                  {:else if st === 'stack'}
                    <div class="flex flex-col items-end gap-[3px]">
                      <span class="inline-flex h-[11px] items-center gap-1.5 rounded-[4px] bg-[#141924] pl-2 pr-[2px]">
                        <span class="h-[3.5px] w-6 rounded-full bg-white/75"></span>
                        <span class="h-[8px] w-[8px] rounded-[2.5px]" style="background: {piPalette.accent};"></span>
                      </span>
                      <span class="inline-flex h-[11px] items-center gap-1.5 rounded-[4px] bg-[#141924] pl-2 pr-[2px]">
                        <span class="h-[3.5px] w-8 rounded-full bg-white/75"></span>
                        <span class="h-[8px] w-[8px] rounded-[2.5px]" style="background: {piPalette.cash};"></span>
                      </span>
                      <span class="inline-flex h-[11px] items-center gap-1.5 rounded-[4px] bg-[#141924] pl-2 pr-[2px]">
                        <span class="h-[3.5px] w-7 rounded-full bg-white/75"></span>
                        <span class="h-[8px] w-[8px] rounded-[2.5px]" style="background: {piPalette.bank};"></span>
                      </span>
                    </div>
                  {:else if st === 'card'}
                    <div class="w-[106px] overflow-hidden rounded-[7px] bg-[#141924]">
                      <div class="flex items-center justify-between px-1.5 py-1" style="background: {hexRgba(piPalette.accent, 0.22)};">
                        <span class="h-[7px] w-3.5 rounded-[2.5px]" style="background: {piPalette.accent};"></span>
                        <span class="h-[3.5px] w-8 rounded-full bg-white/80"></span>
                        <span class="h-[3.5px] w-4 rounded-full bg-white/45"></span>
                      </div>
                      <div class="grid grid-cols-3 gap-1 p-1">
                        <span class="flex h-[14px] items-center gap-1 rounded-[4px] bg-white/[0.05] px-1">
                          <span class="h-[6px] w-[6px] rounded-[2px]" style="background: {piPalette.cash};"></span>
                          <span class="h-[3px] flex-1 rounded-full bg-white/70"></span>
                        </span>
                        <span class="flex h-[14px] items-center gap-1 rounded-[4px] bg-white/[0.05] px-1">
                          <span class="h-[6px] w-[6px] rounded-[2px]" style="background: {piPalette.bank};"></span>
                          <span class="h-[3px] flex-1 rounded-full bg-white/70"></span>
                        </span>
                        <span class="flex h-[14px] items-center gap-1 rounded-[4px] bg-white/[0.05] px-1">
                          <span class="h-[6px] w-[6px] rounded-[2px]" style="background: {piPalette.dirty};"></span>
                          <span class="h-[3px] flex-1 rounded-full bg-white/70"></span>
                        </span>
                      </div>
                    </div>
                  {:else if st === 'banner'}
                    <div class="flex h-[18px] w-[112px] items-center overflow-hidden rounded-[5px] bg-[#141924]">
                      <span class="h-full w-4 shrink-0" style="background: {piPalette.accent};"></span>
                      <div class="flex flex-1 items-center justify-around px-1.5">
                        <span class="h-[5px] w-[5px] rounded-full" style="background: {piPalette.job};"></span>
                        <span class="h-[3.5px] w-5 rounded-full bg-white/75"></span>
                        <span class="h-[5px] w-[5px] rounded-full" style="background: {piPalette.cash};"></span>
                        <span class="h-[3.5px] w-5 rounded-full bg-white/75"></span>
                        <span class="h-[5px] w-[5px] rounded-full" style="background: {piPalette.bank};"></span>
                      </div>
                    </div>
                  {:else if st === 'skew'}
                    <div class="flex flex-col items-end gap-1.5">
                      <div class="flex items-center gap-1">
                        <span class="inline-flex h-[13px] -skew-x-[12deg] overflow-hidden rounded-[2.5px] bg-[#141924]">
                          <span class="w-3" style="background: {piPalette.accent};"></span>
                          <span class="w-6"></span>
                        </span>
                        <span class="inline-flex h-[13px] -skew-x-[12deg] overflow-hidden rounded-[2.5px] bg-[#141924]">
                          <span class="w-3" style="background: {piPalette.job};"></span>
                          <span class="w-8"></span>
                        </span>
                      </div>
                      <div class="flex items-center gap-1">
                        <span class="inline-flex h-[13px] -skew-x-[12deg] overflow-hidden rounded-[2.5px] bg-[#141924]">
                          <span class="w-3" style="background: {piPalette.cash};"></span>
                          <span class="w-7"></span>
                        </span>
                        <span class="inline-flex h-[13px] -skew-x-[12deg] overflow-hidden rounded-[2.5px] bg-[#141924]">
                          <span class="w-3" style="background: {piPalette.bank};"></span>
                          <span class="w-8"></span>
                        </span>
                      </div>
                    </div>
                  {:else if st === 'bento'}
                    <div class="flex w-[108px] flex-col gap-1">
                      <div class="flex gap-1">
                        <div class="flex h-[16px] flex-1 items-center gap-1 rounded-[5px] px-1" style="background: linear-gradient(135deg, {hexRgba(piPalette.accent, 0.25)}, #141924);">
                          <span class="h-[9px] w-[9px] rounded-[2.5px]" style="background: {piPalette.accent};"></span>
                          <span class="h-[3.5px] w-7 rounded-full bg-white/80"></span>
                        </div>
                        <div class="flex h-[16px] w-7 items-center justify-center rounded-[5px] bg-[#141924]">
                          <span class="h-[3.5px] w-4 rounded-full bg-white/75"></span>
                        </div>
                      </div>
                      <div class="grid grid-cols-3 gap-1">
                        <div class="h-[18px] rounded-[5px] p-1" style="background: linear-gradient(180deg, {hexRgba(piPalette.cash, 0.28)}, #141924);">
                          <span class="block h-[3px] w-4 rounded-full" style="background: {piPalette.cash};"></span>
                        </div>
                        <div class="h-[18px] rounded-[5px] p-1" style="background: linear-gradient(180deg, {hexRgba(piPalette.bank, 0.28)}, #141924);">
                          <span class="block h-[3px] w-4 rounded-full" style="background: {piPalette.bank};"></span>
                        </div>
                        <div class="h-[18px] rounded-[5px] p-1" style="background: linear-gradient(180deg, {hexRgba(piPalette.dirty, 0.28)}, #141924);">
                          <span class="block h-[3px] w-4 rounded-full" style="background: {piPalette.dirty};"></span>
                        </div>
                      </div>
                    </div>
                  {:else if st === 'split'}
                    <div class="flex flex-col items-end gap-1.5">
                      <div class="flex items-center gap-1">
                        <span class="inline-flex h-[13px] overflow-hidden rounded-[4px] bg-[#141924]">
                          <span class="w-3" style="background: {piPalette.accent};"></span>
                          <span class="flex items-center px-1.5"><span class="h-[3.5px] w-3.5 rounded-full bg-white/80"></span></span>
                        </span>
                        <span class="inline-flex h-[13px] overflow-hidden rounded-[4px] bg-[#141924]">
                          <span class="w-3" style="background: {piPalette.job};"></span>
                          <span class="flex items-center px-1.5"><span class="h-[3.5px] w-6 rounded-full bg-white/80"></span></span>
                        </span>
                      </div>
                      <div class="flex items-center gap-1">
                        <span class="inline-flex h-[13px] overflow-hidden rounded-[4px] bg-[#141924]">
                          <span class="w-3" style="background: {piPalette.cash};"></span>
                          <span class="flex items-center px-1.5"><span class="h-[3.5px] w-5 rounded-full bg-white/80"></span></span>
                        </span>
                        <span class="inline-flex h-[13px] overflow-hidden rounded-[4px] bg-[#141924]">
                          <span class="w-3" style="background: {piPalette.bank};"></span>
                          <span class="flex items-center px-1.5"><span class="h-[3.5px] w-6 rounded-full bg-white/80"></span></span>
                        </span>
                      </div>
                    </div>
                  {:else}
                    <div class="flex flex-col items-end gap-1.5">
                      <span class="inline-flex h-[13px] items-center gap-1.5 rounded-full bg-white/[0.06] px-2">
                        <span class="h-[4.5px] w-[4.5px] rounded-full" style="background: {piPalette.accent};"></span>
                        <span class="h-[3.5px] w-6 rounded-full bg-white/75"></span>
                        <span class="h-[3.5px] w-4 rounded-full bg-white/45"></span>
                      </span>
                      <span class="inline-flex h-[13px] items-center gap-1.5 rounded-full bg-white/[0.06] px-2">
                        <span class="h-[4.5px] w-[4.5px] rounded-full" style="background: {piPalette.cash};"></span>
                        <span class="h-[3.5px] w-5 rounded-full bg-white/75"></span>
                        <span class="h-[4.5px] w-[4.5px] rounded-full" style="background: {piPalette.bank};"></span>
                        <span class="h-[3.5px] w-5 rounded-full bg-white/75"></span>
                      </span>
                    </div>
                  {/if}
                </div>

                <div>
                  <div class="flex items-center justify-between gap-1.5">
                    <span class="truncate text-[11.5px] font-semibold {cfg.playerInfo.style === st ? 'text-cyan' : 'text-ink'}">
                      {hudStore.t(`playerinfo.style_${st}`)}
                    </span>
                    {#if cfg.playerInfo.style === st}
                      <PulseIcon name="check" size={12} class="shrink-0 text-cyan" />
                    {/if}
                  </div>
                  <p class="mt-0.5 line-clamp-2 text-[9.5px] leading-snug text-muted">
                    {hudStore.t(`playerinfo.style_${st}_desc`)}
                  </p>
                </div>
              </button>
            {/each}
          </div>
        </div>

        <!-- Live Color Palette Sync banner (links directly to Colors tab) -->
        <div class="flex items-center justify-between gap-3 rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-2.5">
          <div class="min-w-0">
            <div class="flex items-center gap-2">
              <span class="text-[12px] font-medium text-ink">{hudStore.t('playerinfo.color_sync')}</span>
              <span class="flex items-center gap-1">
                <span class="h-2.5 w-2.5 rounded-full" style="background: {piPalette.accent};"></span>
                <span class="h-2.5 w-2.5 rounded-full" style="background: {piPalette.job};"></span>
                <span class="h-2.5 w-2.5 rounded-full" style="background: {piPalette.gang};"></span>
                <span class="h-2.5 w-2.5 rounded-full" style="background: {piPalette.cash};"></span>
                <span class="h-2.5 w-2.5 rounded-full" style="background: {piPalette.bank};"></span>
                <span class="h-2.5 w-2.5 rounded-full" style="background: {piPalette.dirty};"></span>
              </span>
            </div>
            <div class="truncate text-[10.5px] text-muted">{hudStore.t('playerinfo.color_sync_desc')}</div>
          </div>
          <button
            type="button"
            onclick={() => selectTab('colors')}
            class="inline-flex h-7 shrink-0 items-center gap-1.5 whitespace-nowrap rounded-[8px] bg-cyan/16 px-2.5 text-[11px] font-semibold text-cyan transition-colors hover:bg-cyan/24"
          >
            <PulseIcon name="palette" size={12} />
            {hudStore.t('playerinfo.open_colors')}
          </button>
        </div>

        <!-- 7 Distinct Weapon HUD Themes Gallery (with real masked Carbine silhouette preview!) -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="flex items-center justify-between gap-2">
            <span class="text-[12px] font-medium text-ink">{hudStore.t('playerinfo.weapon_style')}</span>
            <span class="text-[10px] font-medium text-muted">{WEAPON_STYLES.length}</span>
          </div>

          <div class="grid gap-2 {wide ? 'grid-cols-4' : 'grid-cols-2'}">
            {#each WEAPON_STYLES as ws}
              <button
                type="button"
                onclick={() => (settingsStore.draft.playerInfo.weaponStyle = ws)}
                class="flex flex-col gap-2 rounded-[11px] border p-2.5 text-left transition-colors {cfg.playerInfo.weaponStyle === ws
                  ? 'border-cyan/55 bg-cyan/12 text-ink'
                  : 'border-white/[0.08] bg-white/[0.02] text-secondary hover:border-white/20 hover:bg-white/[0.05]'}"
              >
                <div
                  class="flex h-[48px] w-full items-center justify-center overflow-hidden rounded-[8px] px-2"
                  style="background: rgba(7, 10, 15, 0.72);"
                >
                  {#if ws === 'modern'}
                    <div class="inline-flex items-center gap-2">
                      <span
                        class="block h-[16px] w-[46px] shrink-0"
                        style="background: #f4f8ff; -webkit-mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain; mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain;"
                      ></span>
                      <div class="flex flex-col gap-1">
                        <span class="h-[3.5px] w-11 rounded-full bg-white/85"></span>
                        <span class="h-[2.5px] w-8 rounded-full" style="background: {piPalette.accent};"></span>
                      </div>
                    </div>
                  {:else if ws === 'capsule'}
                    <div
                      class="inline-flex h-[30px] items-center gap-1.5 rounded-full pl-1 pr-3"
                      style="background: linear-gradient(138deg, rgba(224,243,255,0.28), rgba(176,214,244,0.16), rgba(206,232,252,0.24)), rgba(18,32,48,0.62);"
                    >
                      <span
                        class="flex h-[22px] items-center justify-center rounded-full px-2"
                        style="background: {hexRgba(piPalette.accent, 0.22)};"
                      >
                        <span
                          class="block h-[12px] w-[36px]"
                          style="background: {piPalette.accent}; -webkit-mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain; mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain;"
                        ></span>
                      </span>
                      <div class="flex flex-col gap-1">
                        <span class="h-[3.5px] w-9 rounded-full bg-white/85"></span>
                        <span class="h-[3px] w-6 rounded-full bg-[#c8ddf2]/75"></span>
                      </div>
                    </div>
                  {:else if ws === 'tactical'}
                    <div
                      class="inline-flex items-center gap-2 rounded-[8px] px-2.5 py-1.5"
                      style="background: linear-gradient(138deg, rgba(224,243,255,0.28), rgba(176,214,244,0.16), rgba(206,232,252,0.24)), rgba(18,32,48,0.62);"
                    >
                      <div class="flex flex-col gap-1">
                        <span
                          class="block h-[12px] w-[42px]"
                          style="background: #f4f8ff; -webkit-mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain; mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain;"
                        ></span>
                        <div class="flex items-center gap-[1.5px]">
                          {#each [1, 2, 3, 4, 5, 6] as s}
                            <span class="h-[2.5px] w-[5.5px] rounded-[1px]" style="background: {s <= 5 ? piPalette.accent : 'rgba(224,242,255,0.22)'};"></span>
                          {/each}
                        </div>
                      </div>
                      <span class="h-5 w-[1px] bg-[#dff1ff]/25"></span>
                      <div class="flex flex-col items-end gap-0.5">
                        <span class="h-[6px] w-4 rounded-[2px] bg-white/90"></span>
                        <span class="h-[3px] w-3 rounded-full bg-[#c8ddf2]/75"></span>
                      </div>
                    </div>
                  {:else if ws === 'skew'}
                    <div
                      class="inline-flex h-[28px] -skew-x-[12deg] items-stretch overflow-hidden rounded-[4px]"
                      style="background: linear-gradient(138deg, rgba(224,243,255,0.28), rgba(176,214,244,0.16), rgba(206,232,252,0.24)), rgba(18,32,48,0.62);"
                    >
                      <span class="flex items-center px-2" style="background: linear-gradient(145deg, {hexRgba(piPalette.accent, 0.36)}, {hexRgba(piPalette.accent, 0.18)});">
                        <span
                          class="block h-[12px] w-[36px] skew-x-[12deg]"
                          style="background: #f4f8ff; -webkit-mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain; mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain;"
                        ></span>
                      </span>
                      <span class="w-[1px] bg-[#dff1ff]/20"></span>
                      <div class="flex flex-col justify-center gap-1 px-2.5">
                        <span class="h-[3.5px] w-10 rounded-full bg-white/85"></span>
                        <span class="h-[2.5px] w-8 rounded-full" style="background: {piPalette.accent};"></span>
                      </div>
                    </div>
                  {:else if ws === 'split'}
                    <div
                      class="inline-flex h-[28px] items-stretch overflow-hidden rounded-[7px]"
                      style="background: linear-gradient(138deg, rgba(224,243,255,0.28), rgba(176,214,244,0.16), rgba(206,232,252,0.24)), rgba(18,32,48,0.62);"
                    >
                      <span class="flex items-center px-2" style="background: linear-gradient(145deg, {hexRgba(piPalette.accent, 0.36)}, {hexRgba(piPalette.accent, 0.18)});">
                        <span
                          class="block h-[12px] w-[36px]"
                          style="background: #f4f8ff; -webkit-mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain; mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain;"
                        ></span>
                      </span>
                      <span class="w-[1px] bg-[#dff1ff]/20"></span>
                      <div class="flex flex-col justify-center gap-1 px-2.5">
                        <span class="h-[3.5px] w-10 rounded-full bg-white/85"></span>
                        <span class="h-[2.5px] w-8 rounded-full" style="background: {piPalette.accent};"></span>
                      </div>
                    </div>
                  {:else if ws === 'minimal'}
                    <div
                      class="inline-flex h-[26px] items-center gap-2 rounded-full px-2.5"
                      style="background: linear-gradient(138deg, rgba(226,244,255,0.24), rgba(170,210,242,0.14), rgba(204,232,252,0.20)), rgba(18,32,48,0.48);"
                    >
                      <span
                        class="block h-[12px] w-[36px]"
                        style="background: {piPalette.accent}; -webkit-mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain; mask: url('./weapon-images/WEAPON_CARBINERIFLE.webp') no-repeat center / contain;"
                      ></span>
                      <span class="h-[3.5px] w-8 rounded-full bg-white/85"></span>
                      <span class="h-3 w-[1px] bg-[#dff1ff]/25"></span>
                      <span class="h-[3.5px] w-4 rounded-full bg-[#c8ddf2]/75"></span>
                    </div>
                  {:else}
                    <div
                      class="inline-flex h-[26px] items-center gap-2 rounded-[7px] pl-2.5 pr-1"
                      style="background: linear-gradient(138deg, rgba(224,243,255,0.28), rgba(176,214,244,0.16), rgba(206,232,252,0.24)), rgba(18,32,48,0.62);"
                    >
                      <div class="flex flex-col gap-1">
                        <span class="h-[3.5px] w-12 rounded-full bg-white/85"></span>
                        <span class="h-[2.5px] w-10 rounded-full" style="background: {piPalette.accent};"></span>
                      </div>
                      <span
                        class="flex h-[18px] w-[18px] items-center justify-center rounded-[5px]"
                        style="background: linear-gradient(145deg, {hexRgba(piPalette.accent, 0.36)}, {hexRgba(piPalette.accent, 0.18)}); color: #f4f8ff;"
                      >
                        <PulseIcon name="crosshair" size={10} />
                      </span>
                    </div>
                  {/if}
                </div>

                <div>
                  <div class="flex items-center justify-between gap-1.5">
                    <span class="truncate text-[11.5px] font-semibold {cfg.playerInfo.weaponStyle === ws ? 'text-cyan' : 'text-ink'}">
                      {hudStore.t(`playerinfo.w_${ws}`)}
                    </span>
                    {#if cfg.playerInfo.weaponStyle === ws}
                      <PulseIcon name="check" size={12} class="shrink-0 text-cyan" />
                    {/if}
                  </div>
                  <p class="mt-0.5 line-clamp-2 text-[9.5px] leading-snug text-muted">
                    {hudStore.t(`playerinfo.w_${ws}_desc`)}
                  </p>
                </div>
              </button>
            {/each}
          </div>
        </div>

        <!-- Scale & Opacity for Player Info + Weapon -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <SliderRow
            inline={true}
            label={`${hudStore.t('editor.cluster_playerinfo')} — ${hudStore.t('fields.scale')}`}
            value={cfg.clusters.playerInfo.scale}
            min={0.6}
            max={1.6}
            step={0.05}
            displayValue={`${Math.round(cfg.clusters.playerInfo.scale * 100)}%`}
            onchange={(v) => settingsStore.updateClusterScale('playerInfo', v)}
          />
          <SliderRow
            inline={true}
            label={`${hudStore.t('editor.cluster_playerinfo')} — ${hudStore.t('fields.opacity')}`}
            value={cfg.clusters.playerInfo.opacity}
            min={0.2}
            max={1.0}
            step={0.05}
            displayValue={`${Math.round(cfg.clusters.playerInfo.opacity * 100)}%`}
            onchange={(v) => (settingsStore.draft.clusters.playerInfo.opacity = v)}
          />
          <SliderRow
            inline={true}
            label={`${hudStore.t('editor.cluster_weapon')} — ${hudStore.t('fields.scale')}`}
            value={cfg.clusters.weapon.scale}
            min={0.6}
            max={1.6}
            step={0.05}
            displayValue={`${Math.round(cfg.clusters.weapon.scale * 100)}%`}
            onchange={(v) => settingsStore.updateClusterScale('weapon', v)}
          />
          <SliderRow
            inline={true}
            label={`${hudStore.t('editor.cluster_weapon')} — ${hudStore.t('fields.opacity')}`}
            value={cfg.clusters.weapon.opacity}
            min={0.2}
            max={1.0}
            step={0.05}
            displayValue={`${Math.round(cfg.clusters.weapon.opacity * 100)}%`}
            onchange={(v) => (settingsStore.draft.clusters.weapon.opacity = v)}
          />
        </div>

        <!-- Visible Elements -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="py-2 text-[11px] font-semibold uppercase tracking-wider text-muted">
            {hudStore.t('playerinfo.elements')}
          </div>
          <ToggleRow
            label={hudStore.t('playerinfo.show_id')}
            description={hudStore.t('playerinfo.show_id_desc')}
            checked={cfg.playerInfo.showServerId}
            onchange={(v) => (settingsStore.draft.playerInfo.showServerId = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.show_time')}
            description={hudStore.t('playerinfo.show_time_desc')}
            checked={cfg.playerInfo.showTime}
            onchange={(v) => (settingsStore.draft.playerInfo.showTime = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.show_job')}
            description={hudStore.t('playerinfo.show_job_desc')}
            checked={cfg.playerInfo.showJob}
            onchange={(v) => (settingsStore.draft.playerInfo.showJob = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.show_gang')}
            description={hudStore.t('playerinfo.show_gang_desc')}
            checked={cfg.playerInfo.showGang}
            onchange={(v) => (settingsStore.draft.playerInfo.showGang = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.show_cash')}
            description={hudStore.t('playerinfo.show_cash_desc')}
            checked={cfg.playerInfo.showCash}
            onchange={(v) => (settingsStore.draft.playerInfo.showCash = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.show_bank')}
            description={hudStore.t('playerinfo.show_bank_desc')}
            checked={cfg.playerInfo.showBank}
            onchange={(v) => (settingsStore.draft.playerInfo.showBank = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.show_dirty')}
            description={hudStore.t('playerinfo.show_dirty_desc')}
            checked={cfg.playerInfo.showDirtyMoney}
            onchange={(v) => (settingsStore.draft.playerInfo.showDirtyMoney = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.show_weapon')}
            description={hudStore.t('playerinfo.show_weapon_desc')}
            checked={cfg.playerInfo.showWeapon}
            onchange={(v) => (settingsStore.draft.playerInfo.showWeapon = v)}
          />
        </div>

        <!-- Smart RP Behavior -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="py-2 text-[11px] font-semibold uppercase tracking-wider text-muted">
            {hudStore.t('playerinfo.behavior')}
          </div>
          <ToggleRow
            label={hudStore.t('playerinfo.hide_zero_dirty')}
            description={hudStore.t('playerinfo.hide_zero_dirty_desc')}
            checked={cfg.playerInfo.hideZeroDirty}
            onchange={(v) => (settingsStore.draft.playerInfo.hideZeroDirty = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.hide_no_gang')}
            description={hudStore.t('playerinfo.hide_no_gang_desc')}
            checked={cfg.playerInfo.hideNoGang}
            onchange={(v) => (settingsStore.draft.playerInfo.hideNoGang = v)}
          />
          <ToggleRow
            label={hudStore.t('playerinfo.balance_delta')}
            description={hudStore.t('playerinfo.balance_delta_desc')}
            checked={cfg.playerInfo.showBalanceDelta}
            onchange={(v) => (settingsStore.draft.playerInfo.showBalanceDelta = v)}
          />
        </div>

      {:else if activeTab === 'speedo'}
        <!-- Master Speedometer Enable Toggle (synced with Layout Editor disable) -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <ToggleRow
            label={hudStore.t('speedo.enabled')}
            description={hudStore.t('speedo.enabled_desc')}
            checked={cfg.clusters.speedo.hidden !== true}
            onchange={(v) => (settingsStore.draft.clusters.speedo.hidden = !v)}
          />
        </div>

        <!-- Live Vehicle Drive Mode & CVT Y-Shift selector (auto-adapts to Car / EV / CVT; hidden on cycles/boats/air) -->
        {#if isMotorizedRoadVeh}
          <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-2.5 space-y-2.5">
            <div class="flex items-center justify-between gap-3">
              <div class="min-w-0">
                <div class="text-[12px] font-medium text-ink">{hudStore.t('drivemode.title')}</div>
                <div class="text-[10px] text-muted truncate">
                  {hudStore.t(activeDriveDescKey)}
                </div>
              </div>
              <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
                {#each driveModeOptions as dm}
                  <button
                    type="button"
                    onclick={() => selectDriveMode(dm)}
                    class="rounded-[6px] px-2.5 py-1 text-[10.5px] font-semibold transition-colors {activeDriveMode === dm
                      ? dm === 'ECO'
                        ? 'bg-ok/20 text-ok'
                        : dm === 'RACE'
                          ? 'bg-bad/25 text-bad'
                          : dm === 'SPORT'
                            ? 'bg-warn/20 text-warn'
                            : 'bg-cyan/20 text-cyan'
                      : 'text-secondary hover:text-ink'}"
                  >
                    {dm}
                  </button>
                {/each}
              </div>
            </div>

            {#if hasYShiftVeh}
              <div class="flex items-center justify-between gap-3 border-t border-white/[0.06] pt-2">
                <div class="min-w-0">
                  <div class="text-[11.5px] font-medium text-ink">{hudStore.t('drivemode.yshift_title')}</div>
                  <div class="text-[10px] text-muted truncate">{hudStore.t('drivemode.yshift_keybind')}</div>
                </div>
                <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
                  {#each YSHIFT_OPTIONS as lvl}
                    <button
                      type="button"
                      onclick={() => selectYShift(lvl)}
                      class="rounded-[6px] px-2.5 py-1 text-[10.5px] font-semibold transition-colors {activeYShift === lvl
                        ? lvl === 3
                          ? 'bg-bad/25 text-bad'
                          : lvl > 0
                            ? 'bg-warn/20 text-warn'
                            : 'bg-cyan/20 text-cyan'
                        : 'text-secondary hover:text-ink'}"
                    >
                      {lvl === 0 ? 'OFF' : `L${lvl}`}
                    </button>
                  {/each}
                </div>
              </div>
            {/if}
          </div>
        {/if}

        <!-- Vehicle type selector + Model card (all 6 vehicle classes: Car, EV, Moto, Cycle, Boat, Air) -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="space-y-2">
            <div class="min-w-0">
              <div class="text-[12px] font-medium text-ink">{hudStore.t('speedo.model')}</div>
              <div class="text-[10.5px] text-muted">{hudStore.t('speedo.subtitle')}</div>
            </div>
            <div class="grid grid-cols-6 gap-0.5 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each SPEEDO_VEHICLE_TYPES as vt}
                <button
                  type="button"
                  onclick={() => {
                    speedoVehTab = vt;
                    if (!isFiveM) {
                      hudStore.vehicle.type = vt;
                      hudStore.vehicle.isElectric = vt === 'ev';
                      hudStore.fuel.isElectric = vt === 'ev';
                      if (vt === 'ev') {
                        hudStore.vehicle.isCvt = false;
                        hudStore.vehicle.hasYShift = false;
                        hudStore.vehicle.yShift = 0;
                        if (hudStore.vehicle.driveMode === 'RACE' || hudStore.vehicle.driveMode === 'TOWN' || hudStore.vehicle.driveMode === 'EV') {
                          hudStore.vehicle.driveMode = 'NORMAL';
                        }
                      } else if (vt === 'cycle') {
                        hudStore.vehicle.isCvt = false;
                        hudStore.vehicle.hasYShift = false;
                        hudStore.vehicle.speedMs = 7.8;
                        hudStore.vehicle.rpm = 0.65;
                        hudStore.vehicle.altitude = 42;
                        hudStore.vehicle.gear = 'D';
                      } else if (vt === 'boat') {
                        hudStore.vehicle.isCvt = false;
                        hudStore.vehicle.hasYShift = false;
                        hudStore.vehicle.speedMs = 12.8;
                        hudStore.vehicle.gear = 'D';
                        hudStore.vehicle.heading = 48;
                        hudStore.vehicle.anchored = false;
                      } else if (vt === 'air') {
                        hudStore.vehicle.isCvt = false;
                        hudStore.vehicle.hasYShift = false;
                        hudStore.vehicle.airKind = hudStore.vehicle.airKind ?? 'plane';
                        hudStore.vehicle.speedMs = 51.4;
                        hudStore.vehicle.altitude = 420;
                        hudStore.vehicle.verticalSpeed = 4.2;
                        hudStore.vehicle.pitch = 6;
                        hudStore.vehicle.roll = -12;
                        hudStore.vehicle.heading = 274;
                        hudStore.vehicle.landingGear = true;
                      } else if (hudStore.vehicle.driveMode === 'EV') {
                        hudStore.vehicle.driveMode = 'NORMAL';
                      }
                    }
                  }}
                  class="inline-flex items-center justify-center gap-1 whitespace-nowrap rounded-[6px] px-1.5 py-1 text-[10.5px] font-medium transition-colors {speedoVehTab === vt
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  <PulseIcon name={speedoVehIcons[vt]} size={12} />
                  <span class="truncate">{hudStore.t(`speedo.v_${vt}`)}</span>
                </button>
              {/each}
            </div>
          </div>

          {#if availableSpeedoModels.length > 0}
            <div class="grid gap-2 {wide ? 'grid-cols-3' : 'grid-cols-2'}">
              {#each availableSpeedoModels as modelId (modelId)}
                <button
                  type="button"
                  onclick={() => {
                    settingsStore.draft.speedo.models[speedoVehTab] = modelId;
                    if (!isFiveM) {
                      hudStore.vehicle.type = speedoVehTab;
                      hudStore.vehicle.isElectric = speedoVehTab === 'ev';
                      hudStore.fuel.isElectric = speedoVehTab === 'ev';
                      if (speedoVehTab === 'ev') {
                        hudStore.vehicle.isCvt = false;
                        hudStore.vehicle.hasYShift = false;
                        hudStore.vehicle.yShift = 0;
                        hudStore.vehicle.driveMode = modelId === 'ev_drive' ? 'ECO' : 'NORMAL';
                        hudStore.vehicle.gear = hudStore.vehicle.speedMs > 0.35 ? 'D' : 'N';
                      } else if (speedoVehTab === 'bike' && modelId === 'moto_matic') {
                        hudStore.vehicle.isCvt = true;
                        hudStore.vehicle.hasYShift = true;
                        hudStore.vehicle.driveMode = 'TOWN';
                      } else if (speedoVehTab === 'bike' && modelId === 'moto_pcx') {
                        hudStore.vehicle.isCvt = true;
                        hudStore.vehicle.hasYShift = false;
                        hudStore.vehicle.yShift = 0;
                        hudStore.vehicle.driveMode = 'NORMAL';
                      } else {
                        hudStore.vehicle.isCvt = false;
                        hudStore.vehicle.hasYShift = false;
                        if (hudStore.vehicle.driveMode === 'EV' || hudStore.vehicle.driveMode === 'TOWN') {
                          hudStore.vehicle.driveMode = 'NORMAL';
                        }
                      }
                    }
                  }}
                  class="relative flex flex-col gap-1.5 rounded-xl border p-2 text-left transition-colors {(cfg.speedo.models[speedoVehTab] ?? availableSpeedoModels[0]) === modelId
                    ? 'border-cyan/60 bg-cyan/12'
                    : 'border-white/[0.08] bg-white/[0.025] hover:border-white/20 hover:bg-white/[0.06]'}"
                >
                  {#if (cfg.speedo.models[speedoVehTab] ?? availableSpeedoModels[0]) === modelId}
                    <span class="absolute right-2 top-2 flex h-4 w-4 items-center justify-center rounded-full bg-cyan text-canvas">
                      <PulseIcon name="check" size={10} />
                    </span>
                  {/if}
                  <div class="pointer-events-none flex h-[56px] w-full items-center justify-center overflow-hidden rounded-lg bg-black/30 px-2">
                    <SpeedoModelThumb
                      model={modelId}
                      active={(cfg.speedo.models[speedoVehTab] ?? availableSpeedoModels[0]) === modelId}
                    />
                  </div>
                  <div class="px-0.5">
                    <div class="text-[11.5px] font-semibold {(cfg.speedo.models[speedoVehTab] ?? availableSpeedoModels[0]) === modelId ? 'text-cyan' : 'text-ink'}">
                      {hudStore.t(`speedo.model_${modelId}`)}
                    </div>
                    <div class="truncate text-[10px] text-muted">
                      {hudStore.t(`speedo.model_${modelId}_desc`)}
                    </div>
                  </div>
                </button>
              {/each}
            </div>
          {:else}
            <div class="flex flex-col items-center justify-center gap-2 rounded-xl border border-dashed border-white/[0.12] bg-white/[0.02] px-4 py-6 text-center">
              <div class="flex h-9 w-9 items-center justify-center rounded-full bg-white/[0.06] text-secondary">
                <PulseIcon name={speedoVehIcons[speedoVehTab]} size={18} />
              </div>
              <div class="flex items-center gap-2">
                <span class="text-[12px] font-semibold text-ink">
                  {hudStore.t(`speedo.no_models_${speedoVehTab}`)}
                </span>
                <span class="rounded bg-white/[0.08] px-1.5 py-0.5 text-[9.5px] font-semibold uppercase tracking-wider text-muted">
                  {hudStore.t('speedo.coming_soon')}
                </span>
              </div>
              <p class="max-w-[360px] text-[10.5px] leading-snug text-muted">
                {hudStore.t('speedo.no_models_hint')}
              </p>
            </div>
          {/if}
        </div>

        <!-- Finish, Needle, Ticks, Number Font, Scale & Opacity -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="py-2.5 space-y-2">
            <div class="flex items-center justify-between">
              <span class="text-[12px] font-medium text-ink">{hudStore.t('speedo.finish')}</span>
              <span class="text-[10px] tabular-nums text-muted">{SPEEDO_FINISHES.length}</span>
            </div>
            <div class="grid grid-cols-3 gap-1.5">
              {#each SPEEDO_FINISHES as fin}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.speedo.finish = fin)}
                  class="flex h-[30px] items-center gap-2 rounded-[7px] border px-2.5 text-left text-[10.5px] font-medium transition-colors {cfg.speedo.finish === fin
                    ? 'border-cyan/55 bg-cyan/18 text-cyan'
                    : 'border-white/[0.08] bg-white/[0.03] text-secondary hover:border-white/20 hover:text-ink'}"
                >
                  <span
                    class="h-2.5 w-2.5 shrink-0 rounded-full border border-white/25"
                    style="background: {SPEEDO_FINISH_SWATCH[fin] ?? '#1a202c'};"
                  ></span>
                  <span class="truncate">{hudStore.t(`speedo.v_${fin}`)}</span>
                </button>
              {/each}
            </div>
          </div>

          <div class="flex items-center justify-between gap-3 py-2.5">
            <div class="min-w-0">
              <div class="text-[12px] font-medium text-ink">{hudStore.t('speedo.tft_theme')}</div>
              {#if !speedoSupportsTftTheme}
                <div class="text-[10px] leading-tight text-muted">{hudStore.t('speedo.no_tft_theme_note')}</div>
              {/if}
            </div>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each SPEEDO_TFT_THEMES as tm}
                <button
                  type="button"
                  disabled={!speedoSupportsTftTheme}
                  title={!speedoSupportsTftTheme ? hudStore.t('speedo.no_tft_theme_note') : undefined}
                  onclick={() => {
                    if (speedoSupportsTftTheme) {
                      settingsStore.draft.speedo.tftTheme = tm;
                    }
                  }}
                  class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[10.5px] font-medium transition-colors {!speedoSupportsTftTheme
                    ? 'cursor-not-allowed text-muted opacity-35'
                    : (cfg.speedo.tftTheme ?? 'auto') === tm
                      ? 'bg-cyan/20 text-cyan'
                      : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(`speedo.tft_${tm}`)}
                </button>
              {/each}
            </div>
          </div>

          <div class="flex items-center justify-between gap-3 py-2.5">
            <div class="min-w-0">
              <div class="text-[12px] font-medium text-ink">{hudStore.t('speedo.needle')}</div>
              {#if !speedoHasNeedle}
                <div class="text-[10px] leading-tight text-muted">{hudStore.t('speedo.no_needle_note')}</div>
              {:else if !speedoSupportsGlow}
                <div class="text-[10px] leading-tight text-muted">{hudStore.t('speedo.no_glow_note')}</div>
              {/if}
            </div>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each SPEEDO_NEEDLES as n}
                <button
                  type="button"
                  disabled={!speedoHasNeedle || (!speedoSupportsGlow && n === 'glow')}
                  title={!speedoHasNeedle
                    ? hudStore.t('speedo.no_needle_note')
                    : !speedoSupportsGlow && n === 'glow'
                      ? hudStore.t('speedo.no_glow_note')
                      : undefined}
                  onclick={() => {
                    if (speedoHasNeedle && (speedoSupportsGlow || n !== 'glow')) {
                      settingsStore.draft.speedo.needle = n;
                    }
                  }}
                  class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[10.5px] font-medium transition-colors {!speedoHasNeedle || (!speedoSupportsGlow && n === 'glow')
                    ? 'cursor-not-allowed text-muted opacity-35'
                    : (speedoSupportsGlow ? cfg.speedo.needle : cfg.speedo.needle === 'glow' ? 'default' : cfg.speedo.needle) === n
                      ? 'bg-cyan/20 text-cyan'
                      : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(`speedo.n_${n}`)}
                </button>
              {/each}
            </div>
          </div>

          <div class="flex items-center justify-between gap-3 py-2.5">
            <span class="shrink-0 text-[12px] font-medium text-ink">{hudStore.t('speedo.ticks')}</span>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each SPEEDO_TICKS as tk}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.speedo.ticks = tk)}
                  class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[10.5px] font-medium transition-colors {cfg.speedo.ticks === tk
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(`speedo.t_${tk}`)}
                </button>
              {/each}
            </div>
          </div>

          <div class="py-2.5 space-y-2">
            <div class="flex items-center justify-between">
              <span class="text-[12px] font-medium text-ink">{hudStore.t('speedo.num_font')}</span>
              <span class="text-[10px] tabular-nums text-muted">{SPEEDO_NUM_FONTS.length}</span>
            </div>
            <div class="grid grid-cols-5 gap-1.5">
              {#each SPEEDO_NUM_FONTS as nf}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.speedo.numFont = nf)}
                  class="flex h-[30px] items-center justify-center overflow-hidden rounded-[7px] border px-1.5 font-medium transition-colors {cfg.speedo.numFont === nf
                    ? 'border-cyan/55 bg-cyan/18 text-cyan'
                    : 'border-white/[0.08] bg-white/[0.03] text-secondary hover:border-white/20 hover:text-ink'}"
                  style="font-family: {SPEEDO_FONT_CSS[nf]}; font-size: {numFontPreviewPx(nf)};"
                >
                  <span class="truncate leading-none">{hudStore.t(`speedo.f_${nf}`)}</span>
                </button>
              {/each}
            </div>
          </div>

          <div class="py-2.5 space-y-2">
            <div class="flex items-center justify-between">
              <span class="text-[12px] font-medium text-ink">{hudStore.t('speedo.clock_font')}</span>
              <span class="text-[10px] tabular-nums text-muted">{SPEEDO_NUM_FONTS.length}</span>
            </div>
            <div class="grid grid-cols-3 gap-1.5">
              {#each SPEEDO_NUM_FONTS as cf}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.speedo.clockFont = cf)}
                  class="flex h-[30px] items-center justify-between gap-1.5 rounded-[7px] border px-2.5 text-left transition-colors {(cfg.speedo.clockFont ?? 'digital') === cf
                    ? 'border-cyan/55 bg-cyan/18 text-cyan'
                    : 'border-white/[0.08] bg-white/[0.03] text-secondary hover:border-white/20 hover:text-ink'}"
                >
                  <span class="truncate text-[10px] font-medium opacity-80">{hudStore.t(`speedo.f_${cf}`)}</span>
                  <span
                    class="shrink-0 font-bold tabular-nums leading-none"
                    style="font-family: {SPEEDO_FONT_CSS[cf]}; font-size: {clockFontPreviewPx(cf)};"
                  >
                    22:25
                  </span>
                </button>
              {/each}
            </div>
          </div>

          <SliderRow
            inline={true}
            label={hudStore.t('fields.scale')}
            value={cfg.clusters.speedo.scale}
            min={0.6}
            max={1.6}
            step={0.05}
            displayValue={`${Math.round(cfg.clusters.speedo.scale * 100)}%`}
            onchange={(v) => settingsStore.updateClusterScale('speedo', v)}
          />

          <SliderRow
            inline={true}
            label={hudStore.t('fields.opacity')}
            value={cfg.clusters.speedo.opacity}
            min={0.2}
            max={1.0}
            step={0.05}
            displayValue={`${Math.round(cfg.clusters.speedo.opacity * 100)}%`}
            onchange={(v) => (settingsStore.draft.clusters.speedo.opacity = v)}
          />
        </div>

        <!-- Speedometer Parts -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="py-2 text-[11px] font-semibold uppercase tracking-wider text-muted">
            {hudStore.t('speedo.parts')}
          </div>
          <ToggleRow
            label={hudStore.t('speedo.show_rpm')}
            description={hudStore.t('speedo.show_rpm_desc')}
            checked={cfg.speedo.showRpm}
            onchange={(v) => (settingsStore.draft.speedo.showRpm = v)}
          />
          <ToggleRow
            label={hudStore.t('speedo.show_fuel')}
            description={hudStore.t('speedo.show_fuel_desc')}
            checked={cfg.speedo.showFuel}
            onchange={(v) => (settingsStore.draft.speedo.showFuel = v)}
          />
          <ToggleRow
            label={hudStore.t('speedo.show_gear')}
            description={hudStore.t('speedo.show_gear_desc')}
            checked={cfg.speedo.showGear}
            onchange={(v) => (settingsStore.draft.speedo.showGear = v)}
          />
          <ToggleRow
            label={hudStore.t('speedo.show_lamps')}
            description={hudStore.t('speedo.show_lamps_desc')}
            checked={cfg.speedo.showLamps}
            onchange={(v) => (settingsStore.draft.speedo.showLamps = v)}
          />
          {#if selectedSpeedoModel === 'miata'}
            <ToggleRow
              label={hudStore.t('speedo.show_pod_temp')}
              description={hudStore.t('speedo.show_pod_temp_desc')}
              checked={cfg.clusters.podTemp.hidden !== true}
              onchange={(v) => (settingsStore.draft.clusters.podTemp.hidden = !v)}
            />
          {/if}
          <ToggleRow
            label={hudStore.t('speedo.glow')}
            description={speedoSupportsGlow ? hudStore.t('speedo.glow_desc') : hudStore.t('speedo.no_glow_note')}
            checked={speedoSupportsGlow ? cfg.speedo.glow : false}
            disabled={!speedoSupportsGlow}
            onchange={(v) => (settingsStore.draft.speedo.glow = v)}
          />
        </div>

        <!-- Units, Fuel Readout, Clock & Telemetry Features -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="flex items-center justify-between gap-3 py-2.5">
            <span class="shrink-0 text-[12px] font-medium text-ink">{hudStore.t('speedo.units')}</span>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each [['kmh', 'speedo.unit_kmh'], ['mph', 'speedo.unit_mph']] as const as [val, key]}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.speedo.unit = val)}
                  class="whitespace-nowrap rounded-[6px] px-3 py-1 text-[10.5px] font-medium transition-colors {cfg.speedo.unit === val
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(key)}
                </button>
              {/each}
            </div>
          </div>

          <div class="flex items-center justify-between gap-3 py-2.5">
            <span class="shrink-0 text-[12px] font-medium text-ink">{hudStore.t('speedo.fuel_display')}</span>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each [['percent', 'speedo.fuel_percent'], ['range', 'speedo.fuel_range']] as const as [val, key]}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.speedo.fuelDisplay = val)}
                  class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[10.5px] font-medium transition-colors {cfg.speedo.fuelDisplay === val
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(key)}
                </button>
              {/each}
            </div>
          </div>

          <div class="flex items-center justify-between gap-3 py-2.5">
            <div class="min-w-0">
              <div class="text-[12px] font-medium text-ink">{hudStore.t('fields.clock_mode')}</div>
              <div class="text-[10.5px] text-muted">{hudStore.t('fields.clock_mode_desc')}</div>
            </div>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each [['game', 'fields.clock_game'], ['real', 'fields.clock_real']] as const as [val, key]}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.clockMode = val)}
                  class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[10.5px] font-medium transition-colors {(cfg.clockMode ?? 'game') === val
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(key)}
                </button>
              {/each}
            </div>
          </div>

          <ToggleRow
            label={hudStore.t('speedo.shift_light')}
            description={speedoSupportsGlow ? hudStore.t('speedo.shift_light_desc') : hudStore.t('speedo.no_glow_note')}
            checked={speedoSupportsGlow ? cfg.speedo.shiftLight : false}
            disabled={!speedoSupportsGlow}
            onchange={(v) => (settingsStore.draft.speedo.shiftLight = v)}
          />
          <ToggleRow
            label={hudStore.t('speedo.crash_pulse')}
            description={hudStore.t('speedo.crash_pulse_desc')}
            checked={cfg.speedo.crashPulse}
            onchange={(v) => (settingsStore.draft.speedo.crashPulse = v)}
          />
          <ToggleRow
            label={hudStore.t('speedo.trip_pops')}
            description={hudStore.t('speedo.trip_pops_desc')}
            checked={cfg.speedo.tripPops}
            onchange={(v) => (settingsStore.draft.speedo.tripPops = v)}
          />
          <ToggleRow
            label={hudStore.t('speedo.odometer')}
            description={hudStore.t('speedo.odometer_desc')}
            checked={cfg.speedo.odometer}
            onchange={(v) => (settingsStore.draft.speedo.odometer = v)}
          />
          <ToggleRow
            label={hudStore.t('speedo.show_nitro_label')}
            description={hudStore.t('speedo.show_nitro_label_desc')}
            checked={cfg.speedo.showNitroLabel === true}
            onchange={(v) => (settingsStore.draft.speedo.showNitroLabel = v)}
          />
        </div>

      {:else if activeTab === 'minimap'}
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="flex items-center justify-between gap-3 py-2.5">
            <span class="shrink-0 text-[12px] font-medium text-ink">{hudStore.t('minimap.shape')}</span>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each MINIMAP_SHAPES as s}
                <button
                  type="button"
                  onclick={() => settingsStore.setMinimapShape(s)}
                  class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[10.5px] font-medium transition-colors {(cfg.minimap.shape ?? 'circle') === s
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(`minimap.shape_${s}`)}
                </button>
              {/each}
            </div>
          </div>

          <div class="flex items-center justify-between gap-3 py-2.5">
            <span class="shrink-0 text-[12px] font-medium text-ink">{hudStore.t('minimap.visibility')}</span>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each minimapModes as mode}
                <button
                  type="button"
                  onclick={() => settingsStore.setMinimapVisibility(mode.value)}
                  class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[10.5px] font-medium transition-colors {cfg.minimap.visibility === mode.value
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(mode.labelKey)}
                </button>
              {/each}
            </div>
          </div>

          <SliderRow
            inline={true}
            label={hudStore.t('minimap.size')}
            value={cfg.minimap.height}
            min={0.10}
            max={0.32}
            step={0.004}
            displayValue={`${Math.round(cfg.minimap.height * 100)}%`}
            onchange={(v) => settingsStore.updateMinimapRect({ height: v })}
          />

          {#if (cfg.minimap.shape ?? 'circle') !== 'circle'}
            <SliderRow
              inline={true}
              label={hudStore.t('minimap.radius')}
              value={cfg.minimap.borderRadius ?? 12}
              min={0}
              max={24}
              step={1}
              displayValue={`${Math.round(cfg.minimap.borderRadius ?? 12)}px`}
              onchange={(v) => settingsStore.setMinimapBorderRadius(v)}
            />
          {/if}
        </div>

        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <ToggleRow
            label={hudStore.t('minimap.show_compass')}
            description={hudStore.t('minimap.show_compass_desc')}
            checked={cfg.minimap.showCompass}
            onchange={(v) => (settingsStore.draft.minimap.showCompass = v)}
          />
          <ToggleRow
            label={hudStore.t('minimap.show_waypoint_pin')}
            description={hudStore.t('minimap.show_waypoint_pin_desc')}
            checked={cfg.minimap.showWaypointPin}
            onchange={(v) => (settingsStore.draft.minimap.showWaypointPin = v)}
          />
          <ToggleRow
            label={hudStore.t('minimap.show_street')}
            description={hudStore.t('minimap.show_street_desc')}
            checked={cfg.minimap.showStreet}
            onchange={(v) => (settingsStore.draft.minimap.showStreet = v)}
          />
          {#if (cfg.compassBar?.visibility ?? 'foot') !== 'hidden' && (cfg.minimap.showCompass || cfg.minimap.showStreet)}
            <div class="py-2 text-[10.5px] leading-snug text-cyan/85">
              {hudStore.t('editor.compass_dedupe_note')}
            </div>
          {/if}
          <ToggleRow
            label={hudStore.t('minimap.show_frame')}
            checked={cfg.minimap.showFrame}
            onchange={(v) => (settingsStore.draft.minimap.showFrame = v)}
          />
          {#if cfg.minimap.showFrame}
            <SliderRow
              inline={true}
              label={hudStore.t('minimap.frame_opacity')}
              value={cfg.minimap.frameOpacity}
              min={0.2}
              max={1.0}
              step={0.05}
              displayValue={`${Math.round(cfg.minimap.frameOpacity * 100)}%`}
              onchange={(v) => (settingsStore.draft.minimap.frameOpacity = v)}
            />
          {/if}
          <ToggleRow
            label={hudStore.t('minimap.vitals_on_map')}
            description={hudStore.t('minimap.vitals_on_map_desc')}
            checked={cfg.minimap.vitalsOnMap}
            onchange={(v) => (settingsStore.draft.minimap.vitalsOnMap = v)}
          />
        </div>

        <!-- Top Compass & Street Bar -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="flex items-center justify-between py-2.5">
            <div class="flex items-center gap-2">
              <span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-[7px] bg-cyan/15 text-cyan">
                <PulseIcon name="compass" size={13} />
              </span>
              <div>
                <div class="text-[12px] font-medium text-ink">{hudStore.t('compass.title')}</div>
                <div class="text-[10.5px] text-muted">{hudStore.t('compass.desc')}</div>
              </div>
            </div>
          </div>

          <div class="flex items-center justify-between gap-3 py-2.5">
            <span class="shrink-0 text-[12px] font-medium text-ink">{hudStore.t('compass.visibility')}</span>
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each (['always', 'foot', 'vehicle', 'hidden'] as const) as cm}
                <button
                  type="button"
                  onclick={() => (settingsStore.draft.compassBar.visibility = cm)}
                  class="whitespace-nowrap rounded-[6px] px-2 py-1 text-[10.5px] font-medium transition-colors {(cfg.compassBar?.visibility ?? 'foot') === cm
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(`compass.vis_${cm}`)}
                </button>
              {/each}
            </div>
          </div>

          {#if (cfg.compassBar?.visibility ?? 'foot') === 'always'}
            <div class="flex items-center justify-between gap-3 py-2.5">
              <div class="min-w-0">
                <div class="text-[12px] font-medium text-ink">{hudStore.t('compass.always_mode')}</div>
                <div class="text-[10.5px] text-muted">{hudStore.t('compass.always_mode_desc')}</div>
              </div>
              <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
                {#each (['auto', 'foot', 'vehicle'] as const) as am}
                  <button
                    type="button"
                    onclick={() => (settingsStore.draft.compassBar.alwaysMode = am)}
                    class="whitespace-nowrap rounded-[6px] px-2 py-1 text-[10.5px] font-medium transition-colors {(cfg.compassBar?.alwaysMode ?? 'auto') === am
                      ? 'bg-cyan/20 text-cyan'
                      : 'text-secondary hover:text-ink'}"
                  >
                    {hudStore.t(`compass.always_${am}`)}
                  </button>
                {/each}
              </div>
            </div>
          {/if}

          {#if (cfg.compassBar?.visibility ?? 'foot') !== 'hidden'}
            {#if (cfg.compassBar?.visibility ?? 'foot') === 'vehicle' || ((cfg.compassBar?.visibility ?? 'foot') === 'always' && (cfg.compassBar?.alwaysMode ?? 'auto') !== 'foot')}
              <div class="flex items-center justify-between gap-3 py-2.5">
                <span class="shrink-0 text-[12px] font-medium text-ink">{hudStore.t('compass.style')}</span>
                <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
                  {#each (['tape', 'minimal', 'pill', 'tactical'] as const) as cs}
                    <button
                      type="button"
                      onclick={() => (settingsStore.draft.compassBar.style = cs)}
                      class="whitespace-nowrap rounded-[6px] px-2.5 py-1 text-[10.5px] font-medium transition-colors {(cfg.compassBar?.style ?? 'tape') === cs
                        ? 'bg-cyan/20 text-cyan'
                        : 'text-secondary hover:text-ink'}"
                    >
                      {hudStore.t(`compass.style_${cs}`)}
                    </button>
                  {/each}
                </div>
              </div>
            {/if}

            <ToggleRow
              label={hudStore.t('compass.show_street')}
              checked={cfg.compassBar.showStreet}
              onchange={(v) => (settingsStore.draft.compassBar.showStreet = v)}
            />
            <ToggleRow
              label={hudStore.t('compass.show_crossing')}
              checked={cfg.compassBar.showCrossing}
              onchange={(v) => (settingsStore.draft.compassBar.showCrossing = v)}
            />
            <ToggleRow
              label={hudStore.t('compass.show_zone')}
              checked={cfg.compassBar.showZone}
              onchange={(v) => (settingsStore.draft.compassBar.showZone = v)}
            />
            <ToggleRow
              label={hudStore.t('compass.show_degrees')}
              checked={cfg.compassBar.showDegrees}
              onchange={(v) => (settingsStore.draft.compassBar.showDegrees = v)}
            />

            {#if (cfg.compassBar?.visibility ?? 'foot') === 'foot' || ((cfg.compassBar?.visibility ?? 'foot') === 'always' && (cfg.compassBar?.alwaysMode ?? 'auto') !== 'vehicle')}
              <SliderRow
                inline={true}
                label={hudStore.t('compass.foot_scale')}
                value={cfg.clusters.compassFoot.scale}
                min={0.6}
                max={1.6}
                step={0.05}
                displayValue={`${Math.round(cfg.clusters.compassFoot.scale * 100)}%`}
                onchange={(v) => settingsStore.updateClusterScale('compassFoot', v)}
              />
              <SliderRow
                inline={true}
                label={hudStore.t('compass.foot_opacity')}
                value={cfg.clusters.compassFoot.opacity}
                min={0.2}
                max={1.0}
                step={0.05}
                displayValue={`${Math.round(cfg.clusters.compassFoot.opacity * 100)}%`}
                onchange={(v) => (settingsStore.draft.clusters.compassFoot.opacity = v)}
              />
            {/if}

            {#if (cfg.compassBar?.visibility ?? 'foot') === 'vehicle' || ((cfg.compassBar?.visibility ?? 'foot') === 'always' && (cfg.compassBar?.alwaysMode ?? 'auto') !== 'foot')}
              <SliderRow
                inline={true}
                label={hudStore.t('compass.veh_scale')}
                value={cfg.clusters.compass.scale}
                min={0.6}
                max={1.6}
                step={0.05}
                displayValue={`${Math.round(cfg.clusters.compass.scale * 100)}%`}
                onchange={(v) => settingsStore.updateClusterScale('compass', v)}
              />
              <SliderRow
                inline={true}
                label={hudStore.t('compass.veh_opacity')}
                value={cfg.clusters.compass.opacity}
                min={0.2}
                max={1.0}
                step={0.05}
                displayValue={`${Math.round(cfg.clusters.compass.opacity * 100)}%`}
                onchange={(v) => (settingsStore.draft.clusters.compass.opacity = v)}
              />
            {/if}
          {/if}
        </div>

        <p class="px-1 text-[10.5px] leading-snug text-muted">
          {hudStore.t('minimap.drag_tip')}
        </p>

      {:else if activeTab === 'visual'}
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="flex items-center justify-between">
            <span class="text-[12px] font-medium text-ink">{hudStore.t('fields.style')}</span>
            <span class="text-[10px] tabular-nums text-cyan">{HUD_STYLES.length} styles</span>
          </div>

          <div class="grid gap-1.5 {wide ? 'grid-cols-5' : 'grid-cols-4'}">
            {#each HUD_STYLES as styleId}
              <button
                type="button"
                onclick={() => (settingsStore.draft.style = styleId)}
                class="relative flex flex-col items-center justify-between gap-1 rounded-xl border px-1 py-2 transition-colors {cfg.style === styleId
                  ? 'border-cyan/60 bg-cyan/15'
                  : 'border-white/[0.08] bg-white/[0.03] hover:border-white/20 hover:bg-white/[0.07]'}"
              >
                {#if cfg.style === styleId}
                  <span class="absolute right-1 top-1 flex h-3.5 w-3.5 items-center justify-center rounded-full bg-cyan text-canvas">
                    <PulseIcon name="check" size={9} />
                  </span>
                {/if}
                <div class="pointer-events-none flex h-[42px] w-full items-center justify-center overflow-hidden">
                  <div class={styleId === 'bars' ? 'scale-[0.50]' : styleId === 'gauges' || styleId === 'pills' ? 'scale-[0.60]' : 'scale-[0.74]'}>
                    <StatusShape style={styleId} value={72} color={cfg.accentColor || '#6be6ff'}>
                      {#snippet icon()}
                        <PulseIcon name="heart" size={17} />
                      {/snippet}
                    </StatusShape>
                  </div>
                </div>
                <span class="text-[10px] font-medium leading-none {cfg.style === styleId ? 'text-cyan' : 'text-secondary'}">
                  {hudStore.t(`fields.style_${styleId}`)}
                </span>
              </button>
            {/each}
          </div>
        </div>

        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="flex items-center justify-between gap-4 py-2.5">
            <div class="flex min-w-0 items-center gap-2.5">
              <span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-[7px] bg-cyan/15 text-cyan">
                <PulseIcon name="globe" size={13} />
              </span>
              <div class="min-w-0">
                <div class="text-[12px] font-medium text-ink">{hudStore.t('fields.language')}</div>
                <div class="truncate text-[10.5px] text-muted">{hudStore.t('fields.language_desc')}</div>
              </div>
            </div>
            <div bind:this={visualLangDropdownEl} class="relative shrink-0">
              <button
                type="button"
                onclick={() => {
                  visualLangMenuOpen = !visualLangMenuOpen;
                  langMenuOpen = false;
                }}
                class="flex h-[30px] w-[206px] items-center justify-between gap-2 rounded-[8px] border px-2.5 text-[11px] font-medium transition-colors {visualLangMenuOpen
                  ? 'border-cyan/50 bg-white/[0.08] text-ink'
                  : 'border-white/[0.10] bg-white/[0.04] text-ink hover:border-white/20 hover:bg-white/[0.07]'}"
              >
                <span class="flex min-w-0 items-center gap-2">
                  <span class="inline-flex shrink-0 items-center justify-center rounded-[5px] bg-cyan/18 px-1.5 py-[1px] font-mono text-[9.5px] font-bold uppercase tracking-wide text-cyan">
                    {activeLocaleMeta.shortLabel}
                  </span>
                  <span class="truncate">{activeLocaleMeta.nativeName}</span>
                </span>
                <PulseIcon
                  name="chevron-down"
                  size={12}
                  class="shrink-0 text-muted transition-transform duration-150 {visualLangMenuOpen ? 'rotate-180 text-cyan' : ''}"
                />
              </button>

              {#if visualLangMenuOpen}
                <div
                  class="pulse-scroll absolute right-0 top-[calc(100%+4px)] z-40 max-h-[210px] w-[206px] overflow-y-auto rounded-[10px] border border-white/[0.12] p-1"
                  style="background: rgba(11, 14, 20, 0.98);"
                >
                  {#each SUPPORTED_LOCALES as loc (loc.code)}
                    <button
                      type="button"
                      onclick={() => switchUiLang(loc.code)}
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
          </div>

          <SliderRow
            inline={true}
            label={hudStore.t('fields.global_opacity')}
            value={cfg.globalOpacity}
            min={0.2}
            max={1.0}
            step={0.05}
            displayValue={`${Math.round(cfg.globalOpacity * 100)}%`}
            onchange={(v) => (settingsStore.draft.globalOpacity = v)}
          />
          <ToggleRow
            label={hudStore.t('fields.cinematic_mode')}
            description={hudStore.t('fields.cinematic_desc')}
            checked={cfg.cinematicMode}
            onchange={(v) => {
              settingsStore.draft.cinematicMode = v;
              if (isFiveM) {
                void fetchNui('previewCinematic', { enabled: v });
              }
            }}
          />
          <ToggleRow
            label={hudStore.t('fields.letterbox')}
            description={hudStore.t('fields.letterbox_desc')}
            checked={cfg.cinematicLetterbox}
            onchange={(v) => (settingsStore.draft.cinematicLetterbox = v)}
          />
          <ToggleRow
            label={hudStore.t('fields.vignette')}
            description={hudStore.t('fields.vignette_desc')}
            checked={cfg.vignette !== false}
            onchange={(v) => (settingsStore.draft.vignette = v)}
          />
        </div>

        <!-- Lightweight Synthesized WebAudio Feedback -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-1 divide-y divide-white/[0.06]">
          <div class="flex items-center justify-between gap-3 py-2.5">
            <div class="flex min-w-0 items-center gap-2.5">
              <span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-[7px] bg-cyan/15 text-cyan">
                <PulseIcon name="volume" size={13} />
              </span>
              <div class="min-w-0">
                <div class="text-[12px] font-medium text-ink">{hudStore.t('audio.title')}</div>
                <div class="truncate text-[10.5px] text-muted">{hudStore.t('audio.desc')}</div>
              </div>
            </div>
            <button
              type="button"
              role="switch"
              aria-checked={cfg.audio.enabled}
              aria-label={hudStore.t('audio.title')}
              onclick={() => (settingsStore.draft.audio.enabled = !cfg.audio.enabled)}
              class="relative inline-flex h-[20px] w-[36px] shrink-0 items-center rounded-full transition-colors {cfg.audio.enabled
                ? 'bg-cyan'
                : 'bg-white/[0.14]'}"
            >
              <span
                class="inline-block h-[14px] w-[14px] rounded-full bg-canvas transition-transform {cfg.audio.enabled
                  ? 'translate-x-[19px]'
                  : 'translate-x-[3px]'}"
              ></span>
            </button>
          </div>

          {#if cfg.audio.enabled}
            <SliderRow
              inline={true}
              label={hudStore.t('audio.volume')}
              value={cfg.audio.volume}
              min={0.05}
              max={1.0}
              step={0.05}
              displayValue={`${Math.round(cfg.audio.volume * 100)}%`}
              onchange={(v) => (settingsStore.draft.audio.volume = v)}
            />

            {#each ([
              ['blinker', 'audio.blinker', 'audio.blinker_desc'],
              ['seatbelt', 'audio.seatbelt', 'audio.seatbelt_desc'],
              ['doorOpen', 'audio.door_open', 'audio.door_open_desc'],
              ['lowFuel', 'audio.low_fuel', 'audio.low_fuel_desc'],
              ['stall', 'audio.stall', 'audio.stall_desc'],
            ] as const) as [field, lblKey, descKey]}
              <div class="flex items-center justify-between gap-2 py-2">
                <div class="min-w-0 flex-1">
                  <div class="text-[12px] font-medium text-ink">{hudStore.t(lblKey)}</div>
                  <div class="truncate text-[10.5px] text-muted">{hudStore.t(descKey)}</div>
                </div>
                <button
                  type="button"
                  onclick={() => playAudioSample(field as PulseAudioSample, cfg.audio.volume)}
                  class="shrink-0 rounded-[6px] bg-white/[0.06] px-2 py-1 text-[10px] font-semibold text-secondary transition-colors hover:bg-cyan/15 hover:text-cyan"
                >
                  {hudStore.t('audio.test')}
                </button>
                <button
                  type="button"
                  role="switch"
                  aria-checked={cfg.audio[field]}
                  aria-label={hudStore.t(lblKey)}
                  onclick={() => (settingsStore.draft.audio[field] = !cfg.audio[field])}
                  class="relative inline-flex h-[20px] w-[36px] shrink-0 items-center rounded-full transition-colors {cfg.audio[field]
                    ? 'bg-cyan'
                    : 'bg-white/[0.14]'}"
                >
                  <span
                    class="inline-block h-[14px] w-[14px] rounded-full bg-canvas transition-transform {cfg.audio[field]
                      ? 'translate-x-[19px]'
                      : 'translate-x-[3px]'}"
                  ></span>
                </button>
              </div>
            {/each}
          {/if}
        </div>

      {:else if activeTab === 'vehcontrol'}
        <!-- Live Interactive Vehicle Control Menu Preview -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="flex flex-wrap items-center justify-between gap-2">
            <div>
              <div class="flex items-center gap-2">
                <span class="text-[12px] font-medium text-ink">{hudStore.t('vehcontrol.title')}</span>
                <kbd class="rounded border border-cyan/30 bg-cyan/12 px-1.5 py-[1px] font-mono text-[9.5px] font-semibold text-cyan">
                  {carControlLiveKey || hudStore.t('vehcontrol.keybinds_unbound')}
                </kbd>
              </div>
              <p class="mt-0.5 text-[10.5px] leading-snug text-muted">{hudStore.t('vehcontrol.subtitle')}</p>
            </div>

            <div class="inline-flex rounded-[8px] bg-white/[0.05] p-[2px]">
              {#each ([
                ['car', 'vehcontrol.preview_car'],
                ['boat', 'vehcontrol.preview_boat'],
                ['air', 'vehcontrol.preview_air'],
                ['passenger', 'vehcontrol.preview_passenger'],
              ] as const) as [pid, lblKey]}
                <button
                  type="button"
                  onclick={() => selectVehPreviewPreset(pid)}
                  class="rounded-[6px] px-2 py-1 text-[10px] font-semibold transition-colors {vehPreviewPreset === pid
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-muted hover:text-ink'}"
                >
                  {hudStore.t(lblKey)}
                </button>
              {/each}
            </div>
          </div>

          <div
            bind:clientWidth={vehPreviewHostW}
            class="flex min-h-[118px] w-full items-center justify-center overflow-hidden rounded-lg border border-white/[0.07] p-3"
            style="background: linear-gradient(155deg, rgba(16, 23, 36, 0.92) 0%, rgba(9, 13, 21, 0.96) 100%);"
          >
            <div
              class="relative shrink-0"
              style="width: {vehPreviewDockW > 0 ? `${Math.ceil(vehPreviewDockW * vehPreviewScale)}px` : '100%'}; height: {vehPreviewDockH > 0 ? `${Math.ceil(vehPreviewDockH * vehPreviewScale)}px` : '92px'};"
            >
              <div
                bind:offsetWidth={vehPreviewDockW}
                bind:offsetHeight={vehPreviewDockH}
                class="absolute top-0 left-0 w-max origin-top-left"
                style="transform: scale({vehPreviewScale});"
              >
                <VehicleControlsMenu
                  open={true}
                  inline={true}
                  stateData={vehPreviewState}
                  config={cfg.vehicleMenu}
                  onPreviewAction={handleVehPreviewAction}
                />
              </div>
            </div>
          </div>
          <div class="text-[10px] text-muted">{hudStore.t('vehcontrol.shortcut_hint')}</div>
        </div>

        <!-- Sizing & Surface Controls -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="text-[12px] font-medium text-ink">{hudStore.t('vehcontrol.sizing')}</div>
          <SliderRow
            inline={true}
            label={hudStore.t('vehcontrol.scale')}
            value={cfg.vehicleMenu.scale}
            min={0.75}
            max={1.35}
            step={0.05}
            displayValue={`${Math.round(cfg.vehicleMenu.scale * 100)}%`}
            onchange={(v) => (settingsStore.draft.vehicleMenu.scale = v)}
          />
          <SliderRow
            inline={true}
            label={hudStore.t('vehcontrol.bg_opacity')}
            value={cfg.vehicleMenu.bgOpacity}
            min={0.2}
            max={1.0}
            step={0.05}
            displayValue={`${Math.round(cfg.vehicleMenu.bgOpacity * 100)}%`}
            onchange={(v) => (settingsStore.draft.vehicleMenu.bgOpacity = v)}
          />
        </div>

        <!-- 6 Theme Colors (Background, Button, Icon, Inactive LED, Off LED, On LED) -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="flex items-center justify-between gap-2">
            <span class="text-[12px] font-medium text-ink">{hudStore.t('vehcontrol.colors')}</span>
            <button
              type="button"
              onclick={resetVehicleMenuStyle}
              class="inline-flex items-center gap-1 rounded-md border border-white/[0.08] bg-white/[0.04] px-2 py-1 text-[10.5px] font-medium text-secondary transition-colors hover:border-bad/40 hover:bg-bad/15 hover:text-bad"
            >
              <PulseIcon name="reset" size={11} />
              {hudStore.t('vehcontrol.reset_style')}
            </button>
          </div>

          <div class="grid gap-1.5 {wide ? 'grid-cols-3' : 'grid-cols-2'}">
            {#each vehMenuColorItems as item}
              <div class="flex items-center justify-between gap-2 rounded-lg border border-white/[0.08] bg-white/[0.03] px-2.5 py-1.5 transition-colors hover:border-white/20 hover:bg-white/[0.07]">
                <div class="min-w-0">
                  <div class="truncate text-[11px] font-medium text-secondary">{hudStore.t(item.labelKey)}</div>
                  <div class="font-mono text-[9.5px] uppercase tabular-nums text-muted">{cfg.vehicleMenu[item.key]}</div>
                </div>
                <ColorPicker
                  value={cfg.vehicleMenu[item.key]}
                  onchange={(c) => (settingsStore.draft.vehicleMenu[item.key] = c)}
                  variant="swatch"
                  title={hudStore.t(item.labelKey)}
                  ariaLabel={`Pick ${hudStore.t(item.labelKey)}`}
                />
              </div>
            {/each}
          </div>
        </div>

        <!-- Live FiveM Keybinds (auto-synced from ox_lib RegisterKeyMapping -> 0.00ms idle) -->
        {#if hudStore.keybinds.length > 0}
          <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
            <div class="flex flex-wrap items-center justify-between gap-2">
              <div>
                <div class="flex items-center gap-2">
                  <span class="text-[12px] font-medium text-ink">{hudStore.t('vehcontrol.keybinds_title')}</span>
                  <span class="rounded bg-cyan/15 px-1.5 py-[1px] text-[9.5px] font-semibold text-cyan">
                    {hudStore.t('vehcontrol.keybinds_live')}
                  </span>
                </div>
                <p class="mt-0.5 text-[10.5px] leading-snug text-muted">{hudStore.t('vehcontrol.keybinds_hint')}</p>
              </div>
            </div>

            <div class="grid gap-1.5 {wide ? 'grid-cols-2' : 'grid-cols-1'}">
              {#each hudStore.keybinds as kb (kb.id)}
                <div class="flex items-center justify-between gap-2 rounded-lg border border-white/[0.07] bg-white/[0.025] px-2.5 py-1.5">
                  <span class="truncate text-[11px] font-medium text-secondary">{hudStore.t(kb.labelKey)}</span>
                  {#if kb.key}
                    <kbd class="shrink-0 rounded border border-cyan/35 bg-cyan/14 px-2 py-[2px] font-mono text-[10px] font-bold uppercase text-cyan">
                      {kb.key}
                    </kbd>
                  {:else}
                    <span class="shrink-0 rounded border border-white/[0.08] bg-white/[0.04] px-2 py-[2px] text-[10px] font-medium text-muted">
                      {hudStore.t('vehcontrol.keybinds_unbound')}
                    </span>
                  {/if}
                </div>
              {/each}
            </div>
          </div>
        {/if}

      {:else if activeTab === 'colors'}
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div>
            <div class="flex items-center gap-2">
              <span class="text-[12px] font-medium text-ink">{hudStore.t('colors.palettes')}</span>
              <span class="text-[10px] tabular-nums text-muted">{filteredPalettes.length}</span>
            </div>
            <p class="mt-0.5 text-[10.5px] leading-snug text-muted">{hudStore.t('colors.palettes_desc')}</p>
          </div>

          <div class="flex items-center justify-between gap-2">
            <div class="inline-flex shrink-0 rounded-[8px] bg-white/[0.06] p-[2px]">
              {#each paletteTabs as pt}
                <button
                  type="button"
                  onclick={() => setPaletteFilter(pt.id)}
                  class="whitespace-nowrap rounded-[6px] px-2 py-1 text-[10.5px] font-medium transition-colors {paletteFilter === pt.id
                    ? 'bg-cyan/20 text-cyan'
                    : 'text-secondary hover:text-ink'}"
                >
                  {hudStore.t(pt.labelKey)}
                </button>
              {/each}
            </div>

            {#if totalPalettePages > 1}
              <div class="inline-flex shrink-0 items-center gap-1 rounded-[8px] bg-white/[0.05] p-[2px]">
                <button
                  type="button"
                  onclick={() => (palettePage = Math.max(0, palettePage - 1))}
                  disabled={palettePage === 0}
                  aria-label="Previous page"
                  class="flex h-[22px] w-[22px] items-center justify-center rounded-[6px] text-secondary transition-colors hover:bg-white/[0.08] hover:text-ink disabled:cursor-not-allowed disabled:opacity-35 disabled:hover:bg-transparent"
                >
                  <PulseIcon name="chevron-down" size={12} class="rotate-90" />
                </button>
                <span class="min-w-[34px] text-center font-sans text-[10.5px] font-semibold tabular-nums text-secondary">
                  {palettePage + 1} / {totalPalettePages}
                </span>
                <button
                  type="button"
                  onclick={() => (palettePage = Math.min(totalPalettePages - 1, palettePage + 1))}
                  disabled={palettePage >= totalPalettePages - 1}
                  aria-label="Next page"
                  class="flex h-[22px] w-[22px] items-center justify-center rounded-[6px] text-secondary transition-colors hover:bg-white/[0.08] hover:text-ink disabled:cursor-not-allowed disabled:opacity-35 disabled:hover:bg-transparent"
                >
                  <PulseIcon name="chevron-down" size={12} class="-rotate-90" />
                </button>
              </div>
            {/if}
          </div>

          <div class="grid grid-cols-2 gap-1.5">
            {#each pagedPalettes as palette}
              <button
                type="button"
                onclick={() => settingsStore.applyPalette(palette.id)}
                class="flex items-center justify-between gap-2 rounded-lg border px-2.5 py-1.5 text-left transition-colors {activePaletteId === palette.id
                  ? 'border-cyan/55 bg-cyan/15 text-cyan'
                  : 'border-white/[0.08] bg-white/[0.03] text-secondary hover:border-white/20 hover:bg-white/[0.07]'}"
              >
                <span class="truncate text-[11px] font-medium">{hudStore.t(`colors.p_${palette.id}`)}</span>
                <span class="flex shrink-0 items-center gap-1">
                  <span class="h-2.5 w-2.5 rounded-full" style="background: {palette.accent};"></span>
                  <span class="h-2.5 w-2.5 rounded-full" style="background: {palette.indicators.health};"></span>
                  <span class="h-2.5 w-2.5 rounded-full" style="background: {palette.indicators.hunger};"></span>
                  <span class="h-2.5 w-2.5 rounded-full" style="background: {palette.indicators.thirst};"></span>
                </span>
              </button>
            {/each}
          </div>
        </div>

        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-2.5">
          <div class="flex items-center justify-between gap-3">
            <div class="min-w-0">
              <div class="flex items-center gap-2">
                <span class="text-[12px] font-medium text-ink">{hudStore.t('colors.accent')}</span>
                <span class="text-[10.5px] uppercase tabular-nums text-muted">{cfg.accentColor}</span>
              </div>
              <div class="text-[10.5px] text-muted">{hudStore.t('colors.accent_desc')}</div>
            </div>
            <div class="flex shrink-0 items-center gap-1">
              {#each COLOR_SWATCHES as swatch}
                <button
                  type="button"
                  aria-label={swatch}
                  onclick={() => (settingsStore.draft.accentColor = swatch)}
                  class="h-[18px] w-[18px] rounded-[5px] border transition-transform hover:scale-110 {cfg.accentColor.toLowerCase() === swatch.toLowerCase()
                    ? 'border-2 border-white scale-110'
                    : 'border-white/15'}"
                  style="background: {swatch};"
                ></button>
              {/each}
              <ColorPicker
                value={cfg.accentColor}
                onchange={(c) => (settingsStore.draft.accentColor = c)}
                variant="plus"
                title="Custom accent color"
                ariaLabel="Custom accent color"
              />
            </div>
          </div>
        </div>

        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div class="flex items-center justify-between">
            <span class="text-[12px] font-medium text-ink">{hudStore.t('colors.indicators')}</span>
            <button
              type="button"
              onclick={() => settingsStore.resetColors()}
              class="inline-flex items-center gap-1 rounded-md border border-white/[0.08] bg-white/[0.04] px-2 py-1 text-[10.5px] font-medium text-secondary transition-colors hover:border-bad/40 hover:bg-bad/15 hover:text-bad"
            >
              <PulseIcon name="reset" size={11} />
              {hudStore.t('colors.reset_colors')}
            </button>
          </div>

          <div class="grid gap-1.5 {wide ? 'grid-cols-4' : 'grid-cols-2'}">
            {#each ALL_INDICATORS as id}
              <div
                class="flex items-center justify-between gap-2 rounded-lg border border-white/[0.08] bg-white/[0.03] px-2.5 py-1.5 transition-colors hover:border-white/20 hover:bg-white/[0.07]"
              >
                <span class="flex min-w-0 items-center gap-2">
                  <span class="flex h-4 w-4 shrink-0 items-center justify-center" style="color: {cfg.indicators[id].color};">
                    <PulseIcon name={indicatorIcons[id]} size={13} />
                  </span>
                  <span class="truncate text-[11px] font-medium text-secondary">
                    {shortIndicatorLabel(id)}
                  </span>
                </span>
                <ColorPicker
                  value={cfg.indicators[id].color}
                  onchange={(c) => (settingsStore.draft.indicators[id].color = c)}
                  variant="swatch"
                  title={shortIndicatorLabel(id)}
                  ariaLabel={`Pick color for ${shortIndicatorLabel(id)}`}
                />
              </div>
            {/each}
          </div>
        </div>

        <!-- Speedometer Part Colors (Needle, Face, Numbers, Outer Glow with Auto reset) -->
        <div class="rounded-xl border border-white/[0.08] bg-white/[0.03] px-3.5 py-3 space-y-2.5">
          <div>
            <div class="text-[12px] font-medium text-ink">{hudStore.t('speedo.part_colors')}</div>
            <p class="mt-0.5 text-[10.5px] leading-snug text-muted">{hudStore.t('speedo.part_colors_desc')}</p>
          </div>

          <div class="grid gap-1.5 {wide ? 'grid-cols-4' : 'grid-cols-2'}">
            {#each speedoPartColorItems as item}
              <div
                class="flex items-center justify-between gap-2 rounded-lg border border-white/[0.08] bg-white/[0.03] px-2.5 py-1.5 transition-colors {!speedoSupportsGlow && item.key === 'glow'
                  ? 'pointer-events-none opacity-40'
                  : 'hover:border-white/20 hover:bg-white/[0.07]'}"
                title={!speedoSupportsGlow && item.key === 'glow' ? hudStore.t('speedo.no_glow_note') : undefined}
              >
                <span class="flex min-w-0 items-center gap-2">
                  <span
                    class="flex h-4 w-4 shrink-0 items-center justify-center"
                    style="color: {cfg.speedo.colors[item.key] || '#9aa2b3'};"
                  >
                    <PulseIcon name={item.icon} size={13} />
                  </span>
                  <span class="truncate text-[11px] font-medium text-secondary">
                    {hudStore.t(item.labelKey)}
                  </span>
                </span>
                <div class="flex shrink-0 items-center gap-1.5">
                  <button
                    type="button"
                    disabled={!cfg.speedo.colors[item.key]}
                    onclick={() => (settingsStore.draft.speedo.colors[item.key] = '')}
                    class="rounded px-1.5 py-[2px] text-[9.5px] font-medium transition-colors {cfg.speedo.colors[item.key]
                      ? 'bg-white/[0.08] text-secondary hover:bg-bad/15 hover:text-bad'
                      : 'cursor-default bg-white/[0.04] text-muted opacity-60'}"
                  >
                    {hudStore.t('speedo.auto_color')}
                  </button>
                  <ColorPicker
                    value={cfg.speedo.colors[item.key] || '#ffffff'}
                    onchange={(c) => (settingsStore.draft.speedo.colors[item.key] = c)}
                    variant="swatch"
                    title={hudStore.t(item.labelKey)}
                    ariaLabel={`Pick color for ${hudStore.t(item.labelKey)}`}
                  />
                </div>
              </div>
            {/each}
          </div>
        </div>
      {/if}
    </div>

    <!-- Floating frosted icon dock for Reset & Save (flat, zero heavy shadows) -->
    <div
      class="pointer-events-auto absolute bottom-3.5 right-4 z-20 flex items-center gap-1 rounded-full border border-white/[0.10] p-1"
      style="background: rgba(11, 14, 20, 0.96);"
    >
      <button
        type="button"
        onclick={onReset}
        aria-label={hudStore.t('app.reset_all')}
        title={hudStore.t('app.reset_all')}
        class="flex h-8 w-8 items-center justify-center rounded-full text-muted transition-colors hover:bg-bad/18 hover:text-bad"
      >
        <PulseIcon name="reset" size={14} />
      </button>
      <button
        type="button"
        onclick={onSave}
        aria-label={hudStore.t('app.save')}
        title={hudStore.t('app.save')}
        class="flex h-8 w-8 items-center justify-center rounded-full bg-cyan text-canvas transition-colors hover:brightness-105"
      >
        <PulseIcon name="check" size={15} />
      </button>
    </div>
  </section>
</div>
