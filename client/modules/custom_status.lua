-- Dynamic Custom Status Indicator API (0.00ms event-driven — zero polling loops)
-- Third-party scripts can call exports['pulse-hud']:AddCustomStatus / UpdateCustomStatus / RemoveCustomStatus
PulseCustomStatus = {}

local items = {}
local orderSeq = 0
local onChange = nil
local MAX_CUSTOM_STATUSES = 12

---@param fn fun(list: table)
function PulseCustomStatus.OnChange(fn)
    onChange = fn
end

---@return table[]
function PulseCustomStatus.GetList()
    local list = {}
    for _, entry in pairs(items) do
        list[#list + 1] = {
            id = entry.id,
            label = entry.label,
            icon = entry.icon,
            value = entry.value,
            color = entry.color,
            pulse = entry.pulse,
            hideZero = entry.hideZero,
            order = entry.order,
        }
    end
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.id < b.id
    end)
    return list
end

local function emit()
    if onChange then
        onChange(PulseCustomStatus.GetList())
    end
end

---@param raw any
---@return string?
local function cleanId(raw)
    if type(raw) ~= 'string' then return nil end
    local s = raw:gsub('^%s*(.-)%s*$', '%1')
    if s == '' or #s > 32 then return nil end
    return s
end

---@param idOrOpts string | table
---@param maybeOpts? table
---@return boolean
function PulseCustomStatus.Add(idOrOpts, maybeOpts)
    local id, opts
    if type(idOrOpts) == 'table' then
        opts = idOrOpts
        id = cleanId(opts.id)
    else
        id = cleanId(idOrOpts)
        opts = type(maybeOpts) == 'table' and maybeOpts or {}
    end
    if not id then return false end

    if not items[id] then
        local count = 0
        for _ in pairs(items) do count = count + 1 end
        if count >= MAX_CUSTOM_STATUSES then return false end
        orderSeq = orderSeq + 1
    end

    local prev = items[id]
    local val = PulseUtils.Round(PulseUtils.Clamp(opts.value ~= nil and opts.value or (prev and prev.value or 100), 0, 100, 100))
    local col = (type(opts.color) == 'string' and PulseUtils.IsValidHexColor(opts.color))
        and opts.color
        or (prev and prev.color or '#6be6ff')
    local icon = (type(opts.icon) == 'string' and opts.icon ~= '')
        and opts.icon
        or (prev and prev.icon or 'spark')
    local label = (type(opts.label) == 'string' and opts.label ~= '')
        and opts.label
        or (prev and prev.label or id)
    local pulse = opts.pulse ~= nil and (opts.pulse == true) or (prev and prev.pulse == true or false)
    local hideZero = opts.hideZero ~= nil and (opts.hideZero == true) or (prev and prev.hideZero == true or false)
    local ord = type(opts.order) == 'number' and opts.order or (prev and prev.order or orderSeq)

    items[id] = {
        id = id,
        label = label,
        icon = icon,
        value = val,
        color = col,
        pulse = pulse,
        hideZero = hideZero,
        order = ord,
    }
    emit()
    return true
end

---@param id string
---@param patchOrValue number | table
---@return boolean
function PulseCustomStatus.Update(id, patchOrValue)
    local clean = cleanId(id)
    if not clean or not items[clean] then return false end
    if type(patchOrValue) == 'number' then
        return PulseCustomStatus.Add(clean, { value = patchOrValue })
    end
    if type(patchOrValue) == 'table' then
        return PulseCustomStatus.Add(clean, patchOrValue)
    end
    return false
end

---@param id string
---@return boolean
function PulseCustomStatus.Remove(id)
    local clean = cleanId(id)
    if not clean or not items[clean] then return false end
    items[clean] = nil
    emit()
    return true
end

function PulseCustomStatus.Clear()
    items = {}
    emit()
end
