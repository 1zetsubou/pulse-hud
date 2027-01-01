# pulse-hud

A free, open-source **Multi-Framework FiveM HUD** (`Qbox` · `QBCore` · `ESX Legacy` · `Standalone`) built with **Lua 5.4 + `ox_lib`** and **Svelte 5 + TypeScript + Tailwind CSS**.

## Framework Compatibility (Auto-Detected)

Only **`ox_lib`** is required — `Config.Framework = 'auto'` automatically detects and adapts to your server:

| Framework | Needs & Vitals | Player Info & Money | Odometer DB Table | Character KVP |
|---|---|---|---|---|
| **Qbox (`qbx_core`)** | `LocalPlayer.state` bags + metadata | `exports.qbx_core:GetPlayerData()` + `ox_inventory` | `player_vehicles` | `citizenid` |
| **QBCore (`qb-core`)** | `hud:client:UpdateNeeds` + `PlayerData.metadata` | `QBCore.Functions.GetPlayerData()` + `markedbills` / `ox_inventory` | `player_vehicles` | `citizenid` |
| **ESX Legacy (`es_extended`)** | `esx_status:onTick` + `esx:onPlayerDeath` / `esx:onPlayerSpawn` | `ESX.GetPlayerData()` + `esx:setJob` / `esx:setAccountMoney` | `owned_vehicles` | `identifier` |
| **Standalone** | Native GTA V HP/Armor/Stamina/Oxygen + optional `hud:client:UpdateNeeds` | Server ID, Clock, Active Weapon (optional `Config.PlayerInfo.customGetter`) | Bounded Server KVP | Account KVP |

## Highlights

- **15 Status Indicator Styles**: `Squircle`, `Rings`, `Bars`, `Minimal` (liquid-fill icon), `Slim`, `Gauges`, `Hex`, `Pills`, `Icon Fill`, `Numbers`, `Cells`, `Arcs`, `Tiles`, `Dots`, and `Inspired` — supports Health, Armor, Hunger, Thirst, Stress, Stamina/Oxygen, Voice/Radio/Phone Call (universal native support for `sd-phone`, `lb-phone`, `qs-smartphone`/`qs-smartphone-pro`, and `pma-voice` `callChannel` with `RING`/`CALL` phases, `lb-phone` in-call mute sync, `sd-phone` speakerphone bystander filter + optional **0.00ms idle 3D Voice Range Ring**), Fuel, and **Dynamic Custom Statuses**.
- **23 Speedometer Models Across 6 Vehicle Classes** *(real-world physics per vehicle type — zero car gear shifts on bicycles, boats, or aircraft; dynamically code-split for ultra-fast NUI startup)*:
  - **Car (4)**: `LFA Digital`, `S2000 Arch`, `Classic VDO`, `Twin 5-Pod` *(with independent draggable Fuel & Temp satellite pods)*
  - **Electric / EV (5)**: `EV Sport Cockpit`, `EV Wave Orb`, `EV Drive TFT`, `EV Dual TFT`, `PCX EV RoadSync`
  - **Motorcycle (7)**: `Street LCD`, `Superbike TFT`, `Neo-Retro Dot`, `Cafe Hybrid`, `Scrambler Glow`, `NMAX Turbo TFT` *(YECVT T/S Mode + VVA + Y-Shift 1-2-3)*, `PCX 160 RoadSync` *(Day/Night TFT)*
  - **Bicycle (3)**: `Cycle Arc Ring`, `GPS Bike Computer` *(Day/Night Light & Dark LCD)*, `Cycle Minimal` *(human pedaling & freewheel physics)*
  - **Boat (2)**: `Smart Knob Dial` *(circular OLED rotary bezel)*, `Marine Minimal` *(F/N/R direct-drive hydrodynamic physics)*
  - **Aircraft — Plane & Helicopter (2)**: `Aviation Smart Knob` *(subtle live artificial horizon)*, `Digital EFIS Glass` *(aerodynamic turbine & governed rotor physics + stall alert)*
- **Built-in Hybrid Odometer**: Persists owned vehicle mileage to `player_vehicles.mileage` via `oxmysql` *(optional auto-SQL)* with bounded Server KVP fallback for non-owned/spawned vehicles, replicated `vehicleMileage` statebag, batched saves, and server-side anti-spoof validation.
- **0.00ms Vehicle Controls & Interactive Car Menu**:
  - **Interactive Vehicle Control Menu (`F6` / `ox_lib` Keybind)**: Live keep-input tactile dock for engine start/stop, blinkers, hazards, seatbelt, cruise control, headlights, interior light, convertible roof, hood/trunk/doors, windows, seat switching, boat anchor, and aircraft landing gear — fully themeable inside Settings Studio with a live auto-synced FiveM Keybinds panel.
  - **Auto-Defer Seatbelt, Integrated Racing Harness & Native NOS**: Automatically yields if `qbx_seatbelt` (or configured external seatbelt script) is running; otherwise provides full seatbelt keybind (`B`) + windscreen ejection protection. Auto-detects `harness` statebags (pure 4-point racing harness telltale integrated natively across all 7 car & EV speedometers) and vehicle Nitrous (`nitro`/`nitrous`/`hud:client:UpdateNitrous`) with native in-display NOS gauges for motorcycles & EVs and adaptive curved arcs for analog clusters.
  - **Cruise Control**: `ox_lib` keybind using native `SetVehicleMaxSpeed` with zero idle threads.
  - **Drive Modes & YECVT Y-Shift**: `ECO / NORMAL / SPORT / RACE` (Car), `ECO / NORMAL / SPORT` (EV), `TOWN / SPORT + Y-Shift 1-3` (CVT/YECVT scooters).
  - **Turn Signals, Hazard & Boat Anchor**: Optional `ox_lib` keybinds.
- **Player Info & Active Weapon HUD**: 8 color-synced fill-only Player Info themes (`Masonry`, `Stack`, `Card`, `Minimal`, `Banner`, `Skew`, `Bento`, `Split`), floating `+/-` balance deltas, and 7 zero-blur Frost-Ice Weapon HUD themes with 111 weapon silhouettes.
- **Calibrated Minimap + Independent Top Compass & Street Bar**: Circle/Square/Rectangle minimap alignment, waypoint edge pin, plus a draggable On-Foot Dial / In-Vehicle Frosted Compass Bar (`Tape`, `Minimal`, `Pill`, `Tactical`) with `Always / On-Foot / Vehicle / Hidden` modes and automatic anti-duplication against the Minimap compass/street.
- **Hybrid Real MP3 + Synthesized Audio Feedback & Critical Screen Vignette**: Authentic MP3 seatbelt buckle (`puttingseatbelt.mp3`), unbuckle (`seatbelt.mp3`), and seamless looping car dashboard seatbelt alarm (`carseatbeltalarm.mp3`) with **OneSync cabin audio sync** (drivers and passengers inside the same vehicle hear each other buckle/unbuckle), plus lightweight synthesized blinker relay click, two-tone driving door-ajar alarm, low-fuel alert, aviation stall caution tone, and an optional zero-blur radial Screen Vignette on low health (`<= 25%`), low oxygen (`<= 30%`), or high stress (`>= 75%`).
- **Moveable Drag Editor & Settings Studio (`/hud`)**: Open Layout Editor directly from Settings Studio (`Edit Layout` button) — per-widget disable/restore (`eye-off` button, `Delete`/`Backspace` shortcut, and Hidden restore drawer) plus a Settings HUD Elements master switchboard with automatic anti-duplication (standalone Fuel vs Speedometer Fuel, Vitals-on-Map vs Status Bar, Compass Bar vs Minimap), Undo/Redo (`Ctrl+Z`/`Ctrl+Y`), click-to-select 1px/10px arrow-key nudging, live `X · Y · Scale` coordinate badge, auto-selected vehicle tab in Settings, per-character KVP persistence (`citizenid`/`identifier`), Admin `/hudsetglobal` & `/hudresetglobal` via `GlobalState`, 40+ curated color palettes, live **ID | EN** language toggle, and Cinematic Mode (`/hudcine`).

---

## Installation

1. Place `pulse-hud` inside your `resources/` directory (for example `resources/[hud]/pulse-hud`).
2. Ensure `ox_lib` (and your framework, if using one) starts **before** `pulse-hud` in `server.cfg`:
   ```cfg
   ensure ox_lib
   # Start your framework if applicable:
   # ensure qbx_core   # Qbox
   # ensure qb-core    # QBCore
   # ensure es_extended # ESX Legacy (plus esx_status if used)
   ensure pma-voice    # Optional (recommended for voice/radio/call indicators)
   ensure pulse-hud
   ```
3. *(Optional)* Set default server locale (`en` or `id`):
   ```cfg
   setr ox:locale en
   ```
4. *(Optional)* Configure `Config.Framework` (`'auto'` default) or `Config.Mileage.table` (`'auto'` default) in [config/shared.lua](config/shared.lua), and keybinds/fuel/visibility in [config/client.lua](config/client.lua).
5. Build the NUI (only needed after modifying files inside `web/`):
   ```powershell
   cd web
   npm install
   npm run check
   npm run build
   ```

---

## Commands & Keybinds

| Command | Description | Default Keybind |
|---|---|---|
| `/hud` | Open / close Settings Studio *(includes Edit Layout button)* | Unbound *(configure in `config/client.lua`)* |
| `/hudcine` | Toggle Cinematic Mode | Unbound |
| `/hudsetglobal` | *(Admin)* Save current layout as server default | — |
| `/hudresetglobal` | *(Admin)* Clear server default preset | — |

All driving & control keybinds (**Vehicle Control Menu `F6`**, **Seatbelt `B`**, **Engine Toggle**, **Cruise Control**, **Drive Mode**, **Y-Shift**, **Left/Right/Hazard Blinkers**, **Boat Anchor**) are registered via `ox_lib` `lib.addKeybind` (`0.00ms` idle), customizable in **`ESC → Settings → Key Bindings → FiveM`**, and live-synced inside Settings Studio (`/hud` → Vehicle Menu).

---

## Exports

### Client Exports
```lua
-- Visibility & Anti-Overlap UI Locks (multi-script safe, auto-cleans on invoking resource stop)
exports['pulse-hud']:SetHudVisible(false)          -- locks under invoking resource name
exports['pulse-hud']:SetHudVisible(true)           -- releases only invoking resource's lock
exports['pulse-hud']:HideHud('garage_menu')        -- optional explicit reason key
exports['pulse-hud']:ShowHud('garage_menu')        -- releases explicit reason key
local visible = exports['pulse-hud']:IsHudVisible()
local locks = exports['pulse-hud']:GetHudHideLocks()
exports['pulse-hud']:ClearHudHideLocks()
local framework = exports['pulse-hud']:GetFramework() -- 'qbox' | 'qb' | 'esx' | 'standalone'
-- Also supports: LocalPlayer.state.hideHud = true/false,
-- TriggerEvent('pulse-hud:client:setVisible', bool, reason?),
-- TriggerEvent('hud:client:ToggleHud', bool?),
-- TriggerEvent('qbx_hud:client:hideHud', bool?) / 'qbx_hud:client:showHud',
-- and automatic NUI-focus hiding (Config.Visibility.hideOnNuiFocus = true by default)
-- that automatically exempts Chat and Notifications (ox_lib notify / custom notify).
exports['pulse-hud']:SetCinematicMode(true)
exports['pulse-hud']:OpenSettings()
exports['pulse-hud']:OpenEditor()
exports['pulse-hud']:ResetSettings()

-- Fuel & Odometer
local fuel = exports['pulse-hud']:GetFuel(vehicle)
local provider = exports['pulse-hud']:GetFuelProvider()
local km = exports['pulse-hud']:GetMileage()
local entKm = exports['pulse-hud']:GetMileageByEntity(vehicle)
local plateKm = exports['pulse-hud']:GetMileageByPlate('ABC 123')

-- Seatbelt, Cruise, Drive Mode, Y-Shift & Vehicle Controls
exports['pulse-hud']:ToggleSeatbelt()
exports['pulse-hud']:SetSeatbelt(true, false)
local buckled = exports['pulse-hud']:IsSeatbeltOn()
exports['pulse-hud']:ToggleCruise()
exports['pulse-hud']:SetCruise(true, 25.0, false)
local mode = exports['pulse-hud']:GetDriveMode()
exports['pulse-hud']:SetDriveMode('SPORT', false)
exports['pulse-hud']:CycleDriveMode()
exports['pulse-hud']:OpenDriveModeMenu()
exports['pulse-hud']:CycleYShift()
exports['pulse-hud']:ToggleIndicator('hazard') -- 'left' | 'right' | 'hazard'
exports['pulse-hud']:ToggleBoatAnchor()
exports['pulse-hud']:ToggleVehicleControls(true) -- toggle interactive Car Control Menu

-- Player Info & Active Weapon
local pInfo = exports['pulse-hud']:GetPlayerInfo()
exports['pulse-hud']:RefreshPlayerInfo()
local weapon = exports['pulse-hud']:GetWeaponInfo()

-- Dynamic Custom Status API (auto-inherits all 15 HUD styles!)
exports['pulse-hud']:AddCustomStatus({
    id = 'bleeding',
    label = 'Bleeding',
    icon = 'bleed', -- bleed | flame | pill | skull | snowflake | star | spark | heart | shield | ...
    value = 75,     -- 0..100
    color = '#ff4d5e',
    pulse = true,
    hideZero = true,
})
exports['pulse-hud']:UpdateCustomStatus('bleeding', 40) -- or table patch { value = 40, pulse = false }
exports['pulse-hud']:RemoveCustomStatus('bleeding')
```

### Server Exports
```lua
local entKm = exports['pulse-hud']:GetMileageByEntity(vehicleEntity)
local plateKm = exports['pulse-hud']:GetMileageByPlate('ABC 123')
```

---

## Universal Fuel Bridge

Configured via `Config.Fuel.provider` in [config/client.lua](config/client.lua) (`'auto'` default, `'native'`, `'custom'`, or exact resource name). Supports `ox_fuel`, `Renewed-Fuel`, `rcore_fuel`, `ti_fuel`, `lc_fuel`, `LegacyFuel`, `ps-fuel`, `lj-fuel`, `cdn-fuel`, `ND_Fuel`, `qs-fuelstations`, `jg-fuel`, `okokGasStation`, `ak47_fuel`, `cd_fuel`, `dusa_fuel`, `codem-xfuel`, and custom adapters.

---

## Credits

- **Inspiration**: [vexxdfn/vexxd_hud](https://github.com/vexxdfn/vexxd_hud)
- **Svelte 5 + FiveM Boilerplate**: [nurrifqialhusaini/svelte5-fivem](https://github.com/nurrifqialhusaini/svelte5-fivem)
- **Vehicle Mileage Reference / Compatibility**: [jgscripts/jg-vehiclemileage](https://github.com/jgscripts/jg-vehiclemileage)

---

## License

`pulse-hud` is free, open-source software licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE) for full terms. You are free to use, modify, and share this resource for your community, provided any distributed derivative remains open-source under GPL-3.0 (not resold as closed-source / encrypted escrow).
