-- Universal Multi-Framework Vitals Bridge (Qbox | QBCore | ESX esx_status | Standalone)
PulseVitals = {}

local DoesEntityExist = DoesEntityExist
local IsPedFatallyInjured = IsPedFatallyInjured
local GetEntityMaxHealth = GetEntityMaxHealth
local GetEntityHealth = GetEntityHealth
local GetPedArmour = GetPedArmour
local GetPlayerSprintStaminaRemaining = GetPlayerSprintStaminaRemaining
local IsPedSwimmingUnderWater = IsPedSwimmingUnderWater
local GetPlayerUnderwaterTimeRemaining = GetPlayerUnderwaterTimeRemaining

local state = {
    health = 100,
    armor = 0,
    hunger = 100,
    thirst = 100,
    stress = 0,
    stamina = 100,
    oxygen = 100,
    underwater = false,
    isDead = false,
    inLastStand = false,
}

local maxUnderwaterTime = 10.0
local handlersRegistered = false
local onChange = nil

---@return boolean
function PulseVitals.IsActiveEffort()
    return state.underwater or state.stamina < 100
end

---@param fn fun(snapshot: table)
function PulseVitals.OnChange(fn)
    onChange = fn
end

---@return table
function PulseVitals.GetState()
    return state
end

---@return number
function PulseVitals.GetStress()
    return state.stress
end

---@return boolean
function PulseVitals.IsDead()
    return state.isDead or state.inLastStand
end

local function emit()
    if onChange then
        onChange(PulseVitals.GetState())
    end
end

---@param value any
---@param fallback number
---@return number
local function normalizePercent(value, fallback)
    return PulseUtils.Round(PulseUtils.Clamp(value, 0, 100, fallback))
end

---@param entry table
---@return number?
local function readEsxStatusPercent(entry)
    if type(entry) ~= 'table' then return nil end
    if type(entry.getPercent) == 'function' then
        local ok, pct = pcall(entry.getPercent)
        if ok and PulseUtils.IsFiniteNumber(pct) then
            return pct
        end
    end
    if PulseUtils.IsFiniteNumber(entry.percent) then
        return entry.percent
    end
    if PulseUtils.IsFiniteNumber(entry.val) then
        -- esx_status raw values run 0..1,000,000 (10,000 per 1%)
        return entry.val / 10000.0
    end
    return nil
end

---@param metadata table?
---@return boolean changed
local function applyMetadataVitals(metadata)
    if type(metadata) ~= 'table' then return false end
    local changed = false
    if metadata.hunger ~= nil then
        local h = normalizePercent(metadata.hunger, state.hunger)
        if h ~= state.hunger then state.hunger = h; changed = true end
    end
    if metadata.thirst ~= nil then
        local t = normalizePercent(metadata.thirst, state.thirst)
        if t ~= state.thirst then state.thirst = t; changed = true end
    end
    if metadata.stress ~= nil then
        local s = normalizePercent(metadata.stress, state.stress)
        if s ~= state.stress then
            state.stress = s
            changed = true
            if PulseStress and PulseStress.OnStressChanged then
                PulseStress.OnStressChanged(state.stress)
            end
        end
    end
    if metadata.isdead ~= nil then
        local d = metadata.isdead == true
        if d ~= state.isDead then state.isDead = d; changed = true end
    end
    if metadata.inlaststand ~= nil then
        local ls = metadata.inlaststand == true
        if ls ~= state.inLastStand then state.inLastStand = ls; changed = true end
    end
    return changed
end

local function seedFromEsxStatus()
    if GetResourceState('esx_status') ~= 'started' then return end
    for _, key in ipairs({ 'hunger', 'thirst', 'stress' }) do
        TriggerEvent('esx_status:getStatus', key, function(status)
            local pct = readEsxStatusPercent(status)
            if pct == nil then return end
            local nextVal = normalizePercent(pct, state[key])
            if nextVal ~= state[key] then
                state[key] = nextVal
                if key == 'stress' and PulseStress and PulseStress.OnStressChanged then
                    PulseStress.OnStressChanged(state.stress)
                end
                emit()
            end
        end)
    end
end

---@param pdOverride? table
function PulseVitals.SeedFromPlayer(pdOverride)
    local playerState = LocalPlayer and LocalPlayer.state or {}
    local pd = type(pdOverride) == 'table' and pdOverride or PulseFramework.GetPlayerData()
    local metadata = (type(pd) == 'table' and type(pd.metadata) == 'table') and pd.metadata or {}

    state.hunger = normalizePercent(playerState.hunger ~= nil and playerState.hunger or metadata.hunger, state.hunger)
    state.thirst = normalizePercent(playerState.thirst ~= nil and playerState.thirst or metadata.thirst, state.thirst)
    state.stress = normalizePercent(playerState.stress ~= nil and playerState.stress or metadata.stress, state.stress)
    state.isDead = (playerState.isDead == true) or (metadata.isdead == true) or (type(pd) == 'table' and pd.dead == true)
    state.inLastStand = (playerState.inLastStand == true) or (metadata.inlaststand == true)

    if PulseFramework.GetName() == 'esx' then
        seedFromEsxStatus()
    end

    if PulseStress and PulseStress.OnStressChanged then
        PulseStress.OnStressChanged(state.stress)
    end

    PulseVitals.PollVitals()
    emit()
end

---@return boolean changed
function PulseVitals.PollVitals()
    local ped = cache.ped
    local playerId = cache.playerId
    if not ped or ped == 0 or not DoesEntityExist(ped) then
        return false
    end

    local changed = false

    -- Death check (combines framework medical state and native ped injury)
    local isDeadNow = state.isDead or IsPedFatallyInjured(ped)
    local maxHealth = GetEntityMaxHealth(ped)
    local rawHealth = GetEntityHealth(ped)
    local nextHealth = 0
    if not isDeadNow and maxHealth > 100 then
        nextHealth = PulseUtils.Round(PulseUtils.Clamp(((rawHealth - 100) / (maxHealth - 100)) * 100, 0, 100, 0))
    end

    local nextArmor = PulseUtils.Round(PulseUtils.Clamp(GetPedArmour(ped), 0, 100, 0))

    local used = GetPlayerSprintStaminaRemaining(playerId)
    local nextStamina = PulseUtils.Round(PulseUtils.Clamp(100.0 - (used or 0.0), 0, 100, 100))

    local underwater = IsPedSwimmingUnderWater(ped)
    local nextOxygen = 100
    if underwater then
        local remaining = GetPlayerUnderwaterTimeRemaining(playerId)
        if PulseUtils.IsFiniteNumber(remaining) then
            -- Reset scuba-inflated ceiling cleanly when starting a fresh dive without scuba gear
            if not state.underwater and remaining <= 10.5 then
                maxUnderwaterTime = 10.0
            elseif remaining > maxUnderwaterTime then
                maxUnderwaterTime = remaining
            end
            nextOxygen = PulseUtils.Round(PulseUtils.Clamp((remaining / maxUnderwaterTime) * 100, 0, 100, 0))
        else
            nextOxygen = 0
        end
    else
        maxUnderwaterTime = 10.0
    end

    if nextHealth ~= state.health then
        state.health = nextHealth
        changed = true
    end
    if nextArmor ~= state.armor then
        state.armor = nextArmor
        changed = true
    end
    if nextStamina ~= state.stamina then
        state.stamina = nextStamina
        changed = true
    end
    if nextOxygen ~= state.oxygen then
        state.oxygen = nextOxygen
        changed = true
    end
    if underwater ~= state.underwater then
        state.underwater = underwater
        changed = true
    end

    return changed
end

function PulseVitals.RegisterHandlers()
    if handlersRegistered then return end
    handlersRegistered = true

    local bagName = ('player:%s'):format(cache.serverId)

    -- 1. Qbox / Universal Statebags (zero-overhead reactive updates)
    AddStateBagChangeHandler('hunger', bagName, function(_, _, value)
        if value == nil then return end
        local nextVal = normalizePercent(value, state.hunger)
        if nextVal ~= state.hunger then
            state.hunger = nextVal
            emit()
        end
    end)

    AddStateBagChangeHandler('thirst', bagName, function(_, _, value)
        if value == nil then return end
        local nextVal = normalizePercent(value, state.thirst)
        if nextVal ~= state.thirst then
            state.thirst = nextVal
            emit()
        end
    end)

    AddStateBagChangeHandler('stress', bagName, function(_, _, value)
        if value == nil then return end
        local nextVal = normalizePercent(value, state.stress)
        if nextVal ~= state.stress then
            state.stress = nextVal
            if PulseStress and PulseStress.OnStressChanged then
                PulseStress.OnStressChanged(state.stress)
            end
            emit()
        end
    end)

    AddStateBagChangeHandler('isDead', bagName, function(_, _, value)
        local nextVal = value == true
        if nextVal ~= state.isDead then
            state.isDead = nextVal
            emit()
        end
    end)

    AddStateBagChangeHandler('inLastStand', bagName, function(_, _, value)
        local nextVal = value == true
        if nextVal ~= state.inLastStand then
            state.inLastStand = nextVal
            emit()
        end
    end)

    -- 2. QBCore & Qbox HUD / PlayerData events
    RegisterNetEvent('hud:client:UpdateNeeds', function(newHunger, newThirst)
        local changed = false
        if newHunger ~= nil then
            local h = normalizePercent(newHunger, state.hunger)
            if h ~= state.hunger then
                state.hunger = h
                changed = true
            end
        end
        if newThirst ~= nil then
            local t = normalizePercent(newThirst, state.thirst)
            if t ~= state.thirst then
                state.thirst = t
                changed = true
            end
        end
        if changed then emit() end
    end)

    RegisterNetEvent('hud:client:UpdateStress', function(newStress)
        if newStress == nil then return end
        local s = normalizePercent(newStress, state.stress)
        if s ~= state.stress then
            state.stress = s
            if PulseStress and PulseStress.OnStressChanged then
                PulseStress.OnStressChanged(state.stress)
            end
            emit()
        end
    end)

    RegisterNetEvent('QBCore:Player:SetPlayerData', function(val)
        if type(val) == 'table' and type(val.metadata) == 'table' then
            if applyMetadataVitals(val.metadata) then
                emit()
            end
        end
    end)

    -- 3. ESX Legacy (esx_status + esx_ambulancejob / death / spawn)
    AddEventHandler('esx_status:onTick', function(statuses)
        if type(statuses) ~= 'table' then return end
        local changed = false
        for i = 1, #statuses do
            local entry = statuses[i]
            if type(entry) == 'table' then
                local name = entry.name
                if name == 'hunger' or name == 'thirst' or name == 'stress' then
                    local pct = readEsxStatusPercent(entry)
                    if pct ~= nil then
                        local nextVal = normalizePercent(pct, state[name])
                        if nextVal ~= state[name] then
                            state[name] = nextVal
                            changed = true
                            if name == 'stress' and PulseStress and PulseStress.OnStressChanged then
                                PulseStress.OnStressChanged(state.stress)
                            end
                        end
                    end
                end
            end
        end
        if changed then emit() end
    end)

    AddEventHandler('esx:onPlayerDeath', function()
        if not state.isDead then
            state.isDead = true
            state.health = 0
            emit()
        end
    end)

    AddEventHandler('esx:onPlayerSpawn', function()
        if state.isDead or state.inLastStand then
            state.isDead = false
            state.inLastStand = false
            PulseVitals.PollVitals()
            emit()
        end
    end)

    RegisterNetEvent('esx_ambulancejob:revive', function()
        if state.isDead or state.inLastStand then
            state.isDead = false
            state.inLastStand = false
            PulseVitals.PollVitals()
            emit()
        end
    end)

    -- 4. Event-driven instant health/armor feedback on damage (allows slower idle polling -> 0.00ms)
    AddEventHandler('gameEventTriggered', function(eventName, args)
        if eventName ~= 'CEventNetworkEntityDamage' then return end
        if type(args) == 'table' and args[1] == cache.ped then
            if PulseVitals.PollVitals() then
                emit()
            end
        end
    end)
end
