PulseVehicle = {}

-- Localized Lua 5.4 hot-path natives & math upvalues (eliminates ~30 global lookups every 65ms driving tick)
local GetGameTimer = GetGameTimer
local DoesEntityExist = DoesEntityExist
local GetEntitySpeed = GetEntitySpeed
local GetEntityCoords = GetEntityCoords
local GetEntityVelocity = GetEntityVelocity
local GetEntityForwardVector = GetEntityForwardVector
local GetEntityHeading = GetEntityHeading
local GetEntityRotation = GetEntityRotation
local GetVehicleCurrentRpm = GetVehicleCurrentRpm
local GetIsVehicleEngineRunning = GetIsVehicleEngineRunning
local GetVehicleCurrentGear = GetVehicleCurrentGear
local GetVehicleBodyHealth = GetVehicleBodyHealth
local GetVehicleIndicatorLights = GetVehicleIndicatorLights
local GetVehicleHandbrake = GetVehicleHandbrake
local GetLandingGearState = GetLandingGearState
local GetPedInVehicleSeat = GetPedInVehicleSeat
local GetControlNormal = GetControlNormal
local IsControlPressed = IsControlPressed
local IsEntityInAir = IsEntityInAir
local IsVehicleOnAllWheels = IsVehicleOnAllWheels
local IsEntityInWater = IsEntityInWater
local IsPauseMenuActive = IsPauseMenuActive
local Wait = Wait

local listeners = {}
local eventListeners = {}
local running = false
local activeVeh = 0
local activeNetId = 0
local activePlate = nil
local wasDriver = false
local tripMeters = 0.0
local odoKm = 0.0
local cachedExtMileage = 0.0
local odoFetched = false
local odoFetching = false
local lastSyncedOdo = -1.0
local lastSavedOdo = -1.0
local lastPos = nil
local lastSpeedMs = 0.0
local lastBodyHealth = 1000.0
local lastSampleAt = 0
local lastCrashAt = 0
local bestTopSpeedMs = 22.0
local runPeakSpeedMs = 0.0
local runPeakAt = 0
local limitReachedAt = 0
local lastTopPopAt = 0
local hasExtMileage = GetResourceState('jg-vehiclemileage') == 'started'

-- Static per-vehicle properties cached ONCE upon entering a vehicle (eliminates ~12 native calls + pcall every 60ms)
local cachedVeh = 0
local cachedClass = 0
local cachedVType = 'car'
local cachedAirKind = 'plane'
local cachedIsTwoWheeler = false
local cachedIsMarineOrAir = false
local cachedIsOdoEligible = true
local cachedIsRoadMotor = true
local cachedIsElectric = false
local cachedIsCvt = false
local cachedHasYShift = false
local cachedShowFuel = true

-- Throttled fuel & slow telemetry caches (prevents 16.7x/sec cross-resource fuel export spam!)
local cachedPreciseFuel = 100.0
local cachedFuelProvider = 'native'
local nextFuelPollAt = 0
local nextSlowPollAt = 0
local cachedEngHealth = 1000.0
local cachedRawTemp = 86.0
local cachedWeather = 'clear'
local cachedHour = 12
local cachedMinute = 0
local cachedLights = 0
local cachedDoorOpen = false
local cachedHasNos = false
local cachedNosLevel = 0
local cachedNosActive = false
local cachedAnchored = false
local cachedDriveMode = 'NORMAL'
local cachedExtCruise = false
local cachedPassengerOdo = 0.0

-- Event-driven LocalPlayer statebag cache (zero StateBag lookups inside the 65ms vehicle loop!)
local cachedPlayerSeatbelt = false
local cachedPlayerHarness = false
local cachedPlayerHarnessDur = 0
local cachedPlayerCruise = false

local function applyCachedHarness(val)
    if val == true then
        cachedPlayerHarness = true
        cachedPlayerHarnessDur = 100
    elseif type(val) == 'number' and val > 0 then
        cachedPlayerHarness = true
        cachedPlayerHarnessDur = math.min(100, math.floor(val + 0.5))
    else
        cachedPlayerHarness = false
        cachedPlayerHarnessDur = 0
    end
end

do
    local lp = LocalPlayer and LocalPlayer.state
    if lp then
        cachedPlayerSeatbelt = lp.seatbelt == true
        applyCachedHarness(lp.harness)
        cachedPlayerCruise = lp.cruise == true
    end
    local bagName = ('player:%s'):format(cache.serverId)
    AddStateBagChangeHandler('seatbelt', bagName, function(_, _, val)
        cachedPlayerSeatbelt = val == true
    end)
    AddStateBagChangeHandler('harness', bagName, function(_, _, val)
        applyCachedHarness(val)
    end)
    AddStateBagChangeHandler('cruise', bagName, function(_, _, val)
        cachedPlayerCruise = val == true
    end)
end

---@param veh integer
---@return string?
local function getCleanPlate(veh)
    if not veh or veh == 0 or not DoesEntityExist(veh) then return nil end
    local ok, raw = pcall(GetVehicleNumberPlateText, veh)
    if not ok or type(raw) ~= 'string' then return nil end
    local trimmed = raw:gsub('^%s*(.-)%s*$', '%1')
    return trimmed ~= '' and trimmed or nil
end

---@param veh integer
---@return boolean
local function isOdometerEligible(veh)
    local cls = GetVehicleClass(veh)
    return cls ~= 13 and cls ~= 14 and cls ~= 15 and cls ~= 16 and cls ~= 17 and cls ~= 21
end

---@param veh integer
local function beginMileageFetch(veh)
    if odoFetched or odoFetching or not Config.Mileage or not Config.Mileage.enabled then return end
    if not veh or veh == 0 or not DoesEntityExist(veh) or not isOdometerEligible(veh) then
        odoFetched = true
        odoKm = 0.0
        return
    end
    local bagVal = tonumber(Entity(veh).state.vehicleMileage)
    if bagVal and bagVal >= 0 then
        odoKm = bagVal
        lastSyncedOdo = bagVal
        lastSavedOdo = bagVal
        odoFetched = true
        return
    end
    local plate = getCleanPlate(veh)
    if not plate then
        odoFetched = true
        odoKm = 0.0
        return
    end
    odoFetching = true
    CreateThread(function()
        local fetched = lib.callback.await('pulse-hud:server:getMileage', false, plate)
        odoFetching = false
        if activeVeh ~= veh then return end
        local val = tonumber(fetched) or 0.0
        if val < 0 then val = 0.0 end
        odoKm = val
        lastSyncedOdo = val
        lastSavedOdo = val
        odoFetched = true
    end)
end

---@param veh integer
---@param plate? string
---@param netIdOverride? integer
---@param driverFlag? boolean
---@param odoEligibleFlag? boolean
local function flushMileageSave(veh, plate, netIdOverride, driverFlag, odoEligibleFlag)
    if not Config.Mileage or not Config.Mileage.enabled then return end
    if not driverFlag or not odoFetched then return end
    local exists = veh and veh ~= 0 and DoesEntityExist(veh)
    local eligible = odoEligibleFlag
    if eligible == nil then
        eligible = exists and isOdometerEligible(veh) or false
    end
    if not eligible then return end
    local p = plate or (exists and getCleanPlate(veh) or nil)
    if not p then return end
    local rounded = math.floor(odoKm * 10 + 0.5) / 10
    if rounded <= 0 or math.abs(rounded - lastSavedOdo) < 0.05 then return end
    local netId = 0
    if exists and NetworkGetEntityIsNetworked(veh) then
        netId = VehToNet(veh)
    elseif type(netIdOverride) == 'number' and netIdOverride > 0 then
        netId = netIdOverride
    end
    if netId and netId > 0 then
        TriggerServerEvent('pulse-hud:server:saveMileage', netId, p, rounded)
        lastSavedOdo = rounded
        lastSyncedOdo = rounded
    end
end

-- Drive Mode runtime state (per-vehicle statebag persisted + clean driver-only handling/fuel scaling)
local DRIVE_MODE_ORDER = { 'ECO', 'NORMAL', 'SPORT', 'RACE' }
local VALID_DRIVE_MODES = { ECO = true, NORMAL = true, SPORT = true, RACE = true }
local EV_DRIVE_MODE_ORDER = { 'ECO', 'NORMAL', 'SPORT' }
local VALID_EV_MODES = { ECO = true, NORMAL = true, SPORT = true }
local CVT_DRIVE_MODE_ORDER = { 'TOWN', 'SPORT' }
local VALID_CVT_MODES = { TOWN = true, SPORT = true }
local CVT_MODEL_HASHES = {}
local YSHIFT_MODEL_HASHES = {}

if Config.Cvt and type(Config.Cvt.models) == 'table' then
    for i = 1, #Config.Cvt.models do
        local entry = Config.Cvt.models[i]
        if type(entry) == 'number' then
            CVT_MODEL_HASHES[entry] = true
        elseif type(entry) == 'string' and entry ~= '' then
            CVT_MODEL_HASHES[joaat(entry)] = true
        end
    end
end

if Config.Cvt and type(Config.Cvt.yShiftModels) == 'table' then
    for i = 1, #Config.Cvt.yShiftModels do
        local entry = Config.Cvt.yShiftModels[i]
        if type(entry) == 'number' then
            YSHIFT_MODEL_HASHES[entry] = true
        elseif type(entry) == 'string' and entry ~= '' then
            YSHIFT_MODEL_HASHES[joaat(entry)] = true
        end
    end
end

local appliedPerfVeh = 0
local appliedPerfMode = nil
local appliedPerfIsCvt = false
local appliedPerfYShift = 0
local yShiftLevel = 0
local yShiftManual = false
local yShiftCoastElapsed = 0.0
local lastObservedFuel = nil
local fuelAdjustAccum = 0.0
local nativeBurnAccum = 0.0

-- Optimized 0.00ms Cruise Control state (native SetVehicleMaxSpeed — zero Wait(0) loops)
local cruiseVeh = 0
local cruiseActive = false
local cruiseSpeedMs = 0.0
local preferredUnit = 'kmh'

local WEATHER_HASH_MAP = {
    [joaat('EXTRASUNNY')] = 'clear',
    [joaat('CLEAR')]      = 'clear',
    [joaat('NEUTRAL')]    = 'partly_cloudy',
    [joaat('CLOUDS')]     = 'partly_cloudy',
    [joaat('OVERCAST')]   = 'cloudy',
    [joaat('SMOG')]       = 'fog',
    [joaat('FOGGY')]      = 'fog',
    [joaat('CLEARING')]   = 'rain',
    [joaat('RAIN')]       = 'pouring',
    [joaat('THUNDER')]    = 'thunder',
    [joaat('SNOW')]       = 'snow',
    [joaat('SNOWLIGHT')]  = 'snow',
    [joaat('XMAS')]       = 'snow',
    [joaat('BLIZZARD')]   = 'blizzard',
    [joaat('HALLOWEEN')]  = 'windy',
}

---@return string
local function resolveWeather()
    local w1, w2, pct = GetWeatherTypeTransition()
    local activeHash = (pct and pct > 0.5 and w2 and w2 ~= 0) and w2 or w1
    if not activeHash or activeHash == 0 then
        activeHash = GetPrevWeatherTypeHashName()
    end
    return WEATHER_HASH_MAP[activeHash] or 'clear'
end

local state = {
    inVehicle = false,
    type = 'car',
    airKind = 'plane',
    speedMs = 0.0,
    rpm = 0.0,
    gear = 'N',
    fuel = 100.0,
    isElectric = false,
    engineOn = false,
    engineHealth = 1000.0,
    coolantTemp = 88.0,
    oilTemp = 92.0,
    oilPressure = 3.6,
    ambientTemp = 24,
    weather = 'clear',
    isNight = false,
    handbrake = false,
    seatbelt = false,
    harness = false,
    harnessDurability = 0,
    hasNitro = false,
    nitro = 0,
    nitroActive = false,
    cruise = false,
    lights = 0,
    indicators = false,
    doorOpen = false,
    absActive = false,
    driveMode = 'NORMAL',
    isCvt = false,
    hasYShift = false,
    yShift = 0,
    altitude = 0.0,
    verticalSpeed = 0.0,
    pitch = 0.0,
    roll = 0.0,
    heading = 0.0,
    landingGear = true,
    anchored = false,
    tripKm = 0.0,
    odoKm = 0.0,
    clock = '00:00',
}

local function notify()
    for i = 1, #listeners do
        listeners[i](state)
    end
end

local function emitEvent(kind, payload)
    for i = 1, #eventListeners do
        eventListeners[i](kind, payload)
    end
end

---@param cb fun(snapshot: table)
function PulseVehicle.OnChange(cb)
    listeners[#listeners + 1] = cb
end

---@param cb fun(kind: string, payload: table)
function PulseVehicle.OnEvent(cb)
    eventListeners[#eventListeners + 1] = cb
end

---@return table
function PulseVehicle.GetState()
    return state
end

---@param veh integer
---@return string
local function resolveVehicleType(veh)
    local cls = GetVehicleClass(veh)
    if cls == 8 then return 'bike' end
    if cls == 13 then return 'cycle' end
    if cls == 14 then return 'boat' end
    if cls == 15 or cls == 16 then return 'air' end
    if cls == 21 then return 'train' end
    return 'car'
end

---@param veh integer
---@return boolean
local function hasOpenDoor(veh)
    for door = 0, 5 do
        if GetVehicleDoorAngleRatio(veh, door) > 0.05 then
            return true
        end
    end
    return false
end

---@param veh integer
---@return integer
local function resolveLights(veh)
    local _, low, high = GetVehicleLightsState(veh)
    if high == 1 then return 2 end
    if low == 1 then return 1 end
    return 0
end

---@param veh integer
---@return false | 'left' | 'right' | 'hazard'
local function resolveIndicators(veh)
    local ind = GetVehicleIndicatorLights(veh)
    if ind == 3 then return 'hazard' end
    if ind == 1 then return 'left' end
    if ind == 2 then return 'right' end
    return false
end

local eventHasNitro = false
local eventNitroLevel = 0
local eventNitroActive = false

RegisterNetEvent('hud:client:UpdateNitrous', function(hasNitro, nitroLevel, isActive)
    if type(hasNitro) == 'boolean' then
        eventHasNitro = hasNitro
        eventNitroLevel = math.floor(PulseUtils.Clamp(tonumber(nitroLevel) or 0, 0, 100, 0) + 0.5)
        eventNitroActive = isActive == true
    elseif type(hasNitro) == 'number' then
        -- Some nitrous scripts emit (level, active) directly
        eventHasNitro = true
        eventNitroLevel = math.floor(PulseUtils.Clamp(hasNitro, 0, 100, 0) + 0.5)
        eventNitroActive = nitroLevel == true
    end
end)

---@return boolean seatbeltOn, boolean isHarness, integer durability
local function resolveSeatbelt()
    if cachedPlayerHarness then
        return true, true, cachedPlayerHarnessDur
    end
    if cachedPlayerSeatbelt then
        return true, false, 0
    end
    return false, false, 0
end

---@param veh integer
---@param vType string
---@return boolean hasNitro, integer nitroLevel, boolean nitroActive
local function resolveNitrous(veh, vType)
    if vType == 'cycle' or vType == 'train' or not veh or veh == 0 or not DoesEntityExist(veh) then
        return false, 0, false
    end

    local ent = Entity(veh)
    local st = ent and ent.state
    if st then
        local rawLevel = st.nitro
        if rawLevel == nil then rawLevel = st.nitrous end
        if rawLevel == nil then rawLevel = st.nos end
        if rawLevel == nil then rawLevel = st.nosLevel end
        if rawLevel == nil then rawLevel = st.nitro_level end
        if rawLevel == nil then rawLevel = st.nitrousLevel end

        if type(rawLevel) == 'number' then
            local active = st.nitroFlames == true or st.nitroActive == true or st.nosActive == true
                or st.purging == true or st.boosting == true
            return true, math.floor(PulseUtils.Clamp(rawLevel, 0, 100, 0) + 0.5), active
        elseif type(rawLevel) == 'table' then
            local lvl = tonumber(rawLevel.level or rawLevel.amount or rawLevel.nitrous or rawLevel.nos)
            if lvl ~= nil then
                local active = rawLevel.active == true or rawLevel.boosting == true or rawLevel.purging == true
                    or st.nitroFlames == true or st.nitroActive == true
                return true, math.floor(PulseUtils.Clamp(lvl, 0, 100, 0) + 0.5), active
            end
        end
    end

    if LocalPlayer and LocalPlayer.state then
        local pNos = LocalPlayer.state.nitrous or LocalPlayer.state.nitro
        if type(pNos) == 'number' then
            return true, math.floor(PulseUtils.Clamp(pNos, 0, 100, 0) + 0.5),
                (LocalPlayer.state.nitroActive == true or LocalPlayer.state.nitroFlames == true)
        end
    end

    if eventHasNitro then
        return true, eventNitroLevel, eventNitroActive
    end

    return false, 0, false
end

---@param veh integer
---@param vType string
---@param isElectric boolean
---@return boolean
local function resolveIsCvt(veh, vType, isElectric)
    local cfg = Config.Cvt
    if not cfg or not cfg.enabled or vType ~= 'bike' or isElectric then
        return false
    end
    if not veh or veh == 0 or not DoesEntityExist(veh) then
        return false
    end
    if CVT_MODEL_HASHES[GetEntityModel(veh)] then
        return true
    end
    if cfg.autoDetectSingleGear then
        local ok, gears = pcall(GetVehicleHandlingInt, veh, 'CHandlingData', 'nInitialDriveGears')
        if ok and gears == 1 then
            return true
        end
    end
    return false
end

---@param veh integer
---@param isCvt boolean
---@return boolean
local function supportsYShift(veh, isCvt)
    if not isCvt or not Config.Cvt or not Config.Cvt.yShiftEnabled then
        return false
    end
    if not veh or veh == 0 or not DoesEntityExist(veh) then
        return false
    end
    return YSHIFT_MODEL_HASHES[GetEntityModel(veh)] == true
end

---@param rawMode any
---@param isCvt? boolean
---@param isElectric? boolean
---@return string
local function normalizeDriveMode(rawMode, isCvt, isElectric)
    if isElectric then
        if type(rawMode) == 'string' then
            local upper = rawMode:upper()
            if VALID_EV_MODES[upper] then
                return upper
            end
            if upper == 'RACE' then
                return 'SPORT'
            end
        end
        return 'NORMAL'
    end

    if isCvt then
        if type(rawMode) == 'string' then
            local upper = rawMode:upper()
            if VALID_CVT_MODES[upper] then
                return upper
            end
            if upper == 'RACE' then
                return 'SPORT'
            end
            if upper == 'ECO' or upper == 'NORMAL' then
                return 'TOWN'
            end
        end
        local defCvt = Config.Cvt and Config.Cvt.defaultMode or 'TOWN'
        return VALID_CVT_MODES[defCvt] and defCvt or 'TOWN'
    end

    if type(rawMode) == 'string' then
        local upper = rawMode:upper()
        if VALID_DRIVE_MODES[upper] then
            return upper
        end
        if upper == 'TOWN' then
            return 'NORMAL'
        end
    end
    local def = Config.DriveModes and Config.DriveModes.defaultMode or 'NORMAL'
    return VALID_DRIVE_MODES[def] and def or 'NORMAL'
end

---@param mode string
---@param isCvt? boolean
---@param yShift? integer
---@return table
local function getDriveProfile(mode, isCvt, yShift)
    if isCvt then
        local cvtProfiles = Config.Cvt and Config.Cvt.profiles
        local base = (cvtProfiles and cvtProfiles[mode]) or (
            mode == 'SPORT'
                and { powerMult = 1.14, topSpeedPct = 10.0, fuelMult = 1.30 }
                or  { powerMult = 0.88, topSpeedPct = -10.0, fuelMult = 0.80 }
        )
        local lvl = (type(yShift) == 'number' and yShift >= 1 and yShift <= 3) and yShift or 0
        if lvl > 0 then
            local ysCfg = Config.Cvt and Config.Cvt.yShiftLevels and Config.Cvt.yShiftLevels[lvl]
            if ysCfg then
                return {
                    powerMult = (base.powerMult or 1.0) + (ysCfg.powerBonus or 0.0),
                    topSpeedPct = (base.topSpeedPct or 0.0) + (ysCfg.topSpeedBonus or 0.0),
                    fuelMult = (base.fuelMult or 1.0) + (ysCfg.fuelBonus or 0.0),
                }
            end
        end
        return base
    end

    local profiles = Config.DriveModes and Config.DriveModes.profiles
    if profiles and profiles[mode] then
        return profiles[mode]
    end
    if mode == 'ECO' then
        return { powerMult = 0.85, topSpeedPct = -16.0, fuelMult = 0.78 }
    elseif mode == 'SPORT' then
        return { powerMult = 1.12, topSpeedPct = 10.0, fuelMult = 1.25 }
    elseif mode == 'RACE' then
        return { powerMult = 1.24, topSpeedPct = 20.0, fuelMult = 1.55 }
    end
    return { powerMult = 1.00, topSpeedPct = 0.0, fuelMult = 1.00 }
end

---@param veh integer
---@return boolean
local function isLocalDriver(veh)
    return veh ~= 0 and DoesEntityExist(veh) and GetPedInVehicleSeat(veh, -1) == cache.ped
end

---@param veh integer
local function clearPerformanceModifier(veh)
    if veh ~= 0 and DoesEntityExist(veh) then
        ModifyVehicleTopSpeed(veh, 0.0)
        SetVehicleCheatPowerIncrease(veh, 1.0)
    end
    if appliedPerfVeh == veh then
        appliedPerfVeh = 0
        appliedPerfMode = nil
        appliedPerfIsCvt = false
        appliedPerfYShift = 0
    end
end

---@param veh integer
---@param mode string
---@param isElectric boolean
---@param isCvt boolean
---@param yShift integer
local function applyDriveModePerformance(veh, mode, isElectric, isCvt, yShift)
    local cfg = Config.DriveModes
    if not cfg or not cfg.enabled or not cfg.affectPerformance then
        if appliedPerfVeh ~= 0 then
            clearPerformanceModifier(appliedPerfVeh)
        end
        return
    end

    if not isLocalDriver(veh) then
        if appliedPerfVeh == veh then
            clearPerformanceModifier(veh)
        end
        return
    end

    local effYShift = isCvt and yShift or 0
    local profile = getDriveProfile(mode, isCvt, effYShift)
    if appliedPerfVeh ~= veh or appliedPerfMode ~= mode or appliedPerfIsCvt ~= isCvt or appliedPerfYShift ~= effYShift then
        if appliedPerfVeh ~= 0 and appliedPerfVeh ~= veh then
            clearPerformanceModifier(appliedPerfVeh)
        end
        ModifyVehicleTopSpeed(veh, (profile.topSpeedPct or 0.0) + 0.0)
        SetVehicleCheatPowerIncrease(veh, (profile.powerMult or 1.0) + 0.0)
        appliedPerfVeh = veh
        appliedPerfMode = mode
        appliedPerfIsCvt = isCvt
        appliedPerfYShift = effYShift
        if cruiseActive and cruiseVeh == veh and cruiseSpeedMs > 0.0 then
            SetVehicleMaxSpeed(veh, cruiseSpeedMs + 0.0)
        end
    end
end

---@param unit string
function PulseVehicle.SetUnit(unit)
    preferredUnit = unit == 'mph' and 'mph' or 'kmh'
end

---@param veh integer
---@param silent? boolean
local function clearCruise(veh, silent)
    local wasActive = cruiseActive
    local targetVeh = (veh and veh ~= 0) and veh or cruiseVeh
    if targetVeh ~= 0 and DoesEntityExist(targetVeh) then
        if isLocalDriver(targetVeh) or wasActive then
            SetVehicleMaxSpeed(targetVeh, 0.0)
            pcall(function()
                Entity(targetVeh).state:set('cruise', false, true)
            end)
        end
    end
    cruiseVeh = 0
    cruiseActive = false
    cruiseSpeedMs = 0.0
    cachedExtCruise = false
    state.cruise = false
    if wasActive then
        notify()
        if not silent and Config.Cruise and Config.Cruise.notify then
            lib.notify({
                title = locale('cruise.title'),
                description = locale('cruise.disabled'),
                type = 'inform',
            })
        end
    end
end

---@param veh integer
---@return boolean
local function readExternalCruise(veh)
    if veh ~= 0 and DoesEntityExist(veh) then
        local okVeh, bagVal = pcall(function()
            return Entity(veh).state.cruise
        end)
        if okVeh and bagVal == true then
            return true
        end
    end
    if LocalPlayer and LocalPlayer.state and LocalPlayer.state.cruise == true then
        return true
    end
    return false
end

---@return boolean
function PulseVehicle.IsCruiseActive()
    return cruiseActive
end

---@return number
function PulseVehicle.GetCruiseSpeed()
    return cruiseActive and cruiseSpeedMs or 0.0
end

---@param enabled boolean
---@param customSpeedMs? number
---@param silent? boolean
---@return boolean
function PulseVehicle.SetCruise(enabled, customSpeedMs, silent)
    local cfg = Config.Cruise
    if not cfg or not cfg.enabled then
        return false
    end

    if not enabled then
        clearCruise(cruiseVeh ~= 0 and cruiseVeh or activeVeh, silent)
        return true
    end

    local veh = activeVeh ~= 0 and activeVeh or cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) or not isLocalDriver(veh) then
        if not silent and cfg.notify then
            lib.notify({
                title = locale('cruise.title'),
                description = locale('cruise.driver_only'),
                type = 'error',
            })
        end
        return false
    end

    local vType = resolveVehicleType(veh)
    if vType ~= 'car' and vType ~= 'bike' then
        if not silent and cfg.notify then
            lib.notify({
                title = locale('cruise.title'),
                description = locale('cruise.invalid_vehicle'),
                type = 'error',
            })
        end
        return false
    end

    local engineOn = GetIsVehicleEngineRunning(veh) == true or GetIsVehicleEngineRunning(veh) == 1
    if not engineOn then
        if not silent and cfg.notify then
            lib.notify({
                title = locale('cruise.title'),
                description = locale('cruise.engine_off'),
                type = 'error',
            })
        end
        return false
    end

    local rawGear = GetVehicleCurrentGear(veh)
    local curSpeedMs = (type(customSpeedMs) == 'number' and customSpeedMs > 0) and customSpeedMs or GetEntitySpeed(veh)
    local minMs = ((cfg.minSpeedKmh or 20) / 3.6)

    if rawGear == 0 or curSpeedMs < minMs then
        if not silent and cfg.notify then
            local minDisplay = preferredUnit == 'mph'
                and ('%d MPH'):format(math.floor((cfg.minSpeedKmh or 20) * 0.621371 + 0.5))
                or ('%d KM/H'):format(math.floor((cfg.minSpeedKmh or 20) + 0.5))
            lib.notify({
                title = locale('cruise.title'),
                description = locale('cruise.too_slow', minDisplay),
                type = 'error',
            })
        end
        return false
    end

    local targetMs = curSpeedMs
    if cfg.maxSpeedKmh and cfg.maxSpeedKmh > 0 then
        local maxMs = cfg.maxSpeedKmh / 3.6
        if targetMs > maxMs then
            targetMs = maxMs
        end
    end

    if cruiseVeh ~= 0 and cruiseVeh ~= veh then
        clearCruise(cruiseVeh, true)
    end

    SetVehicleMaxSpeed(veh, targetMs + 0.0)
    pcall(function()
        Entity(veh).state:set('cruise', true, true)
    end)

    cruiseVeh = veh
    cruiseActive = true
    cruiseSpeedMs = targetMs
    state.cruise = true
    notify()

    if not silent and cfg.notify then
        local speedText = preferredUnit == 'mph'
            and ('%d MPH'):format(math.floor(targetMs * 2.236936 + 0.5))
            or ('%d KM/H'):format(math.floor(targetMs * 3.6 + 0.5))
        lib.notify({
            title = locale('cruise.title'),
            description = locale('cruise.enabled', speedText),
            type = 'success',
        })
    end
    return true
end

---@return boolean
function PulseVehicle.ToggleCruise()
    if cruiseActive then
        return PulseVehicle.SetCruise(false, nil, false)
    end
    return PulseVehicle.SetCruise(true, nil, false)
end

---@param veh integer
---@param isElectric boolean
---@param isCvt boolean
---@return string
local function readVehicleDriveMode(veh, isElectric, isCvt)
    if not veh or veh == 0 or not DoesEntityExist(veh) then
        return normalizeDriveMode(nil, isCvt, isElectric)
    end
    local ok, bagMode = pcall(function()
        return Entity(veh).state.driveMode
    end)
    if ok and type(bagMode) == 'string' then
        return normalizeDriveMode(bagMode, isCvt, isElectric)
    end
    return normalizeDriveMode(nil, isCvt, isElectric)
end

---@param veh integer
---@param preciseFuel number
---@param provider string
---@param mode string
---@param isElectric boolean
---@param isCvt boolean
---@param yShift integer
---@param engineOn boolean
---@param speedMs number
---@param rpm number
---@param dt number
local function updateDriveModeFuelScaling(veh, preciseFuel, provider, mode, isElectric, isCvt, yShift, engineOn, speedMs, rpm, dt)
    local cfg = Config.DriveModes
    if not cfg or not cfg.enabled or not cfg.affectFuel or not isLocalDriver(veh) then
        lastObservedFuel = preciseFuel
        fuelAdjustAccum = 0.0
        nativeBurnAccum = 0.0
        return
    end

    if not engineOn or speedMs <= 1.5 then
        lastObservedFuel = preciseFuel
        return
    end

    local profile = getDriveProfile(mode, isCvt, yShift)
    local fuelMult = profile.fuelMult or 1.0

    if provider == 'native' then
        -- Vanilla GTA without a dedicated fuel script: apply smooth RPM-scaled burn directly
        local burn = (0.0018 + rpm * 0.009) * fuelMult * dt
        nativeBurnAccum = nativeBurnAccum + burn
        if nativeBurnAccum >= 0.25 and preciseFuel > 0.0 then
            local nextLevel = math.max(0.0, preciseFuel - nativeBurnAccum)
            PulseFuel.Set(veh, nextLevel)
            cachedPreciseFuel = nextLevel
            lastObservedFuel = nextLevel
            nativeBurnAccum = 0.0
        end
        return
    end

    if lastObservedFuel == nil then
        lastObservedFuel = preciseFuel
        return
    end

    local rawDelta = lastObservedFuel - preciseFuel
    if rawDelta < -0.5 then
        -- Vehicle was refueled at a pump or via admin/jerrycan: never interfere
        lastObservedFuel = preciseFuel
        fuelAdjustAccum = 0.0
        return
    end

    if rawDelta > 0.001 and rawDelta < 3.0 then
        lastObservedFuel = preciseFuel
        if math.abs(fuelMult - 1.0) > 0.01 then
            -- fuelMult < 1 (ECO) -> positive refund; fuelMult > 1 (SPORT/RACE) -> extra burn
            fuelAdjustAccum = fuelAdjustAccum + (1.0 - fuelMult) * rawDelta
            if math.abs(fuelAdjustAccum) >= 0.5 then
                local nextLevel = PulseUtils.Clamp(preciseFuel + fuelAdjustAccum, 0.0, 100.0, preciseFuel)
                PulseFuel.Set(veh, nextLevel)
                cachedPreciseFuel = nextLevel
                lastObservedFuel = nextLevel
                fuelAdjustAccum = 0.0
            end
        end
    elseif preciseFuel < lastObservedFuel then
        lastObservedFuel = preciseFuel
    end
end

---@param veh integer
local function cacheVehicleStatic(veh)
    local cls = GetVehicleClass(veh)
    local vType = resolveVehicleType(veh)
    local preciseFuel, isElectric, provider = PulseFuel.ReadPrecise(veh)
    if isElectric and vType == 'car' then
        vType = 'ev'
    end

    cachedVeh = veh
    cachedClass = cls
    cachedVType = vType
    cachedAirKind = cls == 15 and 'heli' or 'plane'
    cachedIsTwoWheeler = vType == 'bike' or vType == 'cycle'
    cachedIsMarineOrAir = vType == 'boat' or vType == 'air'
    cachedIsOdoEligible = cls ~= 13 and cls ~= 14 and cls ~= 15 and cls ~= 16 and cls ~= 17 and cls ~= 21
    cachedIsRoadMotor = vType == 'car' or vType == 'ev' or vType == 'bike'
    cachedIsElectric = isElectric == true
    cachedIsCvt = resolveIsCvt(veh, vType, cachedIsElectric)
    cachedHasYShift = supportsYShift(veh, cachedIsCvt)
    cachedShowFuel = PulseFuel.ShouldShowForVehicle(veh)
    cachedPreciseFuel = preciseFuel
    cachedFuelProvider = provider
    nextFuelPollAt = GetGameTimer() + (Config.Ticks.fuelMs or 600)
    nextSlowPollAt = 0

    if PulseTelemetry and PulseTelemetry.OnVehicleChanged then
        PulseTelemetry.OnVehicleChanged(veh)
    end

    if PulseNui and PulseNui.SendFuel then
        PulseNui.SendFuel(true, cachedShowFuel, PulseUtils.Round(preciseFuel), cachedIsElectric, provider, true)
    end
end

---@param veh integer
---@param forceSlow? boolean
local function sampleVehicle(veh, forceSlow)
    if cachedVeh ~= veh then
        cacheVehicleStatic(veh)
    end

    local now = GetGameTimer()
    local vType = cachedVType
    local isElectric = cachedIsElectric
    local isRoadMotor = cachedIsRoadMotor
    local isCvt = cachedIsCvt
    local hasYShift = cachedHasYShift
    local isTwoWheeler = cachedIsTwoWheeler
    local isMarineOrAir = cachedIsMarineOrAir
    local airKind = cachedAirKind

    local speedMs = GetEntitySpeed(veh)
    local rawRpm = GetVehicleCurrentRpm(veh)
    local engineOn = GetIsVehicleEngineRunning(veh) == true or GetIsVehicleEngineRunning(veh) == 1
    local rawGear = GetVehicleCurrentGear(veh)

    -- Throttled fuel polling (default 600ms instead of 60ms -> 10x less cross-resource export cost, zero duplicate fuel thread!)
    if forceSlow or now >= nextFuelPollAt then
        local precise, elec, provider = PulseFuel.ReadPrecise(veh)
        cachedPreciseFuel = precise
        cachedFuelProvider = provider
        if elec and not cachedIsElectric then
            cachedIsElectric = true
            isElectric = true
            cachedIsCvt = false
            cachedHasYShift = false
            isCvt = false
            hasYShift = false
            if cachedVType == 'car' then
                cachedVType = 'ev'
                vType = 'ev'
            end
        end
        nextFuelPollAt = now + (Config.Ticks.fuelMs or 600)
        if PulseNui and PulseNui.SendFuel then
            PulseNui.SendFuel(true, cachedShowFuel, PulseUtils.Round(precise), cachedIsElectric, provider, forceSlow == true)
        end
    end

    local localDriver = isLocalDriver(veh)
    if localDriver then
        wasDriver = true
        if activeNetId == 0 and NetworkGetEntityIsNetworked(veh) then
            activeNetId = VehToNet(veh)
        end
    end

    -- Throttled slow telemetry (every 500ms: weather, clock, doors, engine health/temp, lights, nitrous, anchor, Entity statebags)
    if forceSlow or now >= nextSlowPollAt then
        cachedEngHealth = math.max(0.0, math.min(1000.0, GetVehicleEngineHealth(veh)))
        cachedRawTemp = GetVehicleEngineTemperature(veh)
        if vType ~= 'cycle' and PulseTelemetry and PulseTelemetry.PollExternal then
            PulseTelemetry.PollExternal(veh, activePlate or getCleanPlate(veh), isElectric, cachedEngHealth)
        end
        cachedWeather = resolveWeather()
        cachedHour = GetClockHours()
        cachedMinute = GetClockMinutes()
        cachedLights = resolveLights(veh)
        cachedDoorOpen = (not isTwoWheeler) and (not isMarineOrAir) and (vType ~= 'train') and hasOpenDoor(veh)
        cachedHasNos, cachedNosLevel, cachedNosActive = resolveNitrous(veh, vType)
        cachedAnchored = (vType == 'boat') and (IsBoatAnchored(veh) == true or IsBoatAnchored(veh) == 1)
        cachedDriveMode = isRoadMotor and readVehicleDriveMode(veh, isElectric, isCvt) or 'NORMAL'
        cachedExtCruise = readExternalCruise(veh)
        if hasYShift and not localDriver then
            local okYs, bagYs = pcall(function()
                return Entity(veh).state.yShift
            end)
            yShiftLevel = (okYs and type(bagYs) == 'number' and bagYs >= 0 and bagYs <= 3) and math.floor(bagYs) or 0
            yShiftManual = false
        end
        if not localDriver and Config.Mileage and Config.Mileage.enabled and cachedIsOdoEligible then
            local bagVal = tonumber(Entity(veh).state.vehicleMileage)
            if bagVal and bagVal >= 0 then
                cachedPassengerOdo = bagVal
                odoKm = bagVal
            end
        elseif (not Config.Mileage or not Config.Mileage.enabled) and hasExtMileage then
            local plate = activePlate or getCleanPlate(veh)
            if plate then
                local okM, mileage = pcall(function()
                    return exports['jg-vehiclemileage']:GetMileage(plate)
                end)
                if okM and type(mileage) == 'number' and mileage >= 0 then
                    cachedExtMileage = mileage
                end
            end
        end
        nextSlowPollAt = now + 500
    end

    local preciseFuel = cachedPreciseFuel
    local fuelProvider = cachedFuelProvider
    local fuelLevel = PulseUtils.Round(preciseFuel)
    local engHealth = cachedEngHealth
    local activeDriveMode = isRoadMotor and cachedDriveMode or 'NORMAL'

    -- Keep Y-Shift cleared on non-YECVT vehicles
    if not hasYShift then
        yShiftLevel = 0
        yShiftManual = false
        yShiftCoastElapsed = 0.0
    end

    local throttleIn = localDriver and GetControlNormal(0, 71) or (speedMs > 1.0 and 0.45 or 0.0)

    -- Automatic NMAX Turbo YECVT kickdown (ONLY on YECVT models; Honda PCX/Vario pure V-Matic CVT skips Y-Shift)
    if hasYShift and localDriver and engineOn and Config.Cvt and Config.Cvt.autoYShift ~= false and not yShiftManual then
        local speedKmh = speedMs * 3.6
        local autoLvl = 0
        if throttleIn >= 0.78 and speedKmh >= 16.0 then
            if activeDriveMode == 'SPORT' then
                if speedKmh >= 92.0 then
                    autoLvl = 3
                elseif speedKmh >= 52.0 then
                    autoLvl = 2
                else
                    autoLvl = 1
                end
            else
                if speedKmh >= 85.0 then
                    autoLvl = 2
                elseif speedKmh >= 46.0 then
                    autoLvl = 1
                end
            end
        elseif throttleIn < 0.2 and yShiftLevel > 0 then
            if speedKmh < 12.0 then
                autoLvl = 0
            elseif speedKmh < 42.0 then
                autoLvl = math.min(yShiftLevel, 1)
            else
                autoLvl = math.min(yShiftLevel, 2)
            end
        else
            autoLvl = yShiftLevel
        end
        if autoLvl ~= yShiftLevel then
            yShiftLevel = autoLvl
            pcall(function()
                Entity(veh).state:set('yShift', autoLvl, true)
            end)
        end
    end

    local gearStr = 'N'
    if vType == 'cycle' or vType == 'air' then
        -- Bicycles & aircraft do not use automotive multi-speed gearboxes
        gearStr = ''
    elseif vType == 'boat' then
        -- Direct-drive marine throttle binnacle (Forward / Neutral / Reverse)
        local vel = GetEntityVelocity(veh)
        local fwd = GetEntityForwardVector(veh)
        local dot = (vel.x * fwd.x) + (vel.y * fwd.y)
        gearStr = (dot < -0.15 and speedMs > 0.45) and 'R' or (speedMs < 0.35 and 'N' or 'F')
    elseif isCvt then
        gearStr = engineOn and (speedMs > 0.35 and 'D' or 'N') or 'P'
    elseif isElectric then
        if not engineOn and speedMs < 0.2 then
            gearStr = 'P'
        elseif rawGear == 0 then
            gearStr = speedMs > 0.35 and 'R' or 'N'
        else
            gearStr = speedMs > 0.35 and 'D' or 'N'
        end
    elseif not engineOn and speedMs < 0.2 then
        gearStr = 'P'
    elseif rawGear == 0 then
        gearStr = speedMs > 0.35 and 'R' or 'N'
    else
        gearStr = tostring(rawGear)
    end

    local rpm = 0.0
    if vType == 'cycle' then
        -- Real-world bicycle freewheel: pedaling cadence drops to 0 when coasting/braking without pedaling
        local pedaling = throttleIn > 0.05 or (localDriver and IsControlPressed(0, 71))
        if not pedaling or speedMs < 0.25 then
            rpm = 0.0
        else
            rpm = math.max(0.0, math.min(1.0, math.max(throttleIn * 0.85, rawRpm)))
        end
    elseif vType == 'boat' then
        -- Continuous marine propeller/jet thrust curve (zero stepped car gear shifts)
        if engineOn then
            local spdFrac = math.min(1.0, speedMs / 28.0)
            if speedMs < 0.25 and throttleIn <= 0.05 then
                rpm = 0.0
            else
                rpm = math.max(0.0, math.min(0.98, throttleIn * 0.55 + spdFrac * 0.45))
            end
        end
    elseif vType == 'air' then
        -- Continuous aircraft turbine / governed helicopter rotor (zero stepped car gear shifts)
        if engineOn then
            if cachedClass == 15 then
                -- Helicopter governed main rotor band
                local spdFrac = math.min(1.0, speedMs / 65.0)
                rpm = math.max(0.0, math.min(0.98, 0.72 + throttleIn * 0.16 + spdFrac * 0.10))
            else
                -- Fixed-wing prop/jet continuous throttle thrust
                local spdFrac = math.min(1.0, speedMs / 90.0)
                rpm = math.max(0.0, math.min(0.98, throttleIn * 0.62 + spdFrac * 0.36))
            end
        end
    elseif engineOn then
        if isCvt then
            -- Authentic continuous CVT roller/pulley RPM starting strictly from true 0.0 at standstill
            local topEst = activeDriveMode == 'SPORT' and 37.5 or 31.0
            local spdFrac = math.min(1.0, speedMs / topEst)
            local ysCfg = (yShiftLevel > 0 and Config.Cvt and Config.Cvt.yShiftLevels) and Config.Cvt.yShiftLevels[yShiftLevel] or nil
            local yBoost = ysCfg and (ysCfg.rpmBoost or 0.0) or 0.0
            if speedMs < 0.25 and throttleIn <= 0.05 then
                rpm = 0.0
            elseif throttleIn > 0.05 then
                -- Smooth continuous ramp from 0.0 -> roller torque plateau -> VVA -> top (no abrupt jump at launch)
                local launch = math.min(1.0, speedMs / 5.5 + throttleIn * 0.35)
                local bite = activeDriveMode == 'SPORT' and 0.32 or 0.24
                local band = activeDriveMode == 'SPORT' and 0.46 or 0.36
                local climb = spdFrac * (activeDriveMode == 'SPORT' and 0.22 or 0.19)
                rpm = math.min(0.97, (bite * launch) + throttleIn * band * (0.20 * launch + 0.80 * math.sqrt(spdFrac)) + climb + yBoost * launch)
            elseif speedMs > 0.6 then
                local coastFloor = activeDriveMode == 'SPORT' and 0.40 or 0.28
                rpm = math.min(0.92, spdFrac * coastFloor + (speedMs > 3.5 and (yBoost * 0.85) or 0.0))
            else
                rpm = 0.0
            end
        else
            -- Calibrate GTA V's ~0.20 idle GetVehicleCurrentRpm strictly to true 0.0 at standstill / no throttle
            if speedMs < 0.25 and throttleIn <= 0.05 and rawRpm <= 0.23 then
                rpm = 0.0
            else
                rpm = math.max(0.0, math.min(1.0, (rawRpm - 0.20) / 0.80))
            end
        end
    end
    local coolant, oilTemp, oilPressure = PulseTelemetry.Compute(engineOn, cachedRawTemp, engHealth, rpm, isElectric)

    -- Integrate trip & persistent vehicle odometer distance (ground-wheels check for road vehicles)
    local pos = GetEntityCoords(veh)
    if lastPos then
        local dist = #(pos - lastPos)
        if dist > 0.2 and dist < 120.0 then
            tripMeters = tripMeters + dist
            if odoFetched and localDriver and cachedIsOdoEligible and IsVehicleOnAllWheels(veh) and not IsEntityInWater(veh) then
                odoKm = odoKm + (dist / 1000.0)
            end
        end
    end
    lastPos = pos

    local bodyHealth = GetVehicleBodyHealth(veh)
    local dt = 0.065
    if lastSampleAt > 0 then
        -- Clamp dt to 0.5s so resuming from Pause Menu never burns/integrates a massive time jump
        dt = math.min(0.5, math.max(0.03, (now - lastSampleAt) / 1000.0))
        local decelG = (lastSpeedMs - speedMs) / dt / 9.81
        if decelG >= 4.0 and (lastBodyHealth - bodyHealth) >= 5.0 and (now - lastCrashAt) > 1500 then
            lastCrashAt = now
            local force = math.max(0.3, math.min(1.0, (decelG - 3.0) / 8.0))
            emitEvent('crash', { force = math.floor(force * 100 + 0.5) / 100 })
            if cruiseActive and Config.Cruise and Config.Cruise.cancelOnCrash then
                clearCruise(veh, false)
            end
        end
    end

    -- YECVT Y-Shift auto-reset (stop or 3s off-throttle coast) & progressive off-throttle engine braking (zero extra threads)
    if isCvt and yShiftLevel > 0 and localDriver then
        local stopMs = ((Config.Cvt and Config.Cvt.yShiftResetStopSpeedKmh) or 3.0) / 3.6
        local coastResetSec = (Config.Cvt and Config.Cvt.yShiftCoastResetSec) or 3.0
        if not engineOn or speedMs < stopMs then
            yShiftLevel = 0
            yShiftManual = false
            yShiftCoastElapsed = 0.0
            pcall(function()
                Entity(veh).state:set('yShift', 0, true)
            end)
        elseif throttleIn <= 0.05 then
            yShiftCoastElapsed = yShiftCoastElapsed + dt
            if speedMs > 4.0 and not IsEntityInAir(veh) and not cruiseActive then
                local dragTable = Config.Cvt and Config.Cvt.yShiftDecelBrake
                local dragCoeff = (dragTable and dragTable[yShiftLevel + 1]) or (yShiftLevel * 0.32)
                local mult = math.max(0.84, 1.0 - dragCoeff * dt * 1.35)
                local vx, vy, vz = table.unpack(GetEntityVelocity(veh))
                SetEntityVelocity(veh, vx * mult, vy * mult, vz)
            end
            if yShiftCoastElapsed >= coastResetSec then
                yShiftLevel = 0
                yShiftManual = false
                yShiftCoastElapsed = 0.0
                pcall(function()
                    Entity(veh).state:set('yShift', 0, true)
                end)
            end
        else
            yShiftCoastElapsed = 0.0
        end
    end

    if isRoadMotor then
        applyDriveModePerformance(veh, activeDriveMode, isElectric, isCvt, yShiftLevel)
    elseif appliedPerfVeh == veh then
        clearPerformanceModifier(veh)
    end

    -- Safety auto-disengage for active Cruise Control inside existing vehicle loop (zero extra threads)
    if cruiseActive then
        local cancelOnBrake = not Config.Cruise or Config.Cruise.cancelOnBrake ~= false
        local braking = cancelOnBrake and (IsControlPressed(0, 72) or IsControlPressed(0, 76))
        if cruiseVeh ~= veh or not localDriver or not engineOn or rawGear == 0 or braking then
            clearCruise(veh, false)
        end
    end

    if isRoadMotor then
        updateDriveModeFuelScaling(veh, preciseFuel, fuelProvider, activeDriveMode, isElectric, isCvt, yShiftLevel, engineOn, speedMs, rpm, dt)
    end

    -- True Top-Speed Limit / Plateau detection (driver-only; IsEntityInAir queried only above 79 km/h)
    if isRoadMotor and localDriver and engineOn and not cruiseActive and speedMs >= 22.0 and not IsEntityInAir(veh) then
        if speedMs > runPeakSpeedMs + 0.25 then
            -- Still accelerating: update candidate peak and wait until speed stops climbing
            runPeakSpeedMs = speedMs
            runPeakAt = now
            limitReachedAt = 0
        else
            local holdingThrottle = IsControlPressed(0, 71)
            local nearPeak = speedMs >= (runPeakSpeedMs - 0.9)
            if holdingThrottle and nearPeak then
                if limitReachedAt == 0 and (now - runPeakAt) >= 250 then
                    limitReachedAt = now
                end
                if limitReachedAt > 0 and (now - limitReachedAt) >= 750 then
                    if runPeakSpeedMs > bestTopSpeedMs + 1.4 and (now - lastTopPopAt) > 6000 then
                        bestTopSpeedMs = runPeakSpeedMs
                        lastTopPopAt = now
                        emitEvent('trip', { kind = 'top', value = math.floor(runPeakSpeedMs * 100 + 0.5) / 100 })
                    end
                end
            elseif speedMs < (runPeakSpeedMs - 2.0) then
                -- Driver braked/lifted right after briefly touching true speed limit
                if limitReachedAt > 0 and (now - limitReachedAt) >= 350 and runPeakSpeedMs > bestTopSpeedMs + 1.4 and (now - lastTopPopAt) > 6000 then
                    bestTopSpeedMs = runPeakSpeedMs
                    lastTopPopAt = now
                    emitEvent('trip', { kind = 'top', value = math.floor(runPeakSpeedMs * 100 + 0.5) / 100 })
                end
                runPeakSpeedMs = speedMs
                runPeakAt = now
                limitReachedAt = 0
            end
        end
    elseif speedMs < 10.0 then
        runPeakSpeedMs = 0.0
        runPeakAt = 0
        limitReachedAt = 0
    end

    lastSpeedMs = speedMs
    lastBodyHealth = bodyHealth
    lastSampleAt = now

    -- Sync hybrid vehicle odometer statebag (every 0.5 km to avoid net spam) & batch-save to server (every Config.Mileage.saveThresholdKm)
    local resolvedOdo = odoKm
    if Config.Mileage and Config.Mileage.enabled and cachedIsOdoEligible then
        if not odoFetched then
            beginMileageFetch(veh)
            local bagVal = tonumber(Entity(veh).state.vehicleMileage)
            if bagVal and bagVal >= 0 then resolvedOdo = bagVal end
        elseif localDriver then
            local rounded = math.floor(odoKm * 10 + 0.5) / 10
            local netId = NetworkGetEntityIsNetworked(veh) and VehToNet(veh) or 0
            if netId and netId > 0 then
                if math.abs(rounded - lastSyncedOdo) >= 0.5 then
                    TriggerServerEvent('pulse-hud:server:syncMileage', netId, rounded)
                    lastSyncedOdo = rounded
                end
                local threshold = (Config.Mileage.saveThresholdKm or 3.0)
                if math.abs(rounded - lastSavedOdo) >= threshold then
                    TriggerServerEvent('pulse-hud:server:saveMileage', netId, activePlate or getCleanPlate(veh), rounded)
                    lastSavedOdo = rounded
                end
            end
            resolvedOdo = rounded
        else
            resolvedOdo = cachedPassengerOdo > 0 and cachedPassengerOdo or odoKm
        end
    elseif hasExtMileage then
        resolvedOdo = cachedExtMileage
    end

    local hour = cachedHour
    local minute = cachedMinute
    local handbrake = false
    if isRoadMotor then
        handbrake = (localDriver and IsControlPressed(0, 76)) or (GetVehicleHandbrake and GetVehicleHandbrake(veh)) == true
    end

    local altitude = pos and pos.z or 0.0
    local verticalSpeed = 0.0
    local pitch = 0.0
    local roll = 0.0
    local heading = 0.0
    local landingGear = true
    local anchored = cachedAnchored

    if vType == 'cycle' then
        engineOn = false
        fuelLevel = 100
    elseif vType == 'boat' then
        heading = GetEntityHeading(veh)
    elseif vType == 'air' then
        local vel = GetEntityVelocity(veh)
        local rot = GetEntityRotation(veh, 0)
        verticalSpeed = vel and vel.z or 0.0
        pitch = rot and rot.x or 0.0
        roll = rot and rot.y or 0.0
        heading = GetEntityHeading(veh)
        if airKind == 'plane' then
            local lgState = GetLandingGearState(veh)
            landingGear = (lgState == 0 or lgState == 1 or lgState == 2)
        else
            landingGear = engineOn
        end
    end

    state.inVehicle = true
    state.type = vType
    state.airKind = airKind
    state.speedMs = math.floor(speedMs * 100 + 0.5) / 100
    state.rpm = math.floor(rpm * 1000 + 0.5) / 1000
    state.gear = gearStr
    state.fuel = math.floor(fuelLevel * 10 + 0.5) / 10
    state.isElectric = isElectric == true
    state.engineOn = engineOn
    state.engineHealth = math.floor(engHealth)
    state.coolantTemp = math.floor(coolant * 10 + 0.5) / 10
    state.oilTemp = math.floor(oilTemp * 10 + 0.5) / 10
    state.oilPressure = math.floor(oilPressure * 10 + 0.5) / 10
    state.ambientTemp = 24
    state.weather = cachedWeather
    state.isNight = hour >= 19 or hour < 6
    local sbOn, isHarness, harnessDur = resolveSeatbelt()
    local noBeltVeh = isTwoWheeler or isMarineOrAir or vType == 'train'
    state.handbrake = (not noBeltVeh) and (handbrake == true)
    state.seatbelt = noBeltVeh or sbOn
    state.harness = (not noBeltVeh) and isHarness
    state.harnessDurability = state.harness and harnessDur or 0
    state.hasNitro = cachedHasNos
    state.nitro = cachedHasNos and cachedNosLevel or 0
    state.nitroActive = cachedHasNos and cachedNosActive or false
    state.cruise = cruiseActive or cachedExtCruise or cachedPlayerCruise
    state.lights = cachedLights
    state.indicators = resolveIndicators(veh)
    state.doorOpen = cachedDoorOpen
    state.absActive = isRoadMotor and handbrake == true and speedMs > 8.0
    state.driveMode = activeDriveMode
    state.isCvt = isCvt
    state.hasYShift = hasYShift
    state.yShift = hasYShift and yShiftLevel or 0
    state.altitude = math.floor(altitude * 10 + 0.5) / 10
    state.verticalSpeed = math.floor(verticalSpeed * 10 + 0.5) / 10
    state.pitch = math.floor(pitch * 10 + 0.5) / 10
    state.roll = math.floor(roll * 10 + 0.5) / 10
    state.heading = math.floor(heading * 10 + 0.5) / 10
    state.landingGear = landingGear == true
    state.anchored = anchored == true
    state.tripKm = math.floor((tripMeters / 1000.0) * 10 + 0.5) / 10
    state.odoKm = math.floor(resolvedOdo)
    state.clock = ('%02d:%02d'):format(hour, minute)
end

local function startLoop()
    if running then return end
    running = true
    CreateThread(function()
        local activeTick = Config.Ticks.vehicleMs or 65
        local wasPaused = false
        while running and activeVeh ~= 0 and DoesEntityExist(activeVeh) do
            if not IsPauseMenuActive() then
                if wasPaused then
                    wasPaused = false
                    lastSampleAt = GetGameTimer()
                end
                sampleVehicle(activeVeh, false)
                notify()
                local stationary = state.speedMs < 0.15 and state.rpm <= 0.01 and not state.indicators
                Wait(stationary and 220 or activeTick)
            else
                wasPaused = true
                Wait(450)
            end
        end
        running = false
    end)
end

---Force an immediate slow-cache sample & NUI notify (used by Car Control Menu & driving keybinds for 0ms reaction)
function PulseVehicle.SyncNow()
    if activeVeh ~= 0 and DoesEntityExist(activeVeh) then
        nextSlowPollAt = 0
        sampleVehicle(activeVeh, true)
        notify()
    end
end

---@return boolean
function PulseVehicle.IsCvt()
    return state.isCvt == true
end

---@return integer
function PulseVehicle.GetYShift()
    return state.isCvt and yShiftLevel or 0
end

---@param level integer
---@param silent? boolean
---@return boolean, integer
function PulseVehicle.SetYShift(level, silent)
    local cfg = Config.Cvt
    if not cfg or not cfg.enabled or not cfg.yShiftEnabled then
        return false, 0
    end

    local veh = activeVeh ~= 0 and activeVeh or cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) or not isLocalDriver(veh) then
        if not silent and Config.DriveModes and Config.DriveModes.notify then
            lib.notify({
                title = locale('drivemode.yshift_title'),
                description = locale('drivemode.driver_only'),
                type = 'error',
            })
        end
        return false, 0
    end

    local vType = resolveVehicleType(veh)
    if vType == 'cycle' or vType == 'boat' or vType == 'air' or vType == 'train' then
        return false, 0
    end
    local _, isElectric = PulseFuel.ReadPrecise(veh)
    local isCvt = resolveIsCvt(veh, vType, isElectric)
    if not supportsYShift(veh, isCvt) then
        if not silent and Config.DriveModes and Config.DriveModes.notify then
            lib.notify({
                title = locale('drivemode.yshift_title'),
                description = locale('drivemode.yshift_cvt_only'),
                type = 'inform',
            })
        end
        return false, 0
    end

    local engineOn = GetIsVehicleEngineRunning(veh) == true or GetIsVehicleEngineRunning(veh) == 1
    if not engineOn then
        return false, 0
    end

    local nextLevel = math.max(0, math.min(3, math.floor(tonumber(level) or 0)))
    yShiftLevel = nextLevel
    yShiftManual = nextLevel > 0
    yShiftCoastElapsed = 0.0
    state.yShift = nextLevel
    pcall(function()
        Entity(veh).state:set('yShift', nextLevel, true)
    end)

    local activeMode = readVehicleDriveMode(veh, false, true)
    applyDriveModePerformance(veh, activeMode, false, true, nextLevel)
    notify()

    if not silent and Config.DriveModes and Config.DriveModes.notify then
        lib.notify({
            title = locale('drivemode.yshift_title'),
            description = nextLevel > 0 and locale('drivemode.yshift_level', nextLevel) or locale('drivemode.yshift_off'),
            type = nextLevel >= 3 and 'warning' or 'inform',
        })
    end
    return true, nextLevel
end

---@return boolean, integer
function PulseVehicle.CycleYShift()
    local nextLevel = (yShiftLevel + 1) % 4
    return PulseVehicle.SetYShift(nextLevel, false)
end

---@return string
function PulseVehicle.GetDriveMode()
    if activeVeh == 0 or not DoesEntityExist(activeVeh) then
        return normalizeDriveMode(nil, false)
    end
    return state.driveMode or readVehicleDriveMode(activeVeh, state.isElectric, state.isCvt)
end

---@param mode string
---@param silent? boolean
---@return boolean, string
function PulseVehicle.SetDriveMode(mode, silent)
    local cfg = Config.DriveModes
    if not cfg or not cfg.enabled then
        return false, state.driveMode or 'NORMAL'
    end

    local veh = activeVeh ~= 0 and activeVeh or cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) then
        return false, state.driveMode or 'NORMAL'
    end

    if not isLocalDriver(veh) then
        if not silent and cfg.notify then
            lib.notify({
                title = locale('drivemode.title'),
                description = locale('drivemode.driver_only'),
                type = 'error',
            })
        end
        return false, state.driveMode or 'NORMAL'
    end

    local vType = resolveVehicleType(veh)
    if vType == 'cycle' or vType == 'boat' or vType == 'air' or vType == 'train' then
        return false, state.driveMode or 'NORMAL'
    end
    local _, isElectric = PulseFuel.ReadPrecise(veh)
    local isCvt = resolveIsCvt(veh, vType, isElectric)
    local nextMode = normalizeDriveMode(mode, isCvt, isElectric)
    pcall(function()
        Entity(veh).state:set('driveMode', nextMode, true)
    end)

    state.driveMode = nextMode
    cachedDriveMode = nextMode
    state.isCvt = isCvt
    fuelAdjustAccum = 0.0
    applyDriveModePerformance(veh, nextMode, isElectric, isCvt, yShiftLevel)
    notify()

    if not silent and cfg.notify then
        local labelKey = (isCvt and nextMode == 'SPORT') and 'sport_cvt' or nextMode:lower()
        lib.notify({
            title = locale('drivemode.title'),
            description = locale('drivemode.switched', locale('drivemode.' .. labelKey)),
            type = (nextMode == 'RACE' or (isCvt and nextMode == 'SPORT')) and 'warning' or 'inform',
        })
    end
    return true, nextMode
end

---@return boolean, string
function PulseVehicle.CycleDriveMode()
    local cur = PulseVehicle.GetDriveMode()
    local order = state.isElectric and EV_DRIVE_MODE_ORDER or (state.isCvt and CVT_DRIVE_MODE_ORDER or DRIVE_MODE_ORDER)
    local nextIdx = 1
    for i = 1, #order do
        if order[i] == cur then
            nextIdx = (i % #order) + 1
            break
        end
    end
    return PulseVehicle.SetDriveMode(order[nextIdx], false)
end

function PulseVehicle.OpenDriveModeMenu()
    local cfg = Config.DriveModes
    if not cfg or not cfg.enabled then return end

    local veh = activeVeh ~= 0 and activeVeh or cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) or not isLocalDriver(veh) then
        if cfg.notify then
            lib.notify({
                title = locale('drivemode.title'),
                description = locale('drivemode.driver_only'),
                type = 'error',
            })
        end
        return
    end

    local vType = resolveVehicleType(veh)
    if vType == 'cycle' or vType == 'boat' or vType == 'air' or vType == 'train' then
        return
    end
    local _, isElectric = PulseFuel.ReadPrecise(veh)
    local isCvt = resolveIsCvt(veh, vType, isElectric)
    local current = normalizeDriveMode(PulseVehicle.GetDriveMode(), isCvt, isElectric)
    local order = isElectric and EV_DRIVE_MODE_ORDER or (isCvt and CVT_DRIVE_MODE_ORDER or DRIVE_MODE_ORDER)
    local iconMap = {
        ECO = 'leaf',
        NORMAL = 'gauge',
        TOWN = 'city',
        SPORT = 'bolt',
        RACE = 'flag-checkered',
    }
    local colorMap = {
        ECO = '#22c55e',
        NORMAL = '#38bdf8',
        TOWN = '#38bdf8',
        SPORT = '#ef4444',
        RACE = '#ff4d2e',
    }

    local options = {}
    for i = 1, #order do
        local m = order[i]
        local prof = getDriveProfile(m, isCvt, 0)
        local key = (isCvt and m == 'SPORT') and 'sport_cvt' or m:lower()
        local isCurrent = current == m
        local pwrPct = math.floor((prof.powerMult or 1.0) * 100 + 0.5)
        local fuelPct = math.floor((prof.fuelMult or 1.0) * 100 + 0.5)
        options[#options + 1] = {
            title = isCurrent and (locale('drivemode.' .. key) .. '  ✓') or locale('drivemode.' .. key),
            description = locale('drivemode.' .. key .. '_desc'),
            icon = iconMap[m],
            iconColor = colorMap[m],
            disabled = isCurrent,
            metadata = {
                { label = locale('drivemode.meta_power'), value = ('%d%%'):format(pwrPct) },
                { label = locale('drivemode.meta_fuel'), value = ('%d%%'):format(fuelPct) },
            },
            onSelect = function()
                PulseVehicle.SetDriveMode(m, false)
            end,
        }
    end

    lib.registerContext({
        id = 'pulse_hud_drivemode_menu',
        title = locale('drivemode.menu_title'),
        options = options,
    })
    lib.showContext('pulse_hud_drivemode_menu')
end

---@return number
function PulseVehicle.GetMileage()
    if activeVeh == 0 or not DoesEntityExist(activeVeh) then return 0.0 end
    local bag = tonumber(Entity(activeVeh).state.vehicleMileage)
    return bag or (math.floor(odoKm * 10 + 0.5) / 10)
end

---@param ent integer
---@return number
function PulseVehicle.GetMileageByEntity(ent)
    if not ent or ent == 0 or not DoesEntityExist(ent) or not IsEntityAVehicle(ent) then return 0.0 end
    local bag = tonumber(Entity(ent).state.vehicleMileage)
    if bag then return bag end
    if ent == activeVeh then return math.floor(odoKm * 10 + 0.5) / 10 end
    local plate = getCleanPlate(ent)
    if not plate then return 0.0 end
    return tonumber(lib.callback.await('pulse-hud:server:getMileage', false, plate)) or 0.0
end

---@param rawPlate string
---@return number
function PulseVehicle.GetMileageByPlate(rawPlate)
    if type(rawPlate) ~= 'string' or rawPlate == '' then return 0.0 end
    return tonumber(lib.callback.await('pulse-hud:server:getMileage', false, rawPlate)) or 0.0
end

---@param vehicle integer | false | nil
function PulseVehicle.OnVehicleChanged(vehicle)
    if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
        if activeVeh ~= vehicle then
            if activeVeh ~= 0 then
                flushMileageSave(activeVeh, activePlate, activeNetId, wasDriver, cachedIsOdoEligible)
            end
            if cruiseActive then
                clearCruise(cruiseVeh, true)
            end
            if appliedPerfVeh ~= 0 and appliedPerfVeh ~= vehicle then
                clearPerformanceModifier(appliedPerfVeh)
            end
            activeVeh = vehicle
            activeNetId = NetworkGetEntityIsNetworked(vehicle) and VehToNet(vehicle) or 0
            activePlate = getCleanPlate(vehicle)
            wasDriver = isLocalDriver(vehicle)
            tripMeters = 0.0
            odoKm = 0.0
            cachedExtMileage = 0.0
            odoFetched = false
            odoFetching = false
            lastSyncedOdo = -1.0
            lastSavedOdo = -1.0
            lastPos = GetEntityCoords(vehicle)
            lastSpeedMs = GetEntitySpeed(vehicle)
            lastBodyHealth = GetVehicleBodyHealth(vehicle)
            lastSampleAt = GetGameTimer()
            lastObservedFuel = nil
            fuelAdjustAccum = 0.0
            nativeBurnAccum = 0.0
            yShiftLevel = 0
            yShiftManual = false
            yShiftCoastElapsed = 0.0
            eventHasNitro = false
            eventNitroLevel = 0
            eventNitroActive = false
            bestTopSpeedMs = 22.0
            runPeakSpeedMs = 0.0
            runPeakAt = 0
            limitReachedAt = 0
            lastTopPopAt = 0
            cacheVehicleStatic(vehicle)
            beginMileageFetch(vehicle)
        end
        sampleVehicle(vehicle, true)
        notify()
        startLoop()
    else
        if activeVeh ~= 0 then
            flushMileageSave(activeVeh, activePlate, activeNetId, wasDriver, cachedIsOdoEligible)
        end
        if cruiseActive then
            clearCruise(cruiseVeh, true)
        end
        if appliedPerfVeh ~= 0 then
            clearPerformanceModifier(appliedPerfVeh)
        end
        if PulseTelemetry and PulseTelemetry.OnVehicleChanged then
            PulseTelemetry.OnVehicleChanged(0)
        end
        activeVeh = 0
        activeNetId = 0
        cachedVeh = 0
        activePlate = nil
        wasDriver = false
        cachedExtMileage = 0.0
        odoFetched = false
        odoFetching = false
        lastPos = nil
        lastObservedFuel = nil
        fuelAdjustAccum = 0.0
        nativeBurnAccum = 0.0
        yShiftLevel = 0
        yShiftManual = false
        yShiftCoastElapsed = 0.0
        eventHasNitro = false
        eventNitroLevel = 0
        eventNitroActive = false
        bestTopSpeedMs = 22.0
        runPeakSpeedMs = 0.0
        runPeakAt = 0
        limitReachedAt = 0
        lastTopPopAt = 0
        state.inVehicle = false
        state.speedMs = 0.0
        state.rpm = 0.0
        state.gear = 'N'
        state.indicators = false
        state.doorOpen = false
        state.handbrake = false
        state.seatbelt = false
        state.harness = false
        state.harnessDurability = 0
        state.hasNitro = false
        state.nitro = 0
        state.nitroActive = false
        state.absActive = false
        state.cruise = false
        cachedExtCruise = false
        cachedPassengerOdo = 0.0
        state.isCvt = false
        state.hasYShift = false
        state.yShift = 0
        notify()
    end
end

function PulseVehicle.Stop()
    running = false
    if activeVeh ~= 0 then
        flushMileageSave(activeVeh, activePlate, activeNetId, wasDriver, cachedIsOdoEligible)
    end
    if cruiseActive then
        clearCruise(cruiseVeh, true)
    end
    if appliedPerfVeh ~= 0 then
        clearPerformanceModifier(appliedPerfVeh)
    end
    if PulseTelemetry and PulseTelemetry.OnVehicleChanged then
        PulseTelemetry.OnVehicleChanged(0)
    end
    activeVeh = 0
    activeNetId = 0
    cachedVeh = 0
    activePlate = nil
    wasDriver = false
    cachedExtMileage = 0.0
    odoFetched = false
    odoFetching = false
    lastPos = nil
    lastObservedFuel = nil
    fuelAdjustAccum = 0.0
    nativeBurnAccum = 0.0
    yShiftLevel = 0
    yShiftManual = false
    yShiftCoastElapsed = 0.0
end
