local settings = PulseStorage.Load()
local uiMode = 'normal' -- 'normal' | 'settings' | 'editor'
local cinematicPreview = nil -- transient preview override while Settings is open
local minimapVisPreview = nil -- transient minimap visibility preview while Settings/Editor is open
local hideLocks = {} -- [lockKey] = { resource = string? } multi-script anti-overlap hide locks
local statebagHideHud = LocalPlayer and LocalPlayer.state and LocalPlayer.state.hideHud == true or false
local chatOpenBag = LocalPlayer and LocalPlayer.state and LocalPlayer.state.chatOpen == true or false
local chatTypingBag = LocalPlayer and LocalPlayer.state and LocalPlayer.state.chatTyping == true or false
local chatResourceStarted = GetResourceState('chat') == 'started'
local lastCompassActive, lastNeedHeading, lastNeedWaypoint, lastNeedStreet = nil, nil, nil, nil
local neverHideResourceSet = {}
for i = 1, #(Config.Visibility and Config.Visibility.neverHideResources or {}) do
    local resName = Config.Visibility.neverHideResources[i]
    if type(resName) == 'string' and resName ~= '' then
        neverHideResourceSet[resName] = true
    end
end
local isLoggedIn = false
local loggedInCid = nil
local running = true
local lastPauseMenu = false
local registeredKeybinds = {} -- { { id = string, labelKey = string, kb = CKeybind } }

---@param kb any
---@return string
local function readKeybindLabel(kb)
    if not kb or not kb.getCurrentKey then return '' end
    local ok, raw = pcall(function()
        return kb:getCurrentKey()
    end)
    if not ok or type(raw) ~= 'string' then return '' end
    local trimmed = raw:gsub('^%s*(.-)%s*$', '%1')
    if trimmed == '' or trimmed == 'NULL' or trimmed:sub(1, 5) == 'INPUT' then
        return ''
    end
    return trimmed
end

---@return table[]
local function buildKeybindsSnapshot()
    local list = {}
    for i = 1, #registeredKeybinds do
        local entry = registeredKeybinds[i]
        list[#list + 1] = {
            id = entry.id,
            labelKey = entry.labelKey,
            key = readKeybindLabel(entry.kb),
        }
    end
    return list
end

---@param id string
---@param labelKey string
---@param opts table
local function registerTrackedKeybind(id, labelKey, opts)
    local kb = lib.addKeybind(opts)
    if kb then
        registeredKeybinds[#registeredKeybinds + 1] = {
            id = id,
            labelKey = labelKey,
            kb = kb,
        }
    end
    return kb
end

---@return boolean
local function hasExternalHideLock()
    return statebagHideHud or next(hideLocks) ~= nil
end

---@param visible boolean
---@param reason? any
---@param invoker? string
local function setExternalVisibility(visible, reason, invoker)
    local res = (type(invoker) == 'string' and invoker ~= '' and invoker ~= cache.resource) and invoker or nil
    -- Chat & notification resources are never allowed to hide the HUD
    if visible ~= true and res and neverHideResourceSet[res] then
        return
    end
    local key
    if type(reason) == 'string' and reason ~= '' then
        key = reason
    elseif res then
        key = res
    else
        key = 'default'
    end

    if visible == true then
        if key == '*' then
            hideLocks = {}
        else
            hideLocks[key] = nil
        end
    else
        hideLocks[key] = { resource = res }
        if PulseVehControl.IsOpen() then
            PulseVehControl.Toggle(false)
        end
    end
end

---@return boolean
local function isChatHoldingFocus()
    if Config.Visibility and Config.Visibility.ignoreChatFocus == false then
        return false
    end
    if chatOpenBag or chatTypingBag then
        return true
    end
    if chatResourceStarted then
        local ok, open = pcall(function()
            return exports.chat:isChatOpen()
        end)
        if ok and open == true then
            return true
        end
    end
    return false
end

---@return boolean
local function isExternalNuiBlocking()
    if not Config.Visibility or Config.Visibility.hideOnNuiFocus ~= true then
        return false
    end
    if uiMode ~= 'normal' or PulseVehControl.IsOpen() then
        return false
    end
    if not IsNuiFocused() then
        return false
    end
    -- Never hide HUD when Chat holds NUI focus (notifications never hold NUI focus either)
    if isChatHoldingFocus() then
        return false
    end
    if Config.Visibility.ignoreKeepInputNui ~= false and IsNuiFocusKeepingInput and IsNuiFocusKeepingInput() then
        return false
    end
    return true
end

---@return boolean
local function isInVehicle()
    local veh = cache.vehicle
    return veh ~= false and veh ~= nil and veh ~= 0 and DoesEntityExist(veh)
end

---@param pauseActive? boolean
---@return boolean
local function computeHudVisible(pauseActive)
    if uiMode == 'settings' or uiMode == 'editor' then
        return true
    end
    if hasExternalHideLock() then return false end
    if Config.Visibility.hideWhenLoggedOut and not isLoggedIn then return false end
    local paused = pauseActive ~= nil and pauseActive or IsPauseMenuActive()
    if Config.Visibility.hideOnPause and paused then return false end
    if Config.Visibility.hideWhenScreenFaded and IsScreenFadedOut() then return false end
    if Config.Visibility.hideWhenDead and PulseVitals.IsDead() then return false end
    if isExternalNuiBlocking() then return false end
    return true
end

---@param hudVisible boolean
---@param inVeh boolean
---@return boolean
local function computeRadarVisible(hudVisible, inVeh)
    if not hudVisible then return false end
    local cinematicActive = settings.cinematicMode
    if cinematicPreview ~= nil then
        cinematicActive = cinematicPreview
    end
    if cinematicActive and uiMode ~= 'editor' then return false end
    local vis = minimapVisPreview or settings.minimap.visibility
    if vis == 'hidden' then return false end
    if (uiMode == 'editor' or uiMode == 'settings') and Config.Minimap.showDuringEditor then return true end
    if vis == 'vehicle' then return inVeh end
    return true
end

---@param hudVisible boolean
---@param inVeh boolean
---@return boolean
local function computeCompassBarVisible(hudVisible, inVeh)
    if not hudVisible then return false end
    local cinematicActive = settings.cinematicMode
    if cinematicPreview ~= nil then
        cinematicActive = cinematicPreview
    end
    if cinematicActive and uiMode ~= 'editor' then return false end
    local cb = settings.compassBar
    local vis = cb and cb.visibility or 'foot'
    if vis == 'hidden' then return false end
    if uiMode == 'editor' or uiMode == 'settings' then return true end
    if vis == 'always' then return true end
    if vis == 'vehicle' then return inVeh end
    return not inVeh
end

---@param pauseActive? boolean
local function refreshVisibility(pauseActive)
    local hudVisible = computeHudVisible(pauseActive)
    local inVeh = isInVehicle()
    local radarOn = computeRadarVisible(hudVisible, inVeh)
    local compassBarOn = computeCompassBarVisible(hudVisible, inVeh)

    local mm = settings.minimap or {}
    local cb = settings.compassBar or {}
    local spModels = settings.speedo and settings.speedo.models
    local vState = inVeh and PulseVehicle.GetState() or nil
    local pcxRoadSync = vState ~= nil and spModels ~= nil and (
        (vState.type == 'bike' and spModels.bike == 'moto_pcx') or
        ((vState.type == 'ev' or vState.isElectric) and spModels.ev == 'ev_pcx')
    )
    local needHeading = (radarOn and mm.showCompass ~= false) or compassBarOn
    local needWaypoint = (radarOn and mm.showWaypointPin ~= false) or (pcxRoadSync == true)
    local needStreet = (radarOn and mm.showStreet ~= false) or (compassBarOn and (cb.showStreet ~= false or cb.showZone ~= false))
    local compassActive = needHeading or needWaypoint or needStreet

    PulseNui.SendVisible(hudVisible)
    PulseMinimap.SetVisible(radarOn)
    if compassActive ~= lastCompassActive
        or needHeading ~= lastNeedHeading
        or needWaypoint ~= lastNeedWaypoint
        or needStreet ~= lastNeedStreet
    then
        lastCompassActive = compassActive
        lastNeedHeading = needHeading
        lastNeedWaypoint = needWaypoint
        lastNeedStreet = needStreet
        PulseMinimap.SetCompassActive(compassActive, needHeading, needWaypoint, needStreet)
    end
end

---@param nextMode 'normal' | 'settings' | 'editor'
local function setUiMode(nextMode)
    if uiMode == nextMode then return end
    if nextMode ~= 'normal' and PulseVehControl.IsOpen() then
        PulseVehControl.Toggle(false)
    end
    uiMode = nextMode
    if uiMode ~= 'settings' then
        cinematicPreview = nil
    end
    if uiMode == 'normal' then
        minimapVisPreview = nil
    end
    local focused = (uiMode == 'settings' or uiMode == 'editor')
    SetNuiFocus(focused, focused)
    SetNuiFocusKeepInput(false)
    if uiMode == 'settings' then
        PulseNui.SendKeybinds(buildKeybindsSnapshot())
    end
    PulseNui.SendMode(uiMode)
    refreshVisibility()
end

---@param enabled boolean
local function setCinematicMode(enabled)
    cinematicPreview = nil
    settings.cinematicMode = enabled == true
    settings = PulseStorage.Save(settings)
    PulseNui.SendCinematic(settings.cinematicMode)
    PulseNui.SendSettings(settings)
    refreshVisibility()
end

local function syncFuelOnce(force)
    local veh = cache.vehicle
    if not veh or veh == 0 or not DoesEntityExist(veh) then
        PulseNui.SendFuel(false, false, 0, false, PulseFuel.ResolveProvider(), force)
        return
    end
    local show = PulseFuel.ShouldShowForVehicle(veh)
    if not show then
        PulseNui.SendFuel(true, false, 0, false, PulseFuel.ResolveProvider(), force)
        return
    end
    local level, isElectric, provider = PulseFuel.Read(veh)
    PulseNui.SendFuel(true, true, level, isElectric, provider, force)
end

local function ensureDefaultMinimapAnchor()
    if not settings.minimap.customized then
        local def = PulseMinimap.GetDefaultViewportRect()
        settings.minimap.x = def.x
        settings.minimap.y = def.y
        settings.minimap.width = def.width
        settings.minimap.height = def.height
    end
end

local function syncVoiceConfig()
    local micCfg = settings and settings.indicators and settings.indicators.mic
    PulseVoice.Configure({
        enabled = not micCfg or micCfg.voiceRing ~= false,
        accentColor = settings and settings.accentColor or '#6be6ff',
    })
end

local function fullSync()
    ensureDefaultMinimapAnchor()
    local defaultRect = PulseMinimap.GetDefaultViewportRect()
    syncVoiceConfig()
    PulseVehicle.SetUnit(settings.speedo and settings.speedo.unit or 'kmh')
    PulseMinimap.Apply(settings.minimap, true)
    PulseNui.SendInit(settings, defaultRect)
    PulseNui.SendCinematic(settings.cinematicMode)
    PulseNui.SendVitals(PulseVitals.GetState(), true)
    PulseNui.SendVoice(PulseVoice.GetState(), true)
    PulseNui.SendCompass(PulseMinimap.GetCompassState())
    PulseNui.SendVehicle(PulseVehicle.GetState(), true)
    PulseNui.SendPlayerInfo(PulsePlayerInfo.GetState(), true, true)
    PulseNui.SendWeapon(PulsePlayerInfo.GetWeaponState(), true)
    PulseNui.SendCustomStatuses(PulseCustomStatus.GetList(), true)
    PulseNui.SendKeybinds(buildKeybindsSnapshot())
    syncFuelOnce(true)
    refreshVisibility()
end

-- Bridge callbacks push changes immediately for crisp responsiveness
PulseVitals.OnChange(function(snapshot)
    PulseNui.SendVitals(snapshot, false)
    PulseMinimap.RefreshNativeBars()
end)

PulseVoice.OnChange(function(snapshot)
    PulseNui.SendVoice(snapshot, false)
end)

PulseMinimap.OnCompassChange(function(compass)
    PulseNui.SendCompass(compass)
end)

PulseVehicle.OnChange(function(snapshot)
    PulseNui.SendVehicle(snapshot, false)
end)

PulseVehicle.OnEvent(function(kind, payload)
    PulseNui.SendVehicleEvent(kind, payload)
end)

PulsePlayerInfo.OnChange(function(snapshot, suppressDelta)
    PulseNui.SendPlayerInfo(snapshot, false, suppressDelta)
end)

PulsePlayerInfo.OnWeaponChange(function(snapshot)
    PulseNui.SendWeapon(snapshot, false)
end)

PulseCustomStatus.OnChange(function(list)
    PulseNui.SendCustomStatuses(list, false)
end)

-- Register validated NUI callbacks synchronously (client/nui.lua loads before client/main.lua)
PulseNui.RegisterCallbacks({
        onReady = function()
            fullSync()
        end,

        onSaveSettings = function(incoming)
            cinematicPreview = nil
            minimapVisPreview = nil
            local prevLocale = settings.locale
            settings = PulseStorage.Save(incoming)
            syncVoiceConfig()
            PulseVehicle.SetUnit(settings.speedo and settings.speedo.unit or 'kmh')
            PulseMinimap.Apply(settings.minimap, false)
            PulseNui.SendCinematic(settings.cinematicMode)
            PulseNui.SendSettings(settings)
            if settings.locale ~= prevLocale then
                PulseNui.SendLocale(settings.locale)
            end
            refreshVisibility()
            return settings
        end,

        onPreviewMinimap = function(data)
            local limits = PulseConstants.Limits
            local shape = PulseConstants.MinimapShapes[data.shape] and data.shape or settings.minimap.shape
            local w = PulseUtils.Clamp(data.width, limits.MinimapWidthMin, limits.MinimapWidthMax, settings.minimap.width)
            local h = PulseUtils.Clamp(data.height, limits.MinimapHeightMin, limits.MinimapHeightMax, settings.minimap.height)
            local x = PulseUtils.Clamp(data.x, 0.0, math.max(0.0, 1.0 - w), settings.minimap.x)
            local y = PulseUtils.Clamp(data.y, 0.0, math.max(0.0, 1.0 - h), settings.minimap.y)
            local radius = math.floor(PulseUtils.Clamp(data.borderRadius, limits.MinimapRadiusMin, limits.MinimapRadiusMax, settings.minimap.borderRadius))
            if (uiMode == 'settings' or uiMode == 'editor') and PulseConstants.MinimapModes[data.visibility] then
                minimapVisPreview = data.visibility
                refreshVisibility()
            end
            PulseMinimap.Apply({
                customized = true,
                shape = shape,
                x = x,
                y = y,
                width = w,
                height = h,
                borderRadius = radius,
            }, false)
        end,

        onPreviewCinematic = function(enabled)
            if uiMode ~= 'settings' then return end
            cinematicPreview = enabled == true
            refreshVisibility()
        end,

        onResetSettings = function()
            cinematicPreview = nil
            minimapVisPreview = nil
            settings = PulseStorage.Reset()
            ensureDefaultMinimapAnchor()
            syncVoiceConfig()
            PulseVehicle.SetUnit(settings.speedo and settings.speedo.unit or 'kmh')
            PulseMinimap.Apply(settings.minimap, true)
            PulseNui.SendCinematic(settings.cinematicMode)
            PulseNui.SendSettings(settings)
            PulseNui.SendLocale(settings.locale)
            refreshVisibility()
            lib.notify({
                title = locale('app.name'),
                description = locale('app.reset_done'),
                type = 'inform',
            })
            return settings
        end,

        onSetMode = function(mode)
            setUiMode(mode)
        end,

        onSetDriveMode = function(mode)
            return PulseVehicle.SetDriveMode(mode, false)
        end,

        onSetYShift = function(level)
            return PulseVehicle.SetYShift(level, false)
        end,

        onVehicleControlAction = function(action, value)
            return PulseVehControl.ExecuteAction(action, value)
        end,

        onCloseVehicleControls = function()
            PulseVehControl.Toggle(false)
        end,

    onClose = function()
        setUiMode('normal')
    end,
})

-- React immediately to vehicle enter/exit via ox_lib cache (fuel is sampled inside vehicle.lua -> zero duplicate threads!)
lib.onCache('vehicle', function(vehicle)
    if not vehicle or vehicle == 0 then
        PulseVehControl.Toggle(false)
        PulseNui.SendFuel(false, false, 0, false, PulseFuel.ResolveProvider(), true)
    end
    PulseVehicle.OnVehicleChanged(vehicle)
    PulseSeatbelt.OnVehicleChanged(vehicle)
    PulseMinimap.RefreshNativeBars()
    refreshVisibility()
end)

-- Player login / logout lifecycle (Qbox | QBCore | ESX | Standalone — deduplicated against simultaneous events)
local function handleLoggedIn(pdOverride)
    local cid = PulseFramework.GetCharacterId(pdOverride)
    if isLoggedIn and cid == loggedInCid then
        return
    end
    isLoggedIn = true
    loggedInCid = cid

    if PulseStorage.SetCharacter(cid) then
        settings = PulseStorage.Load()
    end
    PulseVitals.SeedFromPlayer(pdOverride)
    PulseVoice.Seed()
    PulsePlayerInfo.Seed(pdOverride)
    syncVoiceConfig()
    PulseVehicle.SetUnit(settings.speedo and settings.speedo.unit or 'kmh')
    ensureDefaultMinimapAnchor()
    local defaultRect = PulseMinimap.GetDefaultViewportRect()
    PulseMinimap.Apply(settings.minimap, true)
    PulseNui.SendCinematic(settings.cinematicMode)
    PulseNui.SendSettings(settings, defaultRect)
    PulseNui.SendLocale(settings.locale)
    if isInVehicle() then
        PulseVehicle.OnVehicleChanged(cache.vehicle)
        PulseSeatbelt.OnVehicleChanged(cache.vehicle)
    end
    PulseStress.SetLoggedIn(true)
    refreshVisibility()
end

local function handleLoggedOut()
    if not isLoggedIn then return end
    isLoggedIn = false
    loggedInCid = nil
    PulseStorage.SetCharacter(nil)
    if uiMode ~= 'normal' then
        setUiMode('normal')
    end
    PulseVehControl.Toggle(false)
    PulseStress.SetLoggedIn(false)
    PulseCustomStatus.Clear()
    refreshVisibility()
end

-- Admin read-only callback used by server /hudsetglobal (no client-callable server NetEvent)
lib.callback.register('pulse-hud:client:getCurrentSettings', function()
    return settings
end)

PulseFramework.RegisterLifecycle(handleLoggedIn, handleLoggedOut)

-- Universal statebag & client event hooks so third-party UI scripts can hide pulse-hud cleanly
AddStateBagChangeHandler('hideHud', ('player:%s'):format(cache.serverId), function(_, _, value)
    statebagHideHud = value == true
    if statebagHideHud and PulseVehControl.IsOpen() then
        PulseVehControl.Toggle(false)
    end
    refreshVisibility()
end)

-- Instant 0ms Chat focus exemption so opening/closing Chat never hides or flickers the HUD
AddStateBagChangeHandler('chatOpen', ('player:%s'):format(cache.serverId), function(_, _, value)
    chatOpenBag = value == true
    refreshVisibility()
end)

AddStateBagChangeHandler('chatTyping', ('player:%s'):format(cache.serverId), function(_, _, value)
    chatTypingBag = value == true
    refreshVisibility()
end)

RegisterNetEvent('pulse-hud:client:setVisible', function(visible, reason)
    setExternalVisibility(visible == true, reason, GetInvokingResource())
    refreshVisibility()
end)

RegisterNetEvent('hud:client:ToggleHud', function(state)
    local invoker = GetInvokingResource()
    local key = (type(invoker) == 'string' and invoker ~= '' and invoker ~= cache.resource) and invoker or 'event:toggleHud'
    local nextVisible
    if type(state) == 'boolean' then
        nextVisible = state
    else
        nextVisible = hideLocks[key] ~= nil
    end
    setExternalVisibility(nextVisible, key, invoker)
    refreshVisibility()
end)

RegisterNetEvent('qbx_hud:client:hideHud', function(hide)
    local invoker = GetInvokingResource()
    local key = (type(invoker) == 'string' and invoker ~= '' and invoker ~= cache.resource) and invoker or 'event:qbx_hideHud'
    local shouldHide = (hide == nil) and true or (hide == true)
    setExternalVisibility(not shouldHide, key, invoker)
    refreshVisibility()
end)

RegisterNetEvent('qbx_hud:client:showHud', function()
    local invoker = GetInvokingResource()
    local key = (type(invoker) == 'string' and invoker ~= '' and invoker ~= cache.resource) and invoker or 'event:qbx_hideHud'
    setExternalVisibility(true, key, invoker)
    refreshVisibility()
end)

-- Track chat resource start/stop + auto-release any hide locks owned by a stopped third-party resource
AddEventHandler('onClientResourceStart', function(resourceName)
    if resourceName == 'chat' then
        chatResourceStarted = true
    end
end)

AddEventHandler('onClientResourceStop', function(resourceName)
    if type(resourceName) ~= 'string' or resourceName == '' or resourceName == cache.resource then return end
    local changed = false
    if resourceName == 'chat' then
        chatResourceStarted = false
        if chatOpenBag or chatTypingBag then
            chatOpenBag = false
            chatTypingBag = false
            changed = true
        end
    end
    for lockKey, meta in pairs(hideLocks) do
        if lockKey == resourceName or (type(meta) == 'table' and meta.resource == resourceName) then
            hideLocks[lockKey] = nil
            changed = true
        end
    end
    if changed then
        refreshVisibility()
    end
end)

-- Register commands & optional unbound keybinds
local function canOpenInteractiveUi()
    if Config.Visibility.hideWhenLoggedOut and not isLoggedIn then
        return false
    end
    return true
end

if Config.Commands.settings then
    RegisterCommand(Config.Commands.settings, function()
        if uiMode == 'settings' then
            setUiMode('normal')
        elseif canOpenInteractiveUi() then
            setUiMode('settings')
        end
    end, false)
    TriggerEvent('chat:addSuggestion', '/' .. Config.Commands.settings, locale('commands.settings_help'))
end

if Config.Commands.cinematic then
    RegisterCommand(Config.Commands.cinematic, function()
        if not canOpenInteractiveUi() then return end
        setCinematicMode(not settings.cinematicMode)
    end, false)
    TriggerEvent('chat:addSuggestion', '/' .. Config.Commands.cinematic, locale('commands.cinematic_help'))
end

if Config.Keybinds.settings and Config.Keybinds.settings ~= '' then
    registerTrackedKeybind('settings', 'commands.settings_help', {
        name = 'pulse_hud_settings',
        description = locale('commands.settings_help'),
        defaultKey = Config.Keybinds.settings,
        onPressed = function()
            if uiMode == 'settings' then
                setUiMode('normal')
            elseif canOpenInteractiveUi() then
                setUiMode('settings')
            end
        end,
    })
end

if Config.Keybinds.editor and Config.Keybinds.editor ~= '' then
    registerTrackedKeybind('editor', 'commands.editor_help', {
        name = 'pulse_hud_editor',
        description = locale('commands.editor_help'),
        defaultKey = Config.Keybinds.editor,
        onPressed = function()
            if uiMode == 'editor' then
                setUiMode('normal')
            elseif canOpenInteractiveUi() then
                setUiMode('editor')
            end
        end,
    })
end

if Config.Keybinds.cinematic and Config.Keybinds.cinematic ~= '' then
    registerTrackedKeybind('cinematic', 'commands.cinematic_help', {
        name = 'pulse_hud_cinematic',
        description = locale('commands.cinematic_help'),
        defaultKey = Config.Keybinds.cinematic,
        onPressed = function()
            if not canOpenInteractiveUi() then return end
            setCinematicMode(not settings.cinematicMode)
        end,
    })
end

-- Interactive Vehicle Control Menu keybind (0.00ms idle via ox_lib — customizable in FiveM Key Bindings)
if Config.VehicleControls and Config.VehicleControls.menuEnabled ~= false then
    registerTrackedKeybind('vehicleControls', 'vehcontrol.keybind', {
        name = 'pulse_hud_vehicle_controls',
        description = locale('vehcontrol.keybind'),
        defaultKey = Config.Keybinds.vehicleControls or 'F6',
        onPressed = function()
            if uiMode ~= 'normal' or not canOpenInteractiveUi() then return end
            if PulseVehControl.IsOpen() then
                PulseVehControl.Toggle(false)
            elseif isInVehicle() then
                PulseVehControl.Toggle(true)
            end
        end,
    })
end

-- Built-in Seatbelt keybind (auto-defers dynamically if external seatbelt resource starts later)
if PulseSeatbelt.IsEnabled() then
    registerTrackedKeybind('seatbelt', 'seatbelt.keybind', {
        name = 'pulse_hud_seatbelt',
        description = locale('seatbelt.keybind'),
        defaultKey = Config.Keybinds.seatbelt or 'B',
        onPressed = function()
            if not PulseSeatbelt.IsEnabled() then return end
            if not isInVehicle() or uiMode ~= 'normal' then return end
            PulseSeatbelt.Toggle()
        end,
    })
end

-- Optimized 0.00ms ox_lib Engine Toggle keybind (always bindable in FiveM Key Bindings)
registerTrackedKeybind('engine', 'vehcontrol.engine_keybind', {
    name = 'pulse_hud_engine_toggle',
    description = locale('vehcontrol.engine_keybind'),
    defaultKey = Config.Keybinds.engine or '',
    onPressed = function()
        if not isInVehicle() or uiMode ~= 'normal' then return end
        PulseVehControl.ToggleEngine()
    end,
})

-- Optimized 0.00ms ox_lib Cruise Control keybind (always bindable in FiveM Key Bindings, zero idle threads)
if Config.Cruise and Config.Cruise.enabled then
    registerTrackedKeybind('cruise', 'cruise.keybind', {
        name = 'pulse_hud_cruise',
        description = locale('cruise.keybind'),
        defaultKey = Config.Keybinds.cruise or '',
        onPressed = function()
            if not isInVehicle() or uiMode ~= 'normal' then return end
            PulseVehicle.ToggleCruise()
        end,
    })
end

-- Optimized ox_lib Drive Mode keybinds (0.00ms idle — always bindable in FiveM Key Bindings, no chat command needed)
if Config.DriveModes and Config.DriveModes.enabled then
    registerTrackedKeybind('driveMode', 'drivemode.keybind_cycle', {
        name = 'pulse_hud_drivemode',
        description = locale('drivemode.keybind_cycle'),
        defaultKey = Config.Keybinds.driveMode or '',
        onPressed = function()
            if not isInVehicle() or uiMode ~= 'normal' then return end
            if Config.DriveModes.useContextMenu then
                PulseVehicle.OpenDriveModeMenu()
            else
                PulseVehicle.CycleDriveMode()
            end
        end,
    })

    registerTrackedKeybind('driveModeMenu', 'drivemode.keybind_menu', {
        name = 'pulse_hud_drivemode_menu',
        description = locale('drivemode.keybind_menu'),
        defaultKey = Config.Keybinds.driveModeMenu or '',
        onPressed = function()
            if not isInVehicle() or uiMode ~= 'normal' then return end
            PulseVehicle.OpenDriveModeMenu()
        end,
    })
end

-- Optimized 0.00ms ox_lib Y-Shift keybind for CVT matic scooters (NMAX Turbo YECVT 0 -> 1 -> 2 -> 3 -> 0)
if Config.Cvt and Config.Cvt.enabled and Config.Cvt.yShiftEnabled then
    registerTrackedKeybind('yShift', 'drivemode.yshift_keybind', {
        name = 'pulse_hud_yshift',
        description = locale('drivemode.yshift_keybind'),
        defaultKey = Config.Keybinds.yShift or '',
        onPressed = function()
            if not isInVehicle() or uiMode ~= 'normal' then return end
            PulseVehicle.CycleYShift()
        end,
    })
end

-- Optional 0.00ms Turn Signal / Hazard / Boat Anchor keybinds (unbound by default to prevent conflicts)
if Config.VehicleControls and Config.VehicleControls.blinkers ~= false then
    registerTrackedKeybind('indicatorLeft', 'controls.indicator_left', {
        name = 'pulse_hud_indicator_left',
        description = locale('controls.indicator_left'),
        defaultKey = Config.Keybinds.indicatorLeft or '',
        onPressed = function()
            if not isInVehicle() or uiMode ~= 'normal' then return end
            PulseVehicleControls.ToggleIndicator('left')
        end,
    })
    registerTrackedKeybind('indicatorRight', 'controls.indicator_right', {
        name = 'pulse_hud_indicator_right',
        description = locale('controls.indicator_right'),
        defaultKey = Config.Keybinds.indicatorRight or '',
        onPressed = function()
            if not isInVehicle() or uiMode ~= 'normal' then return end
            PulseVehicleControls.ToggleIndicator('right')
        end,
    })
    registerTrackedKeybind('indicatorHazard', 'controls.indicator_hazard', {
        name = 'pulse_hud_indicator_hazard',
        description = locale('controls.indicator_hazard'),
        defaultKey = Config.Keybinds.indicatorHazard or '',
        onPressed = function()
            if not isInVehicle() or uiMode ~= 'normal' then return end
            PulseVehicleControls.ToggleIndicator('hazard')
        end,
    })
end

if Config.VehicleControls and Config.VehicleControls.boatAnchor ~= false then
    registerTrackedKeybind('boatAnchor', 'boat.anchor_keybind', {
        name = 'pulse_hud_boat_anchor',
        description = locale('boat.anchor_keybind'),
        defaultKey = Config.Keybinds.boatAnchor or '',
        onPressed = function()
            if not isInVehicle() or uiMode ~= 'normal' then return end
            PulseVehicleControls.ToggleBoatAnchor()
        end,
    })
end

-- Public resource exports (standalone — no provide 'qbx_hud')
-- Multi-script safe: each invoking resource (or optional `reason` key) holds its own hide lock and
-- auto-cleans if that resource stops/restarts so overlapping third-party UIs never collide.
exports('SetHudVisible', function(visible, reason)
    setExternalVisibility(visible == true, reason, GetInvokingResource())
    refreshVisibility()
end)

exports('HideHud', function(reason)
    setExternalVisibility(false, reason, GetInvokingResource())
    refreshVisibility()
end)

exports('ShowHud', function(reason)
    setExternalVisibility(true, reason, GetInvokingResource())
    refreshVisibility()
end)

exports('GetHudHideLocks', function()
    local list = {}
    for k in pairs(hideLocks) do
        list[#list + 1] = k
    end
    if statebagHideHud then
        list[#list + 1] = 'state:hideHud'
    end
    table.sort(list)
    return list
end)

exports('ClearHudHideLocks', function()
    hideLocks = {}
    refreshVisibility()
end)

exports('IsHudVisible', function()
    return computeHudVisible()
end)

exports('GetFramework', function()
    return PulseFramework.GetName()
end)

exports('SetCinematicMode', function(enabled)
    setCinematicMode(enabled == true)
end)

exports('OpenSettings', function()
    setUiMode('settings')
end)

exports('OpenEditor', function()
    setUiMode('editor')
end)

exports('GetFuel', function(vehicle)
    return PulseFuel.Get(vehicle or cache.vehicle)
end)

exports('GetFuelProvider', function()
    return PulseFuel.ResolveProvider()
end)

exports('SetVehicleTelemetry', function(data, ttlMs)
    return PulseTelemetry.SetOverride(data, ttlMs, GetInvokingResource())
end)

exports('ClearVehicleTelemetry', function()
    PulseTelemetry.ClearOverride()
    return true
end)

exports('GetVehicleTelemetry', function()
    return PulseTelemetry.GetSnapshot()
end)

exports('GetTelemetryProvider', function()
    return PulseTelemetry.GetActiveProvider()
end)

exports('GetDriveMode', function()
    return PulseVehicle.GetDriveMode()
end)

exports('SetDriveMode', function(mode, silent)
    return PulseVehicle.SetDriveMode(mode, silent == true)
end)

exports('CycleDriveMode', function()
    return PulseVehicle.CycleDriveMode()
end)

exports('OpenDriveModeMenu', function()
    PulseVehicle.OpenDriveModeMenu()
end)

exports('IsCvtVehicle', function()
    return PulseVehicle.IsCvt()
end)

exports('GetYShift', function()
    return PulseVehicle.GetYShift()
end)

exports('SetYShift', function(level, silent)
    return PulseVehicle.SetYShift(level, silent == true)
end)

exports('CycleYShift', function()
    return PulseVehicle.CycleYShift()
end)

exports('ToggleCruise', function()
    return PulseVehicle.ToggleCruise()
end)

exports('SetCruise', function(enabled, speedMs, silent)
    return PulseVehicle.SetCruise(enabled == true, speedMs, silent == true)
end)

exports('IsCruiseActive', function()
    return PulseVehicle.IsCruiseActive()
end)

exports('GetCruiseSpeed', function()
    return PulseVehicle.GetCruiseSpeed()
end)

exports('GetPlayerInfo', function()
    return PulsePlayerInfo.GetState()
end)

exports('RefreshPlayerInfo', function()
    PulsePlayerInfo.Seed()
    return PulsePlayerInfo.GetState()
end)

exports('GetWeaponInfo', function()
    return PulsePlayerInfo.GetWeaponState()
end)

exports('GetMileage', function()
    return PulseVehicle.GetMileage()
end)

exports('GetMileageByEntity', function(ent)
    return PulseVehicle.GetMileageByEntity(ent)
end)

exports('GetMileageByPlate', function(plate)
    return PulseVehicle.GetMileageByPlate(plate)
end)

exports('ToggleSeatbelt', function()
    return PulseSeatbelt.Toggle()
end)

exports('SetSeatbelt', function(enabled, silent)
    return PulseSeatbelt.Set(enabled == true, silent == true)
end)

exports('IsSeatbeltOn', function()
    return PulseSeatbelt.IsBuckled()
end)

exports('ToggleIndicator', function(mode)
    return PulseVehicleControls.ToggleIndicator(mode)
end)

exports('ToggleBoatAnchor', function()
    return PulseVehicleControls.ToggleBoatAnchor()
end)

exports('ToggleVehicleControls', function(show)
    if show ~= false and uiMode ~= 'normal' then return false end
    return PulseVehControl.Toggle(show)
end)

exports('AddCustomStatus', function(idOrOpts, opts)
    return PulseCustomStatus.Add(idOrOpts, opts)
end)

exports('UpdateCustomStatus', function(id, patchOrValue)
    return PulseCustomStatus.Update(id, patchOrValue)
end)

exports('RemoveCustomStatus', function(id)
    return PulseCustomStatus.Remove(id)
end)

exports('GetCustomStatuses', function()
    return PulseCustomStatus.GetList()
end)

exports('ResetSettings', function()
    settings = PulseStorage.Reset()
    ensureDefaultMinimapAnchor()
    syncVoiceConfig()
    PulseVehicle.SetUnit(settings.speedo and settings.speedo.unit or 'kmh')
    PulseMinimap.Apply(settings.minimap, true)
    PulseNui.SendCinematic(settings.cinematicMode)
    PulseNui.SendSettings(settings)
    PulseNui.SendLocale(settings.locale)
    refreshVisibility()
    return settings
end)

-- Register event/statebag bridges & start adaptive loops
PulseVitals.RegisterHandlers()
PulseVoice.RegisterHandlers()
PulsePlayerInfo.RegisterHandlers()
PulseMinimap.StartLoops()
PulseStress.Start()
PulseSeatbelt.Start()

-- Handle live resource restart while player is already logged in (and immediate startup in Standalone mode)
CreateThread(function()
    Wait(100)
    if PulseFramework.IsLoggedIn() then
        handleLoggedIn(PulseFramework.GetPlayerData())
    else
        refreshVisibility()
    end
end)

-- Single consolidated adaptive background scheduler (replaces 5 separate polling threads -> 0.00ms idle on foot!)
CreateThread(function()
    local lastResX, lastResY = GetActiveScreenResolution()
    local lastSafe = GetSafeZoneSize()
    local nextVitalsAt = 0
    local nextVoiceAt = 0
    local nextResAt = 0
    local nextClockAt = 0

    local GetGameTimer = GetGameTimer
    local IsPauseMenuActive = IsPauseMenuActive
    local GetActiveScreenResolution = GetActiveScreenResolution
    local GetSafeZoneSize = GetSafeZoneSize
    local Wait = Wait

    local visMs = Config.Ticks.visibilityMs or 300
    local vitalsBaseMs = Config.Ticks.statusMs or 300
    local voiceBaseMs = Config.Ticks.voiceMs or 200
    local resMs = Config.Ticks.minimapCheckMs or 1500

    while running do
        local now = GetGameTimer()
        local paused = IsPauseMenuActive()

        refreshVisibility(paused)

        if lastPauseMenu and not paused then
            PulseMinimap.OnPauseClosed()
            -- Re-sync live ox_lib keybinds immediately after Pause Menu closes (catches FiveM Key Bindings edits at 0.00ms idle)
            PulseNui.SendKeybinds(buildKeybindsSnapshot())
        end
        lastPauseMenu = paused

        if isLoggedIn and not paused then
            if now >= nextVitalsAt then
                if PulseVitals.PollVitals() then
                    PulseNui.SendVitals(PulseVitals.GetState(), false)
                end
                -- Faster polling only while sprinting/underwater; sleeps calmly when idle
                nextVitalsAt = now + (PulseVitals.IsActiveEffort() and math.min(200, vitalsBaseMs) or math.max(450, vitalsBaseMs))
            end

            if now >= nextVoiceAt then
                if PulseVoice.Poll(false) then
                    PulseNui.SendVoice(PulseVoice.GetState(), false)
                end
                nextVoiceAt = now + voiceBaseMs
            end

            if settings.clockMode ~= 'real' and now >= nextClockAt then
                PulsePlayerInfo.SyncClock()
                nextClockAt = now + 2000
            end

            if now >= nextResAt then
                local rx, ry = GetActiveScreenResolution()
                local sz = GetSafeZoneSize()
                if rx ~= lastResX or ry ~= lastResY or math.abs(sz - lastSafe) > 0.001 then
                    lastResX, lastResY, lastSafe = rx, ry, sz
                    ensureDefaultMinimapAnchor()
                    local defRect = PulseMinimap.GetDefaultViewportRect()
                    PulseMinimap.Apply(settings.minimap, true)
                    -- Never overwrite unsaved draft while Settings/Editor is open
                    if uiMode == 'normal' then
                        PulseNui.SendSettings(settings, defRect)
                    end
                end
                nextResAt = now + resMs
            end

            Wait(math.min(visMs, voiceBaseMs))
        else
            Wait(500)
        end
    end
end)

-- Clean teardown so cursor focus, blur, or radar are never left stuck
AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= cache.resource then return end
    running = false
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    PulseStress.Stop()
    PulseSeatbelt.Stop()
    PulseVehControl.Stop()
    PulseVoice.Stop()
    PulseVehicle.Stop()
    PulsePlayerInfo.Stop()
    PulseMinimap.Stop()
end)
