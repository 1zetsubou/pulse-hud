Config = Config or {}

-- Framework adapter: 'auto' (recommended: auto-detects Qbox -> QBCore -> ESX -> Standalone)
-- | 'qbox' | 'qb' | 'esx' | 'standalone'
Config.Framework = 'auto'

-- Enable verbose console logs for debugging framework/fuel detection, minimap math, and state sync
Config.Debug = false

-- Persisted KVP schema identifier (bump when making breaking layout changes)
Config.SchemaVersion = PulseConstants.SchemaVersion
Config.KvpKey = PulseConstants.KvpKey
Config.GlobalKvpKey = 'pulse_hud:global_default:v1'
Config.GlobalStateKey = 'pulse_hud:defaultPreset'

-- Admin commands (restricted to ACE group.admin via ox_lib lib.addCommand). Set false to disable.
Config.AdminCommands = {
    setGlobal = 'hudsetglobal',
    resetGlobal = 'hudresetglobal',
}

-- Shared default player layout & visual configuration (percentage viewport coordinates 0..100).
-- Stored per character in client KVP (<KvpKey>:<citizenid>) and deep-merged safely on load.
-- Also serves as fallback when no server-side global preset has been saved via /hudsetglobal.
Config.Defaults = {
    schemaVersion = PulseConstants.SchemaVersion,
    style = 'minimal',
    accentColor = '#6be6ff',
    globalOpacity = 1.0,
    detached = false,
    snapToGrid = true,
    gridSize = 12,
    showGuides = true,
    cinematicMode = false,
    cinematicLetterbox = true,
    vignette = true,
    clockMode = 'game',
    locale = 'auto',

    -- Grouped cluster anchors (used when detached == false).
    -- Coordinates are top-left percentages of the viewport (0..100).
    clusters = {
        status = { x = 1.6, y = 96.4, scale = 1.0, opacity = 1.0, direction = 'row', gap = 8 },
        mic = { x = 23.5, y = 96.4, scale = 1.0, opacity = 1.0 },
        fuel = { x = 23.5, y = 96.4, scale = 1.0, opacity = 1.0 },
        stamina = { x = 50.0, y = 94.5, scale = 1.0, opacity = 1.0 },
        speedo = { x = 97.6, y = 96.4, scale = 1.0, opacity = 1.0 },
        telemetry = { x = 97.6, y = 67.5, scale = 1.0, opacity = 1.0 },
        podFuel = { x = 79.8, y = 94.6, scale = 1.0, opacity = 1.0 },
        podTemp = { x = 79.8, y = 87.2, scale = 1.0, opacity = 1.0 },
        playerInfo = { x = 97.6, y = 3.8, scale = 1.0, opacity = 1.0 },
        weapon = { x = 97.6, y = 12.6, scale = 1.0, opacity = 1.0 },
        compass = { x = 50.0, y = 1.8, scale = 1.0, opacity = 1.0 },
        compassFoot = { x = 7.5, y = 3.0, scale = 1.0, opacity = 1.0 },
    },

    -- Per-indicator settings and detached positions (used when detached == true).
    indicators = {
        health = {
            showMode = 'dynamic',
            threshold = 99,
            color = '#62f5a0',
            scale = 1.0,
            opacity = 1.0,
            x = 1.6,
            y = 92.2,
        },
        armor = {
            showMode = 'dynamic',
            threshold = 0,
            color = '#6be6ff',
            scale = 1.0,
            opacity = 1.0,
            x = 4.6,
            y = 92.2,
        },
        hunger = {
            showMode = 'always',
            threshold = 100,
            color = '#ffb830',
            scale = 1.0,
            opacity = 1.0,
            x = 7.6,
            y = 92.2,
        },
        thirst = {
            showMode = 'always',
            threshold = 100,
            color = '#38bdf8',
            scale = 1.0,
            opacity = 1.0,
            x = 10.6,
            y = 92.2,
        },
        stress = {
            showMode = 'always',
            threshold = 0,
            color = '#f472b6',
            scale = 1.0,
            opacity = 1.0,
            x = 13.6,
            y = 92.2,
        },
        stamina = {
            showMode = 'dynamic',
            threshold = 100,
            color = '#f7f8fa',
            scale = 1.0,
            opacity = 1.0,
            x = 16.6,
            y = 92.2,
        },
        mic = {
            showMode = 'always',
            threshold = 100,
            color = '#6be6ff',
            scale = 1.0,
            opacity = 1.0,
            x = 23.5,
            y = 92.2,
            showRangePips = false,
            voiceRing = true,
        },
        fuel = {
            showMode = 'vehicle',
            threshold = 100,
            color = '#6be6ff',
            scale = 1.0,
            opacity = 1.0,
            x = 23.5,
            y = 85.4,
        },
    },

    -- Minimap frame in normalized viewport fractions (0..1).
    -- Default placement is dynamically calculated from resolution/safezone on first load when customized == false.
    minimap = {
        shape = 'circle',
        visibility = 'always',
        customized = false,
        x = 0.018,
        y = 0.605,
        width = 0.104,
        height = 0.185,
        borderRadius = 12,
        showFrame = true,
        frameOpacity = 0.90,
        vitalsOnMap = false,
        showCompass = true,
        showWaypointPin = true,
        showStreet = true,
    },

    -- Speedometer visual, telemetry, and part customization settings (supports custom models).
    speedo = {
        models = {
            car = 'lfa',
            ev = 'ev_sport',
            bike = 'moto_lcd',
            cycle = 'cycle_modern',
            boat = 'boat_modern',
            air = 'air_analogue',
        },
        finish = 'default',
        needle = 'default',
        ticks = 'all',
        numFont = 'default',
        clockFont = 'digital',
        showRpm = true,
        showFuel = true,
        showGear = true,
        showLamps = true,
        glow = true,
        unit = 'kmh',
        fuelDisplay = 'percent',
        tftTheme = 'auto',
        shiftLight = true,
        crashPulse = true,
        tripPops = true,
        odometer = true,
        showNitroLabel = false,
        colors = {
            needle = '',
            face = '',
            numbers = '',
            glow = '',
        },
    },

    -- Player Info & Active Weapon HUD configuration.
    playerInfo = {
        enabled = true,
        style = 'masonry',
        weaponStyle = 'modern',
        align = 'right',
        showServerId = true,
        showTime = true,
        showJob = true,
        showGang = true,
        showCash = true,
        showBank = true,
        showDirtyMoney = true,
        showWeapon = true,
        hideZeroDirty = true,
        hideNoGang = true,
        showBalanceDelta = true,
    },

    -- Independent Top Compass & Street Bar (visible on foot / when minimap is hidden, or always).
    compassBar = {
        visibility = 'foot', -- 'always' | 'foot' | 'vehicle' | 'hidden'
        alwaysMode = 'auto', -- 'auto' (Foot=Dial, Veh=Bar) | 'foot' (Always Dial) | 'vehicle' (Always Bar)
        style = 'tape',      -- 'tape' | 'minimal' | 'pill' | 'tactical'
        showStreet = true,
        showZone = true,
        showDegrees = true,
        showCrossing = true,
    },

    -- Lightweight synthesized WebAudio feedback (zero external audio files).
    audio = {
        enabled = true,
        volume = 0.35,
        blinker = true,
        seatbelt = true,
        doorOpen = true,
        lowFuel = true,
        stall = true,
    },

    -- Interactive Vehicle Control Menu (Car Menu) visual customization.
    vehicleMenu = {
        scale = 1.0,
        bgOpacity = 0.55,
        bgColor = '#000000',
        buttonColor = '#222222',
        iconColor = '#ffffff',
        inactiveColor = '#4b5563',
        offColor = '#ef4444',
        onColor = '#45eb45',
    },
}

-- Hybrid Vehicle Odometer Persistence (owned vehicles via oxmysql + Server KVP fallback).
Config.Mileage = {
    enabled = true,
    useOxmysql = true,       -- Auto-detects oxmysql; falls back cleanly to Server KVP if not started
    autoRunSql = true,       -- Auto-adds FLOAT `mileage` column to the vehicles table if missing
    table = 'auto',          -- 'auto' (ESX -> owned_vehicles, Qbox/QBCore -> player_vehicles) or exact SQL table name
    kvpFallback = true,      -- Persist non-owned/spawned vehicles in bounded Server KVP
    saveThresholdKm = 3.0,   -- Batch DB/KVP saves every 3 km and immediately upon vehicle exit
}
