PulseNui = {}

local isReady = false
local lastVitals = nil
local lastVoice = nil
local lastFuelInVeh, lastFuelShow, lastFuelLevel, lastFuelElec, lastFuelProv = nil, nil, nil, nil, nil
local lastVehicle = nil
local lastPlayerInfo = nil
local lastWeapon = nil
local lastCustomStatusSig = ''
local lastVehControlSig = ''
local lastKeybindsSig = ''
local lastVisible = nil
local lastMode = nil
local lastCinematic = nil

---@param prev table?
---@param cur table
---@param keys string[]
---@return boolean same
local function shallowEqualKeys(prev, cur, keys)
    if not prev then return false end
    for i = 1, #keys do
        local k = keys[i]
        if prev[k] ~= cur[k] then
            return false
        end
    end
    return true
end

---@param dst table?
---@param cur table
---@param keys string[]
---@return table dst
local function syncCache(dst, cur, keys)
    local out = dst or {}
    for i = 1, #keys do
        local k = keys[i]
        out[k] = cur[k]
    end
    return out
end

local VITALS_KEYS = {
    'health', 'armor', 'hunger', 'thirst', 'stress', 'stamina', 'oxygen', 'underwater', 'isDead', 'inLastStand',
}
local VOICE_KEYS = {
    'connected', 'muted', 'talking', 'radioActive', 'radioChannel', 'inCall', 'callState', 'callChannel', 'modeIndex', 'modeCount', 'modeKey',
}
local VEHICLE_KEYS = {
    'inVehicle', 'type', 'airKind', 'speedMs', 'rpm', 'gear', 'fuel', 'isElectric',
    'engineOn', 'engineHealth', 'seatbelt', 'harness', 'harnessDurability',
    'hasNitro', 'nitro', 'nitroActive', 'handbrake', 'indicators', 'lights',
    'doorOpen', 'absActive', 'coolantTemp', 'oilTemp', 'oilPressure', 'ambientTemp',
    'clock', 'weather', 'isNight', 'cruise', 'driveMode', 'isCvt', 'hasYShift', 'yShift',
    'altitude', 'verticalSpeed', 'pitch', 'roll', 'heading', 'landingGear',
    'anchored', 'tripKm', 'odoKm',
}
local PLAYER_INFO_KEYS = {
    'serverId', 'job', 'jobGrade', 'onDuty', 'gang', 'gangGrade', 'hasGang',
    'cash', 'bank', 'dirtyMoney', 'clock', 'currency', 'numberFormat',
}
local WEAPON_KEYS = {
    'equipped', 'hash', 'weaponKey', 'name', 'clipAmmo', 'reserveAmmo', 'maxClip', 'isMelee', 'infiniteAmmo',
}

local LOCALE_ALIASES = {
    pt = 'pt-br',
    ['pt_br'] = 'pt-br',
    ['pt-pt'] = 'pt-br',
    ['zh-cn'] = 'zh',
    ['zh_cn'] = 'zh',
    ['zh-tw'] = 'zh',
    ['zh_tw'] = 'zh',
    ['zh-hans'] = 'zh',
    ['ja-jp'] = 'ja',
    ['ja_jp'] = 'ja',
    jp = 'ja',
    ['es-es'] = 'es',
    ['es-mx'] = 'es',
    ['es-419'] = 'es',
    ['fr-fr'] = 'fr',
    ['de-de'] = 'de',
    ['tr-tr'] = 'tr',
    ['ru-ru'] = 'ru',
    ['id-id'] = 'id',
    ['en-us'] = 'en',
    ['en-gb'] = 'en',
}

---@param raw any
---@return string?
local function normalizeLocaleCode(raw)
    if type(raw) ~= 'string' or raw == '' then return nil end
    local code = raw:lower():gsub('_', '-')
    if code == 'auto' then return nil end
    local mapped = LOCALE_ALIASES[code] or code
    if PulseConstants.Locales[mapped] and mapped ~= 'auto' then
        return mapped
    end
    local base = mapped:match('^([a-z]+)%-')
    if base then
        local baseMapped = LOCALE_ALIASES[base] or base
        if PulseConstants.Locales[baseMapped] and baseMapped ~= 'auto' then
            return baseMapped
        end
    end
    return nil
end

---@param lang string
---@return table?
local function readLocaleFile(lang)
    local raw = LoadResourceFile(cache.resource, ('locales/%s.json'):format(lang))
    if not raw or raw == '' then return nil end
    local ok, decoded = pcall(json.decode, raw)
    if ok and type(decoded) == 'table' then
        return decoded
    end
    return nil
end

---@param preferred? string
---@return table, string
local function loadMergedLocale(preferred)
    local fallback = readLocaleFile('en') or {}
    local target = normalizeLocaleCode(preferred) or normalizeLocaleCode(GetConvar('ox:locale', 'en')) or 'en'
    if target == 'en' then return fallback, 'en' end
    local localized = readLocaleFile(target)
    if not localized then return fallback, 'en' end
    return PulseUtils.DeepMerge(fallback, localized), target
end

---@param action string
---@param data? table
function PulseNui.Send(action, data)
    SendNUIMessage({
        action = action,
        data = data or {},
    })
end

---@return boolean
function PulseNui.IsReady()
    return isReady
end

function PulseNui.SendInit(settings, defaultMinimapRect)
    if not isReady then return end
    lastVitals = nil
    lastVoice = nil
    lastFuelInVeh, lastFuelShow, lastFuelLevel, lastFuelElec, lastFuelProv = nil, nil, nil, nil, nil
    lastVehicle = nil
    lastPlayerInfo = nil
    lastWeapon = nil
    lastCustomStatusSig = ''
    lastVehControlSig = ''
    lastKeybindsSig = ''
    lastVisible = nil
    lastMode = nil
    lastCinematic = nil

    local localeDict, resolvedLang = loadMergedLocale(settings and settings.locale)

    PulseNui.Send('hud:init', {
        settings = settings,
        defaultMinimap = defaultMinimapRect,
        locale = localeDict,
        lang = resolvedLang,
        fuelProvider = PulseFuel.ResolveProvider(),
        inVehicle = cache.vehicle ~= false and cache.vehicle ~= nil and cache.vehicle ~= 0,
        vvaRpmThreshold = (Config.Cvt and tonumber(Config.Cvt.vvaRpmThreshold)) or 0.62,
    })
end

---@param preferred? string
function PulseNui.SendLocale(preferred)
    if not isReady then return end
    local localeDict, resolvedLang = loadMergedLocale(preferred)
    PulseNui.Send('hud:setLocale', {
        lang = resolvedLang,
        locale = localeDict,
    })
end

---@param vitals table
---@param force? boolean
function PulseNui.SendVitals(vitals, force)
    if not isReady then return end
    if not force and shallowEqualKeys(lastVitals, vitals, VITALS_KEYS) then return end
    lastVitals = syncCache(lastVitals, vitals, VITALS_KEYS)
    PulseNui.Send('hud:updateVitals', vitals)
end

---@param voice table
---@param force? boolean
function PulseNui.SendVoice(voice, force)
    if not isReady then return end
    if not force and shallowEqualKeys(lastVoice, voice, VOICE_KEYS) then return end
    lastVoice = syncCache(lastVoice, voice, VOICE_KEYS)
    PulseNui.Send('hud:updateVoice', voice)
end

---@param inVehicle boolean
---@param showFuel boolean
---@param level number
---@param isElectric boolean
---@param provider string
---@param force? boolean
function PulseNui.SendFuel(inVehicle, showFuel, level, isElectric, provider, force)
    if not isReady then return end
    local inVeh = inVehicle == true
    local show = showFuel == true
    local lvl = level or 0
    local elec = isElectric == true
    local prov = provider or 'native'
    if not force
        and lastFuelInVeh == inVeh
        and lastFuelShow == show
        and lastFuelLevel == lvl
        and lastFuelElec == elec
        and lastFuelProv == prov
    then
        return
    end
    lastFuelInVeh, lastFuelShow, lastFuelLevel, lastFuelElec, lastFuelProv = inVeh, show, lvl, elec, prov
    PulseNui.Send('hud:updateFuel', {
        inVehicle = inVeh,
        show = show,
        level = lvl,
        isElectric = elec,
        provider = prov,
    })
end

---@param compass table
function PulseNui.SendCompass(compass)
    if not isReady then return end
    PulseNui.Send('hud:updateCompass', compass)
end

---@param vehicle table
---@param force? boolean
function PulseNui.SendVehicle(vehicle, force)
    if not isReady then return end
    if not force and shallowEqualKeys(lastVehicle, vehicle, VEHICLE_KEYS) then return end
    lastVehicle = syncCache(lastVehicle, vehicle, VEHICLE_KEYS)
    PulseNui.Send('hud:updateVehicle', vehicle)
end

---@param kind 'crash' | 'trip'
---@param payload table
function PulseNui.SendVehicleEvent(kind, payload)
    if not isReady then return end
    if kind == 'crash' then
        PulseNui.Send('hud:vehicleCrash', payload)
    elseif kind == 'trip' then
        PulseNui.Send('hud:tripPop', payload)
    end
end

---@param info table
---@param force? boolean
---@param suppressDelta? boolean
function PulseNui.SendPlayerInfo(info, force, suppressDelta)
    if not isReady then return end
    if not force and shallowEqualKeys(lastPlayerInfo, info, PLAYER_INFO_KEYS) then return end
    lastPlayerInfo = syncCache(lastPlayerInfo, info, PLAYER_INFO_KEYS)
    if suppressDelta then
        local out = PulseUtils.DeepCopy(info)
        out.suppressDelta = true
        PulseNui.Send('hud:updatePlayerInfo', out)
        return
    end
    PulseNui.Send('hud:updatePlayerInfo', info)
end

---@param weapon table
---@param force? boolean
function PulseNui.SendWeapon(weapon, force)
    if not isReady then return end
    if not force and shallowEqualKeys(lastWeapon, weapon, WEAPON_KEYS) then return end
    lastWeapon = syncCache(lastWeapon, weapon, WEAPON_KEYS)
    PulseNui.Send('hud:updateWeapon', weapon)
end

---@param list table[]
---@param force? boolean
function PulseNui.SendCustomStatuses(list, force)
    if not isReady then return end
    local ok, sig = pcall(json.encode, list or {})
    if not ok then sig = '' end
    if not force and sig == lastCustomStatusSig then return end
    lastCustomStatusSig = sig
    PulseNui.Send('hud:updateCustomStatuses', { items = list or {} })
end

---@param visible boolean
function PulseNui.SendVisible(visible)
    if not isReady then return end
    local nextVal = visible == true
    if nextVal == lastVisible then return end
    lastVisible = nextVal
    PulseNui.Send('hud:setVisible', { visible = nextVal })
end

---@param mode 'normal' | 'settings' | 'editor'
function PulseNui.SendMode(mode)
    if not isReady then return end
    if mode == lastMode then return end
    lastMode = mode
    PulseNui.Send('hud:setMode', { mode = mode })
end

---@param enabled boolean
function PulseNui.SendCinematic(enabled)
    if not isReady then return end
    local nextVal = enabled == true
    if nextVal == lastCinematic then return end
    lastCinematic = nextVal
    PulseNui.Send('hud:setCinematic', { enabled = nextVal })
end

---@param settings table
---@param defaultMinimapRect? table
function PulseNui.SendSettings(settings, defaultMinimapRect)
    if not isReady then return end
    PulseNui.Send('hud:applySettings', {
        settings = settings,
        defaultMinimap = defaultMinimapRect,
    })
end

---@param open boolean
function PulseNui.SendVehicleControlsVisible(open)
    if not isReady then return end
    if open ~= true then
        lastVehControlSig = ''
    end
    PulseNui.Send('hud:setVehicleControls', { open = open == true })
end

---@param stateData table
function PulseNui.SendVehicleControlsState(stateData)
    if not isReady then return end
    local ok, sig = pcall(json.encode, stateData or {})
    if ok and sig == lastVehControlSig then return end
    if ok then lastVehControlSig = sig end
    PulseNui.Send('hud:updateVehicleControls', stateData)
end

---@param kind 'seatbeltOn' | 'seatbeltOff'
---@param peer? boolean
function PulseNui.SendPlaySound(kind, peer)
    if not isReady then return end
    PulseNui.Send('hud:playSound', {
        kind = kind,
        peer = peer == true,
    })
end

---@param list table[]
function PulseNui.SendKeybinds(list)
    if not isReady then return end
    local payload = list or {}
    local ok, sig = pcall(json.encode, payload)
    if ok and sig == lastKeybindsSig then return end
    if ok then lastKeybindsSig = sig end
    PulseNui.Send('hud:updateKeybinds', {
        items = payload,
    })
end

---@param handlers table
function PulseNui.RegisterCallbacks(handlers)
    RegisterNUICallback('ready', function(_, cb)
        isReady = true
        if handlers.onReady then handlers.onReady() end
        cb({ ok = true })
    end)

    RegisterNUICallback('saveSettings', function(data, cb)
        if type(data) ~= 'table' or type(data.settings) ~= 'table' then
            cb({ ok = false })
            return
        end
        local saved = handlers.onSaveSettings and handlers.onSaveSettings(data.settings)
        cb({ ok = true, settings = saved })
    end)

    RegisterNUICallback('previewMinimap', function(data, cb)
        if type(data) == 'table' and handlers.onPreviewMinimap then
            handlers.onPreviewMinimap(data)
        end
        cb({ ok = true })
    end)

    RegisterNUICallback('previewCinematic', function(data, cb)
        local enabled = type(data) == 'table' and data.enabled == true
        if handlers.onPreviewCinematic then handlers.onPreviewCinematic(enabled) end
        cb({ ok = true })
    end)

    RegisterNUICallback('resetSettings', function(_, cb)
        local reset = handlers.onResetSettings and handlers.onResetSettings()
        cb({ ok = true, settings = reset })
    end)

    RegisterNUICallback('setMode', function(data, cb)
        local mode = (type(data) == 'table' and data.mode) or 'normal'
        if mode ~= 'normal' and mode ~= 'settings' and mode ~= 'editor' then
            mode = 'normal'
        end
        if handlers.onSetMode then handlers.onSetMode(mode) end
        cb({ ok = true })
    end)

    RegisterNUICallback('setDriveMode', function(data, cb)
        local mode = type(data) == 'table' and data.mode
        local ok, applied = false, nil
        if type(mode) == 'string' and handlers.onSetDriveMode then
            ok, applied = handlers.onSetDriveMode(mode)
        end
        cb({ ok = ok == true, mode = applied })
    end)

    RegisterNUICallback('setYShift', function(data, cb)
        local level = type(data) == 'table' and tonumber(data.level)
        local ok, applied = false, 0
        if level ~= nil and handlers.onSetYShift then
            ok, applied = handlers.onSetYShift(level)
        end
        cb({ ok = ok == true, level = applied })
    end)

    RegisterNUICallback('setLocale', function(data, cb)
        local reqLang = type(data) == 'table' and data.lang or 'auto'
        local dict, resolvedLang = loadMergedLocale(reqLang)
        cb({ ok = true, lang = resolvedLang, locale = dict })
    end)

    RegisterNUICallback('close', function(_, cb)
        if handlers.onClose then handlers.onClose() end
        cb({ ok = true })
    end)

    RegisterNUICallback('vehicleControlAction', function(data, cb)
        if type(data) ~= 'table' or type(data.action) ~= 'string' then
            cb({ ok = false })
            return
        end
        local ok = handlers.onVehicleControlAction and handlers.onVehicleControlAction(data.action, data.value)
        cb({ ok = ok == true })
    end)

    RegisterNUICallback('closeVehicleControls', function(_, cb)
        if handlers.onCloseVehicleControls then handlers.onCloseVehicleControls() end
        cb({ ok = true })
    end)
end
