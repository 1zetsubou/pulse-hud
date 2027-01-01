PulsePlayerInfo = {}

local WEAPON_UNARMED = `WEAPON_UNARMED`
local INFINITE_AMMO_WEAPONS = {
    [`WEAPON_STUNGUN`] = true,
    [`WEAPON_STUNGUN_MP`] = true,
    [`WEAPON_RAYPISTOL`] = true,
}

local function getCfg()
    return Config.PlayerInfo or {}
end

local function getAllowedComponents()
    local cfg = getCfg()
    local comp = cfg.components or {}
    local master = cfg.enabled ~= false
    return {
        enabled = master,
        serverId = master and (comp.serverId ~= false),
        time = master and (comp.time ~= false),
        job = master and (comp.job ~= false),
        gang = master and (comp.gang ~= false),
        cash = master and (comp.cash ~= false),
        bank = master and (comp.bank ~= false),
        dirtyMoney = master and (comp.dirtyMoney ~= false),
        weapon = master and (comp.weapon ~= false),
    }
end

local function formatGameClock()
    return ('%02d:%02d'):format(GetClockHours(), GetClockMinutes())
end

local state = {
    serverId = cache.serverId or GetPlayerServerId(PlayerId()),
    job = '',
    jobGrade = '',
    onDuty = false,
    gang = '',
    gangGrade = '',
    hasGang = false,
    cash = 0,
    bank = 0,
    dirtyMoney = 0,
    clock = formatGameClock(),
    currency = '$',
    numberFormat = 'en-US',
    allowed = getAllowedComponents(),
}

local weaponState = {
    equipped = false,
    hash = 0,
    weaponKey = '',
    name = '',
    clipAmmo = 0,
    reserveAmmo = 0,
    maxClip = 0,
    isMelee = false,
    infiniteAmmo = false,
}

local onChange = nil
local onWeaponChange = nil
local handlersRegistered = false
local running = true
local weaponThreadActive = false
local oxWeaponInfo = nil

-- Complete GTA V weapon key -> display label catalog (matches all 111 silhouettes in web/build/weapon-images/)
local WEAPON_NAMES = {
    WEAPON_ACIDPACKAGE = 'Acid Package',
    WEAPON_ADVANCEDRIFLE = 'Advanced Rifle',
    WEAPON_APPISTOL = 'AP Pistol',
    WEAPON_ASSAULTRIFLE = 'Assault Rifle',
    WEAPON_ASSAULTRIFLE_MK2 = 'Assault Rifle Mk II',
    WEAPON_ASSAULTSHOTGUN = 'Assault Shotgun',
    WEAPON_ASSAULTSMG = 'Assault SMG',
    WEAPON_AUTOSHOTGUN = 'Sweeper Shotgun',
    WEAPON_BALL = 'Ball',
    WEAPON_BAT = 'Baseball Bat',
    WEAPON_BATTLEAXE = 'Battle Axe',
    WEAPON_BATTLERIFLE = 'Battle Rifle',
    WEAPON_BOTTLE = 'Bottle',
    WEAPON_BULLPUPRIFLE = 'Bullpup Rifle',
    WEAPON_BULLPUPRIFLE_MK2 = 'Bullpup Rifle Mk II',
    WEAPON_BULLPUPSHOTGUN = 'Bullpup Shotgun',
    WEAPON_BZGAS = 'BZ Gas',
    WEAPON_CANDYCANE = 'Candy Cane',
    WEAPON_CARBINERIFLE = 'Carbine Rifle',
    WEAPON_CARBINERIFLE_MK2 = 'Carbine Rifle Mk II',
    WEAPON_CERAMICPISTOL = 'Ceramic Pistol',
    WEAPON_COMBATMG = 'Combat MG',
    WEAPON_COMBATMG_MK2 = 'Combat MG Mk II',
    WEAPON_COMBATPDW = 'Combat PDW',
    WEAPON_COMBATPISTOL = 'Combat Pistol',
    WEAPON_COMBATSHOTGUN = 'Combat Shotgun',
    WEAPON_COMPACTLAUNCHER = 'Compact Launcher',
    WEAPON_COMPACTRIFLE = 'Compact Rifle',
    WEAPON_CROWBAR = 'Crowbar',
    WEAPON_DAGGER = 'Antique Dagger',
    WEAPON_DBSHOTGUN = 'Double Barrel Shotgun',
    WEAPON_DOUBLEACTION = 'Double-Action Revolver',
    WEAPON_EMPLAUNCHER = 'Compact EMP Launcher',
    WEAPON_FERTILIZERCAN = 'Fertilizer Can',
    WEAPON_FIREWORK = 'Firework Launcher',
    WEAPON_FLARE = 'Flare',
    WEAPON_FLAREGUN = 'Flare Gun',
    WEAPON_FLASHLIGHT = 'Flashlight',
    WEAPON_GADGETPISTOL = 'Perico Pistol',
    WEAPON_GOLFCLUB = 'Golf Club',
    WEAPON_GRENADE = 'Grenade',
    WEAPON_GRENADELAUNCHER = 'Grenade Launcher',
    WEAPON_GRENADELAUNCHER_SMOKE = 'Tear Gas Launcher',
    WEAPON_GUSENBERG = 'Gusenberg Sweeper',
    WEAPON_HACKINGDEVICE = 'Hacking Device',
    WEAPON_HAMMER = 'Hammer',
    WEAPON_HATCHET = 'Hatchet',
    WEAPON_HAZARDCAN = 'Hazardous Jerry Can',
    WEAPON_HEAVYPISTOL = 'Heavy Pistol',
    WEAPON_HEAVYRIFLE = 'Heavy Rifle',
    WEAPON_HEAVYSHOTGUN = 'Heavy Shotgun',
    WEAPON_HEAVYSNIPER = 'Heavy Sniper',
    WEAPON_HEAVYSNIPER_MK2 = 'Heavy Sniper Mk II',
    WEAPON_HOMINGLAUNCHER = 'Homing Launcher',
    WEAPON_KNIFE = 'Knife',
    WEAPON_KNUCKLE = 'Brass Knuckles',
    WEAPON_MACHETE = 'Machete',
    WEAPON_MACHINEPISTOL = 'Machine Pistol',
    WEAPON_MARKSMANPISTOL = 'Marksman Pistol',
    WEAPON_MARKSMANRIFLE = 'Marksman Rifle',
    WEAPON_MARKSMANRIFLE_MK2 = 'Marksman Rifle Mk II',
    WEAPON_MG = 'MG',
    WEAPON_MICROSMG = 'Micro SMG',
    WEAPON_MILITARYRIFLE = 'Military Rifle',
    WEAPON_MINIGUN = 'Minigun',
    WEAPON_MINISMG = 'Mini SMG',
    WEAPON_MOLOTOV = 'Molotov',
    WEAPON_MUSKET = 'Musket',
    WEAPON_NAVYREVOLVER = 'Navy Revolver',
    WEAPON_NIGHTSTICK = 'Nightstick',
    WEAPON_PETROLCAN = 'Jerry Can',
    WEAPON_PIPEBOMB = 'Pipe Bomb',
    WEAPON_PISTOL = 'Pistol',
    WEAPON_PISTOL_MK2 = 'Pistol Mk II',
    WEAPON_PISTOL50 = 'Pistol .50',
    WEAPON_PISTOLXM3 = 'WM 29 Pistol',
    WEAPON_POOLCUE = 'Pool Cue',
    WEAPON_PRECISIONRIFLE = 'Precision Rifle',
    WEAPON_PROXMINE = 'Proximity Mine',
    WEAPON_PUMPSHOTGUN = 'Pump Shotgun',
    WEAPON_PUMPSHOTGUN_MK2 = 'Pump Shotgun Mk II',
    WEAPON_RAILGUN = 'Railgun',
    WEAPON_RAILGUNXM3 = 'Railgun XM3',
    WEAPON_RAYCARBINE = 'Unholy Hellbringer',
    WEAPON_RAYMINIGUN = 'Widowmaker',
    WEAPON_RAYPISTOL = 'Up-n-Atomizer',
    WEAPON_REVOLVER = 'Heavy Revolver',
    WEAPON_REVOLVER_MK2 = 'Heavy Revolver Mk II',
    WEAPON_RPG = 'RPG',
    WEAPON_SAWNOFFSHOTGUN = 'Sawed-Off Shotgun',
    WEAPON_SMG = 'SMG',
    WEAPON_SMG_MK2 = 'SMG Mk II',
    WEAPON_SMOKEGRENADE = 'Smoke Grenade',
    WEAPON_SNIPERRIFLE = 'Sniper Rifle',
    WEAPON_SNOWBALL = 'Snowball',
    WEAPON_SNOWLAUNCHER = 'Snowball Launcher',
    WEAPON_SNSPISTOL = 'SNS Pistol',
    WEAPON_SNSPISTOL_MK2 = 'SNS Pistol Mk II',
    WEAPON_SPECIALCARBINE = 'Special Carbine',
    WEAPON_SPECIALCARBINE_MK2 = 'Special Carbine Mk II',
    WEAPON_STICKYBOMB = 'Sticky Bomb',
    WEAPON_STONE_HATCHET = 'Stone Hatchet',
    WEAPON_STUNGUN = 'Stun Gun',
    WEAPON_STUNGUN_MP = 'Stun Gun',
    WEAPON_STUNROD = 'The Shocker',
    WEAPON_SWITCHBLADE = 'Switchblade',
    WEAPON_TACTICALRIFLE = 'Service Carbine',
    WEAPON_TECPISTOL = 'Tactical SMG',
    WEAPON_VINTAGEPISTOL = 'Vintage Pistol',
    WEAPON_WRENCH = 'Pipe Wrench',
}

-- O(1) hash lookup table built once at resource start
local WEAPON_HASH_MAP = {}
for key, label in pairs(WEAPON_NAMES) do
    WEAPON_HASH_MAP[joaat(key)] = { key = key, label = label }
end

local function isResourceStarted(name)
    return GetResourceState(name) == 'started'
end

local function safeMoneyNumber(val)
    local n = tonumber(val)
    if not n or n ~= n or n == math.huge or n == -math.huge then
        return 0
    end
    return math.floor(n + 0.5)
end

---@return table?
local function getFrameworkPlayerData()
    if PulseFramework and PulseFramework.GetPlayerData then
        return PulseFramework.GetPlayerData()
    end
    return nil
end

---@param itemName string
---@return number?
local function getOxItemCount(itemName)
    if not isResourceStarted('ox_inventory') then return nil end
    local ok, count = pcall(function()
        return exports.ox_inventory:GetItemCount(itemName)
    end)
    if ok and type(count) == 'number' then
        return safeMoneyNumber(count)
    end
    return nil
end

---@param pd table?
---@return number
local function readDirtyMoney(pd)
    local cfg = getCfg()
    local itemName = cfg.dirtyMoneyItem or 'black_money'

    local oxCount = getOxItemCount(itemName)
    if oxCount ~= nil and oxCount > 0 then
        return oxCount
    end

    if type(pd) == 'table' then
        -- QBCore markedbills item fallback
        if type(pd.items) == 'table' then
            local total = 0
            for _, item in pairs(pd.items) do
                if type(item) == 'table' and (item.name == itemName or item.name == 'markedbills') then
                    if type(item.info) == 'table' and tonumber(item.info.worth) then
                        total = total + safeMoneyNumber(item.info.worth)
                    else
                        total = total + safeMoneyNumber(item.amount or item.count or 0)
                    end
                end
            end
            if total > 0 then return total end
        end

        -- ESX accounts fallback
        if type(pd.accounts) == 'table' then
            for _, acc in pairs(pd.accounts) do
                if type(acc) == 'table' and acc.name == 'black_money' then
                    return safeMoneyNumber(acc.money)
                end
            end
        end

        if type(pd.money) == 'table' and pd.money.black_money ~= nil then
            return safeMoneyNumber(pd.money.black_money)
        end
    end

    return oxCount or 0
end

---@param suppressDelta? boolean
local function emit(suppressDelta)
    if onChange then
        onChange(PulsePlayerInfo.GetState(), suppressDelta == true)
    end
end

local function emitWeapon()
    if onWeaponChange then
        onWeaponChange(PulsePlayerInfo.GetWeaponState())
    end
end

---@param job table?
local function applyJob(job)
    if type(job) ~= 'table' then return end
    state.job = tostring(job.label or job.name or '')
    if type(job.grade) == 'table' then
        state.jobGrade = tostring(job.grade.name or job.grade.label or '')
    elseif job.grade_label ~= nil and tostring(job.grade_label) ~= '' then
        state.jobGrade = tostring(job.grade_label)
    elseif job.grade_name ~= nil and tostring(job.grade_name) ~= '' then
        state.jobGrade = tostring(job.grade_name)
    else
        state.jobGrade = ''
    end
    if job.onduty ~= nil then
        state.onDuty = job.onduty == true
    elseif PulseFramework and PulseFramework.GetName() == 'esx' then
        local jName = tostring(job.name or ''):lower()
        state.onDuty = jName ~= '' and jName ~= 'unemployed' and jName:sub(1, 3) ~= 'off'
    end
end

---@param gang table?
local function applyGang(gang)
    if isResourceStarted('rcore_gangs') then
        local ok, rg = pcall(function()
            return exports.rcore_gangs:GetPlayerGang()
        end)
        if ok and type(rg) == 'table' and rg.name and rg.name ~= '' and rg.name ~= 'none' then
            state.gang = tostring(rg.label or rg.name)
            state.gangGrade = tostring(rg.rank or rg.grade or '')
            state.hasGang = true
            return
        end
    end

    if type(gang) ~= 'table' then
        state.gang = ''
        state.gangGrade = ''
        state.hasGang = false
        return
    end

    local rawName = tostring(gang.name or ''):lower()
    if rawName == '' or rawName == 'none' then
        state.gang = ''
        state.gangGrade = ''
        state.hasGang = false
        return
    end

    state.gang = tostring(gang.label or gang.name or '')
    if type(gang.grade) == 'table' then
        state.gangGrade = tostring(gang.grade.name or gang.grade.label or '')
    else
        state.gangGrade = ''
    end
    state.hasGang = state.gang ~= ''
end

---@param pd table?
local function applyMoney(pd)
    local cfg = getCfg()

    if cfg.cashIsItem then
        local oxCash = getOxItemCount(cfg.cashItem or 'money')
        if oxCash ~= nil then
            state.cash = oxCash
        end
    elseif type(pd) == 'table' then
        if type(pd.money) == 'table' then
            if pd.money.cash ~= nil then
                state.cash = safeMoneyNumber(pd.money.cash)
            end
            if pd.money.bank ~= nil then
                state.bank = safeMoneyNumber(pd.money.bank)
            end
        elseif type(pd.accounts) == 'table' then
            for _, acc in pairs(pd.accounts) do
                if type(acc) == 'table' then
                    if acc.name == 'money' then
                        state.cash = safeMoneyNumber(acc.money)
                    elseif acc.name == 'bank' then
                        state.bank = safeMoneyNumber(acc.money)
                    end
                end
            end
        end
    end

    if cfg.cashIsItem and type(pd) == 'table' then
        if type(pd.money) == 'table' and pd.money.bank ~= nil then
            state.bank = safeMoneyNumber(pd.money.bank)
        elseif type(pd.accounts) == 'table' then
            for _, acc in pairs(pd.accounts) do
                if type(acc) == 'table' and acc.name == 'bank' then
                    state.bank = safeMoneyNumber(acc.money)
                    break
                end
            end
        end
    end

    state.dirtyMoney = readDirtyMoney(pd)
end

local function applyCustomGetter()
    local cfg = getCfg()
    if type(cfg.customGetter) ~= 'function' then return end
    local ok, custom = pcall(cfg.customGetter)
    if not ok or type(custom) ~= 'table' then return end
    if custom.job ~= nil then state.job = tostring(custom.job) end
    if custom.jobGrade ~= nil then state.jobGrade = tostring(custom.jobGrade) end
    if custom.onDuty ~= nil then state.onDuty = custom.onDuty == true end
    if custom.gang ~= nil then
        state.gang = tostring(custom.gang)
        state.hasGang = state.gang ~= '' and state.gang:lower() ~= 'none'
    end
    if custom.gangGrade ~= nil then state.gangGrade = tostring(custom.gangGrade) end
    if custom.cash ~= nil then state.cash = safeMoneyNumber(custom.cash) end
    if custom.bank ~= nil then state.bank = safeMoneyNumber(custom.bank) end
    if custom.dirtyMoney ~= nil then state.dirtyMoney = safeMoneyNumber(custom.dirtyMoney) end
end

local function buildOxWeaponInfo()
    if oxWeaponInfo ~= nil then return oxWeaponInfo end
    oxWeaponInfo = {}
    if not isResourceStarted('ox_inventory') then return oxWeaponInfo end
    local ok, items = pcall(function()
        return exports.ox_inventory:Items()
    end)
    if ok and type(items) == 'table' then
        for name, def in pairs(items) do
            if type(name) == 'string' and type(def) == 'table' and name:sub(1, 7):upper() == 'WEAPON_' then
                local upperKey = name:upper()
                oxWeaponInfo[joaat(upperKey)] = {
                    key = upperKey,
                    label = tostring(def.label or upperKey),
                }
            end
        end
    end
    return oxWeaponInfo
end

---@param hash integer
---@return string label, string weaponKey
local function resolveWeaponMeta(hash)
    if not hash or hash == 0 or hash == WEAPON_UNARMED then return '', '' end
    local oxInfo = buildOxWeaponInfo()
    local oxEntry = oxInfo[hash]
    local baseEntry = WEAPON_HASH_MAP[hash]
    local key = (baseEntry and baseEntry.key) or (oxEntry and oxEntry.key) or ''
    local label = (oxEntry and oxEntry.label) or (baseEntry and baseEntry.label) or 'Weapon'
    return label, key
end

---@param weaponHash any
local function syncWeaponOnce(weaponHash)
    local cfg = getCfg()
    if cfg.enabled == false or (cfg.components and cfg.components.weapon == false) then
        if weaponState.equipped then
            weaponState.equipped = false
            weaponState.hash = 0
            weaponState.weaponKey = ''
            weaponState.name = ''
            weaponState.clipAmmo = 0
            weaponState.reserveAmmo = 0
            weaponState.maxClip = 0
            weaponState.isMelee = false
            weaponState.infiniteAmmo = false
            emitWeapon()
        end
        return
    end

    local hash = tonumber(weaponHash) or 0
    if hash == 0 or hash == WEAPON_UNARMED then
        if weaponState.equipped then
            weaponState.equipped = false
            weaponState.hash = 0
            weaponState.weaponKey = ''
            weaponState.name = ''
            weaponState.clipAmmo = 0
            weaponState.reserveAmmo = 0
            weaponState.maxClip = 0
            weaponState.isMelee = false
            weaponState.infiniteAmmo = false
            emitWeapon()
        end
        return
    end

    local ped = cache.ped
    if not ped or ped == 0 or not DoesEntityExist(ped) then return end

    local isVehWeapon = GetCurrentPedVehicleWeapon(ped)
    local weaponGroup = GetWeapontypeGroup(hash)
    local isMelee = (not isVehWeapon) and (weaponGroup == `GROUP_MELEE` or weaponGroup == `GROUP_UNARMED`)
    local totalAmmo = 0
    if not isMelee then
        if isVehWeapon and cache.vehicle then
            -- GetCurrentPedVehicleWeapon returns (bool, weaponHash), NOT a slot index.
            -- Query slot 0 restricted ammo (used by weaponized vehicles); -1 means unrestricted/infinite.
            local restricted = GetVehicleWeaponRestrictedAmmo(cache.vehicle, 0)
            totalAmmo = (type(restricted) == 'number' and restricted >= 0) and restricted or -1
        else
            totalAmmo = GetAmmoInPedWeapon(ped, hash)
        end
    end

    local _, clipAmmo = GetAmmoInClip(ped, hash)
    clipAmmo = isMelee and 0 or math.max(0, clipAmmo or 0)
    local maxClip = isMelee and 0 or math.max(0, GetMaxAmmoInClip(ped, hash, true) or 0)
    local infiniteAmmo = (not isMelee) and (totalAmmo < 0 or INFINITE_AMMO_WEAPONS[hash] == true or (maxClip == 0 and totalAmmo == 0))
    local reserveAmmo = 0
    if not isMelee and not infiniteAmmo then
        if maxClip == 0 then
            -- Throwables (grenade/molotov/etc.), jerrycans & single-pool weapons (minigun/vehicle ammo)
            clipAmmo = math.max(0, totalAmmo)
            maxClip = math.max(1, clipAmmo)
            reserveAmmo = 0
        else
            reserveAmmo = math.max(0, totalAmmo - clipAmmo)
        end
    end
    local label, weaponKey = resolveWeaponMeta(hash)
    if isVehWeapon then
        label = 'Vehicle Weapon'
    end

    local changed = (not weaponState.equipped)
        or weaponState.hash ~= hash
        or weaponState.weaponKey ~= weaponKey
        or weaponState.name ~= label
        or weaponState.clipAmmo ~= clipAmmo
        or weaponState.reserveAmmo ~= reserveAmmo
        or weaponState.maxClip ~= maxClip
        or weaponState.isMelee ~= isMelee
        or weaponState.infiniteAmmo ~= infiniteAmmo

    if changed then
        weaponState.equipped = true
        weaponState.hash = hash
        weaponState.weaponKey = weaponKey
        weaponState.name = label
        weaponState.clipAmmo = clipAmmo
        weaponState.reserveAmmo = reserveAmmo
        weaponState.maxClip = maxClip
        weaponState.isMelee = isMelee
        weaponState.infiniteAmmo = infiniteAmmo
        emitWeapon()
    end
end

local function ensureWeaponMonitor()
    if weaponThreadActive then return end
    weaponThreadActive = true
    CreateThread(function()
        while running do
            local cur = cache.weapon
            if not cur or cur == false or cur == 0 or cur == WEAPON_UNARMED then
                syncWeaponOnce(false)
                break
            end
            syncWeaponOnce(cur)
            if weaponState.isMelee then
                -- Melee weapons have no ammo counter; stop polling until weapon cache changes again (0.00ms!)
                break
            end
            -- CEventGunShot already handles instant fire updates; 500ms fallback only catches reload/pickup changes
            Wait(500)
        end
        weaponThreadActive = false
    end)
end

---@param fn fun(snapshot: table)
function PulsePlayerInfo.OnChange(fn)
    onChange = fn
end

---@param fn fun(snapshot: table)
function PulsePlayerInfo.OnWeaponChange(fn)
    onWeaponChange = fn
end

---@return table
function PulsePlayerInfo.GetState()
    return {
        serverId = state.serverId,
        job = state.job,
        jobGrade = state.jobGrade,
        onDuty = state.onDuty,
        gang = state.gang,
        gangGrade = state.gangGrade,
        hasGang = state.hasGang,
        cash = state.cash,
        bank = state.bank,
        dirtyMoney = state.dirtyMoney,
        clock = state.clock,
        currency = state.currency,
        numberFormat = state.numberFormat,
        allowed = state.allowed,
    }
end

---@return table
function PulsePlayerInfo.GetWeaponState()
    return {
        equipped = weaponState.equipped,
        hash = weaponState.hash,
        weaponKey = weaponState.weaponKey,
        name = weaponState.name,
        clipAmmo = weaponState.clipAmmo,
        reserveAmmo = weaponState.reserveAmmo,
        maxClip = weaponState.maxClip,
        isMelee = weaponState.isMelee,
        infiniteAmmo = weaponState.infiniteAmmo,
    }
end

---@param pdOverride? table
function PulsePlayerInfo.Seed(pdOverride)
    local cfg = getCfg()
    state.serverId = cache.serverId or GetPlayerServerId(PlayerId())
    state.currency = tostring(cfg.currency or '$')
    state.numberFormat = tostring(cfg.numberFormat or 'en-US')
    state.allowed = getAllowedComponents()
    state.clock = formatGameClock()

    local pd = type(pdOverride) == 'table' and pdOverride or getFrameworkPlayerData()
    if type(pd) == 'table' then
        applyJob(pd.job)
        applyGang(pd.gang)
        applyMoney(pd)
    else
        state.dirtyMoney = readDirtyMoney(nil)
    end
    applyCustomGetter()
    -- Suppress +/- balance delta animations on initial seed / character switch
    emit(true)

    local curWeapon = cache.weapon
    if curWeapon and curWeapon ~= false and curWeapon ~= WEAPON_UNARMED then
        syncWeaponOnce(curWeapon)
        ensureWeaponMonitor()
    else
        syncWeaponOnce(false)
    end
end

function PulsePlayerInfo.RegisterHandlers()
    if handlersRegistered then return end
    handlersRegistered = true

    -- Job & duty updates (Qbox / QBCore)
    RegisterNetEvent('QBCore:Client:OnJobUpdate', function(jobInfo)
        applyJob(jobInfo)
        applyCustomGetter()
        emit()
    end)

    RegisterNetEvent('QBCore:Client:SetDuty', function(duty)
        local nextDuty = duty == true
        if nextDuty ~= state.onDuty then
            state.onDuty = nextDuty
            emit()
        end
    end)

    -- Gang updates (Qbox / QBCore / rcore_gangs)
    RegisterNetEvent('QBCore:Client:OnGangUpdate', function(gangInfo)
        applyGang(gangInfo)
        applyCustomGetter()
        emit()
    end)

    RegisterNetEvent('rcore_gangs:client:set_gang', function()
        applyGang(nil)
        applyCustomGetter()
        emit()
    end)

    -- Money updates: re-read authoritative balances from framework to prevent delta drift (e.g. /setmoney)
    RegisterNetEvent('hud:client:OnMoneyChange', function()
        local pd = getFrameworkPlayerData()
        applyMoney(pd)
        applyCustomGetter()
        emit()
    end)

    RegisterNetEvent('QBCore:Player:SetPlayerData', function(val)
        if type(val) ~= 'table' then return end
        applyJob(val.job)
        applyGang(val.gang)
        applyMoney(val)
        applyCustomGetter()
        emit()
    end)

    -- ox_inventory reactive dirty-money & item-cash counter (0.00ms idle)
    AddEventHandler('ox_inventory:itemCount', function(itemName, totalCount)
        local cfg = getCfg()
        local dirtyName = cfg.dirtyMoneyItem or 'black_money'
        local cashName = cfg.cashItem or 'money'
        local changed = false

        if itemName == dirtyName then
            local nextDirty = safeMoneyNumber(totalCount)
            if nextDirty ~= state.dirtyMoney then
                state.dirtyMoney = nextDirty
                changed = true
            end
        end

        if cfg.cashIsItem and itemName == cashName then
            local nextCash = safeMoneyNumber(totalCount)
            if nextCash ~= state.cash then
                state.cash = nextCash
                changed = true
            end
        end

        if changed then
            applyCustomGetter()
            emit()
        end
    end)

    -- ESX compatibility fallback events
    RegisterNetEvent('esx:setJob', function(job)
        applyJob(job)
        applyCustomGetter()
        emit()
    end)

    RegisterNetEvent('esx:setAccountMoney', function(account)
        if type(account) ~= 'table' then return end
        if account.name == 'money' then
            state.cash = safeMoneyNumber(account.money)
        elseif account.name == 'bank' then
            state.bank = safeMoneyNumber(account.money)
        elseif account.name == 'black_money' then
            state.dirtyMoney = safeMoneyNumber(account.money)
        else
            return
        end
        applyCustomGetter()
        emit()
    end)

    -- Event-driven weapon & instant gunshot ammo feedback (0.00ms idle when unarmed)
    lib.onCache('weapon', function(weaponHash)
        if weaponHash and weaponHash ~= false and weaponHash ~= 0 and weaponHash ~= WEAPON_UNARMED then
            syncWeaponOnce(weaponHash)
            ensureWeaponMonitor()
        else
            syncWeaponOnce(false)
        end
    end)

    AddEventHandler('CEventGunShot', function(_, shooter)
        if shooter == cache.ped and weaponState.equipped and not weaponState.isMelee then
            syncWeaponOnce(cache.weapon)
        end
    end)
end

-- Called from main.lua's consolidated scheduler every 2000ms (only when clockMode ~= 'real')
function PulsePlayerInfo.SyncClock()
    local nextClock = formatGameClock()
    if nextClock ~= state.clock then
        state.clock = nextClock
        emit(false)
    end
end

function PulsePlayerInfo.Stop()
    running = false
    weaponThreadActive = false
end
