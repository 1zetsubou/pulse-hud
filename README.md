<div align="center">

# PULSE HUD

**A free, open-source, ultra-optimized Multi-Framework FiveM HUD**  
Built with **Lua 5.4 + `ox_lib`** and **Svelte 5 + TypeScript + Tailwind CSS** — ready for **Qbox**, **QBCore**, **ESX Legacy**, and **Standalone** out of the box.

<!-- Essential Project Badges -->
<p>
  <a href="https://github.com/1zetsubou/pulse-hud/releases/latest">
    <img src="https://img.shields.io/github/v/release/1zetsubou/pulse-hud?style=for-the-badge&logo=github&label=Release&color=38bdf8&labelColor=0d1117" alt="Latest Release" />
  </a>
  <img src="https://img.shields.io/badge/Frameworks-Qbox%20%7C%20QBCore%20%7C%20ESX%20%7C%20Standalone-0ea5e9?style=for-the-badge&labelColor=0d1117" alt="Multi-Framework Support" />
  <img src="https://img.shields.io/badge/Resmon-0.00ms%20Idle-22c55e?style=for-the-badge&labelColor=0d1117" alt="0.00ms Idle Resmon" />
  <a href="https://github.com/1zetsubou/pulse-hud/blob/main/LICENSE">
    <img src="https://img.shields.io/github/license/1zetsubou/pulse-hud?style=for-the-badge&label=License&color=10b981&labelColor=0d1117" alt="GPL-3.0 License" />
  </a>
</p>

<!-- Quick Navigation -->
<p>
  <a href="#-features">Features</a> •
  <a href="#-framework-compatibility">Compatibility</a> •
  <a href="#-performance">Performance</a> •
  <a href="#-installation">Installation</a> •
  <a href="#-commands--keybinds">Commands &amp; Keybinds</a> •
  <a href="#-exports--api">Exports</a> •
  <a href="#-bridges--integrations">Bridges</a> •
  <a href="#-credits">Credits</a> •
  <a href="#-license">License</a> •
  <a href="#-statistics--repo-growth">Stats</a>
</p>

</div>

---

## ✨ Features

| Category | What's Included |
|---|---|
| **Status Indicators** | **15 unique styles** (`Squircle`, `Rings`, `Bars`, `Minimal`, `Slim`, `Gauges`, `Hex`, `Pills`, `Icon Fill`, `Numbers`, `Cells`, `Arcs`, `Tiles`, `Dots`, `Inspired`) covering Health, Armor, Hunger, Thirst, Stress, Stamina/Oxygen, Voice/Radio/Phone, Fuel, and **Dynamic Custom Statuses**. |
| **23 Speedometers (6 Classes)** | Real-world per-class physics (no car gear shifts on bicycles, boats, or aircraft), sleek rim-hugging **NOS** arc (with optional Nitro Label toggle), **4-point Racing Harness** indicator, and live **Engine Telemetry** gauges (Coolant °C, Oil °C, Oil Pressure) — dynamically code-split for fast startup. |
| **Interactive Car Control Menu** | Live keep-input tactile dock (`F6` via `ox_lib`) for engine, blinkers, hazards, seatbelt, cruise, headlights, interior light, convertible roof, hood/trunk/doors, windows, seat switching, boat anchor, and aircraft landing gear — fully customizable in Settings Studio. |
| **Hybrid Vehicle Odometer** | Owned vehicles saved to `player_vehicles` (Qbox/QBCore) or `owned_vehicles` (ESX) via `oxmysql` with optional auto-SQL + bounded Server KVP fallback, replicated statebag, batched saves, and server-side anti-spoof rate limiting. |
| **Calibrated Minimap & Compass** | Circle, Square, and Rectangle minimap alignment with waypoint edge pin, plus independent draggable **On-Foot Dial** & **In-Vehicle Frosted Compass Bar** (`Tape`, `Minimal`, `Pill`, `Tactical`) with automatic anti-duplication. |
| **Player Info & Weapon HUD** | **8 color-synced Player Info themes** (`Masonry`, `Stack`, `Card`, `Minimal`, `Banner`, `Skew`, `Bento`, `Split`) with `+/-` floating balance deltas + **7 zero-blur Frost-Ice Weapon HUD themes** & **111 weapon silhouettes**. |
| **Audio & Critical Vignette** | Authentic MP3 seatbelt buckle (`puttingseatbelt.mp3`), unbuckle (`seatbelt.mp3`), and seamless looping car seatbelt alarm (`carseatbeltalarm.mp3`) with **OneSync cabin audio sync** (co-occupants in the same car hear each other buckle/unbuckle), plus synthesized blinker click, two-tone driving door-ajar alarm, low-fuel chime, aircraft stall tone, and critical screen vignette. |
| **Settings Studio & Drag Editor** | Moveable drag-and-drop editor with Undo/Redo (`Ctrl+Z`/`Ctrl+Y`), 1px/10px arrow-key nudging, per-widget disable/restore (`eye-off` / `Delete`), automatic anti-duplication, 40+ curated palettes, live **10-language** selector (`EN`, `ID`, `ES`, `PT-BR`, `FR`, `DE`, `TR`, `RU`, `ZH`, `JA`) with localized compass cardinals, per-character KVP persistence, Admin server defaults (`/hudsetglobal`), and Cinematic Mode (`/hudcine`). |
| **Smart Anti-Overlap UI Guard** | Multi-script hide locks (`HideHud`/`ShowHud`) with auto-cleanup on resource stop, plus optional automatic NUI-focus hiding that **never hides during Chat or Notifications**. |

<details>
<summary><strong>🏎️ View All 23 Speedometer Models Across 6 Vehicle Classes</strong></summary>

<br />

| Vehicle Class | Count | Models |
|---|---|---|
| **Car** | 4 | `LFA Digital` · `S2000 Arch` · `Classic VDO` · `Twin 5-Pod` *(independent draggable Fuel & Temp pods)* |
| **Electric / EV** | 5 | `EV Sport Cockpit` · `EV Wave Orb` · `EV Drive TFT` · `EV Dual TFT` · `PCX EV RoadSync` |
| **Motorcycle** | 7 | `Street LCD` · `Superbike TFT` · `Neo-Retro Dot` · `Cafe Hybrid` · `Scrambler Glow` · `NMAX Turbo TFT` *(YECVT T/S Mode + VVA + Y-Shift 1-2-3)* · `PCX 160 RoadSync` *(Day/Night TFT)* |
| **Bicycle** | 3 | `Cycle Arc Ring` · `GPS Bike Computer` *(Day/Night LCD)* · `Cycle Minimal` *(pedaling & freewheel physics)* |
| **Boat** | 2 | `Smart Knob Dial` *(circular OLED bezel)* · `Marine Minimal` *(F/N/R direct-drive hydrodynamic physics)* |
| **Aircraft (Plane & Heli)** | 2 | `Aviation Smart Knob` *(live artificial horizon)* · `Digital EFIS Glass` *(turbine & governed rotor physics + stall alert)* |

</details>

---

## 🧩 Framework Compatibility

Only **`ox_lib`** is required. Leave `Config.Framework = 'auto'` in [config/shared.lua](config/shared.lua) to auto-detect your server automatically:

| Framework | Needs & Vitals | Player Info & Economy | Odometer SQL Table | Character KVP Key |
|---|---|---|---|---|
| **Qbox** (`qbx_core`) | `LocalPlayer.state` bags + metadata | `exports.qbx_core:GetPlayerData()` + `ox_inventory` | `player_vehicles` | `citizenid` |
| **QBCore** (`qb-core`) | `hud:client:UpdateNeeds` + `PlayerData.metadata` | `QBCore.Functions.GetPlayerData()` + `markedbills` / `ox_inventory` | `player_vehicles` | `citizenid` |
| **ESX Legacy** (`es_extended`) | `esx_status:onTick` + `esx:onPlayerDeath` / `esx:onPlayerSpawn` | `ESX.GetPlayerData()` + `esx:setJob` / `esx:setAccountMoney` | `owned_vehicles` | `identifier` |
| **Standalone** | Native GTA V HP/Armor/Stamina/Oxygen + optional events | Server ID, Clock, Active Weapon *(+ `customGetter`)* | Bounded Server KVP | Account KVP |

---

## ⚡ Performance

Engineered from the ground up for ultra-low resmon and smooth FiveM CEF FPS:

| State | Typical Resmon | Technical Highlights |
|---|---|---|
| **Server-Side** | `0.00ms` | 100% event-driven, zero polling threads, rate-limited OneSync events, bounded RAM cache (2,000 plates) + bounded KVP LRU (400 plates). |
| **Client On-Foot (Idle)** | `0.00ms – 0.01ms` | Zero `Wait(0)` loops (`stream/minimap.gfx` suppresses native bars), single consolidated adaptive scheduler, event-driven voice/stress/weapons/keybinds. |
| **Client Driving** | `~0.01ms – 0.03ms` | Single vehicle telemetry thread with Lua 5.4 localized natives, throttled fuel (600ms) / slow telemetry (500ms) / street names (350ms), IPC diffing on all NUI channels. |
| **NUI / CEF GPU** | Lightweight | **Zero CSS `backdrop-filter: blur`** & **zero CSS shadows**, lazy code-split speedometers & settings modal, self-terminating `requestAnimationFrame` loops, zero dev preview leak in production. |

---

## 🚀 Installation

> **No Node.js required for server owners!** The compiled production NUI (`web/build/`) is already included and ready to drag-and-drop.

### 1. Download & Place Resource
Download **`pulse-hud.zip`** from the **[Latest Release](https://github.com/1zetsubou/pulse-hud/releases/latest)** and extract the `pulse-hud` folder straight into your server `resources/` directory — or clone the repository:
```bash
git clone https://github.com/1zetsubou/pulse-hud.git
```

### 2. Configure `server.cfg`
Ensure **`ox_lib`** (and your framework, if used) starts **before** `pulse-hud`:
```cfg
ensure ox_lib

# Start your framework (if applicable):
# ensure qbx_core      # Qbox
# ensure qb-core       # QBCore
# ensure es_extended   # ESX Legacy (+ esx_status if used)

ensure pma-voice       # Optional (recommended for voice / radio / phone indicators)
ensure pulse-hud
```

### 3. Optional Settings
- Set default server locale (`en`, `id`, `es`, `pt-br`, `fr`, `de`, `tr`, `ru`, `zh`, or `ja`) in `server.cfg`:
  ```cfg
  setr ox:locale en
  ```
- Customize defaults, framework override (`Config.Framework`), or odometer table (`Config.Mileage.table`) in [config/shared.lua](config/shared.lua).
- Customize commands, default keybinds, seatbelt auto-defer, fuel bridge, and auto-hide rules in [config/client.lua](config/client.lua).

<details>
<summary><strong>🛠️ For Developers: Building the NUI From Source</strong></summary>

Only required if you modify files inside `web/src/`:
```bash
cd web
npm install
npm run check
npm run build
```
Run live browser Dev Preview (no FiveM required):
```bash
npm run dev
```

</details>

---

## 🎮 Commands & Keybinds

### Chat Commands
| Command | Permission | Description |
|---|---|---|
| `/hud` | Everyone | Open / close **Settings Studio** *(includes the **Edit Layout** button)* |
| `/hudcine` | Everyone | Toggle **Cinematic Mode** |
| `/hudsetglobal` | `group.admin` | Save your current HUD layout as the server-wide default (`GlobalState`) |
| `/hudresetglobal` | `group.admin` | Clear the server-wide default preset and fall back to `Config.Defaults` |

### Native FiveM Keybinds (`ox_lib`, `0.00ms` idle)
All vehicle controls are registered via `lib.addKeybind`, customizable in **`ESC → Settings → Key Bindings → FiveM`**, and **auto-synced live** inside `/hud` → **Vehicle Menu**:

| Action | Default Key | Configurable In |
|---|---|---|
| **Vehicle Control Menu** | `F6` | `Config.Keybinds.vehicleControls` / FiveM Key Bindings |
| **Seatbelt Toggle** | `B` | `Config.Keybinds.seatbelt` / FiveM Key Bindings |
| **Engine Toggle** | Unbound | `Config.Keybinds.engine` / FiveM Key Bindings |
| **Cruise Control** | Unbound | `Config.Keybinds.cruise` / FiveM Key Bindings |
| **Drive Mode (Cycle / Menu)** | Unbound | `Config.Keybinds.driveMode` / `driveModeMenu` |
| **CVT Y-Shift (1-2-3)** | Unbound | `Config.Keybinds.yShift` / FiveM Key Bindings |
| **Turn Signals & Hazard** | Unbound | `Config.Keybinds.indicatorLeft` / `Right` / `Hazard` |
| **Boat Anchor** | Unbound | `Config.Keybinds.boatAnchor` / FiveM Key Bindings |

---

## 🔌 Exports & API

<details>
<summary><strong>👁️ Visibility & Anti-Overlap UI Locks (Client)</strong></summary>

Multi-script safe: each calling resource holds its own lock (or explicit `reason` key) and automatically releases if that resource stops or restarts. **Chat** and **Notifications** are exempted automatically.

```lua
-- Per-resource lock (uses GetInvokingResource() automatically)
exports['pulse-hud']:SetHudVisible(false)
exports['pulse-hud']:SetHudVisible(true)

-- Shorthand with optional explicit reason key
exports['pulse-hud']:HideHud('garage_menu')
exports['pulse-hud']:ShowHud('garage_menu')

-- Utilities & UI modes
local isVisible = exports['pulse-hud']:IsHudVisible()
local locks     = exports['pulse-hud']:GetHudHideLocks()
exports['pulse-hud']:ClearHudHideLocks()
exports['pulse-hud']:SetCinematicMode(true)
exports['pulse-hud']:OpenSettings()
exports['pulse-hud']:OpenEditor()
exports['pulse-hud']:ResetSettings()

local framework = exports['pulse-hud']:GetFramework() -- 'qbox' | 'qb' | 'esx' | 'standalone'
```

Also supports `LocalPlayer.state:set('hideHud', true/false, false)` and client events `pulse-hud:client:setVisible`, `hud:client:ToggleHud`, `qbx_hud:client:hideHud`, `qbx_hud:client:showHud`.

</details>

<details>
<summary><strong>⛽ Fuel, Odometer & Vehicle Controls (Client & Server)</strong></summary>

```lua
-- Client: Fuel, Engine Telemetry & Odometer
local fuel     = exports['pulse-hud']:GetFuel(vehicle)
local provider = exports['pulse-hud']:GetFuelProvider()
local km       = exports['pulse-hud']:GetMileage()
local entKm    = exports['pulse-hud']:GetMileageByEntity(vehicle)
local plateKm  = exports['pulse-hud']:GetMileageByPlate('ABC 123')

-- Engine Telemetry (Coolant °C, Oil °C, Oil Pressure ×100kPa) — optional override for mechanic/ECU scripts
-- Accepts partial or full values, plus optional ttlMs; auto-clears on vehicle exit or resource stop.
exports['pulse-hud']:SetVehicleTelemetry({
    coolantTemp   = 118.5, -- 40..130 °C (optional)
    oilTemp       = 142.0, -- 40..160 °C (optional)
    oilPressure   = 1.1,   -- 0..8 ×100kPa (optional)
    coolantHealth = 25,    -- 0..100 % radiator/coolant life (optional, feeds thermal physics)
    oilHealth     = 18,    -- 0..100 % oil life (optional, feeds pressure/heat physics)
}, 5000) -- optional TTL in ms
exports['pulse-hud']:ClearVehicleTelemetry()
local telemetry    = exports['pulse-hud']:GetVehicleTelemetry() -- { coolantTemp, oilTemp, oilPressure, coolantHealth, oilHealth, provider }
local teleProvider = exports['pulse-hud']:GetTelemetryProvider()

-- Client: Seatbelt, Cruise, Drive Mode, Y-Shift & Vehicle Controls
exports['pulse-hud']:ToggleSeatbelt()
exports['pulse-hud']:SetSeatbelt(true, false)
local buckled = exports['pulse-hud']:IsSeatbeltOn()

exports['pulse-hud']:ToggleCruise()
exports['pulse-hud']:SetCruise(true, 25.0, false)
local cruiseOn    = exports['pulse-hud']:IsCruiseActive()
local cruiseSpeed = exports['pulse-hud']:GetCruiseSpeed() -- m/s

local mode   = exports['pulse-hud']:GetDriveMode()
exports['pulse-hud']:SetDriveMode('SPORT', false)
exports['pulse-hud']:CycleDriveMode()
exports['pulse-hud']:OpenDriveModeMenu()
local isCvt  = exports['pulse-hud']:IsCvtVehicle()
local yShift = exports['pulse-hud']:GetYShift() -- 0..3
exports['pulse-hud']:SetYShift(2, false)
exports['pulse-hud']:CycleYShift()

exports['pulse-hud']:ToggleIndicator('hazard') -- 'left' | 'right' | 'hazard'
exports['pulse-hud']:ToggleBoatAnchor()
exports['pulse-hud']:ToggleVehicleControls(true) -- open/close Car Control Menu

-- Server Exports
local srvEntKm   = exports['pulse-hud']:GetMileageByEntity(vehicleEntity)
local srvPlateKm = exports['pulse-hud']:GetMileageByPlate('ABC 123')
```

</details>

<details>
<summary><strong>🌡️ Engine Telemetry Setup Guide — Coolant, Oil Temp &amp; Oil Pressure (Beginner-Friendly)</strong></summary>

Powers the **Coolant Temp (`40–130°C`)**, **Oil Temp (`40–160°C`)**, and **Oil Pressure (`0–8 ×100kPa`)** gauges & warning lights across 9 speedometers (`LFA`, `S2000`, `Miata`, `EV Sport`, and Moto clusters).

> **How it works:** Your mechanic/damage script keeps **all of its own rules** (smoke, stalls, engine damage, repair prices). `pulse-hud` simply acts as the **live dashboard display** reading those values — and any value your script does not provide automatically falls back to `pulse-hud`'s built-in realistic thermal physics.

---

#### ✅ Step 0 — Check If You Even Need To Set Anything Up
You do **NOT** need to edit a single line of code if:
- Your server has **no mechanic/wear script** *(built-in thermal physics works out of the box)*, **OR**
- You already use **`jg-mechanic`**, **`t1ger_mechanic`**, **`jim-mechanic`**, **`qbx_mechanicjob`**, **`qb-mechanicjob`**, **`RealisticVehicleFailure`**, **`bbv-engineheat`**, or any script that modifies GTA's native `SetVehicleEngineTemperature` / `SetVehicleOilLevel` *(all auto-detected automatically when `Config.VehicleTelemetry.provider = 'auto'`)*.

---

#### 🧭 Which Method Should I Use? (Quick Picker)

| Your Mechanic / Custom Script Situation | Best Method |
|---|---|
| Paid/escrow script with a getter export or statebag in its docs | **Method A** (`customGetter` in `config/client.lua`) |
| Script triggers a client event (`TriggerEvent` / `RegisterNetEvent`) | **Method B** (`AddEventHandler` in `config/client.lua`) |
| Script has an open/editable file (`client/editable.lua`, `config/functions.lua`, `bridge/`) | **Method C** (`SetVehicleTelemetry` export) |
| Server-side script, or you want **passengers** to see the same gauge too | **Method D** (1-line Entity Statebag) |

---

#### 🟢 Method A — Connect Inside `pulse-hud/config/client.lua` *(Recommended for Paid/Escrow Scripts)*
You **never** need to touch your mechanic script's files.

1. Open **`pulse-hud/config/client.lua`** and scroll to **`Config.VehicleTelemetry`**.
2. Replace `customGetter = nil` with the example matching your script (return only the fields your script has — leave the rest `nil` so `pulse-hud` fills them automatically):

```lua
-- Example 1: Reading part health (0-100%) from another mechanic script's export
Config.VehicleTelemetry.customGetter = function(vehicle, plate)
    -- Replace 'my-mechanic' & export names with the ones from your mechanic script's docs
    local oilPct      = exports['my-mechanic']:GetOilHealth(plate)      -- 0..100
    local radiatorPct = exports['my-mechanic']:GetRadiatorHealth(plate) -- 0..100
    return {
        oilHealth     = oilPct,      -- low oil -> drops oil pressure & raises oil temp automatically
        coolantHealth = radiatorPct, -- low radiator -> raises coolant temp into red zone automatically
    }
end
```

```lua
-- Example 2: Reading values from a vehicle Statebag set by your mechanic / ECU script
Config.VehicleTelemetry.customGetter = function(vehicle, plate)
    local st = Entity(vehicle).state
    return {
        coolantTemp = st.myScriptCoolant,  -- exact °C (40..130)
        oilTemp     = st.myScriptOilTemp,  -- exact °C (40..160)
        oilPressure = st.myScriptOilPress, -- exact ×100kPa (0..8)
    }
end
```

3. Save the file and run `restart pulse-hud` in your server console.

##### 🔄 Converting Different Scales & Units *(If Your Script Uses Different Numbers)*
Many paid/free scripts use `0–1000`, `0.0–1.0`, Fahrenheit (`°F`), `PSI`, or simple `true/false` overheat flags. Just convert them in 1 line inside `customGetter`:

| Your Script's Format | Convert to `pulse-hud` Format | One-Line Lua Formula |
|---|---|---|
| Health on `0 – 1000` scale | `0 – 100` (%) | `val / 10` |
| Health on `0.0 – 1.0` decimal | `0 – 100` (%) | `val * 100` |
| Temperature in Fahrenheit (`°F`) | Celsius (`°C`) | `(tempF - 32) * 5 / 9` |
| Oil pressure in `PSI` | `×100kPa` (`bar`) | `psi * 0.06895` |
| Oil pressure in raw `kPa` | `×100kPa` (`bar`) | `kpa / 100` |
| Boolean flag (`isOverheating = true`) | Red-zone coolant temp | `isOverheating and 125.0 or nil` |
| Boolean flag (`lowOil = true`) | Low-oil warning pressure | `lowOil and 0.8 or nil` |

```lua
-- Complete conversion example inside pulse-hud/config/client.lua:
Config.VehicleTelemetry.customGetter = function(vehicle, plate)
    local st = Entity(vehicle).state

    local oilPct   = st.oilDurability and (st.oilDurability / 10) or nil       -- 0..1000 -> 0..100%
    local radPct   = st.radiatorFrac  and (st.radiatorFrac * 100) or nil       -- 0.0..1.0 -> 0..100%
    local coolC    = st.engineTempF   and ((st.engineTempF - 32) * 5 / 9) or nil -- °F -> °C
    local oilPress = st.oilPsi        and (st.oilPsi * 0.06895) or nil         -- PSI -> ×100kPa

    if st.isOverheating == true then coolC = 125.0 end
    if st.lowOilWarning == true then oilPress = 0.8 end

    return {
        coolantTemp   = coolC,
        oilPressure   = oilPress,
        coolantHealth = radPct,
        oilHealth     = oilPct,
    }
end
```

---

#### 🟡 Method B — Script Sends a Client Event (`AddEventHandler` — Zero Edits to Mechanic Script)
If your mechanic or overheat script broadcasts updates via a client event (check its docs or editable file for `TriggerEvent(...)` / `TriggerClientEvent(...)`), simply paste a listener at the **very bottom** of **`pulse-hud/config/client.lua`**:

```lua
-- Example 1: Mechanic script broadcasts a table of wear/temperature data
-- (Use RegisterNetEvent if the event comes from the server via TriggerClientEvent)
RegisterNetEvent('my-mechanic:client:updateVehicleWear', function(data)
    if type(data) ~= 'table' then return end
    exports['pulse-hud']:SetVehicleTelemetry({
        coolantHealth = data.radiator,    -- 0..100 % (or use coolantTemp = data.temp)
        oilHealth     = data.oil,         -- 0..100 % (or use oilTemp / oilPressure)
    }, 5000) -- optional TTL (5s): returns to automatic if updates stop
end)

-- Example 2: Overheat script only triggers simple on/off events
AddEventHandler('my-overheat:client:overheatState', function(isOverheating)
    if isOverheating then
        exports['pulse-hud']:SetVehicleTelemetry({ coolantTemp = 124.0 })
    else
        exports['pulse-hud']:ClearVehicleTelemetry()
    end
end)
```

---

#### 🔵 Method C — Push From Your Mechanic / Overheat Script's Editable File *(Client Export)*
Most paid scripts include an open client file such as `client/editable.lua`, `editable/client.lua`, `config/functions.lua`, or `bridge/`.

1. Find the loop or hook where your script updates engine temperature, oil wear, or radiator damage (or shows an overheat/low-oil notification).
2. Paste this block right there (the `GetResourceState` check ensures your script never errors if `pulse-hud` is stopped or restarted):

```lua
if GetResourceState('pulse-hud') == 'started' then
    -- Option 1: Send exact gauge numbers (only include the ones your script has)
    exports['pulse-hud']:SetVehicleTelemetry({
        coolantTemp = 118.0, -- 40..130 °C
        oilTemp     = 140.0, -- 40..160 °C
        oilPressure = 1.1,   -- 0..8 ×100kPa (< 1.3 turns on the low-oil warning light)
    }, 3000) -- optional TTL (ms): auto-returns to normal if your script stops updating for 3s

    -- Option 2: Or just send part health (0..100%) and let pulse-hud calculate realistic physics!
    -- exports['pulse-hud']:SetVehicleTelemetry({
    --     coolantHealth = 20, -- 0..100 %
    --     oilHealth     = 15, -- 0..100 %
    -- }, 3000)
end
```

3. *(Optional)* Inside your script's repair/service function, immediately clear the override:
```lua
if GetResourceState('pulse-hud') == 'started' then
    exports['pulse-hud']:ClearVehicleTelemetry()
end
```
*(Overrides also auto-clear whenever the player exits/switches vehicles or if your script stops.)*

---

#### 🟣 Method D — Sync to Both Driver & Passengers *(1-Line Entity Statebag — Client or Server)*
If your script runs **server-side** or you want **passengers** to see the exact same gauge readings via OneSync, just set a statebag on the vehicle entity — no export call needed:

```lua
-- Set individual keys (works from either client-side or server-side):
Entity(vehicle).state:set('coolantTemp', 118.0, true)   -- 40..130 °C
Entity(vehicle).state:set('oilTemp', 142.0, true)       -- 40..160 °C
Entity(vehicle).state:set('oilPressure', 1.1, true)     -- 0..8 ×100kPa

-- Or set part wear % (0..100):
Entity(vehicle).state:set('coolantHealth', 25, true)    -- or 'radiatorHealth'
Entity(vehicle).state:set('oilHealth', 18, true)

-- Or send multiple fields at once in one table:
Entity(vehicle).state:set('engineTelemetry', {
    coolantTemp = 118.0,
    oilTemp     = 142.0,
    oilPressure = 1.1,
}, true)

-- Reset back to automatic simulation (e.g. after mechanic repair):
Entity(vehicle).state:set('engineTelemetry', nil, true)
```

---

#### 🔒 What If My Paid Script Is 100% Locked Escrow?
If a paid script has **no** exports, **no** statebags, **no** events, and **no** editable files, FiveM's asset escrow prevents any HUD from reading its encrypted local variables directly. Even then:
- Whenever that script reduces GTA's native `SetVehicleEngineHealth`, heats `SetVehicleEngineTemperature`, or drains `SetVehicleOilLevel`, **`pulse-hud` still reacts automatically**.
- To get exact per-part oil/coolant readings, ask that script's author for a single getter export or Entity Statebag key and plug it into **Method A** above.

---

#### 📋 Field Cheat-Sheet & Gauge Behavior

| Field | Range | Unit | Effect on Speedometer |
|---|---|---|---|
| `coolantTemp` | `40` – `130` | `°C` | Directly moves Coolant gauge (`≥ 110°C` enters red overheat zone) |
| `oilTemp` | `40` – `160` | `°C` | Directly moves Oil Temp gauge (`≥ 135°C` triggers red warning glow) |
| `oilPressure` | `0` – `8` | `×100kPa` | Directly moves Oil Pressure gauge (`< 1.3` while running turns on Oil Warning light) |
| `coolantHealth` | `0` – `100` | `%` | `< 95%` gradually heats up Coolant Temp into red zone (stronger at high RPM) |
| `oilHealth` | `0` – `100` | `%` | `< 95%` gradually drops Oil Pressure & raises Oil Temp into warning zones |

#### 🔍 Quick 5-Second Test In-Game
Sit in any vehicle and run this on the client (e.g. via `runcode` or a quick test command) to confirm which `provider` is active and verify your numbers are arriving:
```lua
print(json.encode(exports['pulse-hud']:GetVehicleTelemetry(), { indent = true }))
```

</details>

<details>
<summary><strong>🧬 Player Info, Weapon & Dynamic Custom Status API (Client)</strong></summary>

Custom statuses automatically inherit **all 15 HUD indicator styles**!

```lua
-- Player Info & Active Weapon
local info   = exports['pulse-hud']:GetPlayerInfo()
exports['pulse-hud']:RefreshPlayerInfo()
local weapon = exports['pulse-hud']:GetWeaponInfo()

-- Dynamic Custom Status Indicators
exports['pulse-hud']:AddCustomStatus({
    id = 'bleeding',
    label = 'Bleeding',
    icon = 'bleed', -- bleed | flame | pill | skull | snowflake | star | spark | heart | shield | ...
    value = 75,     -- 0..100
    color = '#ff4d5e',
    pulse = true,
    hideZero = true,
})
exports['pulse-hud']:UpdateCustomStatus('bleeding', 40) -- number or patch table { value = 40, pulse = false }
exports['pulse-hud']:RemoveCustomStatus('bleeding')
local statuses = exports['pulse-hud']:GetCustomStatuses()
```

</details>

---

## 🔗 Bridges & Integrations

- **Universal Fuel Bridge (`Config.Fuel.provider = 'auto'`)**: Auto-detects `ox_fuel`, `Renewed-Fuel`, `rcore_fuel`, `ti_fuel`, `lc_fuel`, `LegacyFuel`, `ps-fuel`, `lj-fuel`, `cdn-fuel`, `ND_Fuel`, `cc-fuel`, `hyon_gas_station`, `frfuel`, `BigDaddy-Fuel`, `qs-fuelstations`, `jg-fuel`, `okokGasStation`, `ak47_fuel`, `cd_fuel`, `dusa_fuel`, `x-fuel`, `codem-xfuel`/`v2`, `myFuel`, `lyre_fuel`, native fallback, or custom adapters (`customGetter`/`customSetter`).
- **Universal Engine Telemetry Bridge (`Config.VehicleTelemetry.provider = 'auto'`)**: Auto-detects `jg-mechanic` (`servicingData`), `t1ger_mechanic` (`GetCorePartHealth` / `GetServicePartMileage`), `jim-mechanic`, `qbx_mechanicjob` / `qb-mechanicjob`, plus GTA native `GetVehicleOilLevel` (`RealisticVehicleFailure`) and Entity Statebags (`coolantTemp`, `oilTemp`, `oilPressure`, `coolantHealth` / `radiatorHealth`, `oilHealth`, `engineTelemetry`) — with `SetVehicleTelemetry` / `ClearVehicleTelemetry` / `GetVehicleTelemetry` client exports, `customGetter` hook, and seamless built-in thermal fallback at `0.00ms` idle.
- **Voice, Radio & Phone Call Bridge**: Native support for `pma-voice` (+ optional `0.00ms` idle **3D Voice Range Ring**), `sd-phone` *(with speakerphone bystander filter)*, `lb-phone` *(with in-call mute sync)*, `qs-smartphone` / `qs-smartphone-pro`, and universal `callChannel` fallback.
- **Seatbelt, Harness & Nitrous Auto-Sync**: Auto-defers to `qbx_seatbelt` / `esx_seatbelt` / `seatbelt` / `zyke_seatbelt` if running, auto-detects `harness` statebags, and supports `nitro`/`nitrous`/`nos` statebags + `hud:client:UpdateNitrous`.

---

## 🙏 Credits

A huge thank you to the community projects that inspired and powered parts of this resource:

- **HUD Design & Concept Inspiration**: [vexxdfn/vexxd_hud](https://github.com/vexxdfn/vexxd_hud)
- **Svelte 5 + FiveM NUI Boilerplate**: [nurrifqialhusaini/svelte5-fivem](https://github.com/nurrifqialhusaini/svelte5-fivem)
- **Vehicle Mileage Reference & Compatibility**: [jgscripts/jg-vehiclemileage](https://github.com/jgscripts/jg-vehiclemileage)

---

## 📄 License

`pulse-hud` is free, open-source software licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE) for full terms.  
You are free to use, modify, and share this resource for your community, provided any distributed derivative remains open-source under GPL-3.0 (not resold as closed-source / encrypted escrow).

---

## 📈 Statistics & Repo Growth

<div align="center">

<a href="https://github.com/1zetsubou/pulse-hud/releases">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./.github/stats/repo-stats-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset="./.github/stats/repo-stats-light.svg" />
    <img alt="Pulse HUD — Downloads, Watchers & Stars Chart" src="./.github/stats/repo-stats-light.svg" />
  </picture>
</a>

<p>
  <a href="https://github.com/1zetsubou/pulse-hud">
    <img src="https://komarev.com/ghpvc/?username=1zetsubou-pulse-hud&label=Views&color=0ea5e9&style=flat-square" alt="Repository Views" />
  </a>
  <a href="https://github.com/1zetsubou/pulse-hud/releases">
    <img src="https://img.shields.io/github/downloads/1zetsubou/pulse-hud/total?style=flat-square&logo=github&label=Downloads&color=10b981&labelColor=0d1117" alt="Total Downloads" />
  </a>
  <a href="https://github.com/1zetsubou/pulse-hud/watchers">
    <img src="https://img.shields.io/github/watchers/1zetsubou/pulse-hud?style=flat-square&logo=github&label=Watchers&color=38bdf8&labelColor=0d1117" alt="GitHub Watchers" />
  </a>
  <a href="https://github.com/1zetsubou/pulse-hud/stargazers">
    <img src="https://img.shields.io/github/stars/1zetsubou/pulse-hud?style=flat-square&logo=github&label=Stars&color=f59e0b&labelColor=0d1117" alt="GitHub Stars" />
  </a>
  <a href="https://github.com/1zetsubou/pulse-hud/network/members">
    <img src="https://img.shields.io/github/forks/1zetsubou/pulse-hud?style=flat-square&logo=github&label=Forks&color=8b5cf6&labelColor=0d1117" alt="GitHub Forks" />
  </a>
  <a href="https://github.com/1zetsubou/pulse-hud/commits/main">
    <img src="https://img.shields.io/github/last-commit/1zetsubou/pulse-hud?style=flat-square&logo=git&label=Last%20Update&color=0284c7&labelColor=0d1117" alt="Last Commit" />
  </a>
  <img src="https://img.shields.io/github/repo-size/1zetsubou/pulse-hud?style=flat-square&label=Size&color=334155&labelColor=0d1117" alt="Repository Size" />
</p>

<br />
<strong>If you find <code>pulse-hud</code> useful for your FiveM server, please consider leaving a ⭐ Star on GitHub!</strong>

</div>
