-- Interactive Vehicle Control Menu (0.00ms idle when closed; live keep-input driving while open)
PulseVehControl = {}

local isOpen = false
local rolledWindows = {} -- [veh] = { [winIdx] = true } tracked for clean roll-down/roll-up toggles

---@return boolean
local function isRestricted()
    local ped = cache.ped
    if not ped or ped == 0 then return true end
    if IsPedCuffed(ped) == true or IsPedCuffed(ped) == 1 then return true end
    if PulseVitals and PulseVitals.IsDead and PulseVitals.IsDead() then return true end
    return false
end

local function pruneRolledWindows()
    for vehKey in pairs(rolledWindows) do
        if not DoesEntityExist(vehKey) then
            rolledWindows[vehKey] = nil
        end
    end
end

---@param veh integer
---@return 'land' | 'sea' | 'air' | 'cycle'
local function resolveControlCategory(veh)
    local cls = GetVehicleClass(veh)
    if cls == 13 then return 'cycle' end
    if cls == 14 then return 'sea' end
    if cls == 15 or cls == 16 then return 'air' end
    return 'land'
end

---@param veh integer
---@return boolean
local function toggleEngine(veh)
    if not veh or veh == 0 or not DoesEntityExist(veh) then return false end
    if GetPedInVehicleSeat(veh, -1) ~= cache.ped then return false end
    local cls = GetVehicleClass(veh)
    if cls == 13 then return false end

    local running = GetIsVehicleEngineRunning(veh) == true or GetIsVehicleEngineRunning(veh) == 1
    local nextOn = not running
    SetVehicleEngineOn(veh, nextOn, false, true)
    SetVehicleUndriveable(veh, not nextOn)
    return true
end

---@param veh integer
---@param seat integer
---@return boolean
local function canControlDoor(veh, seat, doorIdx)
    if not DoesVehicleHaveDoor(veh, doorIdx) then return false end
    if seat == -1 then return true end
    -- Passengers can only operate their own door (seat 0 -> door 1, seat 1 -> door 2, seat 2 -> door 3)
    return doorIdx == (seat + 1)
end

---@param veh integer
---@param seat integer
---@param winIdx integer
---@return boolean
local function canControlWindow(veh, seat, winIdx)
    if winIdx < 0 or winIdx > 3 then return false end
    if seat == -1 then return true end
    return winIdx == (seat + 1)
end

---@return table | false
function PulseVehControl.BuildState()
    local veh = cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) or isRestricted() then
        return false
    end

    local ped = cache.ped
    local seat = cache.seat
    if type(seat) ~= 'number' then
        seat = (GetPedInVehicleSeat(veh, -1) == ped) and -1 or 0
    end
    local isPassenger = seat ~= -1
    if isPassenger and Config.VehicleControls and Config.VehicleControls.allowPassengers == false then
        return false
    end

    local cls = GetVehicleClass(veh)
    local category = resolveControlCategory(veh)
    local model = GetEntityModel(veh)
    local seatCount = math.max(1, math.min(8, GetVehicleModelNumberOfSeats(model) or 1))
    local _, headlightsRaw, highBeamsRaw = GetVehicleLightsState(veh)
    local headlights = (headlightsRaw == 1 or headlightsRaw == true)
    local highBeams = (highBeamsRaw == 1 or highBeamsRaw == true)
    local indicatorMask = GetVehicleIndicatorLights(veh) or 0

    local doors = {}
    local availableDoors = {}
    for i = 0, 5 do
        local hasDoor = canControlDoor(veh, seat, i)
        availableDoors[i + 1] = hasDoor
        doors[i + 1] = hasDoor and (GetVehicleDoorAngleRatio(veh, i) > 0.05) or false
    end

    local seats = {}
    for i = 1, seatCount do
        local sIdx = i - 2 -- 1 -> -1 (driver), 2 -> 0 (front passenger), ...
        local occ = GetPedInVehicleSeat(veh, sIdx)
        if occ == ped then
            seats[i] = 'in_seat'
        elseif occ and occ ~= 0 and DoesEntityExist(occ) then
            seats[i] = 'occupied'
        else
            seats[i] = 'free'
        end
    end

    local winCount = (category == 'land' and cls ~= 8) and math.min(4, seatCount) or 0
    local windows = {}
    local availableWindows = {}
    local winTrack = rolledWindows[veh]
    for i = 0, winCount - 1 do
        local canWin = canControlWindow(veh, seat, i)
        availableWindows[i + 1] = canWin
        local intact = IsVehicleWindowIntact(veh, i) == true or IsVehicleWindowIntact(veh, i) == 1
        local rolledDown = (winTrack and winTrack[i] == true) or (not intact)
        windows[i + 1] = canWin and rolledDown or false
    end

    local isConvertible = IsVehicleAConvertible(veh, false) == true or IsVehicleAConvertible(veh, false) == 1
    local roofState = isConvertible and GetConvertibleRoofState(veh) or 0
    local isSeatbelt = PulseSeatbelt.IsEnabled() and PulseSeatbelt.IsBuckled() or (LocalPlayer.state.seatbelt == true)
    local isCruise = PulseVehicle.IsCruiseActive() or (LocalPlayer.state.cruise == true)
    local anchored = category == 'sea' and (IsBoatAnchored(veh) == true or IsBoatAnchored(veh) == 1) or false
    local gearDown = category == 'air' and (GetLandingGearState(veh) == 0) or false
    local speedKmh = GetEntitySpeed(veh) * 3.6
    local anchorMaxKmh = (Config.VehicleControls and Config.VehicleControls.anchorMaxSpeedKmh) or 18.0

    return {
        category = category,
        isBike = cls == 8,
        isPassenger = isPassenger,
        engineStatus = GetIsVehicleEngineRunning(veh) == true or GetIsVehicleEngineRunning(veh) == 1,
        headlights = headlights or highBeams,
        highBeams = highBeams,
        interiorLight = IsVehicleInteriorLightOn(veh) == true or IsVehicleInteriorLightOn(veh) == 1,
        indicatingLeft = indicatorMask == 1,
        indicatingRight = indicatorMask == 2,
        hazards = indicatorMask == 3,
        seatbelt = isSeatbelt,
        cruiseControl = isCruise,
        doors = doors,
        availableDoors = availableDoors,
        windows = windows,
        availableWindows = availableWindows,
        seats = seats,
        seatsCount = seatCount,
        isConvertible = isConvertible,
        convertibleRoofRaised = roofState == 0,
        anchored = anchored,
        anchorTooFast = category == 'sea' and (not anchored) and (speedKmh > anchorMaxKmh),
        landingGearDown = gearDown,
    }
end

---@param action string
---@param value any
---@return boolean
function PulseVehControl.ExecuteAction(action, value)
    if type(action) ~= 'string' then return false end
    local veh = cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) or isRestricted() then
        PulseVehControl.Toggle(false)
        return false
    end

    local ped = cache.ped
    local seat = cache.seat
    if type(seat) ~= 'number' then
        seat = (GetPedInVehicleSeat(veh, -1) == ped) and -1 or 0
    end
    local isPassenger = seat ~= -1
    if isPassenger and Config.VehicleControls and Config.VehicleControls.allowPassengers == false then
        return false
    end

    if action == 'TOGGLE_ENGINE' and not isPassenger then
        toggleEngine(veh)
    elseif action == 'INDICATE' and not isPassenger then
        if value == 'left' or value == 'right' or value == 'hazard' or value == 'hazards' then
            PulseVehicleControls.ToggleIndicator(value == 'hazards' and 'hazard' or value)
        end
    elseif action == 'TOGGLE_SEATBELT' then
        if PulseSeatbelt.IsEnabled() then
            PulseSeatbelt.Toggle()
        else
            -- Friendly fallback when an external seatbelt resource (e.g. qbx_seatbelt) owns seatbelts
            TriggerEvent('seatbelt:client:ToggleSeatbelt')
        end
    elseif action == 'TOGGLE_CRUISE_CONTROL' and not isPassenger then
        PulseVehicle.ToggleCruise()
    elseif action == 'TOGGLE_HEADLIGHTS' and not isPassenger then
        if not (GetIsVehicleEngineRunning(veh) == true or GetIsVehicleEngineRunning(veh) == 1) then
            return false
        end
        local _, low, high = GetVehicleLightsState(veh)
        local anyOn = (low == 1 or low == true) or (high == 1 or high == true)
        -- 3 = Force lights on, 4 = Force lights off (matches GTA native light override)
        SetVehicleLights(veh, anyOn and 4 or 3)
    elseif action == 'TOGGLE_INTERIOR_LIGHT' and not isPassenger then
        local on = IsVehicleInteriorLightOn(veh) == true or IsVehicleInteriorLightOn(veh) == 1
        SetVehicleInteriorlight(veh, not on)
    elseif action == 'TOGGLE_VEHICLE_DOOR' then
        local doorIdx = math.floor(tonumber(value) or -1)
        if doorIdx >= 0 and doorIdx <= 5 and canControlDoor(veh, seat, doorIdx) then
            if GetVehicleDoorAngleRatio(veh, doorIdx) > 0.05 then
                SetVehicleDoorShut(veh, doorIdx, false)
            else
                SetVehicleDoorOpen(veh, doorIdx, false, false)
            end
        end
    elseif action == 'TOGGLE_VEHICLE_WINDOW' then
        local winIdx = math.floor(tonumber(value) or -1)
        if canControlWindow(veh, seat, winIdx) then
            rolledWindows[veh] = rolledWindows[veh] or {}
            local intact = IsVehicleWindowIntact(veh, winIdx) == true or IsVehicleWindowIntact(veh, winIdx) == 1
            local currentlyDown = (rolledWindows[veh][winIdx] == true) or (not intact)
            if currentlyDown then
                RollUpWindow(veh, winIdx)
                rolledWindows[veh][winIdx] = nil
            else
                RollDownWindow(veh, winIdx)
                rolledWindows[veh][winIdx] = true
            end
        end
    elseif action == 'SET_VEHICLE_SEAT' then
        local targetSeat = math.floor(tonumber(value) or -99)
        local maxSeats = GetVehicleModelNumberOfSeats(GetEntityModel(veh)) or 1
        if targetSeat >= -1 and targetSeat < (maxSeats - 1) and targetSeat ~= seat then
            if IsVehicleSeatFree(veh, targetSeat) then
                SetPedIntoVehicle(ped, veh, targetSeat)
            end
        end
    elseif action == 'TOGGLE_ANCHOR' and not isPassenger then
        PulseVehicleControls.ToggleBoatAnchor()
    elseif action == 'TOGGLE_GEAR' and not isPassenger then
        local cur = GetLandingGearState(veh)
        ControlLandingGear(veh, cur == 0 and 1 or 2)
    elseif action == 'TOGGLE_CONVERTIBLE_ROOF' and not isPassenger then
        if IsVehicleAConvertible(veh, false) then
            if GetConvertibleRoofState(veh) == 0 then
                LowerConvertibleRoof(veh, false)
            else
                RaiseConvertibleRoof(veh, false)
            end
        end
    else
        return false
    end

    -- Push immediate state refresh so both button LEDs and speedometer/alarms react with zero latency
    if PulseVehicle and PulseVehicle.SyncNow then
        PulseVehicle.SyncNow()
    end
    local nextState = PulseVehControl.BuildState()
    if nextState then
        PulseNui.SendVehicleControlsState(nextState)
    end
    return true
end

---@return boolean
function PulseVehControl.IsOpen()
    return isOpen
end

---@return boolean
function PulseVehControl.ToggleEngine()
    return toggleEngine(cache.vehicle)
end

local function startThreads()
    local updateMs = (Config.VehicleControls and Config.VehicleControls.updateMs) or 200

    -- Per-frame camera/attack/pause lock ONLY while menu is open (0.00ms when closed)
    CreateThread(function()
        local DisableControlAction = DisableControlAction
        local Wait = Wait
        while isOpen do
            DisableControlAction(0, 1, true)   -- LookLeftRight
            DisableControlAction(0, 2, true)   -- LookUpDown
            DisableControlAction(0, 24, true)  -- Attack
            DisableControlAction(0, 25, true)  -- Aim
            DisableControlAction(0, 68, true)  -- VehAim
            DisableControlAction(0, 69, true)  -- VehAttack
            DisableControlAction(0, 70, true)  -- VehAttack2
            DisableControlAction(0, 91, true)  -- VehPassengerAim
            DisableControlAction(0, 92, true)  -- VehPassengerAttack
            DisableControlAction(1, 199, true) -- PauseMenu
            DisableControlAction(1, 200, true) -- PauseMenuAlternate (ESC)
            Wait(0)
        end
    end)

    -- Live vehicle state sync loop ONLY while menu is open (0.00ms when closed)
    CreateThread(function()
        while isOpen do
            local snapshot = PulseVehControl.BuildState()
            if not snapshot or IsPauseMenuActive() then
                PulseVehControl.Toggle(false)
                break
            end
            PulseNui.SendVehicleControlsState(snapshot)
            Wait(updateMs)
        end
    end)
end

---@param show? boolean
---@return boolean
function PulseVehControl.Toggle(show)
    local target = show
    if target == nil then
        target = not isOpen
    end

    if not target then
        if not isOpen then return false end
        isOpen = false
        SetNuiFocus(false, false)
        SetNuiFocusKeepInput(false)
        PulseNui.SendVehicleControlsVisible(false)
        return true
    end

    if isOpen or IsPauseMenuActive() or isRestricted() then return false end
    if Config.VehicleControls and Config.VehicleControls.menuEnabled == false then return false end
    local veh = cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) then return false end
    if GetVehicleClass(veh) == 13 then return false end -- Bicycles have no car controls

    pruneRolledWindows()
    local snapshot = PulseVehControl.BuildState()
    if not snapshot then return false end

    isOpen = true
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    PulseNui.SendVehicleControlsState(snapshot)
    PulseNui.SendVehicleControlsVisible(true)
    startThreads()
    return true
end

function PulseVehControl.Stop()
    if isOpen then
        isOpen = false
        SetNuiFocus(false, false)
        SetNuiFocusKeepInput(false)
    end
    rolledWindows = {}
end
