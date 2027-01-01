PulseVoice = {}

local GetGameTimer = GetGameTimer
local MumbleIsConnected = MumbleIsConnected
local MumbleIsPlayerTalking = MumbleIsPlayerTalking
local IsPauseMenuActive = IsPauseMenuActive
local IsNuiFocused = IsNuiFocused
local IsControlPressed = IsControlPressed

local state = {
    connected = true,
    muted = false,
    talking = false,
    radioActive = false,
    radioChannel = 0,
    inCall = false,
    callState = 'idle', -- 'idle' | 'ringing' | 'active'
    callChannel = 0,
    modeIndex = 2,
    modeCount = 3,
    modeKey = 'normal',
}

local FALLBACK_DISTANCES = { 2.5, 6.0, 15.0, 24.0 }
local handlersRegistered = false
local onChange = nil
local voiceRingEnabled = true
local ringR, ringG, ringB = 107, 230, 255
local ringThreadActive = false
local ringStartAt = 0
local ringDeadline = 0
local ringRadius = 6.0
local ringRunning = true
local cachedDisableProximity = false
local sdPhoneStarted = false
local rawPmaCallChannel = 0
local rawBagInCall = false
local rawBagCallId = 0
local rawBagCallStatus = nil
local rawBagCallStatusId = 0
-- lb-phone native statebags (onCallWith, callAnswered, mutedCall)
local rawLbOnCall = false
local rawLbCallAnswered = false
local rawLbMutedCall = false
-- qs-smartphone / qs-smartphone-pro client events (phone:incomingCall, phone:callState)
local rawQsCallState = nil
local rawQsRingingUntil = 0

local QS_RESOURCES = {
    ['qs-smartphone'] = true,
    ['qs-smartphone-pro'] = true,
    ['qs-smartphone-lite'] = true,
}

local QS_RINGING_STATES = {
    ringing = true,
    ring = true,
    calling = true,
    dialing = true,
    outgoing = true,
    incoming = true,
    waiting = true,
}

local QS_ACTIVE_STATES = {
    active = true,
    connected = true,
    answered = true,
    incall = true,
    in_call = true,
    ongoing = true,
    started = true,
}

local QS_IDLE_STATES = {
    ended = true,
    ['end'] = true,
    idle = true,
    none = true,
    off = true,
    declined = true,
    rejected = true,
    missed = true,
    cancelled = true,
    canceled = true,
    hangup = true,
    disconnected = true,
    closed = true,
}

---@return boolean
local function isSdPhoneRunning()
    return GetResourceState('sd-phone') == 'started'
end

---@return boolean
local function computeMuted()
    return (not state.connected) or cachedDisableProximity or (state.inCall and rawLbMutedCall)
end

---@param raw any
---@return boolean
local function parseLbOnCall(raw)
    if raw == true then return true end
    if type(raw) == 'number' then return raw > 0 end
    if type(raw) == 'string' then return raw ~= '' and raw ~= '0' end
    return false
end

---@param raw any
---@return boolean recognized, string|nil stateName
local function parseQsCallState(raw)
    if type(raw) == 'boolean' then
        return true, raw and 'active' or nil
    end
    if type(raw) == 'string' then
        local key = raw:lower():gsub('%s+', '')
        if QS_RINGING_STATES[key] then return true, 'ringing' end
        if QS_ACTIVE_STATES[key] then return true, 'active' end
        if QS_IDLE_STATES[key] then return true, nil end
        return false, nil
    end
    if type(raw) == 'table' then
        local field = raw.state or raw.status or raw.callState
        if field ~= nil then
            return parseQsCallState(field)
        end
        if raw.inCall ~= nil or raw.InCall ~= nil then
            local active = (raw.inCall == true) or (raw.InCall == true)
            return true, active and 'active' or nil
        end
        if raw.active ~= nil then
            return true, raw.active == true and 'active' or nil
        end
    end
    return false, nil
end

---@param raw any
---@return string|nil status, integer channel
local function parseCallStatus(raw)
    if type(raw) == 'table' then
        local st = raw.status
        local ch = math.floor(tonumber(raw.callId or raw.channel) or 0)
        if st == 'ringing' or st == 'active' then
            return st, ch > 0 and ch or 0
        end
    elseif type(raw) == 'string' then
        local lower = raw:lower()
        if lower == 'ringing' or lower == 'active' then
            return lower, 0
        end
    end
    return nil, 0
end

---@return boolean changed
local function recomputeCallState()
    local nextInCall = false
    local nextCallState = 'idle'
    local nextCallChannel = 0

    if rawBagCallStatus == 'ringing' or rawBagCallStatus == 'active' then
        -- 1. sd-phone & statebag-compliant phones (callStatus = { callId, status })
        nextInCall = true
        nextCallState = rawBagCallStatus
        if rawBagCallStatusId > 0 then
            nextCallChannel = rawBagCallStatusId
        elseif rawBagCallId > 0 then
            nextCallChannel = rawBagCallId
        else
            nextCallChannel = rawPmaCallChannel
        end
    elseif rawBagInCall then
        -- 2. sd-phone / generic inCall statebag
        nextInCall = true
        nextCallState = (sdPhoneStarted and rawPmaCallChannel == 0) and 'ringing' or 'active'
        nextCallChannel = rawBagCallId > 0 and rawBagCallId or rawPmaCallChannel
    elseif rawLbOnCall then
        -- 3. lb-phone native statebags (onCallWith + callAnswered)
        nextInCall = true
        nextCallState = (rawLbCallAnswered or rawPmaCallChannel > 0) and 'active' or 'ringing'
        nextCallChannel = rawPmaCallChannel
    elseif rawQsCallState == 'ringing' or rawQsCallState == 'active' then
        -- 4. qs-smartphone / qs-smartphone-pro client call events
        nextInCall = true
        nextCallState = rawPmaCallChannel > 0 and 'active' or rawQsCallState
        nextCallChannel = rawPmaCallChannel
    elseif rawPmaCallChannel > 0 then
        -- 5. Universal pma-voice callChannel fallback.
        -- sd-phone speakerphone on pma-voice temporarily joins nearby bystanders (< 3m)
        -- onto the caller's pma-voice callChannel (>= 1000) without setting their inCall
        -- or callStatus statebags; filter out those speakerphone guest channels when
        -- sd-phone is running while preserving full fallback for all other phone scripts.
        if not (sdPhoneStarted and rawPmaCallChannel >= 1000) then
            nextInCall = true
            nextCallState = 'active'
            nextCallChannel = rawPmaCallChannel
        end
    end

    local changed = false
    if nextInCall ~= state.inCall then
        state.inCall = nextInCall
        changed = true
    end
    if nextCallState ~= state.callState then
        state.callState = nextCallState
        changed = true
    end
    if nextCallChannel ~= state.callChannel then
        state.callChannel = nextCallChannel
        changed = true
    end

    local nextMuted = computeMuted()
    if nextMuted ~= state.muted then
        state.muted = nextMuted
        changed = true
    end
    return changed
end

---@param hex any
local function parseHexRgb(hex)
    if type(hex) ~= 'string' then return 107, 230, 255 end
    local clean = hex:gsub('^#', '')
    if #clean ~= 6 or not clean:match('^[0-9a-fA-F]+$') then
        return 107, 230, 255
    end
    return tonumber(clean:sub(1, 2), 16) or 107,
        tonumber(clean:sub(3, 4), 16) or 230,
        tonumber(clean:sub(5, 6), 16) or 255
end

---@param opts? { enabled?: boolean, accentColor?: string }
function PulseVoice.Configure(opts)
    if type(opts) ~= 'table' then return end
    if opts.enabled ~= nil then
        voiceRingEnabled = opts.enabled == true
    end
    if type(opts.accentColor) == 'string' then
        ringR, ringG, ringB = parseHexRgb(opts.accentColor)
    end
end

---@param radius number
local function triggerVoiceRing(radius)
    if not voiceRingEnabled or not ringRunning then return end
    if IsPauseMenuActive() or IsScreenFadedOut() then return end
    local r = tonumber(radius) or FALLBACK_DISTANCES[state.modeIndex] or 6.0
    ringRadius = PulseUtils.Clamp(r, 1.0, 35.0, 6.0)
    local now = GetGameTimer()
    ringStartAt = now
    ringDeadline = now + 1400

    if ringThreadActive then return end
    ringThreadActive = true
    CreateThread(function()
        while ringRunning and GetGameTimer() < ringDeadline do
            if not voiceRingEnabled or IsPauseMenuActive() then break end
            local ped = cache.ped
            if ped and ped ~= 0 and DoesEntityExist(ped) then
                local nowMs = GetGameTimer()
                local elapsed = nowMs - ringStartAt
                local remain = ringDeadline - nowMs
                local easeIn = math.min(1.0, elapsed / 180.0)
                local fadeOut = math.min(1.0, remain / 480.0)
                local scaleEase = 0.72 + 0.28 * (1.0 - (1.0 - easeIn) * (1.0 - easeIn))
                local diam = ringRadius * 2.0 * scaleEase
                local alpha = math.floor(PulseUtils.Clamp(165 * easeIn * fadeOut, 0, 185, 0))

                if alpha > 2 then
                    local coords = GetEntityCoords(ped)
                    local z = coords.z - 0.96
                    local foundGround, groundZ = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z + 0.4, false)
                    if foundGround and math.abs(coords.z - groundZ) < 2.2 then
                        z = groundZ + 0.04
                    end
                    DrawMarker(
                        25,
                        coords.x,
                        coords.y,
                        z,
                        0.0, 0.0, 0.0,
                        0.0, 0.0, 0.0,
                        diam, diam, 1.0,
                        ringR, ringG, ringB, alpha,
                        false, false, 2, false, nil, nil, false
                    )
                end
            end
            Wait(0)
        end
        ringThreadActive = false
    end)
end

---@param fn fun(snapshot: table)
function PulseVoice.OnChange(fn)
    onChange = fn
end

---@return table
function PulseVoice.GetState()
    return state
end

local function emit()
    if onChange then
        onChange(PulseVoice.GetState())
    end
end

---@param modeName any
---@param index integer
---@return string
local function resolveModeKey(modeName, index)
    if type(modeName) == 'string' then
        local lower = modeName:lower()
        if lower:find('whisper', 1, true) then return 'whisper' end
        if lower:find('normal', 1, true) then return 'normal' end
        if lower:find('shout', 1, true) then return 'shout' end
        if lower:find('custom', 1, true) then return 'custom' end
    end
    if index <= 1 then return 'whisper' end
    if index == 2 then return 'normal' end
    if index >= 3 then return 'shout' end
    return 'normal'
end

---@param proximity any
---@param showRing? boolean
local function applyProximity(proximity, showRing)
    local changed = false
    if type(proximity) == 'table' then
        local idx = tonumber(proximity.index) or state.modeIndex
        idx = PulseUtils.Clamp(idx, 1, 4, state.modeIndex)
        local key = resolveModeKey(proximity.mode, math.floor(idx))
        if idx ~= state.modeIndex then
            state.modeIndex = math.floor(idx)
            changed = true
        end
        if key ~= state.modeKey then
            state.modeKey = key
            changed = true
        end
        if showRing and changed then
            local dist = tonumber(proximity.distance) or FALLBACK_DISTANCES[state.modeIndex] or 6.0
            triggerVoiceRing(dist)
        end
    end
    return changed
end

function PulseVoice.Seed()
    local playerState = LocalPlayer.state
    sdPhoneStarted = isSdPhoneRunning()
    applyProximity(playerState.proximity, false)
    local channel = tonumber(playerState.radioChannel) or 0
    state.radioChannel = channel > 0 and channel or 0
    state.radioActive = playerState.radioActive == true

    local callCh = math.floor(tonumber(playerState.callChannel) or 0)
    rawPmaCallChannel = callCh > 0 and callCh or 0
    rawBagInCall = playerState.inCall == true
    local bagId = math.floor(tonumber(playerState.callId) or 0)
    rawBagCallId = bagId > 0 and bagId or 0
    rawBagCallStatus, rawBagCallStatusId = parseCallStatus(playerState.callStatus)
    rawLbOnCall = parseLbOnCall(playerState.onCallWith)
    rawLbCallAnswered = playerState.callAnswered == true
    rawLbMutedCall = playerState.mutedCall == true

    state.connected = MumbleIsConnected() == true or MumbleIsConnected() == 1
    cachedDisableProximity = playerState.disableProximity == true
    recomputeCallState()
    state.muted = computeMuted()
    PulseVoice.Poll(false)
    emit()
end

---@param pauseActive? boolean
---@return boolean changed
function PulseVoice.Poll(pauseActive)
    local changed = false

    -- Safety expiry for qs-smartphone incoming ring if a missed call fires no end event
    if rawQsCallState == 'ringing' and rawQsRingingUntil > 0 and GetGameTimer() >= rawQsRingingUntil then
        rawQsCallState = nil
        rawQsRingingUntil = 0
        if recomputeCallState() then
            changed = true
        end
    end

    local connected = MumbleIsConnected()
    local isConnected = (connected == true or connected == 1)
    if isConnected ~= state.connected then
        state.connected = isConnected
        changed = true
    end

    local isMuted = computeMuted()
    local isTalking = false
    if not isMuted then
        local talkingRaw = MumbleIsPlayerTalking(cache.playerId)
        isTalking = (talkingRaw == true or talkingRaw == 1)
        -- Instant zero-latency Push-to-Talk feedback (control 249 = INPUT_PUSH_TO_TALK)
        if not isTalking then
            local paused = pauseActive ~= nil and pauseActive or IsPauseMenuActive()
            if not paused and not IsNuiFocused() and IsControlPressed(0, 249) then
                isTalking = true
            end
        end
    end

    if isMuted ~= state.muted then
        state.muted = isMuted
        changed = true
    end
    if isTalking ~= state.talking then
        state.talking = isTalking
        changed = true
    end

    return changed
end

function PulseVoice.RegisterHandlers()
    if handlersRegistered then return end
    handlersRegistered = true

    local bagName = ('player:%s'):format(cache.serverId)

    AddEventHandler('pma-voice:setTalkingMode', function(mode)
        local idx = tonumber(mode)
        if not idx then return end
        local clamped = math.floor(PulseUtils.Clamp(idx, 1, 4, state.modeIndex))
        local key = resolveModeKey(nil, clamped)
        local prox = LocalPlayer.state and LocalPlayer.state.proximity
        local dist = (type(prox) == 'table' and tonumber(prox.distance)) or FALLBACK_DISTANCES[clamped] or 6.0
        triggerVoiceRing(dist)
        if clamped ~= state.modeIndex or key ~= state.modeKey then
            state.modeIndex = clamped
            state.modeKey = key
            emit()
        end
    end)

    AddEventHandler('pma-voice:radioActive', function(active)
        local nextVal = active == true
        if nextVal ~= state.radioActive then
            state.radioActive = nextVal
            emit()
        end
    end)

    AddStateBagChangeHandler('proximity', bagName, function(_, _, value)
        if applyProximity(value, true) then
            emit()
        end
    end)

    AddStateBagChangeHandler('callChannel', bagName, function(_, _, value)
        local prevCh = rawPmaCallChannel
        local ch = math.floor(tonumber(value) or 0)
        rawPmaCallChannel = ch > 0 and ch or 0
        if prevCh > 0 and rawPmaCallChannel == 0 and rawQsCallState ~= nil then
            rawQsCallState = nil
            rawQsRingingUntil = 0
        elseif rawPmaCallChannel > 0 and rawQsCallState == 'ringing' then
            rawQsCallState = 'active'
            rawQsRingingUntil = 0
        end
        if recomputeCallState() then
            emit()
        end
    end)

    -- Native sd-phone (and compatible phone scripts) replicated call statebags:
    -- supports ringing vs active call phases, SaltyChat fallback, and speakerphone bystander filtering.
    AddStateBagChangeHandler('inCall', bagName, function(_, _, value)
        rawBagInCall = value == true
        if not rawBagInCall and sdPhoneStarted then
            rawBagCallStatus = nil
            rawBagCallStatusId = 0
            rawBagCallId = 0
        end
        if recomputeCallState() then
            emit()
        end
    end)

    AddStateBagChangeHandler('callId', bagName, function(_, _, value)
        local id = math.floor(tonumber(value) or 0)
        rawBagCallId = id > 0 and id or 0
        if recomputeCallState() then
            emit()
        end
    end)

    AddStateBagChangeHandler('callStatus', bagName, function(_, _, value)
        rawBagCallStatus, rawBagCallStatusId = parseCallStatus(value)
        if recomputeCallState() then
            emit()
        end
    end)

    -- Native lb-phone replicated call statebags (onCallWith, callAnswered, mutedCall)
    AddStateBagChangeHandler('onCallWith', bagName, function(_, _, value)
        rawLbOnCall = parseLbOnCall(value)
        if not rawLbOnCall then
            rawLbCallAnswered = false
            rawLbMutedCall = false
        end
        if recomputeCallState() then
            emit()
        end
    end)

    AddStateBagChangeHandler('callAnswered', bagName, function(_, _, value)
        rawLbCallAnswered = value == true
        if recomputeCallState() then
            emit()
        end
    end)

    AddStateBagChangeHandler('mutedCall', bagName, function(_, _, value)
        rawLbMutedCall = value == true
        if recomputeCallState() then
            emit()
        end
    end)

    -- Native qs-smartphone / qs-smartphone-pro client call lifecycle events
    AddEventHandler('phone:incomingCall', function()
        rawQsCallState = 'ringing'
        rawQsRingingUntil = GetGameTimer() + 45000
        if recomputeCallState() then
            emit()
        end
    end)

    AddEventHandler('phone:callState', function(payload)
        local recognized, parsed = parseQsCallState(payload)
        if not recognized then return end
        rawQsCallState = parsed
        rawQsRingingUntil = parsed == 'ringing' and (GetGameTimer() + 45000) or 0
        if recomputeCallState() then
            emit()
        end
    end)

    AddEventHandler('onClientResourceStart', function(res)
        if res ~= 'sd-phone' then return end
        sdPhoneStarted = true
        if recomputeCallState() then
            emit()
        end
    end)

    AddEventHandler('onClientResourceStop', function(res)
        if res == 'sd-phone' then
            sdPhoneStarted = false
            rawBagInCall = false
            rawBagCallId = 0
            rawBagCallStatus = nil
            rawBagCallStatusId = 0
            if recomputeCallState() then
                emit()
            end
        elseif res == 'lb-phone' then
            rawLbOnCall = false
            rawLbCallAnswered = false
            rawLbMutedCall = false
            if recomputeCallState() then
                emit()
            end
        elseif QS_RESOURCES[res] then
            rawQsCallState = nil
            rawQsRingingUntil = 0
            if recomputeCallState() then
                emit()
            end
        end
    end)

    AddStateBagChangeHandler('radioChannel', bagName, function(_, _, value)
        local ch = tonumber(value) or 0
        local nextCh = ch > 0 and ch or 0
        if nextCh ~= state.radioChannel then
            state.radioChannel = nextCh
            emit()
        end
    end)

    AddStateBagChangeHandler('radioActive', bagName, function(_, _, value)
        local nextVal = value == true
        if nextVal ~= state.radioActive then
            state.radioActive = nextVal
            emit()
        end
    end)

    AddStateBagChangeHandler('disableProximity', bagName, function(_, _, value)
        cachedDisableProximity = value == true
        local isMuted = computeMuted()
        if isMuted ~= state.muted then
            state.muted = isMuted
            emit()
        end
    end)
end

function PulseVoice.Stop()
    ringRunning = false
    ringDeadline = 0
end
