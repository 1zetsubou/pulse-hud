-- Event-driven Stress Screen Effects (0.00ms idle when stress < minimumForEffects)
PulseStress = {}

local running = true
local loggedIn = false
local threadActive = false
local lastEffectAt = 0

---@return boolean
local function isPlayerLoggedIn()
    if loggedIn then return true end
    if PulseFramework and PulseFramework.IsLoggedIn then
        return PulseFramework.IsLoggedIn()
    end
    return LocalPlayer.state.isLoggedIn == true
end

---@param stress number
---@return table? tier
local function findTier(stress)
    local tiers = Config.Stress.tiers
    if not tiers then return nil end
    for i = #tiers, 1, -1 do
        local tier = tiers[i]
        if stress >= tier.min and stress <= tier.max then
            return tier
        end
    end
    return nil
end

function PulseStress.ClearEffects()
    TriggerScreenblurFadeOut(0)
end

local function ensureThread()
    if threadActive or not running or not Config.Stress.enabled then return end
    threadActive = true
    CreateThread(function()
        local minStress = Config.Stress.minimumForEffects or 50
        while running do
            if not isPlayerLoggedIn() then
                break
            end
            local stress = PulseVitals.GetStress()
            if stress < minStress then
                break
            end
            if not (Config.Stress.disableOnDead and PulseVitals.IsDead()) then
                local tier = findTier(stress)
                if tier then
                    local now = GetGameTimer()
                    local cooldown = tier.cooldownMs or Config.Stress.effectCooldownMs or 15000
                    if now - lastEffectAt >= cooldown then
                        lastEffectAt = now
                        if Config.Stress.blurEnabled and tier.blurMs and tier.blurMs > 0 then
                            TriggerScreenblurFadeIn(350)
                            SetTimeout(tier.blurMs, function()
                                if running then
                                    TriggerScreenblurFadeOut(600)
                                end
                            end)
                        end
                        if Config.Stress.shakeEnabled and tier.shake and tier.shake > 0 then
                            ShakeGameplayCam('SMALL_EXPLOSION_SHAKE', tier.shake)
                        end
                    end
                end
            end
            Wait(1500)
        end
        threadActive = false
    end)
end

---@param stress number
function PulseStress.OnStressChanged(stress)
    if not running or not Config.Stress.enabled then return end
    local minStress = Config.Stress.minimumForEffects or 50
    if (tonumber(stress) or 0) >= minStress and isPlayerLoggedIn() then
        ensureThread()
    end
end

---@param state boolean
function PulseStress.SetLoggedIn(state)
    loggedIn = state == true
    if loggedIn then
        PulseStress.OnStressChanged(PulseVitals.GetStress())
    else
        PulseStress.ClearEffects()
    end
end

function PulseStress.Start()
    running = true
    if Config.Stress.enabled and isPlayerLoggedIn() then
        PulseStress.OnStressChanged(PulseVitals.GetStress())
    end
end

function PulseStress.Stop()
    running = false
    loggedIn = false
    PulseStress.ClearEffects()
end
