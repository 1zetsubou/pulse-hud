PulseFuel = {}

local resolvedProvider = nil
local knownResources = {}
local electricModelHashes = {}

for i = 1, #Config.Fuel.priority do
    knownResources[Config.Fuel.priority[i]] = true
end

for i = 1, #(Config.Fuel.electricModels or {}) do
    local entry = Config.Fuel.electricModels[i]
    if type(entry) == 'string' then
        electricModelHashes[joaat(entry)] = true
    elseif type(entry) == 'number' then
        electricModelHashes[entry] = true
    end
end

---@param fuelType any
---@return boolean
local function isElectricType(fuelType)
    if type(fuelType) ~= 'string' then return false end
    local lower = fuelType:lower()
    return lower == 'electric' or lower == 'ev' or lower == 'battery'
end

---@param vehicle integer
---@return number
local function readFallbackFuel(vehicle)
    local okState, stateFuel = pcall(function()
        return Entity(vehicle).state.fuel
    end)
    if okState and PulseUtils.IsFiniteNumber(stateFuel) then
        return PulseUtils.Clamp(stateFuel, 0, 100, 0)
    end
    local nativeFuel = GetVehicleFuelLevel(vehicle)
    if PulseUtils.IsFiniteNumber(nativeFuel) then
        return PulseUtils.Clamp(nativeFuel, 0, 100, 0)
    end
    return 0
end

---@return string
function PulseFuel.ResolveProvider()
    if resolvedProvider then return resolvedProvider end

    local configured = Config.Fuel.provider
    if configured == 'custom' and type(Config.Fuel.customGetter) == 'function' then
        resolvedProvider = 'custom'
        PulseUtils.Debug('Fuel provider: custom')
        return resolvedProvider
    end

    if configured == 'native' then
        resolvedProvider = 'native'
        PulseUtils.Debug('Fuel provider: native')
        return resolvedProvider
    end

    if type(configured) == 'string' and configured ~= 'auto' and configured ~= '' then
        if GetResourceState(configured) == 'started' then
            resolvedProvider = configured
            PulseUtils.Debug('Fuel provider (forced): %s', resolvedProvider)
            return resolvedProvider
        end
        resolvedProvider = 'native'
        PulseUtils.Debug('Forced fuel provider %s is not started; falling back to native/statebag', configured)
        return resolvedProvider
    end

    for i = 1, #Config.Fuel.priority do
        local name = Config.Fuel.priority[i]
        if GetResourceState(name) == 'started' then
            resolvedProvider = name
            PulseUtils.Debug('Fuel provider (auto): %s', resolvedProvider)
            return resolvedProvider
        end
    end

    resolvedProvider = 'native'
    PulseUtils.Debug('Fuel provider (auto fallback): native')
    return resolvedProvider
end

function PulseFuel.InvalidateProvider()
    resolvedProvider = nil
end

---@param vehicle integer
---@return boolean
function PulseFuel.ShouldShowForVehicle(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return false
    end
    if Config.Fuel.hideOnBicycles and GetVehicleClass(vehicle) == 13 then
        return false
    end
    return true
end

---@param vehicle integer
---@return number level, boolean isElectric, string provider
function PulseFuel.ReadPrecise(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return 0.0, false, 'none'
    end

    local provider = PulseFuel.ResolveProvider()
    local model = GetEntityModel(vehicle)
    local isElectric = electricModelHashes[model] == true
    local level = nil
    local fuelType = nil

    if provider == 'custom' then
        local ok, customLevel, customType = pcall(Config.Fuel.customGetter, vehicle)
        if ok and PulseUtils.IsFiniteNumber(customLevel) then
            level = customLevel
            fuelType = customType
        end
    elseif provider == 'ox_fuel' then
        level = readFallbackFuel(vehicle)
    elseif provider == 'Renewed-Fuel' then
        local ok, expLevel, expType = pcall(function()
            return exports['Renewed-Fuel']:GetFuel(vehicle)
        end)
        if ok and PulseUtils.IsFiniteNumber(expLevel) then
            level = expLevel
            fuelType = expType
        else
            level = readFallbackFuel(vehicle)
        end
    elseif provider == 'rcore_fuel' then
        local ok, expLevel = pcall(function()
            return exports['rcore_fuel']:GetVehicleFuelPercentage(vehicle)
        end)
        if ok and PulseUtils.IsFiniteNumber(expLevel) then
            level = expLevel
        end
    elseif provider == 'ti_fuel' then
        local ok, expLevel, expType = pcall(function()
            return exports['ti_fuel']:getFuel(vehicle)
        end)
        if ok and PulseUtils.IsFiniteNumber(expLevel) then
            level = expLevel
            fuelType = expType
        end
    elseif provider ~= 'native' then
        local ok, expLevel, expType = pcall(function()
            return exports[provider]:GetFuel(vehicle)
        end)
        if ok and PulseUtils.IsFiniteNumber(expLevel) then
            level = expLevel
            fuelType = expType
        end
    end

    if not PulseUtils.IsFiniteNumber(level) then
        level = readFallbackFuel(vehicle)
    end

    if not isElectric and fuelType then
        isElectric = isElectricType(fuelType)
    end

    return PulseUtils.Clamp(level, 0.0, 100.0, 0.0), isElectric, provider
end

---@param vehicle integer
---@return number level, boolean isElectric, string provider
function PulseFuel.Read(vehicle)
    local level, isElectric, provider = PulseFuel.ReadPrecise(vehicle)
    return PulseUtils.Round(level), isElectric, provider
end

---@param vehicle integer
---@param level number
---@return boolean
function PulseFuel.Set(vehicle, level)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return false
    end

    local clamped = math.floor(PulseUtils.Clamp(level, 0.0, 100.0, 0.0) * 100 + 0.5) / 100
    local provider = PulseFuel.ResolveProvider()

    if provider == 'custom' then
        if type(Config.Fuel.customSetter) == 'function' then
            local ok = pcall(Config.Fuel.customSetter, vehicle, clamped)
            if ok then return true end
        end
        SetVehicleFuelLevel(vehicle, clamped + 0.0)
        pcall(function() Entity(vehicle).state:set('fuel', clamped, true) end)
        return true
    elseif provider == 'ox_fuel' then
        local ok = pcall(function()
            Entity(vehicle).state:set('fuel', clamped, true)
        end)
        SetVehicleFuelLevel(vehicle, clamped + 0.0)
        return ok
    elseif provider == 'Renewed-Fuel' then
        local ok = pcall(function()
            exports['Renewed-Fuel']:SetFuel(vehicle, clamped)
        end)
        if not ok then
            pcall(function() Entity(vehicle).state:set('fuel', clamped, true) end)
            SetVehicleFuelLevel(vehicle, clamped + 0.0)
        end
        return true
    elseif provider == 'rcore_fuel' then
        local ok = pcall(function()
            exports['rcore_fuel']:SetVehicleFuel(vehicle, clamped)
        end)
        if not ok then
            SetVehicleFuelLevel(vehicle, clamped + 0.0)
            pcall(function() Entity(vehicle).state:set('fuel', clamped, true) end)
        end
        return true
    elseif provider == 'ti_fuel' then
        local ok = pcall(function()
            exports['ti_fuel']:setFuel(vehicle, clamped)
        end)
        if not ok then
            SetVehicleFuelLevel(vehicle, clamped + 0.0)
        end
        return true
    elseif provider ~= 'native' then
        -- Covers all standard free & paid fuel resources exposing SetFuel (lc_fuel, LegacyFuel, ps-fuel,
        -- cdn-fuel, jg-fuel, qs-fuelstations, okokGasStation, ak47_fuel, cd_fuel, dusa_fuel, codem-xfuelv2, etc.)
        local ok = pcall(function()
            exports[provider]:SetFuel(vehicle, clamped)
        end)
        if not ok then
            pcall(function() Entity(vehicle).state:set('fuel', clamped, true) end)
            SetVehicleFuelLevel(vehicle, clamped + 0.0)
        end
        return true
    end

    SetVehicleFuelLevel(vehicle, clamped + 0.0)
    pcall(function() Entity(vehicle).state:set('fuel', clamped, true) end)
    return true
end

---@param vehicle integer
---@return number
function PulseFuel.Get(vehicle)
    local level = PulseFuel.Read(vehicle)
    return level
end

AddEventHandler('onResourceStart', function(resourceName)
    if knownResources[resourceName] or resourceName == Config.Fuel.provider then
        PulseFuel.InvalidateProvider()
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if knownResources[resourceName] or resourceName == Config.Fuel.provider then
        PulseFuel.InvalidateProvider()
    end
end)
