-- Hybrid Vehicle Odometer Persistence for pulse-hud
-- Owned vehicles: player_vehicles.mileage via oxmysql (optional auto-SQL, zero crash if oxmysql absent)
-- Non-owned / spawned vehicles (or no oxmysql): bounded Server KVP fallback per trimmed plate
-- Driver-only validation + monotonic anti-spoof checks + replicated vehicleMileage statebag

local KVP_PREFIX = 'pulse_hud:odo:'
local KVP_INDEX_KEY = 'pulse_hud:odo_index:v1'
local MAX_KVP_PLATES = 400
local MAX_MEM_PLATES = 2000
local MAX_DELTA_PER_SYNC = 25.0

local ownedCache = {}       -- [plate] = true | false (cached ownership lookup for this session)
local mileageCache = {}     -- [plate] = number (in km)
local memOrder = {}         -- bounded FIFO list so 24/7 servers never grow RAM unbounded
local memInSet = {}
local lastDriverPlate = {}  -- [src] = { plate = string, netId = integer, at = integer } (grace for garage despawn)
local lastAdvanceAt = {}    -- [src] = { [plate] = integer } (anti-spam / physical speed-cap tracker)
local kvpOrder = {}         -- LRU list of non-owned plates stored in KVP
local kvpInSet = {}
local sqlReady = false

---@param plate string
---@param km number
local function setMileageCache(plate, km)
    mileageCache[plate] = km
    if not memInSet[plate] then
        memOrder[#memOrder + 1] = plate
        memInSet[plate] = true
        while #memOrder > MAX_MEM_PLATES do
            local evicted = table.remove(memOrder, 1)
            if evicted then
                memInSet[evicted] = nil
                mileageCache[evicted] = nil
                ownedCache[evicted] = nil
            end
        end
    end
end

---@param raw any
---@return string?
local function cleanPlate(raw)
    if type(raw) ~= 'string' then return nil end
    local trimmed = raw:gsub('^%s*(.-)%s*$', '%1'):gsub('[%c]', '')
    if trimmed == '' or #trimmed > 16 then return nil end
    return trimmed
end

---@return boolean
local function hasOxmysql()
    local cfg = Config.Mileage
    if not cfg or not cfg.enabled or cfg.useOxmysql == false then
        return false
    end
    return GetResourceState('oxmysql') == 'started'
end

---@return string
local function getVehiclesTable()
    local tbl = Config.Mileage and Config.Mileage.table
    if type(tbl) ~= 'string' or tbl == '' or tbl == 'auto' then
        local fw = type(Config.Framework) == 'string' and Config.Framework:lower() or 'auto'
        if fw == 'esx' or fw == 'es_extended' or (fw == 'auto' and GetResourceState('es_extended') == 'started' and GetResourceState('qbx_core') ~= 'started' and GetResourceState('qb-core') ~= 'started') then
            return 'owned_vehicles'
        end
        return 'player_vehicles'
    end
    if not tbl:match('^[%w_]+$') then
        return 'player_vehicles'
    end
    return tbl
end

local function loadKvpIndex()
    local raw = GetResourceKvpString(KVP_INDEX_KEY)
    if not raw or raw == '' then return end
    local ok, decoded = pcall(json.decode, raw)
    if ok and type(decoded) == 'table' then
        for i = 1, #decoded do
            local p = cleanPlate(decoded[i])
            if p and not kvpInSet[p] then
                kvpOrder[#kvpOrder + 1] = p
                kvpInSet[p] = true
            end
        end
    end
end

local function saveKvpIndex()
    local ok, encoded = pcall(json.encode, kvpOrder)
    if ok and encoded then
        SetResourceKvp(KVP_INDEX_KEY, encoded)
    end
end

---@param plate string
---@return number
local function readKvpMileage(plate)
    local val = GetResourceKvpFloat(KVP_PREFIX .. plate)
    if type(val) == 'number' and val > 0 and val == val and val ~= math.huge then
        return math.floor(val * 10 + 0.5) / 10
    end
    return 0.0
end

---@param plate string
---@param km number
local function writeKvpMileage(plate, km)
    if Config.Mileage and Config.Mileage.kvpFallback == false then return end
    SetResourceKvpFloat(KVP_PREFIX .. plate, km + 0.0)
    if not kvpInSet[plate] then
        kvpOrder[#kvpOrder + 1] = plate
        kvpInSet[plate] = true
        while #kvpOrder > MAX_KVP_PLATES do
            local evicted = table.remove(kvpOrder, 1)
            if evicted then
                kvpInSet[evicted] = nil
                DeleteResourceKvp(KVP_PREFIX .. evicted)
            end
        end
        saveKvpIndex()
    end
end

local function ensureSqlReady()
    local cfg = Config.Mileage
    if not cfg or not cfg.enabled or sqlReady then return end
    if not hasOxmysql() then
        PulseUtils.Debug('Odometer running in Server KVP mode (oxmysql not started)')
        return
    end

    local tbl = getVehiclesTable()
    local maxAttempts = 5
    for attempt = 1, maxAttempts do
        if not hasOxmysql() then return end
        if cfg.autoRunSql ~= false then
            local okCol, colRow = pcall(function()
                return exports.oxmysql:scalar_async(
                    ("SHOW COLUMNS FROM `%s` LIKE 'mileage'"):format(tbl),
                    {}
                )
            end)
            if okCol then
                if not colRow then
                    local okAdd = pcall(function()
                        exports.oxmysql:query_async(
                            ("ALTER TABLE `%s` ADD COLUMN `mileage` FLOAT NOT NULL DEFAULT 0"):format(tbl),
                            {}
                        )
                    end)
                    if not okAdd then
                        PulseUtils.Debug('Failed to add mileage column to %s; using Server KVP fallback', tbl)
                        return
                    end
                    PulseUtils.Debug('Added mileage column to %s automatically', tbl)
                end
                sqlReady = true
                PulseUtils.Debug('Odometer running in Hybrid mode (%s + KVP fallback)', tbl)
                return
            end
            if attempt < maxAttempts then
                Wait(2000)
            else
                PulseUtils.Debug('Odometer SQL check failed on %s after %d attempts; using Server KVP fallback', tbl, maxAttempts)
                return
            end
        else
            sqlReady = true
            PulseUtils.Debug('Odometer running in Hybrid mode (%s + KVP fallback)', tbl)
            return
        end
    end
end

-- Auto-ensure mileage column on player_vehicles if oxmysql is running (retries if DB is still connecting)
CreateThread(function()
    loadKvpIndex()
    ensureSqlReady()
end)

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName == 'oxmysql' and not sqlReady then
        CreateThread(function()
            Wait(1500)
            ensureSqlReady()
        end)
    end
end)

---@param plate string
---@return number km, boolean isOwned
local function loadPlateMileage(plate)
    if mileageCache[plate] ~= nil then
        return mileageCache[plate], ownedCache[plate] == true
    end

    if sqlReady and hasOxmysql() then
        local tbl = getVehiclesTable()
        local ok, row = pcall(function()
            return exports.oxmysql:single_async(
                ("SELECT `mileage` FROM `%s` WHERE `plate` = ? LIMIT 1"):format(tbl),
                { plate }
            )
        end)
        if ok and type(row) == 'table' then
            local km = tonumber(row.mileage) or 0.0
            if km < 0 or km ~= km or km == math.huge then km = 0.0 end
            km = math.floor(km * 10 + 0.5) / 10
            ownedCache[plate] = true
            setMileageCache(plate, km)
            return km, true
        end
        ownedCache[plate] = false
    end

    local km = readKvpMileage(plate)
    setMileageCache(plate, km)
    return km, false
end

---@param plate string
---@param km number
local function persistPlateMileage(plate, km)
    local rounded = math.floor(km * 10 + 0.5) / 10
    setMileageCache(plate, rounded)

    if sqlReady and hasOxmysql() then
        local knownOwned = ownedCache[plate]
        if knownOwned ~= false then
            local tbl = getVehiclesTable()
            local ok, affected = pcall(function()
                return exports.oxmysql:update_async(
                    ("UPDATE `%s` SET `mileage` = ? WHERE `plate` = ?"):format(tbl),
                    { rounded, plate }
                )
            end)
            if ok and tonumber(affected) and tonumber(affected) > 0 then
                ownedCache[plate] = true
                return
            elseif ok and knownOwned == nil then
                ownedCache[plate] = false
            end
        end
    end

    writeKvpMileage(plate, rounded)
end

---@param src integer
---@param netId any
---@param expectedPlate? string
---@return integer? veh, string? plate
local function validateDriverVehicle(src, netId, expectedPlate)
    if not src or src <= 0 then return nil, nil end
    if type(netId) ~= 'number' or netId <= 0 or netId % 1 ~= 0 then return nil, nil end

    local veh = NetworkGetEntityFromNetworkId(netId)
    if not veh or veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then
        return nil, nil
    end

    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil, nil end
    local driver = GetPedInVehicleSeat(veh, -1)
    if driver ~= ped and driver ~= 0 then
        -- Allow brief exit grace only when seat is now empty and player is right next to vehicle
        return nil, nil
    end
    if driver == 0 then
        local pCoords = GetEntityCoords(ped)
        local vCoords = GetEntityCoords(veh)
        if #(pCoords - vCoords) > 8.0 then
            return nil, nil
        end
    end

    local plate = cleanPlate(GetVehicleNumberPlateText(veh))
    if not plate then return nil, nil end
    if expectedPlate and expectedPlate ~= plate then
        return nil, nil
    end

    return veh, plate
end

---@param src integer
---@param plate string
---@param prevKm number
---@param incoming any
---@return number?
local function sanitizeMileageAdvance(src, plate, prevKm, incoming)
    if type(incoming) ~= 'number' or incoming ~= incoming or incoming == math.huge or incoming < 0 or incoming > 9999999 then
        return nil
    end
    local nextKm = math.floor(incoming * 10 + 0.5) / 10
    if nextKm < prevKm then
        return prevKm
    end
    local delta = nextKm - prevKm
    if delta > MAX_DELTA_PER_SYNC then
        return nil
    end
    if delta > 0.0 then
        local now = GetGameTimer()
        local srcMap = lastAdvanceAt[src]
        local prevAt = srcMap and srcMap[plate] or nil
        if prevAt then
            -- Generous physical speed cap (~900 km/h + 1.5 km burst buffer) stops rapid-fire spoof packets
            -- while never blocking legitimate hypercars, teleports-free driving, or instant exit saves.
            local elapsedSec = math.max(0.0, (now - prevAt) / 1000.0)
            local maxPhysicalDelta = math.min(MAX_DELTA_PER_SYNC, elapsedSec * 0.25 + 1.5)
            if delta > maxPhysicalDelta then
                return nil
            end
        end
        if not srcMap then
            srcMap = {}
            lastAdvanceAt[src] = srcMap
        end
        srcMap[plate] = now
    end
    return nextKm
end

lib.callback.register('pulse-hud:server:getMileage', function(src, rawPlate)
    if not Config.Mileage or not Config.Mileage.enabled then return 0.0 end
    local plate = cleanPlate(rawPlate)
    if not plate then return 0.0 end
    -- Track confirmed driver immediately on entry so short trips (< 0.5 km) stored in a garage still save cleanly
    if src and src > 0 then
        local ped = GetPlayerPed(src)
        local veh = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
        if veh and veh ~= 0 and DoesEntityExist(veh) and GetPedInVehicleSeat(veh, -1) == ped then
            local vehPlate = cleanPlate(GetVehicleNumberPlateText(veh))
            if vehPlate == plate then
                local netId = NetworkGetNetworkIdFromEntity(veh)
                if type(netId) == 'number' and netId > 0 then
                    lastDriverPlate[src] = { plate = plate, netId = netId, at = GetGameTimer() }
                end
            end
        end
    end
    local km = loadPlateMileage(plate)
    return km
end)

RegisterNetEvent('pulse-hud:server:syncMileage', function(netId, incomingKm)
    if not Config.Mileage or not Config.Mileage.enabled then return end
    local src = source
    local veh, plate = validateDriverVehicle(src, netId)
    if not veh or not plate then return end

    local baseKm = tonumber(Entity(veh).state.vehicleMileage)
    if not baseKm then
        baseKm = loadPlateMileage(plate)
    end
    local validKm = sanitizeMileageAdvance(src, plate, baseKm, incomingKm)
    if not validKm then return end

    setMileageCache(plate, validKm)
    lastDriverPlate[src] = { plate = plate, netId = netId, at = GetGameTimer() }
    Entity(veh).state:set('vehicleMileage', validKm, true)
end)

RegisterNetEvent('pulse-hud:server:saveMileage', function(netId, rawPlate, incomingKm)
    if not Config.Mileage or not Config.Mileage.enabled then return end
    local src = source
    local expected = cleanPlate(rawPlate)
    local veh, plate = validateDriverVehicle(src, netId, expected)

    if veh and plate then
        local baseKm = tonumber(Entity(veh).state.vehicleMileage)
        if not baseKm then
            baseKm = loadPlateMileage(plate)
        end
        local validKm = sanitizeMileageAdvance(src, plate, baseKm, incomingKm)
        if not validKm then return end

        lastDriverPlate[src] = { plate = plate, netId = netId, at = GetGameTimer() }
        Entity(veh).state:set('vehicleMileage', validKm, true)
        persistPlateMileage(plate, validKm)
        return
    end

    -- Fallback when a garage/impound script deletes the vehicle entity immediately upon exit:
    -- only accepted if the entity no longer exists, matches the confirmed driver's last (plate, netId),
    -- and passes monotonic MAX_DELTA_PER_SYNC anti-spoof validation (consumed once, cannot be replayed).
    local recent = lastDriverPlate[src]
    local ent = (type(netId) == 'number' and netId > 0 and netId % 1 == 0) and NetworkGetEntityFromNetworkId(netId) or 0
    local entityGone = (not ent or ent == 0 or not DoesEntityExist(ent))
    if entityGone and expected and recent and recent.plate == expected and recent.netId == netId then
        local baseKm = loadPlateMileage(expected)
        local validKm = sanitizeMileageAdvance(src, expected, baseKm, incomingKm)
        if validKm and validKm > baseKm then
            persistPlateMileage(expected, validKm)
        end
        lastDriverPlate[src] = nil
    end
end)

AddEventHandler('playerDropped', function()
    lastDriverPlate[source] = nil
    lastAdvanceAt[source] = nil
end)

-- Public server exports (clean pulse-hud API)
exports('GetMileageByEntity', function(ent)
    if not ent or ent == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then
        return 0.0
    end
    local bag = tonumber(Entity(ent).state.vehicleMileage)
    if bag then return bag end
    local plate = cleanPlate(GetVehicleNumberPlateText(ent))
    if not plate then return 0.0 end
    return (loadPlateMileage(plate))
end)

exports('GetMileageByPlate', function(rawPlate)
    local plate = cleanPlate(rawPlate)
    if not plate then return 0.0 end
    return (loadPlateMileage(plate))
end)
