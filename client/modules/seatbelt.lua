-- Built-in Seatbelt (Auto-Defer) & 0.00ms Vehicle Controls (Turn Signals, Hazard, Boat Anchor)
PulseSeatbelt = {}

local active = false
local buckled = false
local lockThreadRunning = false
local activeVeh = 0
local syncVeh = 0
local lastSyncBuckled = nil
local syncHandlersRegistered = false

-- Event-cached external seatbelt check (0 GetResourceState calls inside the Wait(0) exit-lock loop!)
local externalResourceSet = {}
local seatbeltEnabled = false

local function refreshSeatbeltEnabled()
    local cfg = Config.Seatbelt
    if not cfg or cfg.mode == false then
        seatbeltEnabled = false
        return
    end
    if cfg.mode == true then
        seatbeltEnabled = true
        return
    end
    local list = cfg.externalResources or {}
    local found = false
    for i = 1, #list do
        local res = list[i]
        if type(res) == 'string' and res ~= '' then
            externalResourceSet[res] = true
            if GetResourceState(res) == 'started' then
                found = true
            end
        end
    end
    seatbeltEnabled = not found
end

refreshSeatbeltEnabled()

AddEventHandler('onClientResourceStart', function(resName)
    if externalResourceSet[resName] then
        refreshSeatbeltEnabled()
    end
end)

AddEventHandler('onClientResourceStop', function(resName)
    if externalResourceSet[resName] then
        refreshSeatbeltEnabled()
    end
end)

---@return boolean
function PulseSeatbelt.IsEnabled()
    return seatbeltEnabled
end

---@param veh integer
---@return boolean
local function isSeatbeltVehicle(veh)
    if not veh or veh == 0 or not DoesEntityExist(veh) then return false end
    local cls = GetVehicleClass(veh)
    -- Cars, SUVs, vans, trucks, offroad, emergency, etc. (excludes bikes 8, cycles 13, boats 14, helis 15, planes 16, trains 21)
    return cls ~= 8 and cls ~= 13 and cls ~= 14 and cls ~= 15 and cls ~= 16 and cls ~= 21
end

---@param state boolean
local function applyWindscreenFlag(state)
    local ped = cache.ped
    if not ped or ped == 0 then return end
    local ejectMs = ((Config.Seatbelt and Config.Seatbelt.ejectSpeedKmh) or 95.0) / 3.6
    SetFlyThroughWindscreenParams(ejectMs, ejectMs + 4.0, 17.0, 10.0)
    -- Flag 32 = PED_FLAG_CAN_FLY_THRU_WINDSCREEN (false when buckled)
    SetPedConfigFlag(ped, 32, not state)
end

local function ensureExitLockThread()
    if lockThreadRunning then return end
    if Config.Seatbelt and Config.Seatbelt.preventExitWhileBuckled == false then return end
    lockThreadRunning = true
    local DisableControlAction = DisableControlAction
    local Wait = Wait
    CreateThread(function()
        while active and buckled and seatbeltEnabled and activeVeh ~= 0 and cache.vehicle == activeVeh do
            -- Prevent accidental exit while buckled (INPUT_VEH_EXIT = 75)
            DisableControlAction(0, 75, true)
            DisableControlAction(27, 75, true)
            Wait(0)
        end
        lockThreadRunning = false
    end)
end

---@param nextState boolean
---@param silent? boolean
---@return boolean
function PulseSeatbelt.Set(nextState, silent)
    if not PulseSeatbelt.IsEnabled() then return false end
    local veh = cache.vehicle
    if not isSeatbeltVehicle(veh) then
        if buckled then
            buckled = false
            LocalPlayer.state:set('seatbelt', false, false)
            applyWindscreenFlag(false)
        end
        return false
    end

    local target = nextState == true
    if target == buckled then return true end

    buckled = target
    activeVeh = veh
    LocalPlayer.state:set('seatbelt', buckled, false)
    applyWindscreenFlag(buckled)

    if buckled then
        ensureExitLockThread()
    end

    if PulseVehicle and PulseVehicle.SyncNow then
        PulseVehicle.SyncNow()
    end

    if not silent and Config.Seatbelt and Config.Seatbelt.notify then
        lib.notify({
            title = locale('seatbelt.title'),
            description = locale(buckled and 'seatbelt.on' or 'seatbelt.off'),
            type = buckled and 'success' or 'inform',
        })
    end
    return true
end

---@return boolean
function PulseSeatbelt.Toggle()
    return PulseSeatbelt.Set(not buckled, false)
end

---@return boolean
function PulseSeatbelt.IsBuckled()
    return buckled
end

---@param nextBuckled boolean
local function broadcastSeatbeltToCabin(nextBuckled)
    local veh = cache.vehicle
    if not veh or veh == 0 or veh ~= syncVeh or not isSeatbeltVehicle(veh) then return end
    if lastSyncBuckled == nextBuckled then return end
    lastSyncBuckled = nextBuckled
    if not NetworkGetEntityIsNetworked(veh) then return end
    local netId = VehToNet(veh)
    if netId and netId > 0 then
        TriggerServerEvent('pulse-hud:server:seatbeltSound', netId, nextBuckled)
    end
end

---@param vehicle integer | false | nil
function PulseSeatbelt.OnVehicleChanged(vehicle)
    local enabled = PulseSeatbelt.IsEnabled()
    if vehicle and vehicle ~= 0 and isSeatbeltVehicle(vehicle) then
        syncVeh = vehicle
        local bagBuckled = (LocalPlayer.state.seatbelt == true)
            or (LocalPlayer.state.harness == true)
            or (type(LocalPlayer.state.harness) == 'number' and LocalPlayer.state.harness > 0)
        lastSyncBuckled = bagBuckled
        if not enabled then
            activeVeh = 0
            buckled = false
            return
        end
        activeVeh = vehicle
        buckled = LocalPlayer.state.seatbelt == true
        applyWindscreenFlag(buckled)
        if buckled then
            ensureExitLockThread()
        end
    else
        syncVeh = 0
        lastSyncBuckled = nil
        activeVeh = 0
        if buckled then
            buckled = false
            if enabled then
                LocalPlayer.state:set('seatbelt', false, false)
            end
            applyWindscreenFlag(false)
        elseif enabled and LocalPlayer.state.seatbelt == true then
            LocalPlayer.state:set('seatbelt', false, false)
            applyWindscreenFlag(false)
        end
    end
end

-- ===== 0.00ms Vehicle Controls (Turn Signals, Hazard, Boat Anchor) =====
PulseVehicleControls = {}

---@param mode 'left' | 'right' | 'hazard'
---@return boolean
function PulseVehicleControls.ToggleIndicator(mode)
    if not Config.VehicleControls or Config.VehicleControls.blinkers == false then return false end
    local veh = cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) then return false end
    if GetPedInVehicleSeat(veh, -1) ~= cache.ped then return false end

    local cls = GetVehicleClass(veh)
    if cls == 13 or cls == 14 or cls == 15 or cls == 16 or cls == 21 then return false end

    local cur = GetVehicleIndicatorLights(veh) -- 0=none, 1=left, 2=right, 3=both
    if mode == 'left' then
        local on = cur ~= 1
        SetVehicleIndicatorLights(veh, 1, on)
        SetVehicleIndicatorLights(veh, 0, false)
    elseif mode == 'right' then
        local on = cur ~= 2
        SetVehicleIndicatorLights(veh, 0, on)
        SetVehicleIndicatorLights(veh, 1, false)
    elseif mode == 'hazard' then
        local on = cur ~= 3
        SetVehicleIndicatorLights(veh, 0, on)
        SetVehicleIndicatorLights(veh, 1, on)
    end
    if PulseVehicle and PulseVehicle.SyncNow then
        PulseVehicle.SyncNow()
    end
    return true
end

---@return boolean
function PulseVehicleControls.ToggleBoatAnchor()
    if not Config.VehicleControls or Config.VehicleControls.boatAnchor == false then return false end
    local veh = cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) then return false end
    if GetPedInVehicleSeat(veh, -1) ~= cache.ped then return false end
    if GetVehicleClass(veh) ~= 14 then return false end

    local anchored = IsBoatAnchored(veh) == true or IsBoatAnchored(veh) == 1
    if not anchored then
        local maxMs = ((Config.VehicleControls.anchorMaxSpeedKmh) or 18.0) / 3.6
        if GetEntitySpeed(veh) > maxMs then
            if Config.VehicleControls.notify then
                lib.notify({
                    title = locale('boat.anchor_title'),
                    description = locale('boat.anchor_too_fast'),
                    type = 'error',
                })
            end
            return false
        end
    end

    local nextState = not anchored
    SetBoatAnchor(veh, nextState)
    if SetBoatFrozenWhenAnchored then
        SetBoatFrozenWhenAnchored(veh, nextState)
    end
    if PulseVehicle and PulseVehicle.SyncNow then
        PulseVehicle.SyncNow()
    end

    if Config.VehicleControls.notify then
        lib.notify({
            title = locale('boat.anchor_title'),
            description = locale(nextState and 'boat.anchor_dropped' or 'boat.anchor_raised'),
            type = nextState and 'success' or 'inform',
        })
    end
    return true
end

function PulseSeatbelt.Start()
    active = true
    if cache.vehicle then
        PulseSeatbelt.OnVehicleChanged(cache.vehicle)
    end
    -- Re-apply windscreen flag cleanly if ped model changes / player respawns
    lib.onCache('ped', function(newPed)
        if not active or not newPed or newPed == 0 then return end
        if PulseSeatbelt.IsEnabled() then
            applyWindscreenFlag(buckled)
        end
    end)

    -- OneSync cabin seatbelt sync handlers (works with BOTH built-in seatbelt & external qbx_seatbelt / harness)
    if not syncHandlersRegistered then
        syncHandlersRegistered = true
        local bagName = ('player:%s'):format(cache.serverId)

        AddStateBagChangeHandler('seatbelt', bagName, function(_, _, val)
            if not active then return end
            local hasHarness = (LocalPlayer.state.harness == true)
                or (type(LocalPlayer.state.harness) == 'number' and LocalPlayer.state.harness > 0)
            broadcastSeatbeltToCabin((val == true) or hasHarness)
        end)

        AddStateBagChangeHandler('harness', bagName, function(_, _, val)
            if not active then return end
            local hasHarness = (val == true) or (type(val) == 'number' and val > 0)
            broadcastSeatbeltToCabin(hasHarness or (LocalPlayer.state.seatbelt == true))
        end)

        RegisterNetEvent('pulse-hud:client:peerSeatbeltSound', function(peerBuckled, netId)
            if not active or IsPauseMenuActive() then return end
            if type(peerBuckled) ~= 'boolean' or type(netId) ~= 'number' then return end
            local veh = cache.vehicle
            if not veh or veh == 0 or not DoesEntityExist(veh) or not isSeatbeltVehicle(veh) then return end
            if not NetworkGetEntityIsNetworked(veh) or VehToNet(veh) ~= netId then return end
            if PulseNui and PulseNui.SendPlaySound then
                PulseNui.SendPlaySound(peerBuckled and 'seatbeltOn' or 'seatbeltOff', true)
            end
        end)
    end
end

function PulseSeatbelt.Stop()
    active = false
    syncVeh = 0
    lastSyncBuckled = nil
    if buckled then
        buckled = false
        LocalPlayer.state:set('seatbelt', false, false)
        applyWindscreenFlag(false)
    end
    activeVeh = 0
end
