import { FALLBACK_LOCALE, isSupportedLocale } from '$lib/defaults';
import { fetchNui, isFiveM } from '$lib/nui';
import type {
  BalanceDeltaEntry,
  CompassState,
  CustomStatusItem,
  FuelState,
  HudLocale,
  KeybindEntry,
  LocaleDict,
  PlayerInfoState,
  SpeedoModelId,
  SpeedoVehicleType,
  SupportedLocale,
  TripPopEntry,
  UiMode,
  VehicleControlsState,
  VehicleState,
  VitalsState,
  VoiceState,
  WeaponState,
} from '$lib/types';

let tripPopSeq = 0;
let deltaSeq = 0;

class HudStore {
  visible = $state(false);
  mode = $state<UiMode>('normal');
  cinematic = $state(false);
  fuelProvider = $state('native');
  vvaRpmThreshold = $state(0.62);
  lang = $state<SupportedLocale>('en');
  locale = $state<LocaleDict>(FALLBACK_LOCALE);
  private devLocaleLoader: ((lang: SupportedLocale) => Promise<LocaleDict | null>) | null = null;
  crashSeq = $state(0);
  crashForce = $state(0);
  tripPops = $state<TripPopEntry[]>([]);
  customStatuses = $state<CustomStatusItem[]>([]);
  keybinds = $state<KeybindEntry[]>([
    { id: 'vehicleControls', labelKey: 'vehcontrol.keybind', key: 'F6' },
    { id: 'seatbelt', labelKey: 'seatbelt.keybind', key: 'B' },
    { id: 'engine', labelKey: 'vehcontrol.engine_keybind', key: '' },
    { id: 'cruise', labelKey: 'cruise.keybind', key: '' },
    { id: 'driveMode', labelKey: 'drivemode.keybind_cycle', key: '' },
    { id: 'driveModeMenu', labelKey: 'drivemode.keybind_menu', key: '' },
    { id: 'yShift', labelKey: 'drivemode.yshift_keybind', key: '' },
    { id: 'indicatorLeft', labelKey: 'controls.indicator_left', key: '' },
    { id: 'indicatorRight', labelKey: 'controls.indicator_right', key: '' },
    { id: 'indicatorHazard', labelKey: 'controls.indicator_hazard', key: '' },
    { id: 'boatAnchor', labelKey: 'boat.anchor_keybind', key: '' },
  ]);
  speedoPreview = $state<{ type: SpeedoVehicleType; model: SpeedoModelId } | null>(null);
  vehicleControlsOpen = $state(false);
  vehicleControls = $state<VehicleControlsState>({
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

  vitals = $state<VitalsState>({
    health: 100,
    armor: 0,
    hunger: 82,
    thirst: 76,
    stress: 12,
    stamina: 100,
    oxygen: 100,
    underwater: false,
    isDead: false,
    inLastStand: false,
  });

  voice = $state<VoiceState>({
    connected: true,
    muted: false,
    talking: false,
    radioActive: false,
    radioChannel: 0,
    inCall: false,
    callState: 'idle',
    callChannel: 0,
    modeIndex: 2,
    modeCount: 3,
    modeKey: 'normal',
  });

  fuel = $state<FuelState>({
    inVehicle: false,
    show: false,
    level: 68,
    isElectric: false,
    provider: 'native',
  });

  vehicle = $state<VehicleState>({
    inVehicle: false,
    type: 'car',
    speedMs: 0,
    rpm: 0,
    gear: 'N',
    fuel: 68,
    isElectric: false,
    engineOn: true,
    engineHealth: 960,
    coolantTemp: 82,
    oilTemp: 94,
    oilPressure: 3.4,
    ambientTemp: 24,
    weather: 'clear',
    isNight: false,
    handbrake: false,
    seatbelt: true,
    harness: false,
    harnessDurability: 0,
    hasNitro: false,
    nitro: 0,
    nitroActive: false,
    cruise: false,
    lights: 1,
    indicators: false,
    doorOpen: false,
    absActive: false,
    driveMode: 'NORMAL',
    isCvt: false,
    hasYShift: false,
    yShift: 0,
    airKind: 'plane',
    altitude: 42,
    verticalSpeed: 0,
    pitch: 0,
    roll: 0,
    heading: 48,
    landingGear: true,
    anchored: false,
    tripKm: 774.7,
    odoKm: 779,
    clock: '22:25',
    unit: 'kmh',
  });

  compass = $state<CompassState>({
    heading: 0,
    waypointActive: false,
    waypointDistance: 0,
    waypointUnit: 'm',
    waypointBearing: 0,
    waypointOffRadar: false,
    zone: '',
    street: '',
    crossing: '',
  });

  playerInfo = $state<PlayerInfoState>({
    serverId: 0,
    job: '',
    jobGrade: '',
    onDuty: false,
    gang: '',
    gangGrade: '',
    hasGang: false,
    cash: 0,
    bank: 0,
    dirtyMoney: 0,
    clock: '22:25',
    currency: '$',
    numberFormat: 'en-US',
    allowed: {
      enabled: true,
      serverId: true,
      time: true,
      job: true,
      gang: true,
      cash: true,
      bank: true,
      dirtyMoney: true,
      weapon: true,
    },
  });

  weapon = $state<WeaponState>({
    equipped: false,
    hash: 0,
    weaponKey: '',
    name: '',
    clipAmmo: 0,
    reserveAmmo: 0,
    maxClip: 0,
    isMelee: false,
    infiniteAmmo: false,
  });

  balanceDeltas = $state<Record<'cash' | 'bank' | 'dirtyMoney', BalanceDeltaEntry | null>>({
    cash: null,
    bank: null,
    dirtyMoney: null,
  });

  private playerInfoSeeded = false;
  private deltaTimers: Partial<Record<'cash' | 'bank' | 'dirtyMoney', number>> = {};

  pushBalanceDelta(kind: 'cash' | 'bank' | 'dirtyMoney', amount: number): void {
    if (!Number.isFinite(amount) || amount === 0) return;
    const prevTimer = this.deltaTimers[kind];
    if (prevTimer) window.clearTimeout(prevTimer);
    const id = ++deltaSeq;
    this.balanceDeltas[kind] = { id, amount: Math.round(amount) };
    this.deltaTimers[kind] = window.setTimeout(() => {
      if (this.balanceDeltas[kind]?.id === id) {
        this.balanceDeltas[kind] = null;
      }
    }, 2600);
  }

  updatePlayerInfo(incoming: Partial<PlayerInfoState> & { suppressDelta?: boolean }, suppressDelta = false): void {
    const prevCash = this.playerInfo.cash;
    const prevBank = this.playerInfo.bank;
    const prevDirty = this.playerInfo.dirtyMoney;
    const shouldSuppress = suppressDelta || incoming.suppressDelta === true;
    const { suppressDelta: _ignore, allowed, ...rest } = incoming;

    Object.assign(this.playerInfo, rest);
    if (allowed) {
      Object.assign(this.playerInfo.allowed, allowed);
    }

    if (this.playerInfoSeeded && !shouldSuppress) {
      if (typeof rest.cash === 'number' && rest.cash !== prevCash) {
        this.pushBalanceDelta('cash', rest.cash - prevCash);
      }
      if (typeof rest.bank === 'number' && rest.bank !== prevBank) {
        this.pushBalanceDelta('bank', rest.bank - prevBank);
      }
      if (typeof rest.dirtyMoney === 'number' && rest.dirtyMoney !== prevDirty) {
        this.pushBalanceDelta('dirtyMoney', rest.dirtyMoney - prevDirty);
      }
    }
    this.playerInfoSeeded = true;
  }

  triggerCrash(force = 0.7): void {
    this.crashForce = Math.max(0.3, Math.min(1, force));
    this.crashSeq += 1;
  }

  pushTripPop(kind: 'top', value: number): void {
    const id = ++tripPopSeq;
    // Replace any active pop of the same kind so sprint & top-speed pods stay crisp without duplicate spam
    this.tripPops = [...this.tripPops.filter((p) => p.kind !== kind).slice(-1), { id, kind, value }];
    window.setTimeout(() => {
      this.tripPops = this.tripPops.filter((p) => p.id !== id);
    }, 4200);
  }

  setCustomStatuses(items: CustomStatusItem[]): void {
    this.customStatuses = Array.isArray(items) ? items : [];
  }

  setKeybinds(items: KeybindEntry[]): void {
    if (Array.isArray(items) && items.length > 0) {
      this.keybinds = items;
    }
  }

  syncDevVehicleControlsFromVehicle(): void {
    const v = this.vehicle;
    const vc = this.vehicleControls;
    const cat: 'land' | 'sea' | 'air' | 'cycle' =
      v.type === 'cycle' ? 'cycle' : v.type === 'boat' ? 'sea' : v.type === 'air' ? 'air' : 'land';
    vc.category = cat;
    vc.isBike = v.type === 'bike';
    vc.engineStatus = v.engineOn;
    vc.headlights = v.lights > 0;
    vc.highBeams = v.lights === 2;
    vc.indicatingLeft = v.indicators === 'left';
    vc.indicatingRight = v.indicators === 'right';
    vc.hazards = v.indicators === 'hazard';
    vc.seatbelt = v.seatbelt;
    vc.cruiseControl = v.cruise;
    vc.anchored = v.anchored === true;
    vc.anchorTooFast = cat === 'sea' && !vc.anchored && v.speedMs * 3.6 > 18;
    vc.landingGearDown = v.landingGear !== false;
    if (v.doorOpen && !vc.doors.some(Boolean)) {
      vc.doors = [true, false, false, false, false, false];
    } else if (!v.doorOpen && vc.doors.some(Boolean)) {
      vc.doors = [false, false, false, false, false, false];
    }
    if (cat === 'land' && !vc.isBike) {
      vc.availableDoors = vc.isPassenger ? [false, true, false, false, false, false] : [true, true, true, true, true, true];
      vc.availableWindows = vc.isPassenger ? [false, true, false, false] : [true, true, true, true];
      vc.seatsCount = 4;
    } else if (vc.isBike) {
      vc.availableDoors = [false, false, false, false, false, false];
      vc.availableWindows = [];
      vc.seatsCount = 2;
    } else if (cat === 'air') {
      vc.availableDoors = vc.isPassenger ? [false, true, false, false, false, false] : [true, true, false, false, false, false];
      vc.availableWindows = [];
      vc.seatsCount = 4;
    } else {
      vc.availableDoors = [false, false, false, false, false, false];
      vc.availableWindows = [];
      vc.seatsCount = 4;
    }
  }

  applyDevVehicleControlAction(action: string, value?: string | number): void {
    const vc = this.vehicleControls;
    const v = this.vehicle;
    switch (action) {
      case 'TOGGLE_ENGINE':
        if (vc.isPassenger) return;
        v.engineOn = !v.engineOn;
        vc.engineStatus = v.engineOn;
        break;
      case 'INDICATE':
        if (vc.isPassenger) return;
        if (value === 'left') {
          v.indicators = v.indicators === 'left' ? false : 'left';
        } else if (value === 'right') {
          v.indicators = v.indicators === 'right' ? false : 'right';
        } else {
          v.indicators = v.indicators === 'hazard' ? false : 'hazard';
        }
        vc.indicatingLeft = v.indicators === 'left';
        vc.indicatingRight = v.indicators === 'right';
        vc.hazards = v.indicators === 'hazard';
        break;
      case 'TOGGLE_SEATBELT':
        v.seatbelt = !v.seatbelt;
        if (!v.seatbelt) {
          v.harness = false;
          v.harnessDurability = 0;
        }
        vc.seatbelt = v.seatbelt;
        break;
      case 'TOGGLE_CRUISE_CONTROL':
        if (vc.isPassenger) return;
        v.cruise = !v.cruise;
        vc.cruiseControl = v.cruise;
        break;
      case 'TOGGLE_HEADLIGHTS':
        if (vc.isPassenger || !v.engineOn) return;
        v.lights = v.lights > 0 ? 0 : 1;
        vc.headlights = v.lights > 0;
        vc.highBeams = false;
        break;
      case 'TOGGLE_INTERIOR_LIGHT':
        if (vc.isPassenger) return;
        vc.interiorLight = !vc.interiorLight;
        break;
      case 'TOGGLE_CONVERTIBLE_ROOF':
        if (vc.isPassenger || !vc.isConvertible) return;
        vc.convertibleRoofRaised = !vc.convertibleRoofRaised;
        break;
      case 'TOGGLE_ANCHOR':
        if (vc.isPassenger || vc.category !== 'sea' || vc.anchorTooFast) return;
        v.anchored = !v.anchored;
        vc.anchored = v.anchored;
        break;
      case 'TOGGLE_GEAR':
        if (vc.isPassenger || vc.category !== 'air') return;
        v.landingGear = v.landingGear === false;
        vc.landingGearDown = v.landingGear !== false;
        break;
      case 'TOGGLE_VEHICLE_DOOR': {
        const idx = Number(value);
        if (!Number.isInteger(idx) || idx < 0 || idx >= vc.doors.length || !vc.availableDoors[idx]) return;
        vc.doors[idx] = !vc.doors[idx];
        v.doorOpen = vc.doors.some(Boolean);
        break;
      }
      case 'TOGGLE_VEHICLE_WINDOW': {
        const idx = Number(value);
        if (!Number.isInteger(idx) || idx < 0 || idx >= vc.windows.length || !vc.availableWindows[idx]) return;
        vc.windows[idx] = !vc.windows[idx];
        break;
      }
      case 'SET_VEHICLE_SEAT': {
        const target = Number(value) + 1; // GTA -1 -> index 0
        if (!Number.isInteger(target) || target < 0 || target >= vc.seatsCount) return;
        if (vc.seats[target] === 'occupied' || vc.seats[target] === 'in_seat') return;
        vc.seats = vc.seats.map((st, i) => (i === target ? 'in_seat' : st === 'in_seat' ? 'free' : st));
        vc.isPassenger = target !== 0;
        this.syncDevVehicleControlsFromVehicle();
        break;
      }
    }
  }

  t(key: string): string {
    const [group, item] = key.split('.');
    if (!group || !item) return key;
    return this.locale[group]?.[item] ?? FALLBACK_LOCALE[group]?.[item] ?? key;
  }

  setLocale(dict?: LocaleDict | null, nextLang?: SupportedLocale): void {
    if (isSupportedLocale(nextLang)) {
      this.lang = nextLang;
    }
    if (!dict) return;
    const merged: LocaleDict = {};
    for (const group of new Set([...Object.keys(FALLBACK_LOCALE), ...Object.keys(dict)])) {
      merged[group] = {
        ...(FALLBACK_LOCALE[group] ?? {}),
        ...(dict[group] ?? {}),
      };
    }
    this.locale = merged;
  }

  registerDevLocaleLoader(loader: (lang: SupportedLocale) => Promise<LocaleDict | null>): void {
    this.devLocaleLoader = loader;
  }

  async switchLanguage(next: HudLocale): Promise<void> {
    if (isSupportedLocale(next)) {
      this.lang = next;
    }
    if (isFiveM) {
      const res = await fetchNui<{ ok: boolean; lang?: SupportedLocale; locale?: LocaleDict }>('setLocale', {
        lang: next,
      });
      if (res?.locale) {
        const resolved = isSupportedLocale(res.lang)
          ? res.lang
          : isSupportedLocale(next)
            ? next
            : this.lang;
        this.setLocale(res.locale, resolved);
      }
      return;
    }
    const target: SupportedLocale = isSupportedLocale(next) ? next : 'en';
    this.lang = target;
    if (this.devLocaleLoader) {
      const dict = await this.devLocaleLoader(target);
      if (dict) {
        this.setLocale(dict, target);
      }
    } else if (target === 'en') {
      this.setLocale(FALLBACK_LOCALE, 'en');
    }
  }
}

export const hudStore = new HudStore();
