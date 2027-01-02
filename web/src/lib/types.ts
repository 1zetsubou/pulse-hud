export type UiMode = 'normal' | 'settings' | 'editor';
export type HudStyle =
  | 'squircle'
  | 'rings'
  | 'bars'
  | 'minimal'
  | 'slim'
  | 'gauges'
  | 'hex'
  | 'pills'
  | 'iconfill'
  | 'numbers'
  | 'cells'
  | 'arcs'
  | 'tiles'
  | 'dots'
  | 'inspired';
export type StatusLayout = 'row' | 'map';
export type ShowMode = 'always' | 'dynamic' | 'vehicle' | 'hidden';
export type MinimapVisibility = 'always' | 'vehicle' | 'hidden';
export type MinimapShape = 'circle' | 'square' | 'rectangle';
export type CompassBarVisibility = 'always' | 'foot' | 'vehicle' | 'hidden';
export type CompassAlwaysMode = 'auto' | 'foot' | 'vehicle';
export type CompassBarStyle = 'tape' | 'minimal' | 'pill' | 'tactical';

export type IndicatorId =
  | 'health'
  | 'armor'
  | 'hunger'
  | 'thirst'
  | 'stress'
  | 'stamina'
  | 'mic'
  | 'fuel';

export type StatusIndicatorId = 'health' | 'armor' | 'hunger' | 'thirst' | 'stress' | 'stamina';
export type ClusterId =
  | 'status'
  | 'mic'
  | 'fuel'
  | 'stamina'
  | 'speedo'
  | 'telemetry'
  | 'podFuel'
  | 'podTemp'
  | 'playerInfo'
  | 'weapon'
  | 'compass'
  | 'compassFoot';
export type PlayerInfoStyle =
  | 'masonry'
  | 'stack'
  | 'card'
  | 'minimal'
  | 'banner'
  | 'skew'
  | 'bento'
  | 'split';
export type PlayerInfoAlign = 'left' | 'center' | 'right';
export type WeaponStyle =
  | 'modern'
  | 'capsule'
  | 'tactical'
  | 'skew'
  | 'split'
  | 'minimal'
  | 'compact';
export type SpeedUnit = 'kmh' | 'mph';
export type ClockMode = 'game' | 'real';
export type SupportedLocale = 'en' | 'id' | 'es' | 'pt-br' | 'fr' | 'de' | 'tr' | 'ru' | 'zh' | 'ja';
export type HudLocale = 'auto' | SupportedLocale;
export type SpeedoModelId =
  | 'lfa'
  | 's2000'
  | 'vintage'
  | 'miata'
  | 'moto_lcd'
  | 'moto_tft'
  | 'moto_round'
  | 'moto_triumph'
  | 'moto_retro'
  | 'moto_matic'
  | 'moto_pcx'
  | 'ev_sport'
  | 'ev_orb'
  | 'ev_drive'
  | 'ev_dual'
  | 'ev_pcx'
  | 'cycle_modern'
  | 'cycle_computer'
  | 'cycle_minimal'
  | 'boat_modern'
  | 'boat_minimal'
  | 'air_analogue'
  | 'air_digital';
export type SpeedoVehicleType = 'car' | 'ev' | 'bike' | 'cycle' | 'boat' | 'air';
export type SpeedoFinish =
  | 'default'
  | 'dark'
  | 'glass'
  | 'light'
  | 'carbon'
  | 'brushed'
  | 'frosted'
  | 'neon'
  | 'wood';
export type SpeedoNeedleStyle = 'default' | 'slim' | 'bold' | 'glow';
export type SpeedoTicksMode = 'all' | 'major' | 'none';
export type SpeedoFuelDisplay = 'percent' | 'range';
export type SpeedoTftTheme = 'auto' | 'day' | 'night';
export type SpeedoNumFont =
  | 'default'
  | 'digital'
  | 'wide'
  | 'scifi'
  | 'tech'
  | 'racing'
  | 'condensed'
  | 'sport'
  | 'poster'
  | 'block'
  | 'extended'
  | 'rounded'
  | 'mono'
  | 'terminal'
  | 'pixel';

export interface SpeedoColorsConfig {
  needle: string;
  face: string;
  numbers: string;
  glow: string;
}

export interface SpeedoConfig {
  models: Record<SpeedoVehicleType, SpeedoModelId>;
  finish: SpeedoFinish;
  needle: SpeedoNeedleStyle;
  ticks: SpeedoTicksMode;
  numFont: SpeedoNumFont;
  clockFont: SpeedoNumFont;
  showRpm: boolean;
  showFuel: boolean;
  showGear: boolean;
  showLamps: boolean;
  glow: boolean;
  unit: SpeedUnit;
  fuelDisplay: SpeedoFuelDisplay;
  tftTheme?: SpeedoTftTheme;
  shiftLight: boolean;
  crashPulse: boolean;
  tripPops: boolean;
  odometer: boolean;
  showNitroLabel?: boolean;
  colors: SpeedoColorsConfig;
}

export interface TripPopEntry {
  id: number;
  kind: 'top';
  value: number;
}
export type WeatherKind =
  | 'clear'
  | 'partly_cloudy'
  | 'cloudy'
  | 'fog'
  | 'rain'
  | 'pouring'
  | 'thunder'
  | 'snow'
  | 'blizzard'
  | 'windy';

export interface VehicleState {
  inVehicle: boolean;
  type: 'car' | 'ev' | 'bike' | 'boat' | 'air' | 'cycle' | 'train';
  airKind?: 'plane' | 'heli';
  speedMs: number;
  rpm: number;
  gear: string;
  fuel: number;
  isElectric: boolean;
  engineOn: boolean;
  engineHealth: number;
  coolantTemp: number;
  oilTemp: number;
  oilPressure: number;
  ambientTemp: number;
  weather?: WeatherKind;
  isNight?: boolean;
  handbrake: boolean;
  seatbelt: boolean;
  harness?: boolean;
  harnessDurability?: number;
  hasNitro?: boolean;
  nitro?: number;
  nitroActive?: boolean;
  cruise: boolean;
  lights: 0 | 1 | 2;
  indicators: false | 'left' | 'right' | 'hazard';
  doorOpen: boolean;
  absActive: boolean;
  driveMode: string;
  isCvt?: boolean;
  hasYShift?: boolean;
  yShift?: 0 | 1 | 2 | 3;
  altitude?: number;
  verticalSpeed?: number;
  pitch?: number;
  roll?: number;
  heading?: number;
  landingGear?: boolean;
  anchored?: boolean;
  tripKm: number;
  odoKm: number;
  clock: string;
  unit?: SpeedUnit;
}

export type VehicleControlSeatState = 'in_seat' | 'occupied' | 'free';

export interface VehicleControlsState {
  category: 'land' | 'sea' | 'air' | 'cycle';
  isBike: boolean;
  isPassenger: boolean;
  engineStatus: boolean;
  headlights: boolean;
  highBeams: boolean;
  interiorLight: boolean;
  indicatingLeft: boolean;
  indicatingRight: boolean;
  hazards: boolean;
  seatbelt: boolean;
  cruiseControl: boolean;
  doors: boolean[];
  availableDoors: boolean[];
  windows: boolean[];
  availableWindows: boolean[];
  seats: VehicleControlSeatState[];
  seatsCount: number;
  isConvertible: boolean;
  convertibleRoofRaised: boolean;
  anchored: boolean;
  anchorTooFast: boolean;
  landingGearDown: boolean;
}

export interface VitalsState {
  health: number;
  armor: number;
  hunger: number;
  thirst: number;
  stress: number;
  stamina: number;
  oxygen: number;
  underwater: boolean;
  isDead: boolean;
  inLastStand: boolean;
}

export interface VoiceState {
  connected: boolean;
  muted: boolean;
  talking: boolean;
  radioActive: boolean;
  radioChannel: number;
  inCall?: boolean;
  callState?: 'idle' | 'ringing' | 'active';
  callChannel?: number;
  modeIndex: number;
  modeCount: number;
  modeKey: 'whisper' | 'normal' | 'shout' | 'custom';
}

export interface FuelState {
  inVehicle: boolean;
  show: boolean;
  level: number;
  isElectric: boolean;
  provider: string;
}

export interface CompassState {
  heading: number;
  waypointActive: boolean;
  waypointDistance: number;
  waypointUnit: string;
  waypointBearing: number;
  waypointOffRadar: boolean;
  zone: string;
  street: string;
  crossing: string;
}

export interface PlayerInfoAllowed {
  enabled: boolean;
  serverId: boolean;
  time: boolean;
  job: boolean;
  gang: boolean;
  cash: boolean;
  bank: boolean;
  dirtyMoney: boolean;
  weapon: boolean;
}

export interface PlayerInfoState {
  serverId: number;
  job: string;
  jobGrade: string;
  onDuty: boolean;
  gang: string;
  gangGrade: string;
  hasGang: boolean;
  cash: number;
  bank: number;
  dirtyMoney: number;
  clock: string;
  currency: string;
  numberFormat: string;
  allowed: PlayerInfoAllowed;
}

export interface WeaponState {
  equipped: boolean;
  hash: number;
  weaponKey?: string;
  name: string;
  clipAmmo: number;
  reserveAmmo: number;
  maxClip: number;
  isMelee: boolean;
  infiniteAmmo: boolean;
}

export interface BalanceDeltaEntry {
  id: number;
  amount: number;
}

export interface PlayerInfoConfig {
  enabled: boolean;
  style: PlayerInfoStyle;
  weaponStyle: WeaponStyle;
  align: PlayerInfoAlign;
  showServerId: boolean;
  showTime: boolean;
  showJob: boolean;
  showGang: boolean;
  showCash: boolean;
  showBank: boolean;
  showDirtyMoney: boolean;
  showWeapon: boolean;
  hideZeroDirty: boolean;
  hideNoGang: boolean;
  showBalanceDelta: boolean;
}

export interface ClusterLayout {
  x: number;
  y: number;
  scale: number;
  opacity: number;
  hidden?: boolean;
  direction?: StatusLayout;
  gap?: number;
}

export interface IndicatorConfig {
  showMode: ShowMode;
  threshold: number;
  color: string;
  scale: number;
  opacity: number;
  x: number;
  y: number;
  style?: HudStyle;
  showRangePips?: boolean;
  voiceRing?: boolean;
}

export interface CompassBarConfig {
  visibility: CompassBarVisibility;
  alwaysMode: CompassAlwaysMode;
  style: CompassBarStyle;
  showStreet: boolean;
  showZone: boolean;
  showDegrees: boolean;
  showCrossing: boolean;
}

export interface AudioConfig {
  enabled: boolean;
  volume: number;
  blinker: boolean;
  seatbelt: boolean;
  doorOpen: boolean;
  lowFuel: boolean;
  stall: boolean;
}

export interface VehicleMenuConfig {
  scale: number;
  bgOpacity: number;
  bgColor: string;
  buttonColor: string;
  iconColor: string;
  inactiveColor: string;
  offColor: string;
  onColor: string;
}

export interface CustomStatusItem {
  id: string;
  label: string;
  icon: string;
  value: number;
  color: string;
  pulse?: boolean;
  hideZero?: boolean;
  order?: number;
}

export interface KeybindEntry {
  id: string;
  labelKey: string;
  key: string;
}

export interface MinimapConfig {
  shape: MinimapShape;
  visibility: MinimapVisibility;
  customized: boolean;
  x: number;
  y: number;
  width: number;
  height: number;
  borderRadius: number;
  showFrame: boolean;
  frameOpacity: number;
  vitalsOnMap: boolean;
  showCompass: boolean;
  showWaypointPin: boolean;
  showStreet: boolean;
}

export type PaletteCategory = 'rp' | 'neon' | 'pastel';

export interface ColorPalette {
  id: string;
  category: PaletteCategory;
  accent: string;
  indicators: Record<IndicatorId, string>;
}

export interface HudSettings {
  schemaVersion: number;
  style: HudStyle;
  accentColor: string;
  globalOpacity: number;
  detached: boolean;
  snapToGrid: boolean;
  gridSize: number;
  showGuides: boolean;
  cinematicMode: boolean;
  cinematicLetterbox: boolean;
  vignette: boolean;
  clockMode: ClockMode;
  locale: HudLocale;
  clusters: Record<ClusterId, ClusterLayout>;
  indicators: Record<IndicatorId, IndicatorConfig>;
  minimap: MinimapConfig;
  speedo: SpeedoConfig;
  playerInfo: PlayerInfoConfig;
  compassBar: CompassBarConfig;
  audio: AudioConfig;
  vehicleMenu: VehicleMenuConfig;
}

export interface MinimapRect {
  x: number;
  y: number;
  width: number;
  height: number;
  shape?: MinimapShape;
  borderRadius?: number;
  visibility?: MinimapVisibility;
}

export type LocaleDict = Record<string, Record<string, string>>;

export interface GuideLine {
  axis: 'x' | 'y';
  posPx: number;
}

export interface RectPx {
  id: string;
  left: number;
  top: number;
  right: number;
  bottom: number;
  cx: number;
  cy: number;
}
