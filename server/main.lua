local MAX_PRESET_BYTES = 16384
local GLOBAL_KVP_KEY = Config.GlobalKvpKey or 'pulse_hud:global_default:v1'
local GLOBAL_STATE_KEY = Config.GlobalStateKey or 'pulse_hud:defaultPreset'

---@return table? preset
local function loadGlobalPreset()
    local raw = GetResourceKvpString(GLOBAL_KVP_KEY)
    if not raw or raw == '' then return nil end
    if #raw > MAX_PRESET_BYTES then
        PulseUtils.Debug('Server global preset exceeds %d bytes; clearing', MAX_PRESET_BYTES)
        DeleteResourceKvp(GLOBAL_KVP_KEY)
        return nil
    end
    local ok, decoded = pcall(json.decode, raw)
    if not ok or type(decoded) ~= 'table' then
        PulseUtils.Debug('Corrupt server global preset KVP; clearing')
        DeleteResourceKvp(GLOBAL_KVP_KEY)
        return nil
    end
    return PulseSanitize.Settings(decoded, Config.Defaults)
end

local function publishGlobalPreset(preset)
    GlobalState:set(GLOBAL_STATE_KEY, preset, true)
end

-- Seed replicated GlobalState preset once on server resource start (zero SQL, zero client polling)
local initialPreset = loadGlobalPreset()
publishGlobalPreset(initialPreset)
if initialPreset then
    PulseUtils.Debug('Loaded server global HUD preset from KVP')
end

-- Admin-only command: saves the executing admin's current layout as the server-wide default preset.
-- Pulls settings via lib.callback.await (no client-callable server NetEvent that players could spoof).
if Config.AdminCommands and Config.AdminCommands.setGlobal then
    lib.addCommand(Config.AdminCommands.setGlobal, {
        help = locale('commands.set_global_help'),
        restricted = 'group.admin',
    }, function(source)
        if not source or source <= 0 then return end
        local ok, current = pcall(function()
            return lib.callback.await('pulse-hud:client:getCurrentSettings', source)
        end)
        if not ok or type(current) ~= 'table' then
            TriggerClientEvent('ox_lib:notify', source, {
                title = locale('app.name'),
                description = locale('commands.global_failed'),
                type = 'error',
            })
            return
        end

        local sanitized = PulseSanitize.Settings(current, Config.Defaults)
        -- Never force cinematicMode onto new characters as a server default
        sanitized.cinematicMode = false
        local okEnc, encoded = pcall(json.encode, sanitized)
        if not okEnc or not encoded or #encoded > MAX_PRESET_BYTES then
            TriggerClientEvent('ox_lib:notify', source, {
                title = locale('app.name'),
                description = locale('commands.global_failed'),
                type = 'error',
            })
            return
        end

        SetResourceKvp(GLOBAL_KVP_KEY, encoded)
        publishGlobalPreset(sanitized)
        PulseUtils.Debug('Admin %s updated global HUD preset (%d bytes)', source, #encoded)

        TriggerClientEvent('ox_lib:notify', source, {
            title = locale('app.name'),
            description = locale('commands.global_saved'),
            type = 'success',
        })
    end)
end

-- Admin-only command: removes the saved server-wide default preset and falls back to Config.Defaults.
if Config.AdminCommands and Config.AdminCommands.resetGlobal then
    lib.addCommand(Config.AdminCommands.resetGlobal, {
        help = locale('commands.reset_global_help'),
        restricted = 'group.admin',
    }, function(source)
        DeleteResourceKvp(GLOBAL_KVP_KEY)
        publishGlobalPreset(nil)
        PulseUtils.Debug('Server global HUD preset cleared by %s', source)

        if source and source > 0 then
            TriggerClientEvent('ox_lib:notify', source, {
                title = locale('app.name'),
                description = locale('commands.global_reset'),
                type = 'inform',
            })
        end
    end)
end

-- OneSync cabin seatbelt audio sync: broadcasts buckle/unbuckle SFX ONLY to other players
-- seated inside the exact same vehicle (0.00ms idle, server-authoritative vehicle & rate-limit validation).
local lastSeatbeltSoundAt = {}

RegisterNetEvent('pulse-hud:server:seatbeltSound', function(netId, buckled)
    local src = source
    if not src or src <= 0 then return end
    if type(netId) ~= 'number' or netId <= 0 or netId % 1 ~= 0 then return end
    if type(buckled) ~= 'boolean' then return end

    local now = GetGameTimer()
    if lastSeatbeltSoundAt[src] and (now - lastSeatbeltSoundAt[src]) < 450 then
        return
    end
    lastSeatbeltSoundAt[src] = now

    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return end

    local veh = GetVehiclePedIsIn(ped, false)
    if not veh or veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return end
    if NetworkGetNetworkIdFromEntity(veh) ~= netId then return end

    local players = GetPlayers()
    for i = 1, #players do
        local targetSrc = tonumber(players[i])
        if targetSrc and targetSrc ~= src then
            local targetPed = GetPlayerPed(targetSrc)
            if targetPed and targetPed ~= 0 and GetVehiclePedIsIn(targetPed, false) == veh then
                TriggerClientEvent('pulse-hud:client:peerSeatbeltSound', targetSrc, buckled, netId)
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    lastSeatbeltSoundAt[source] = nil
end)
