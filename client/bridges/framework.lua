-- Universal Multi-Framework Auto-Detect Bridge for pulse-hud
-- Supports: Qbox (qbx_core) | QBCore (qb-core) | ESX Legacy (es_extended) | Standalone (ox_lib only)
-- Zero hard dependency on any framework; 0.00ms idle overhead.
PulseFramework = {}

local detectedFramework = nil
local cachedPlayerData = nil
local esxLoadedFlag = false
local lifecycleRegistered = false

local FRAMEWORK_RESOURCES = {
    qbx_core = 'qbox',
    ['qb-core'] = 'qb',
    es_extended = 'esx',
}

---@param name string
---@return boolean
local function isStarted(name)
    return GetResourceState(name) == 'started'
end

---@return 'qbox' | 'qb' | 'esx' | 'standalone'
function PulseFramework.GetName()
    if detectedFramework then
        return detectedFramework
    end

    local configured = Config and Config.Framework
    if type(configured) == 'string' then
        local lower = configured:lower()
        if lower == 'qbox' or lower == 'qbx' then
            detectedFramework = isStarted('qbx_core') and 'qbox' or 'standalone'
            PulseUtils.Debug('Framework (configured): %s', detectedFramework)
            return detectedFramework
        elseif lower == 'qb' or lower == 'qbcore' or lower == 'qb-core' then
            detectedFramework = isStarted('qb-core') and 'qb' or 'standalone'
            PulseUtils.Debug('Framework (configured): %s', detectedFramework)
            return detectedFramework
        elseif lower == 'esx' or lower == 'es_extended' then
            detectedFramework = isStarted('es_extended') and 'esx' or 'standalone'
            PulseUtils.Debug('Framework (configured): %s', detectedFramework)
            return detectedFramework
        elseif lower == 'standalone' or lower == 'none' then
            detectedFramework = 'standalone'
            PulseUtils.Debug('Framework (configured): standalone')
            return detectedFramework
        end
    end

    -- Auto-detection order: Qbox -> QBCore -> ESX -> Standalone
    if isStarted('qbx_core') then
        detectedFramework = 'qbox'
    elseif isStarted('qb-core') then
        detectedFramework = 'qb'
    elseif isStarted('es_extended') then
        detectedFramework = 'esx'
    else
        detectedFramework = 'standalone'
    end

    PulseUtils.Debug('Framework (auto-detected): %s', detectedFramework)
    return detectedFramework
end

function PulseFramework.Invalidate()
    detectedFramework = nil
end

---@return table?
function PulseFramework.GetPlayerData()
    local fw = PulseFramework.GetName()

    if fw == 'qbox' then
        local ok, pd = pcall(function()
            return exports.qbx_core:GetPlayerData()
        end)
        if ok and type(pd) == 'table' and next(pd) ~= nil then
            cachedPlayerData = pd
            return pd
        end
        return cachedPlayerData
    end

    if fw == 'qb' then
        local ok, pd = pcall(function()
            local core = exports['qb-core']:GetCoreObject()
            return core and core.Functions and core.Functions.GetPlayerData() or nil
        end)
        if ok and type(pd) == 'table' and next(pd) ~= nil then
            cachedPlayerData = pd
            return pd
        end
        return cachedPlayerData
    end

    if fw == 'esx' then
        local ok, pd = pcall(function()
            local esx = exports['es_extended']:getSharedObject()
            return esx and esx.GetPlayerData and esx.GetPlayerData() or nil
        end)
        if ok and type(pd) == 'table' and next(pd) ~= nil then
            cachedPlayerData = pd
            return pd
        end
        return cachedPlayerData
    end

    return nil
end

---@param pdOverride? table
---@return string?
function PulseFramework.GetCharacterId(pdOverride)
    local fw = PulseFramework.GetName()
    if fw == 'standalone' then return nil end

    local pd = type(pdOverride) == 'table' and pdOverride or PulseFramework.GetPlayerData()
    if type(pd) ~= 'table' then return nil end

    if fw == 'qbox' or fw == 'qb' then
        if type(pd.citizenid) == 'string' and pd.citizenid ~= '' then
            return pd.citizenid
        end
    elseif fw == 'esx' then
        if type(pd.identifier) == 'string' and pd.identifier ~= '' then
            return pd.identifier
        end
    end

    return nil
end

---@return boolean
function PulseFramework.IsLoggedIn()
    local fw = PulseFramework.GetName()
    if fw == 'standalone' then
        return NetworkIsSessionStarted() == true or NetworkIsSessionStarted() == 1
    end

    if LocalPlayer and LocalPlayer.state and LocalPlayer.state.isLoggedIn == true then
        return true
    end

    if fw == 'esx' then
        if esxLoadedFlag then return true end
        local ok, loaded = pcall(function()
            local esx = exports['es_extended']:getSharedObject()
            return esx and esx.IsPlayerLoaded and esx.IsPlayerLoaded() == true or false
        end)
        if ok and loaded then
            esxLoadedFlag = true
            return true
        end
        local pd = PulseFramework.GetPlayerData()
        return type(pd) == 'table' and type(pd.identifier) == 'string' and pd.identifier ~= ''
    end

    -- Qbox / QBCore fallback when resource restarts mid-session
    local pd = PulseFramework.GetPlayerData()
    return type(pd) == 'table' and type(pd.citizenid) == 'string' and pd.citizenid ~= ''
end

---@param onLoaded fun(playerData?: table)
---@param onUnloaded fun()
function PulseFramework.RegisterLifecycle(onLoaded, onUnloaded)
    if lifecycleRegistered then return end
    lifecycleRegistered = true

    local bagName = ('player:%s'):format(cache.serverId)

    -- Qbox / QBCore login & logout events
    RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
        local pd = PulseFramework.GetPlayerData()
        if onLoaded then onLoaded(pd) end
    end)

    RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
        cachedPlayerData = nil
        if onUnloaded then onUnloaded() end
    end)

    RegisterNetEvent('qbx_core:client:playerLoggedOut', function()
        cachedPlayerData = nil
        if onUnloaded then onUnloaded() end
    end)

    RegisterNetEvent('QBCore:Player:SetPlayerData', function(val)
        if type(val) == 'table' then
            cachedPlayerData = val
        end
    end)

    -- Qbox replicated login statebag
    AddStateBagChangeHandler('isLoggedIn', bagName, function(_, _, value)
        if value == true then
            if onLoaded then onLoaded(PulseFramework.GetPlayerData()) end
        elseif value == false then
            cachedPlayerData = nil
            esxLoadedFlag = false
            if onUnloaded then onUnloaded() end
        end
    end)

    -- ESX Legacy login, logout & multicharacter switch events
    RegisterNetEvent('esx:playerLoaded', function(xPlayer)
        esxLoadedFlag = true
        if type(xPlayer) == 'table' then
            cachedPlayerData = xPlayer
        end
        if onLoaded then onLoaded(type(xPlayer) == 'table' and xPlayer or PulseFramework.GetPlayerData()) end
    end)

    RegisterNetEvent('esx:onPlayerLogout', function()
        esxLoadedFlag = false
        cachedPlayerData = nil
        if onUnloaded then onUnloaded() end
    end)

    RegisterNetEvent('esx_multicharacter:SetupCharacters', function()
        esxLoadedFlag = false
        cachedPlayerData = nil
        if onUnloaded then onUnloaded() end
    end)

    AddEventHandler('onClientResourceStart', function(resName)
        if FRAMEWORK_RESOURCES[resName] then
            PulseFramework.Invalidate()
        end
    end)

    AddEventHandler('onClientResourceStop', function(resName)
        if FRAMEWORK_RESOURCES[resName] then
            PulseFramework.Invalidate()
        end
    end)
end
