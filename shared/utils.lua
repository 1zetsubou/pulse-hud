PulseUtils = {}

---@param value any
---@return boolean
function PulseUtils.IsFiniteNumber(value)
    return type(value) == 'number' and value == value and value ~= math.huge and value ~= -math.huge
end

---@param value any
---@param min number
---@param max number
---@param fallback number
---@return number
function PulseUtils.Clamp(value, min, max, fallback)
    local num = tonumber(value)
    if not PulseUtils.IsFiniteNumber(num) then
        return fallback
    end
    if num < min then return min end
    if num > max then return max end
    return num
end

---@param value number
---@param decimals? integer
---@return number
function PulseUtils.Round(value, decimals)
    local mult = 10 ^ (decimals or 0)
    return math.floor(value * mult + 0.5) / mult
end

---@param value any
---@return boolean
function PulseUtils.IsValidHexColor(value)
    if type(value) ~= 'string' then return false end
    return value:match('^#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]$') ~= nil
end

---@generic T
---@param orig T
---@return T
function PulseUtils.DeepCopy(orig)
    if type(orig) ~= 'table' then return orig end
    local copy = {}
    for k, v in pairs(orig) do
        copy[PulseUtils.DeepCopy(k)] = PulseUtils.DeepCopy(v)
    end
    return copy
end

---@param base table
---@param override table
---@return table
function PulseUtils.DeepMerge(base, override)
    local result = PulseUtils.DeepCopy(base)
    if type(override) ~= 'table' then return result end
    for k, v in pairs(override) do
        if type(v) == 'table' and type(result[k]) == 'table' then
            result[k] = PulseUtils.DeepMerge(result[k], v)
        elseif v ~= nil then
            result[k] = PulseUtils.DeepCopy(v)
        end
    end
    return result
end

---@param value any
---@param fallback boolean
---@return boolean
function PulseUtils.ToBool(value, fallback)
    if type(value) == 'boolean' then return value end
    return fallback
end

---@param message string
---@param ... any
function PulseUtils.Debug(message, ...)
    if Config and Config.Debug then
        print(('[pulse-hud] ' .. message):format(...))
    end
end
