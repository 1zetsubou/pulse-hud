Config = Config or {}

-- Chat/console commands. Set any entry to false to disable it.
-- Note: Layout Editor is opened directly via /hud -> Edit Layout (or exports['pulse-hud']:OpenEditor()),
-- and Vehicle Control Menu is opened via FiveM Key Bindings (default F6, or exports['pulse-hud']:ToggleVehicleControls()).
Config.Commands = {
    settings = 'hud',
    cinematic = 'hudcine',
}

-- Optional default keybinds via ox_lib. Leave empty ('') to avoid conflicting with server keybinds
-- (players can still bind Drive Mode anytime in FiveM Settings -> Key Bindings -> FiveM with 0.00ms idle cost).
Config.Keybinds = {
    settings = '',
    editor = '',
    cinematic = '',
    driveMode = '',
    driveModeMenu = '',
    yShift = '',
    cruise = '',
    seatbelt = 'B',
    indicatorLeft = '',
    indicatorRight = '',
    indicatorHazard = '',
    boatAnchor = '',
    vehicleControls = 'F6',
    engine = '',
}

-- Built-in Seatbelt / Harness system (0.00ms idle via ox_lib keybind).
-- mode = 'auto' (recommended: auto-disables if an external seatbelt resource is running)
--      | true (always enabled) | false (disabled)
-- Note for QBCore users: if you keep qb-smallresources' built-in seatbelt enabled, set mode = false (or disable qb-smallresources' seatbelt to use pulse-hud's seatbelt + OneSync cabin audio).
Config.Seatbelt = {
    mode = 'auto',
    externalResources = {
        'qbx_seatbelt',
        'esx_seatbelt',
        'seatbelt',
        'zyke_seatbelt',
    },
    ejectSpeedKmh = 95.0, -- Impact deceleration delta (km/h) to eject unbuckled occupants
    preventExitWhileBuckled = true, -- Block vehicle exit (F) while buckled (set false to eliminate buckled Wait(0) check)
    notify = true,
}

-- Optional 0.00ms ox_lib Vehicle Controls (Interactive Car Menu, Turn Signals, Hazard, Boat Anchor).
Config.VehicleControls = {
    menuEnabled = true,        -- Interactive Vehicle Control Menu (F6 / /carcontrol)
    allowPassengers = true,    -- Passengers can toggle their own door/window and switch free seats
    updateMs = 200,            -- Live state refresh cadence while the menu is open (0.00ms when closed)
    blinkers = true,           -- Left / Right / Hazard turn signal keybinds
    boatAnchor = true,         -- Toggle boat anchor safely at low speed
    anchorMaxSpeedKmh = 18.0,  -- Max boat speed (km/h) allowed to drop anchor
    notify = true,
}

-- Optimized 0.00ms Cruise Control / Speed Limiter (uses ox_lib keybind + native SetVehicleMaxSpeed, zero Wait(0) loops).
Config.Cruise = {
    enabled = true,
    minSpeedKmh = 20,        -- Minimum speed required to engage Cruise Control (km/h)
    maxSpeedKmh = 0,         -- Optional upper speed limit for Cruise Control (0 = unlimited)
    cancelOnBrake = true,    -- Automatically disengage when pressing brake or handbrake
    cancelOnCrash = true,    -- Automatically disengage on hard crash impact
    notify = true,           -- Show ox_lib notification on toggle
}

-- Event-driven Player Info & Active Weapon HUD (0.00ms idle — no fast polling loops).
-- Auto-detects Qbox, QBCore, ESX, ox_inventory & rcore_gangs.
Config.PlayerInfo = {
    enabled = true,
    currency = '$',                 -- Currency symbol ('$', 'Rp', '€', etc.)
    numberFormat = 'en-US',         -- Number formatting locale ('en-US', 'id-ID', 'de-DE', etc.)
    dirtyMoneyItem = 'black_money', -- ox_inventory dirty money item (QBCore fallback checks 'markedbills')
    cashIsItem = false,             -- Set true if cash is stored purely as an ox_inventory item
    cashItem = 'money',             -- ox_inventory item name used when cashIsItem = true
    components = {
        serverId = true,
        time = true,
        job = true,
        gang = true,
        cash = true,
        bank = true,
        dirtyMoney = true,
        weapon = true,
    },
    -- Optional custom adapter returning partial/full table:
    -- { job?, jobGrade?, onDuty?, gang?, gangGrade?, cash?, bank?, dirtyMoney? }
    ---@type fun(): table?
    customGetter = nil,
}

-- Vehicle Drive Modes (Car/Moto: ECO / NORMAL / SPORT / RACE; EV: ECO / NORMAL / SPORT; CVT: TOWN / SPORT).
-- Synced per-vehicle via Entity statebag and directly drives speedometer throttle-blip needle physics.
Config.DriveModes = {
    enabled = true,
    defaultMode = 'NORMAL',      -- 'ECO' | 'NORMAL' | 'SPORT' | 'RACE'
    affectPerformance = true,    -- Driver-only ModifyVehicleTopSpeed + SetVehicleCheatPowerIncrease (cleanly restored on exit)
    affectFuel = true,           -- Differential fuel burn scaling across ALL supported free & paid fuel scripts
    useContextMenu = false,      -- false = driveMode keybind cycles directly; true = opens ox_lib context UI picker
    notify = true,               -- Show ox_lib toast when switching mode
    profiles = {
        ECO    = { powerMult = 0.85, topSpeedPct = -16.0, fuelMult = 0.78 },
        NORMAL = { powerMult = 1.00, topSpeedPct = 0.0,   fuelMult = 1.00 },
        SPORT  = { powerMult = 1.12, topSpeedPct = 10.0,  fuelMult = 1.25 },
        RACE   = { powerMult = 1.24, topSpeedPct = 20.0,  fuelMult = 1.55 },
    },
}

-- Yamaha NMAX Turbo Tech MAX 2026 style CVT / YECVT Riding Modes (TOWN / SPORT + automatic VVA + 3-level Y-Shift).
-- Active on Class-8 motorcycles listed in Config.Cvt.models or auto-detected 1-gear scooters (never uses ECO/NORMAL/RACE).
Config.Cvt = {
    enabled = true,
    autoDetectSingleGear = true,   -- Auto-detect vanilla/addon 1-gear scooters via CHandlingData nInitialDriveGears == 1
    defaultMode = 'TOWN',          -- 'TOWN' (T-Mode) | 'SPORT' (S-Mode)
    vvaRpmThreshold = 0.62,        -- Automatic VVA cam-lobe engagement (~6,000 RPM)
    yShiftEnabled = true,          -- 3-level electric CVT pulley step (0 -> 1 -> 2 -> 3)
    autoYShift = true,             -- Automatic YECVT kickdown stepping under full throttle (overridden by manual Y-Shift keybind)
    yShiftResetStopSpeedKmh = 3.0, -- Auto-reset Y-Shift to 0 when scooter comes to a stop
    yShiftCoastResetSec = 3.0,     -- Auto-reset Y-Shift to 0 after coasting off-throttle for 3 seconds
    yShiftDecelBrake = { 0.0, 0.32, 0.62, 0.95 }, -- Progressive off-throttle YECVT engine-brake drag (levels 0..3)
    profiles = {
        TOWN  = { powerMult = 0.88, topSpeedPct = -10.0, fuelMult = 0.80 },
        SPORT = { powerMult = 1.14, topSpeedPct = 10.0,  fuelMult = 1.30 },
    },
    yShiftLevels = {
        [1] = { powerBonus = 0.05, topSpeedBonus = 2.0, fuelBonus = 0.08, rpmBoost = 0.08 },
        [2] = { powerBonus = 0.10, topSpeedBonus = 4.0, fuelBonus = 0.16, rpmBoost = 0.16 },
        [3] = { powerBonus = 0.16, topSpeedBonus = 7.0, fuelBonus = 0.25, rpmBoost = 0.24 },
    },
    -- Model names or hashes that support Yamaha YECVT 3-level Y-Shift (other CVT models like PCX/Vario run pure V-Matic CVT without Y-Shift)
    yShiftModels = {
        'nmax',
        'nmaxturbo',
        'nmax155',
        'aerox',
        'aerox155',
        'lexi',
        'lexi125',
        'lexi155',
        'xmax',
        'xmax250',
    },
    -- All model names or hashes treated as petrol CVT matic scooters (O(1) hashed at startup)
    models = {
        'faggio',
        'faggio2',
        'faggio3',
        'nmax',
        'nmaxturbo',
        'nmax155',
        'aerox',
        'aerox155',
        'lexi',
        'lexi125',
        'lexi155',
        'vario',
        'vario125',
        'vario150',
        'vario160',
        'pcx',
        'pcx160',
        'xmax',
        'xmax250',
        'adv150',
        'adv160',
        'vespa',
        'scoopy',
        'beat',
        'stylo',
        'mio',
        'filano',
        'fazzio',
        'freego',
    },
}

-- Adaptive polling intervals in milliseconds (0.00ms idle on foot via adaptive backoff + consolidated scheduler).
-- Note: Fuel is sampled inside the vehicle telemetry loop at fuelMs (zero duplicate threads, 0.00ms on foot).
Config.Ticks = {
    statusMs = 300,
    voiceMs = 200,
    fuelMs = 600,
    vehicleMs = 65,
    minimapCheckMs = 1500,
    visibilityMs = 300,
    compassMoveMs = 65,
    compassIdleMs = 350,
}

-- Global HUD visibility rules.
Config.Visibility = {
    hideWhenLoggedOut = true,
    hideOnPause = true,
    hideWhenScreenFaded = true,
    hideWhenDead = false,
    -- Auto-hide HUD whenever another script opens a full-screen NUI (garages, clothing, inventory, banking, adminmenu, etc.).
    -- Automatically exempts pulse-hud itself (/hud, /hudedit, /carcontrol), Chat (never hides when chatting),
    -- and Notifications (toast notifications like ox_lib notify never take NUI focus and are whitelisted below).
    hideOnNuiFocus = true,
    -- Keep HUD visible if another NUI keeps game input active (SetNuiFocusKeepInput(true), e.g. phone/radial while driving).
    ignoreKeepInputNui = true,
    -- Keep HUD visible whenever Chat is open (syncs via chatOpen/chatTyping statebags & exports.chat:isChatOpen()).
    ignoreChatFocus = true,
    -- Resources that are NEVER allowed to hide the HUD (chat & notification scripts whose UI always overlays gameplay).
    neverHideResources = {
        'chat',
        'ox_lib',
        'okokNotify',
        'qs-notify',
        'bulletin',
        't-notify',
        'mythic_notify',
        'qb-notify',
        'esx_notify',
    },
}

-- Optional stress screen effects (qbx_core itself does not apply blur/shake).
Config.Stress = {
    enabled = true,
    minimumForEffects = 50,
    effectCooldownMs = 15000,
    blurEnabled = true,
    shakeEnabled = true,
    disableOnDead = true,
    tiers = {
        { min = 50, max = 69, blurMs = 700, shake = 0.04, cooldownMs = 30000 },
        { min = 70, max = 84, blurMs = 1000, shake = 0.08, cooldownMs = 20000 },
        { min = 85, max = 100, blurMs = 1400, shake = 0.14, cooldownMs = 12000 },
    },
}

-- Circular, square & rectangle minimap integration (script-gfx + full-bleed runtime masks).
Config.Minimap = {
    -- Hides vanilla GTA/FiveM health & armor bars beneath the radar:
    --   'gfx' (default, 0.00ms): uses patched stream/minimap.gfx + one-shot SETUP_HEALTH_ARMOUR(3).
    --   'lua' (~0.02ms while radar visible): per-frame Scaleform fallback if stream/minimap.gfx is removed/overridden.
    --   false: disables bar suppression.
    hideNativeBars = 'gfx',
    hideNorthBlip = true,
    -- Show radar live while dragging/resizing in /hudedit so alignment is easy to verify.
    showDuringEditor = true,
    -- Slightly oversizes the circular mask (1.00 = exact aperture edge) so the soft edge tucks under the SVG rim.
    maskScale = 1.04,
    -- False (recommended for 0.00ms idle): GTA's native radar rotates smoothly & clips cleanly to the circle mask with zero Wait(0) loops.
    -- True: forces per-frame LockMinimapPosition/Angle (adds ~0.03-0.05ms while radar is visible).
    lockToPlayer = false,
    -- World distance spanned by the locked radar (only used when lockToPlayer = true).
    zoomDistance = 130.0,
    -- Distance (meters) past which the waypoint renders as a purple pin along the circular ring edge (0 disables).
    blipRange = 120.0,
    -- Zoom level applied cleanly once on apply/enter when lockToPlayer = false.
    legacyZoom = 1100,
    -- Fine-tuning offsets (fractions of circle diameter). +X right, +Y down.
    calibration = {
        offsetX = 0.0,
        offsetY = 0.0,
    },
}

-- Universal Fuel Bridge configuration.
-- provider = 'auto' (recommended) | 'custom' | 'native' | '<exact resource name>'
Config.Fuel = {
    provider = 'auto',
    hideOnBicycles = true,
    -- Extra model names or hashes treated as electric (displays lightning icon instead of gas pump).
    electricModels = {
        'raiden',
        'neon',
        'cyclone',
        'cyclone2',
        'voltic',
        'voltic2',
        'tezeract',
        'dilettante',
        'dilettante2',
        'imorgon',
        'khamelion',
        'surge',
        'iwagen',
        'omnisegt',
        'powersurge',
        'virtue',
        'buffalo5',
        'coureur',
    },
    -- Auto-detection priority order (free GitHub + paid FiveM scripts).
    priority = {
        -- Statebag / modern Qbox-friendly
        'ox_fuel',
        'Renewed-Fuel',
        -- Non-standard / multi-return export APIs
        'rcore_fuel',
        'ti_fuel',
        -- Popular free / open-source GitHub scripts (GetFuel)
        'lc_fuel',
        'LegacyFuel',
        'ps-fuel',
        'lj-fuel',
        'cdn-fuel',
        'ND_Fuel',
        'nd_fuel',
        'cc-fuel',
        'hyon_gas_station',
        'frfuel',
        'BigDaddy-Fuel',
        -- Popular paid FiveM scripts (GetFuel)
        'qs-fuelstations',
        'jg-fuel',
        'okokGasStation',
        'ak47_fuel',
        'ak47_qb_fuel',
        'cd_fuel',
        'dusa_fuel',
        'x-fuel',
        'codem-xfuel',
        'codem-xfuelv2',
        'myFuel',
        'lyre_fuel',
    },
    -- Optional custom adapters used when Config.Fuel.provider == 'custom'.
    -- customGetter: return (fuelLevel: number 0..100, fuelType?: 'petrol' | 'diesel' | 'electric')
    -- customSetter: apply adjusted fuel level (0..100) for Drive Mode fuel scaling
    ---@type fun(vehicle: integer): number?, string?
    customGetter = nil,
    ---@type fun(vehicle: integer, level: number)?
    customSetter = nil,
}

-- Universal Engine Telemetry Bridge (Coolant Temp °C, Oil Temp °C, Oil Pressure ×100kPa).
-- Feeds all 9 clusters with thermal/oil gauges (LFA, S2000, Miata, EV Sport, Moto clusters)
-- while falling back seamlessly to built-in thermal physics when no mechanic script is active.
-- provider = 'auto' (recommended) | 'custom' | 'native' | '<exact resource name>'
Config.VehicleTelemetry = {
    provider = 'auto',
    -- Auto-detection priority order for compatible paid & free mechanic / servicing scripts.
    priority = {
        'jg-mechanic',
        't1ger_mechanic',
        'jim-mechanic',
        'qbx_mechanicjob',
        'qb-mechanicjob',
    },
    -- Read GTA native oil volume ratio (GetVehicleOilLevel / fOilVolume) for failure scripts
    -- such as RealisticVehicleFailure or framework damage handlers that mutate SetVehicleOilLevel.
    useNativeOilLevel = true,
    -- Distance (km) treated as 0% fluid life for mileage-based servicing scripts (e.g. t1ger_mechanic).
    serviceLifespanKm = {
        oil = 500.0,
        coolant = 800.0,
    },
    -- Optional custom adapter (active in both provider = 'custom' and provider = 'auto').
    -- Return partial or full table:
    -- { coolantTemp?: number, oilTemp?: number, oilPressure?: number, coolantHealth?: number, oilHealth?: number }
    ---@type fun(vehicle: integer, plate: string?): table?
    customGetter = nil,
}

-- Note: Config.Defaults lives in config/shared.lua so both client KVP and server global presets share one source of truth.
