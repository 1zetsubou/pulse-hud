PulseTelemetry = {}

local GetGameTimer = GetGameTimer
local DoesEntityExist = DoesEntityExist
local GetVehicleOilLevel = GetVehicleOilLevel
local GetVehicleHandlingFloat = GetVehicleHandlingFloat
local GetResourceState = GetResourceState

local resolvedProvider = nil
local knownResources = {}
local unsupportedExport = {} -- [provider] = { list = bool, single = bool }

-- Per-vehicle static native oil volume cache (populated once on vehicle enter -> zero hot-path overhead)
local trackedVeh = 0
local cachedMaxOilVolume = 0.0
local initialOilLevel = -1.0

-- Optional client export override (auto-cleared on vehicle change/exit, TTL expiry, or invoker resource stop)
local overrideData = nil
local overrideVeh = 0
local overrideInvoker = nil
local overrideExpiresAt = nil

-- Cached external telemetry sample (refreshed only inside vehicle.lua's 500ms slow poll -> 0.00ms idle on foot)
local extCache = {
    coolantTemp = nil,
    oilTemp = nil,
    oilPressure = nil,
    coolantHealth = nil,
    oilHealth = nil,
    source = 'native',
}

local function rebuildKnownResources()
    knownResources = {}
    local cfg = Config.VehicleTelemetry
    if cfg and type(cfg.priority) == 'table' then
        for i = 1, #cfg.priority do
            local name = cfg.priority[i]
            if type(name) == 'string' and name ~= '' then
                knownResources[name] = true
            end
        end
    end
end

rebuildKnownResources()

---@param val any
---@param min number
---@param max number
---@return number?
local function finiteClamped(val, min, max)
    local num = tonumber(val)
    if not PulseUtils.IsFiniteNumber(num) then return nil end
    if num < min then return min end
    if num > max then return max end
    return num
end

---@param target table
---@param raw table
---@param sourceTag string
---@return boolean appliedAny
local function mergeTelemetryTable(target, raw, sourceTag)
    if type(raw) ~= 'table' then return false end
    local applied = false

    if target.coolantTemp == nil then
        local v = finiteClamped(raw.coolantTemp or raw.engineTemp or raw.engineTemperature, 40.0, 130.0)
        if v ~= nil then
            target.coolantTemp = v
            applied = true
        end
    end
    if target.oilTemp == nil then
        local v = finiteClamped(raw.oilTemp, 40.0, 160.0)
        if v ~= nil then
            target.oilTemp = v
            applied = true
        end
    end
    if target.oilPressure == nil then
        local v = finiteClamped(raw.oilPressure, 0.0, 8.0)
        if v ~= nil then
            target.oilPressure = v
            applied = true
        end
    end
    if target.coolantHealth == nil then
        local v = finiteClamped(raw.coolantHealth or raw.radiatorHealth or raw.radiator or raw.coolantLevel or raw.coolant, 0.0, 100.0)
        if v ~= nil then
            target.coolantHealth = v
            applied = true
        end
    end
    if target.oilHealth == nil then
        local v = finiteClamped(raw.oilHealth or raw.oilQuality or raw.engineOil or raw.oil, 0.0, 100.0)
        if v ~= nil then
            target.oilHealth = v
            applied = true
        end
    end

    if applied and target.source == 'native' then
        target.source = sourceTag
    end
    return applied
end

---@return string
function PulseTelemetry.ResolveProvider()
    if resolvedProvider then return resolvedProvider end

    local cfg = Config.VehicleTelemetry or {}
    local configured = cfg.provider or 'auto'

    if configured == 'custom' then
        resolvedProvider = type(cfg.customGetter) == 'function' and 'custom' or 'native'
        PulseUtils.Debug('Telemetry provider: %s', resolvedProvider)
        return resolvedProvider
    end

    if configured == 'native' then
        resolvedProvider = 'native'
        PulseUtils.Debug('Telemetry provider: native')
        return resolvedProvider
    end

    if type(configured) == 'string' and configured ~= 'auto' and configured ~= '' then
        if GetResourceState(configured) == 'started' then
            resolvedProvider = configured
            PulseUtils.Debug('Telemetry provider (forced): %s', resolvedProvider)
            return resolvedProvider
        end
        resolvedProvider = 'native'
        PulseUtils.Debug('Forced telemetry provider %s is not started; falling back to native', configured)
        return resolvedProvider
    end

    local priority = cfg.priority or {}
    for i = 1, #priority do
        local name = priority[i]
        if GetResourceState(name) == 'started' then
            resolvedProvider = name
            PulseUtils.Debug('Telemetry provider (auto): %s', resolvedProvider)
            return resolvedProvider
        end
    end

    resolvedProvider = 'native'
    PulseUtils.Debug('Telemetry provider (auto fallback): native')
    return resolvedProvider
end

function PulseTelemetry.InvalidateProvider()
    resolvedProvider = nil
    unsupportedExport = {}
end

---@param veh integer | false | nil
function PulseTelemetry.OnVehicleChanged(veh)
    local nextVeh = (type(veh) == 'number' and veh ~= 0 and DoesEntityExist(veh)) and veh or 0
    if nextVeh ~= trackedVeh then
        trackedVeh = nextVeh
        cachedMaxOilVolume = 0.0
        initialOilLevel = -1.0

        -- Clear per-vehicle export override when exiting or switching vehicles;
        -- if an override was staged on foot (overrideVeh == 0), bind it to the first entered vehicle.
        if overrideData ~= nil then
            if nextVeh == 0 or (overrideVeh ~= 0 and overrideVeh ~= nextVeh) then
                overrideData = nil
                overrideVeh = 0
                overrideInvoker = nil
                overrideExpiresAt = nil
            elseif overrideVeh == 0 and nextVeh ~= 0 then
                overrideVeh = nextVeh
            end
        end

        extCache.coolantTemp = nil
        extCache.oilTemp = nil
        extCache.oilPressure = nil
        extCache.coolantHealth = nil
        extCache.oilHealth = nil
        extCache.source = 'native'

        if nextVeh ~= 0 then
            local okVol, fOil = pcall(GetVehicleHandlingFloat, nextVeh, 'CHandlingData', 'fOilVolume')
            if okVol and PulseUtils.IsFiniteNumber(fOil) and fOil > 0.1 then
                cachedMaxOilVolume = fOil
            end
            local okOil, curOil = pcall(GetVehicleOilLevel, nextVeh)
            if okOil and PulseUtils.IsFiniteNumber(curOil) and curOil >= 0.0 then
                initialOilLevel = curOil
            end
        end
    end
end

---@param data table | false | nil
---@param ttlMs? number
---@param invoker? string
---@return boolean
function PulseTelemetry.SetOverride(data, ttlMs, invoker)
    if type(data) ~= 'table' then
        PulseTelemetry.ClearOverride()
        return true
    end

    local sanitized = {
        coolantTemp = finiteClamped(data.coolantTemp or data.engineTemp or data.engineTemperature, 40.0, 130.0),
        oilTemp = finiteClamped(data.oilTemp, 40.0, 160.0),
        oilPressure = finiteClamped(data.oilPressure, 0.0, 8.0),
        coolantHealth = finiteClamped(data.coolantHealth or data.radiatorHealth or data.radiator or data.coolantLevel, 0.0, 100.0),
        oilHealth = finiteClamped(data.oilHealth or data.oilQuality, 0.0, 100.0),
    }

    if sanitized.coolantTemp == nil
        and sanitized.oilTemp == nil
        and sanitized.oilPressure == nil
        and sanitized.coolantHealth == nil
        and sanitized.oilHealth == nil
    then
        PulseTelemetry.ClearOverride()
        return false
    end

    overrideData = sanitized
    overrideVeh = (type(data.vehicle) == 'number' and data.vehicle ~= 0) and data.vehicle or (trackedVeh ~= 0 and trackedVeh or (cache.vehicle or 0))
    local res = (type(invoker) == 'string' and invoker ~= '' and invoker ~= cache.resource) and invoker or nil
    overrideInvoker = res
    local ttl = tonumber(ttlMs)
    overrideExpiresAt = (PulseUtils.IsFiniteNumber(ttl) and ttl > 0) and (GetGameTimer() + math.floor(ttl)) or nil

    if PulseVehicle and PulseVehicle.SyncNow then
        PulseVehicle.SyncNow()
    end
    return true
end

function PulseTelemetry.ClearOverride()
    local hadOverride = overrideData ~= nil
    overrideData = nil
    overrideVeh = 0
    overrideInvoker = nil
    overrideExpiresAt = nil
    if hadOverride and PulseVehicle and PulseVehicle.SyncNow then
        PulseVehicle.SyncNow()
    end
end

---@param provider string
---@param veh integer
---@param plate? string
---@param isElectric boolean
---@param out table
local function readMechanicProvider(provider, veh, plate, isElectric, out)
    local cfg = Config.VehicleTelemetry or {}

    if provider == 'jg-mechanic' then
        local okSt, st = pcall(function() return Entity(veh).state end)
        if not okSt or not st then return end
        local srv = st.servicingData or st.servicingHealth
        if type(srv) ~= 'table' then return end

        local applied = false
        if out.oilHealth == nil and not isElectric then
            local oil = finiteClamped(srv.engineOil or srv.engine_oil, 0.0, 100.0)
            if oil ~= nil then
                out.oilHealth = oil
                applied = true
            end
        end
        if out.coolantHealth == nil then
            local rawCool = isElectric
                and (srv.evCoolant or srv.ev_coolant or srv.coolant)
                or (srv.coolant or srv.radiator or srv.evCoolant)
            local cool = finiteClamped(rawCool, 0.0, 100.0)
            if cool ~= nil then
                out.coolantHealth = cool
                applied = true
            end
        end
        if applied and out.source == 'native' then
            out.source = 'jg-mechanic'
        end
        return
    end

    if provider == 't1ger_mechanic' then
        local okReady, ready = pcall(function()
            return exports['t1ger_mechanic']:IsVehicleDataReady(veh)
        end)
        if not okReady or not ready then return end

        local applied = false
        local lifeCfg = cfg.serviceLifespanKm or {}
        local oilLife = (PulseUtils.IsFiniteNumber(lifeCfg.oil) and lifeCfg.oil > 0) and lifeCfg.oil or 500.0
        local coolLife = (PulseUtils.IsFiniteNumber(lifeCfg.coolant) and lifeCfg.coolant > 0) and lifeCfg.coolant or 800.0

        if out.coolantHealth == nil then
            local okRad, rad = pcall(function()
                return exports['t1ger_mechanic']:GetCorePartHealth(veh, 'radiator')
            end)
            if okRad and PulseUtils.IsFiniteNumber(rad) and rad >= 0 then
                out.coolantHealth = PulseUtils.Clamp(rad, 0.0, 100.0, 100.0)
                applied = true
            end
            local okCoolKm, coolKm = pcall(function()
                return exports['t1ger_mechanic']:GetServicePartMileage(veh, 'coolant')
            end)
            if okCoolKm and PulseUtils.IsFiniteNumber(coolKm) and coolKm >= 0 then
                local coolPct = PulseUtils.Clamp(100.0 - (coolKm / coolLife) * 100.0, 0.0, 100.0, 100.0)
                out.coolantHealth = out.coolantHealth ~= nil and math.min(out.coolantHealth, coolPct) or coolPct
                applied = true
            end
        end
        if out.oilHealth == nil and not isElectric then
            local okOilKm, oilKm = pcall(function()
                return exports['t1ger_mechanic']:GetServicePartMileage(veh, 'oil')
            end)
            if okOilKm and PulseUtils.IsFiniteNumber(oilKm) and oilKm >= 0 then
                out.oilHealth = PulseUtils.Clamp(100.0 - (oilKm / oilLife) * 100.0, 0.0, 100.0, 100.0)
                applied = true
            end
        end
        if applied and out.source == 'native' then
            out.source = 't1ger_mechanic'
        end
        return
    end

    -- qbx_mechanicjob / qb-mechanicjob / jim-mechanic (and any compatible GetVehicleStatusList / GetVehicleStatus mechanic)
    if plate and plate ~= '' then
        local disabled = unsupportedExport[provider]
        if not disabled then
            disabled = { list = false, single = false }
            unsupportedExport[provider] = disabled
        end

        if not disabled.list then
            local okList, list = pcall(function()
                return exports[provider]:GetVehicleStatusList(plate)
            end)
            if okList then
                if type(list) == 'table' then
                    mergeTelemetryTable(out, {
                        coolantHealth = list.radiator or list.coolant,
                        oilHealth = list.oil or list.engineOil,
                    }, provider)
                end
                return
            else
                disabled.list = true
            end
        end

        if not disabled.single then
            local okRad, rad = pcall(function()
                return exports[provider]:GetVehicleStatus(plate, 'radiator')
            end)
            if okRad then
                local applied = false
                if out.coolantHealth == nil then
                    local v = finiteClamped(rad, 0.0, 100.0)
                    if v ~= nil then
                        out.coolantHealth = v
                        applied = true
                    end
                end
                if out.oilHealth == nil and not isElectric then
                    local okOil, oil = pcall(function()
                        return exports[provider]:GetVehicleStatus(plate, 'oil')
                    end)
                    if okOil then
                        local v = finiteClamped(oil, 0.0, 100.0)
                        if v ~= nil then
                            out.oilHealth = v
                            applied = true
                        end
                    end
                end
                if applied and out.source == 'native' then
                    out.source = provider
                end
            else
                disabled.single = true
            end
        end
    end
end

---Sample external telemetry sources (called ONLY inside vehicle.lua's 500ms slow poll -> 0.00ms on foot).
---@param veh integer
---@param plate? string
---@param isElectric boolean
---@param engHealth number
function PulseTelemetry.PollExternal(veh, plate, isElectric, engHealth)
    if not veh or veh == 0 or not DoesEntityExist(veh) then
        return
    end
    if trackedVeh ~= veh then
        PulseTelemetry.OnVehicleChanged(veh)
    end

    local nextSample = {
        coolantTemp = nil,
        oilTemp = nil,
        oilPressure = nil,
        coolantHealth = nil,
        oilHealth = nil,
        source = 'native',
    }

    -- Layer 1A: Explicit client export override
    if overrideData ~= nil then
        if overrideExpiresAt and GetGameTimer() > overrideExpiresAt then
            overrideData = nil
            overrideVeh = 0
            overrideInvoker = nil
            overrideExpiresAt = nil
        elseif overrideVeh == 0 or overrideVeh == veh then
            mergeTelemetryTable(nextSample, overrideData, 'export')
        end
    end

    -- Layer 1B: Universal Entity Statebags (auto-synced to driver & passengers via OneSync, zero-alloc fast path)
    local okSt, st = pcall(function() return Entity(veh).state end)
    if okSt and st then
        local nested = st.engineTelemetry or st.vehicleTelemetry
        if type(nested) == 'table' then
            mergeTelemetryTable(nextSample, nested, 'statebag')
        end

        local sbCoolT = st.coolantTemp or st.engineTemp or st.engineTemperature
        local sbOilT = st.oilTemp
        local sbOilP = st.oilPressure
        local sbCoolH = st.coolantHealth or st.radiatorHealth or st.coolantLevel
        local sbOilH = st.oilHealth or st.oilQuality
        if sbCoolT ~= nil or sbOilT ~= nil or sbOilP ~= nil or sbCoolH ~= nil or sbOilH ~= nil then
            mergeTelemetryTable(nextSample, {
                coolantTemp = sbCoolT,
                oilTemp = sbOilT,
                oilPressure = sbOilP,
                coolantHealth = sbCoolH,
                oilHealth = sbOilH,
            }, 'statebag')
        end

        -- Common modern handler statebag container (e.g. state.vehicleStatus = { radiator, oil })
        local vehStatus = st.vehicleStatus or st.VehicleStatus
        if type(vehStatus) == 'table' then
            mergeTelemetryTable(nextSample, {
                coolantHealth = vehStatus.radiator or vehStatus.coolant,
                oilHealth = vehStatus.oil or vehStatus.engineOil,
            }, 'statebag')
        end
    end

    -- Layer 2: User customGetter hook (works in both provider = 'custom' and provider = 'auto')
    local cfg = Config.VehicleTelemetry or {}
    local configured = cfg.provider or 'auto'
    if type(cfg.customGetter) == 'function' and (configured == 'custom' or configured == 'auto') then
        local okCustom, res = pcall(cfg.customGetter, veh, plate)
        if okCustom and type(res) == 'table' then
            mergeTelemetryTable(nextSample, res, 'custom')
        end
    end

    -- Layer 3A: Auto-detected / forced paid & free mechanic provider
    local provider = PulseTelemetry.ResolveProvider()
    if provider ~= 'native' and provider ~= 'custom' then
        readMechanicProvider(provider, veh, plate, isElectric, nextSample)
    end

    -- Layer 3B: Native GTA oil volume ratio (RealisticVehicleFailure, qb-core/esx_core SetVehicleOilLevel)
    -- Guarded against addon vehicles with missing/zero fOilVolume so vanilla servers remain 100% unchanged.
    if nextSample.oilHealth == nil and cfg.useNativeOilLevel ~= false and not isElectric and cachedMaxOilVolume > 0.1 then
        local okOil, curOil = pcall(GetVehicleOilLevel, veh)
        if okOil and PulseUtils.IsFiniteNumber(curOil) and curOil >= 0.0 then
            if curOil > 0.0 or initialOilLevel > 0.1 or engHealth < 900.0 then
                local pct = PulseUtils.Clamp((curOil / cachedMaxOilVolume) * 100.0, 0.0, 100.0, 100.0)
                if pct < 95.0 then
                    nextSample.oilHealth = pct
                    if nextSample.source == 'native' then
                        nextSample.source = 'native-oil'
                    end
                end
            end
        end
    end

    extCache = nextSample
end

---Compute final gauge values (coolantTemp °C, oilTemp °C, oilPressure ×100kPa).
---When no external source/wear is active, output is mathematically identical to built-in thermal physics.
---@param engineOn boolean
---@param rawTemp number
---@param engHealth number
---@param rpm number
---@param isElectric boolean
---@return number coolantTemp, number oilTemp, number oilPressure
function PulseTelemetry.Compute(engineOn, rawTemp, engHealth, rpm, isElectric)
    local coolantWear = 0.0
    if extCache.coolantHealth ~= nil and extCache.coolantHealth < 95.0 then
        coolantWear = (95.0 - extCache.coolantHealth) / 95.0
    end

    local oilWear = 0.0
    if not isElectric and extCache.oilHealth ~= nil and extCache.oilHealth < 95.0 then
        oilWear = (95.0 - extCache.oilHealth) / 95.0
    end

    -- Coolant temperature (40..130°C)
    local coolant
    if extCache.coolantTemp ~= nil then
        coolant = extCache.coolantTemp
    else
        coolant = engineOn and math.max(40.0, math.min(130.0, rawTemp > 0 and rawTemp or 86.0)) or 42.0
        if engHealth < 350.0 and engineOn then
            coolant = math.min(130.0, coolant + (350.0 - engHealth) * 0.1)
        end
        if engineOn and (coolantWear > 0.0 or oilWear > 0.35) then
            local radDelta = coolantWear * 36.0 * (0.55 + 0.45 * rpm)
            local oilFrictionDelta = oilWear > 0.35 and (((oilWear - 0.35) / 0.65) * 12.0 * (0.5 + 0.5 * rpm)) or 0.0
            coolant = math.min(130.0, coolant + radDelta + oilFrictionDelta)
        end
    end

    -- Oil temperature (40..160°C)
    local oilTemp
    if extCache.oilTemp ~= nil then
        oilTemp = extCache.oilTemp
    else
        oilTemp = engineOn and math.max(40.0, math.min(160.0, coolant + 6.0 + rpm * 22.0)) or 40.0
        if engineOn and oilWear > 0.0 then
            oilTemp = math.min(160.0, oilTemp + oilWear * 38.0 * (0.6 + 0.4 * rpm))
        end
    end

    -- Oil pressure (0..8 ×100kPa)
    local oilPressure
    if extCache.oilPressure ~= nil then
        oilPressure = extCache.oilPressure
    elseif not engineOn then
        oilPressure = 0.0
    else
        local basePressure = (1.6 + rpm * 5.2) * (0.45 + 0.55 * (engHealth / 1000.0))
        if oilWear > 0.0 then
            local oilFactor = 1.0 - (oilWear * 0.88)
            oilPressure = math.max(0.1, math.min(8.0, basePressure * oilFactor))
        else
            oilPressure = math.max(0.8, math.min(8.0, basePressure))
        end
    end

    return coolant, oilTemp, oilPressure
end

---@return string
function PulseTelemetry.GetActiveProvider()
    local vState = PulseVehicle and PulseVehicle.GetState and PulseVehicle.GetState() or nil
    if vState and vState.inVehicle == true and extCache.source and extCache.source ~= 'native' then
        return extCache.source
    end
    local cfg = Config.VehicleTelemetry or {}
    local configured = cfg.provider or 'auto'
    if type(cfg.customGetter) == 'function' and (configured == 'custom' or configured == 'auto') then
        return 'custom'
    end
    return PulseTelemetry.ResolveProvider()
end

---@return table
function PulseTelemetry.GetSnapshot()
    local vState = PulseVehicle and PulseVehicle.GetState and PulseVehicle.GetState() or nil
    local inVeh = vState ~= nil and vState.inVehicle == true
    return {
        inVehicle = inVeh,
        coolantTemp = inVeh and vState.coolantTemp or 42.0,
        oilTemp = inVeh and vState.oilTemp or 40.0,
        oilPressure = inVeh and vState.oilPressure or 0.0,
        coolantHealth = inVeh and extCache.coolantHealth or nil,
        oilHealth = inVeh and extCache.oilHealth or nil,
        provider = PulseTelemetry.GetActiveProvider(),
    }
end

AddEventHandler('onResourceStart', function(resourceName)
    local cfg = Config.VehicleTelemetry
    if knownResources[resourceName] or (cfg and resourceName == cfg.provider) then
        PulseTelemetry.InvalidateProvider()
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    local cfg = Config.VehicleTelemetry
    if knownResources[resourceName] or (cfg and resourceName == cfg.provider) then
        PulseTelemetry.InvalidateProvider()
    end
end)

AddEventHandler('onClientResourceStop', function(resourceName)
    if overrideInvoker and resourceName == overrideInvoker then
        PulseTelemetry.ClearOverride()
    end
end)
