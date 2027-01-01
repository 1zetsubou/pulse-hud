import {
  mdiAirbag,
  mdiBatteryAlertVariantOutline,
  mdiBatteryChargingLow,
  mdiCarBattery,
  mdiCarBrakeAlert,
  mdiCarBrakeFluidLevel,
  mdiCarBrakeLowPressure,
  mdiCarBrakeParking,
  mdiCarBrakeRetarder,
  mdiCarDoor,
  mdiCarEmergency,
  mdiCarEsp,
  mdiCarHatchback,
  mdiCarSide,
  mdiCarTractionControl,
  mdiCarWireless,
  mdiCoolantTemperature,
  mdiFlashAlert,
  mdiKeyAlertOutline,
  mdiOil,
  mdiRoadVariant,
  mdiSeatbelt,
  mdiSteering,
  mdiSteeringOff,
} from '@mdi/js';

export type DashIconTone = 'red' | 'amber' | 'green' | 'blue' | 'white';

export interface DashIconEntry {
  tone: DashIconTone;
  label: string;
  /** Official @mdi/js export name (Material Design Icons, Apache-2.0). */
  source: string;
  /** Single-path 24×24 SVG `d` data from @mdi/js. */
  path: string;
}

/** 24 Red critical automotive warning telltales backed by @mdi/js (Apache-2.0). */
export const DASH_ICONS_WARNING = {
  handbrake: { tone: 'red', label: 'Brake / Handbrake', source: 'mdiCarBrakeAlert', path: mdiCarBrakeAlert },
  'oil-low': { tone: 'red', label: 'Low Oil Pressure', source: 'mdiOil', path: mdiOil },
  'battery-low': { tone: 'red', label: 'Battery / Charging Fault', source: 'mdiCarBattery', path: mdiCarBattery },
  'coolant-hot': { tone: 'red', label: 'Engine Overheating', source: 'mdiCoolantTemperature', path: mdiCoolantTemperature },
  'steering-fault': { tone: 'red', label: 'Power Steering Fault', source: 'mdiSteeringOff', path: mdiSteeringOff },
  seatbelt: { tone: 'red', label: 'Seatbelt Unbuckled', source: 'mdiSeatbelt', path: mdiSeatbelt },
  'airbag-off': { tone: 'red', label: 'Airbag Fault / Off', source: 'mdiAirbag', path: mdiAirbag },
  'park-brake': { tone: 'red', label: 'Parking Brake', source: 'mdiCarBrakeParking', path: mdiCarBrakeParking },
  'door-open': { tone: 'red', label: 'Door Open', source: 'mdiCarDoor', path: mdiCarDoor },
  'hood-open': { tone: 'red', label: 'Hood Open', source: 'mdiCarSide', path: mdiCarSide },
  'trunk-open': { tone: 'red', label: 'Trunk Open', source: 'mdiCarHatchback', path: mdiCarHatchback },
  'steering-lock': { tone: 'red', label: 'Steering Lock', source: 'mdiSteering', path: mdiSteering },
  'lane-assist-off': { tone: 'red', label: 'Lane Assist Off', source: 'mdiRoadVariant', path: mdiRoadVariant },
  'key-battery-low': { tone: 'red', label: 'Key Fob Battery Low', source: 'mdiBatteryAlertVariantOutline', path: mdiBatteryAlertVariantOutline },
  'proximity-alarm': { tone: 'red', label: 'Proximity Alarm', source: 'mdiCarWireless', path: mdiCarWireless },
  'start-fault': { tone: 'red', label: 'Key / Start Fault', source: 'mdiKeyAlertOutline', path: mdiKeyAlertOutline },
  'collision-warn': { tone: 'red', label: 'Forward Collision Warning', source: 'mdiCarEmergency', path: mdiCarEmergency },
  'brake-fluid-low': { tone: 'red', label: 'Low Brake Fluid', source: 'mdiCarBrakeFluidLevel', path: mdiCarBrakeFluidLevel },
  'epb-fault': { tone: 'red', label: 'Electric Parking Brake Fault', source: 'mdiFlashAlert', path: mdiFlashAlert },
  'esp-fault': { tone: 'red', label: 'ESP System Fault', source: 'mdiCarEsp', path: mdiCarEsp },
  'rbs-fault': { tone: 'red', label: 'RBS System Fault', source: 'mdiCarBrakeRetarder', path: mdiCarBrakeRetarder },
  'brake-light-fault': { tone: 'red', label: 'Brake Pressure / Light Fault', source: 'mdiCarBrakeLowPressure', path: mdiCarBrakeLowPressure },
  'stability-control': { tone: 'red', label: 'Traction / Stability Control', source: 'mdiCarTractionControl', path: mdiCarTractionControl },
  'ev-range-low': { tone: 'red', label: 'Low EV Range', source: 'mdiBatteryChargingLow', path: mdiBatteryChargingLow },
} satisfies Record<string, DashIconEntry>;
