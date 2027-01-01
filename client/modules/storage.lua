PulseStorage = {}

local activeCitizenId = nil

---@param citizenid any
---@return string?
local function cleanCitizenId(citizenid)
    if type(citizenid) ~= 'string' then return nil end
    local cleaned = citizenid:gsub('[^%w_%-]', '')
    if cleaned == '' then return nil end
    return cleaned
end

---@return string
local function activeKvpKey()
    if activeCitizenId then
        return ('%s:%s'):format(Config.KvpKey, activeCitizenId)
    end
    return Config.KvpKey
end

---@return table? preset
local function readGlobalPreset()
    local stateKey = Config.GlobalStateKey or 'pulse_hud:defaultPreset'
    local globalPreset = GlobalState and GlobalState[stateKey]
    if type(globalPreset) == 'table' then
        return globalPreset
    end
    return nil
end

---@return table defaults
function PulseStorage.GetDefaults()
    local globalPreset = readGlobalPreset()
    if globalPreset then
        return PulseSanitize.Settings(globalPreset, Config.Defaults)
    end
    return PulseUtils.DeepCopy(Config.Defaults)
end

---@param input any
---@param fallback? table
---@return table
function PulseStorage.Sanitize(input, fallback)
    return PulseSanitize.Settings(input, fallback or PulseStorage.GetDefaults())
end

---@param citizenid any
---@return boolean changed
function PulseStorage.SetCharacter(citizenid)
    local nextId = cleanCitizenId(citizenid)
    if nextId == activeCitizenId then return false end
    activeCitizenId = nextId
    PulseUtils.Debug('Storage character key -> %s', activeKvpKey())
    return true
end

---@return string?
function PulseStorage.GetCharacter()
    return activeCitizenId
end

---@return table
function PulseStorage.Load()
    local defaults = PulseStorage.GetDefaults()
    local key = activeKvpKey()
    local raw = GetResourceKvpString(key)

    if (not raw or raw == '') and activeCitizenId then
        -- Prefer server global preset for brand-new characters; only inherit legacy account KVP when no global preset exists
        if readGlobalPreset() then
            PulseUtils.Debug('No character KVP for %s; using server global preset', activeCitizenId)
            return PulseSanitize.Settings(nil, defaults)
        end
        local legacyRaw = GetResourceKvpString(Config.KvpKey)
        if legacyRaw and legacyRaw ~= '' then
            local okLegacy, legacyDecoded = pcall(json.decode, legacyRaw)
            if okLegacy and type(legacyDecoded) == 'table' then
                local migrated = PulseSanitize.Settings(legacyDecoded, defaults)
                PulseUtils.Debug('Migrated legacy KVP into character key %s', key)
                return PulseStorage.Save(migrated)
            end
        end
        PulseUtils.Debug('No character KVP for %s; using defaults', activeCitizenId)
        return PulseSanitize.Settings(nil, defaults)
    end

    if not raw or raw == '' then
        PulseUtils.Debug('No saved KVP found (%s); using defaults', key)
        return PulseSanitize.Settings(nil, defaults)
    end

    local ok, decoded = pcall(json.decode, raw)
    if not ok or type(decoded) ~= 'table' then
        PulseUtils.Debug('Corrupt KVP detected (%s); resetting to defaults', key)
        return PulseStorage.Reset()
    end

    return PulseSanitize.Settings(decoded, defaults)
end

---@param settings table
---@return table sanitized
function PulseStorage.Save(settings)
    local sanitized = PulseSanitize.Settings(settings, PulseStorage.GetDefaults())
    local ok, encoded = pcall(json.encode, sanitized)
    if ok and encoded then
        local key = activeKvpKey()
        SetResourceKvp(key, encoded)
        PulseUtils.Debug('Saved HUD settings to KVP %s (%d bytes)', key, #encoded)
    end
    return sanitized
end

---@return table
function PulseStorage.Reset()
    local key = activeKvpKey()
    DeleteResourceKvp(key)
    return PulseSanitize.Settings(nil, PulseStorage.GetDefaults())
end
