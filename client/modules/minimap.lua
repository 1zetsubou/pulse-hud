PulseMinimap = {}

local RADAR_MASK_FILE = 'assets/radar-mask.png'
local RADAR_RECT_MASK_FILE = 'assets/radar-mask-rect.png'
local RADAR_CIRCLE_TXN = 'radarmasksm'
local RADAR_RECT_TXN = 'radarmask_rect'
local RADAR_RECT_FB_TXN = 'radarmask_rect_fb'
local FALLBACK_TXD = 'circlemap'
local BLIP_TYPE_WAYPOINT = 8
local RECT_MASK_SIZE = 256
local RECT_MASK_PAD = 2

local running = true
local radarVisible = false
local lastRadarApplied = nil
local compassActive = false
local needCompassHeading = true
local needCompassWaypoint = true
local needCompassStreet = true
local radarLocked = false
local radarMaskTxdHandle = nil
local radarMaskTxdName = nil
local circleMaskLoaded = false
local circleMaskTried = false
local rectMaskTex = nil
local rectMaskSig = ''
local rectFbLoaded = false
local rectFbTried = false
local fallbackMaskMissing = false
local fallbackTries = 0
local maskReplaced = false
local activeMaskKey = nil
local northBlipHidden = false
local minimapScaleform = nil
local scaleformLoaded = false
local currentSettingsRect = nil
local currentShape = 'circle'
local currentBorderRadius = 12
local lastApplySignature = ''
local bigmapRefreshRunning = false
local refreshDeadline = 0
local refreshScheduled = false
local pendingBigmapRefresh = false
local onCompassChange = nil

-- Prebuilt BGRA grayscale pixel table (v, v, v, 255) for fast <0.3ms rounded-rect runtime masks
local GRAY_PX = {}
for i = 0, 255 do
    GRAY_PX[i] = string.char(i, i, i, 255)
end
local BLACK_ROW_256 = string.rep(GRAY_PX[0], RECT_MASK_SIZE)

-- Cached measurement preference (refreshed lazily instead of pcall every tick)
local cachedUseMetric = true
local nextMetricCheckAt = 0
local lastCompassSnapshot = {
    heading = 0.0,
    waypointActive = false,
    waypointDistance = 0,
    waypointUnit = 'm',
    waypointBearing = 0,
    waypointOffRadar = false,
    zone = '',
    street = '',
    crossing = '',
}
local compassSnapshotSeeded = false

---@param fn fun(data: table)
function PulseMinimap.OnCompassChange(fn)
    onCompassChange = fn
end

---@return table rect { x, y, sx, sy }
local function measureGfxRect(alignX, alignY)
    SetScriptGfxAlign(string.byte(alignX), string.byte(alignY))
    SetScriptGfxAlignParams(0.0, 0.0, 0.0, 0.0)
    local x, y = GetScriptGfxPosition(0.0, 0.0)
    local x2, y2 = GetScriptGfxPosition(1.0, 1.0)
    ResetScriptGfxAlign()
    return { x = x, y = y, sx = x2 - x, sy = y2 - y }
end

---@return table? screen
local function getScreenMetrics()
    local width, height = GetActiveScreenResolution()
    if width < 1 or height < 1 then return nil end

    local aspect = GetAspectRatio(false)
    if type(aspect) ~= 'number' or aspect <= 0 then
        aspect = width / height
    end

    local safezone = PulseUtils.Clamp(GetSafeZoneSize(), 0.0, 1.0, 1.0)
    local transform = measureGfxRect('L', 'T')
    if not PulseUtils.IsFiniteNumber(transform.sx) or not PulseUtils.IsFiniteNumber(transform.sy)
        or math.abs(transform.sx) < 1e-5 or math.abs(transform.sy) < 1e-5 then
        return nil
    end

    local inset = (1.0 - safezone) * 0.5
    return {
        width = width,
        height = height,
        aspect = aspect,
        safezone = safezone,
        transform = transform,
        safe = { left = inset, right = inset, top = inset, bottom = inset },
    }
end

local function ensureRuntimeTxd()
    if radarMaskTxdHandle and radarMaskTxdName then
        return radarMaskTxdHandle, radarMaskTxdName
    end
    if not CreateRuntimeTxd then
        return nil, nil
    end
    local txdName = ('%s_radar'):format(cache.resource)
    local txd = CreateRuntimeTxd(txdName)
    if txd and txd ~= 0 then
        radarMaskTxdHandle = txd
        radarMaskTxdName = txdName
        return txd, txdName
    end
    return nil, nil
end

local function bindMaskTexture(txdName, txnName, key)
    if activeMaskKey == key and maskReplaced then
        return true
    end
    if maskReplaced then
        RemoveReplaceTexture('platform:/textures/graphics', 'radarmasksm')
        RemoveReplaceTexture('platform:/textures/graphics', 'radarmask1g')
        maskReplaced = false
    end
    AddReplaceTexture('platform:/textures/graphics', 'radarmasksm', txdName, txnName)
    AddReplaceTexture('platform:/textures/graphics', 'radarmask1g', txdName, txnName)
    maskReplaced = true
    activeMaskKey = key
    return true
end

local function loadCircleMask()
    if not circleMaskLoaded and not circleMaskTried and CreateRuntimeTextureFromImage then
        circleMaskTried = true
        local txd = ensureRuntimeTxd()
        local tex = txd and CreateRuntimeTextureFromImage(txd, RADAR_CIRCLE_TXN, RADAR_MASK_FILE)
        if tex and tex ~= 0 then
            circleMaskLoaded = true
            PulseUtils.Debug('Loaded runtime circular radar mask from %s', RADAR_MASK_FILE)
        else
            PulseUtils.Debug('Failed to load runtime radar mask from %s', RADAR_MASK_FILE)
        end
    end

    if circleMaskLoaded and radarMaskTxdName then
        return bindMaskTexture(radarMaskTxdName, RADAR_CIRCLE_TXN, 'circle_rt')
    end

    if fallbackMaskMissing then
        return false
    end
    if fallbackTries >= 3 then
        fallbackMaskMissing = true
        return false
    end
    fallbackTries = fallbackTries + 1

    RequestStreamedTextureDict(FALLBACK_TXD, false)
    if HasStreamedTextureDictLoaded(FALLBACK_TXD) then
        PulseUtils.Debug('Loaded fallback circular radar mask from stream/%s.ytd', FALLBACK_TXD)
        return bindMaskTexture(FALLBACK_TXD, RADAR_CIRCLE_TXN, 'circle_ytd')
    end

    return false
end

---Generates a 4-way symmetric, screen-pixel-accurate anti-aliased rounded-rectangle BGRA luminance mask
---so square & rectangle radar maps fill 100% of the NUI border and curve cleanly with borderRadius (0..24px).
---@param boxW number
---@param boxH number
---@param radiusPx number
---@return boolean
local function updateRectMaskTexture(boxW, boxH, radiusPx)
    if not (CreateRuntimeTexture and SetRuntimeTextureArgbData and CommitRuntimeTexture) then
        return false
    end

    local bw = math.max(32.0, tonumber(boxW) or 180.0)
    local bh = math.max(32.0, tonumber(boxH) or 180.0)
    local maxR = math.min(bw, bh) * 0.5
    local r = PulseUtils.Clamp(math.floor((tonumber(radiusPx) or 0) + 0.5), 0, math.floor(maxR), 0)
    local sig = ('%d:%d:%d'):format(math.floor(bw + 0.5), math.floor(bh + 0.5), r)

    if rectMaskTex and rectMaskSig == sig then
        return true
    end

    if not rectMaskTex then
        local txd = ensureRuntimeTxd()
        if not txd then return false end
        local tex = CreateRuntimeTexture(txd, RADAR_RECT_TXN, RECT_MASK_SIZE, RECT_MASK_SIZE)
        if not tex or tex == 0 then return false end
        rectMaskTex = tex
    end

    local N = RECT_MASK_SIZE
    local HALF = N // 2
    local PAD = RECT_MASK_PAD
    local innerSpan = N - PAD * 2
    local blurW = bw * (N / innerSpan)
    local blurH = bh * (N / innerSpan)
    local hw = bw * 0.5
    local hh = bh * 0.5
    local innerHw = hw - r
    local innerHh = hh - r

    local sqrt = math.sqrt
    local floor = math.floor
    local concat = table.concat
    local grayPx = GRAY_PX
    local blk = grayPx[0]
    local wht = grayPx[255]

    local function buildRow(dy)
        local qy = dy - innerHh
        local qyPos = qy > 0.0 and qy or 0.0
        local qyPosSq = qyPos * qyPos
        local cols = {}
        -- Outer 1px safety ring is forced black so GPU bilinear filtering never bleeds white past UV [0..1]
        cols[1] = blk
        cols[N] = blk
        for x = 1, HALF - 1 do
            local dx = (0.5 - (x + 0.5) / N) * blurW
            local qx = dx - innerHw
            local dist
            if qx > 0.0 and qy > 0.0 then
                dist = sqrt(qx * qx + qyPosSq) - r
            else
                local m = qx > qy and qx or qy
                dist = m - r
            end
            local px
            if dist <= -0.5 then
                px = wht
            elseif dist >= 0.5 then
                px = blk
            else
                px = grayPx[floor((0.5 - dist) * 255.0 + 0.5)]
            end
            cols[x + 1] = px
            cols[N - x] = px
        end
        return concat(cols)
    end

    local rows = {}
    local midRow = nil
    -- Outer top/bottom 1px safety ring is forced black
    rows[1] = BLACK_ROW_256
    rows[N] = BLACK_ROW_256

    for y = 1, HALF - 1 do
        local dy = (0.5 - (y + 0.5) / N) * blurH
        local rowStr
        if dy <= innerHh - 1.0 then
            if not midRow then
                midRow = buildRow(0.0)
            end
            rowStr = midRow
        else
            rowStr = buildRow(dy)
        end
        rows[y + 1] = rowStr
        rows[N - y] = rowStr
    end

    local buf = concat(rows)
    SetRuntimeTextureArgbData(rectMaskTex, buf, #buf)
    CommitRuntimeTexture(rectMaskTex)
    rectMaskSig = sig
    return true
end

local function loadRectMask(boxW, boxH, radiusPx)
    if updateRectMaskTexture(boxW, boxH, radiusPx) and radarMaskTxdName then
        return bindMaskTexture(radarMaskTxdName, RADAR_RECT_TXN, 'rect_rt')
    end

    if not rectFbLoaded and not rectFbTried and CreateRuntimeTextureFromImage then
        rectFbTried = true
        local txd = ensureRuntimeTxd()
        local tex = txd and CreateRuntimeTextureFromImage(txd, RADAR_RECT_FB_TXN, RADAR_RECT_MASK_FILE)
        if tex and tex ~= 0 then
            rectFbLoaded = true
            PulseUtils.Debug('Loaded fallback rectangular radar mask from %s', RADAR_RECT_MASK_FILE)
        end
    end

    if rectFbLoaded and radarMaskTxdName then
        return bindMaskTexture(radarMaskTxdName, RADAR_RECT_FB_TXN, 'rect_fb')
    end

    return false
end

local function applyRadarMask(shape, boxW, boxH, radiusPx)
    if shape == 'circle' then
        return loadCircleMask()
    end
    return loadRectMask(boxW, boxH, radiusPx)
end

local function restoreRadarMask()
    if not maskReplaced then return end
    RemoveReplaceTexture('platform:/textures/graphics', 'radarmasksm')
    RemoveReplaceTexture('platform:/textures/graphics', 'radarmask1g')
    maskReplaced = false
    activeMaskKey = nil
end

local function applyZoomLevels()
    SetMapZoomDataLevel(0, 2.75, 0.9, 0.08, 0.0, 0.0)
    SetMapZoomDataLevel(1, 2.8,  0.9, 0.08, 0.0, 0.0)
    SetMapZoomDataLevel(2, 8.0,  0.9, 0.08, 0.0, 0.0)
    SetMapZoomDataLevel(3, 20.0, 0.9, 0.08, 0.0, 0.0)
    SetMapZoomDataLevel(4, 35.0, 0.9, 0.08, 0.0, 0.0)
    SetMapZoomDataLevel(5, 55.0, 0.0, 0.1,  2.0, 1.0)
    SetMapZoomDataLevel(6, 450.0,0.0, 0.1,  1.0, 1.0)
    SetMapZoomDataLevel(7, 4.5,  0.0, 0.0,  0.0, 0.0)
    SetMapZoomDataLevel(8, 11.0, 0.0, 0.0,  2.0, 3.0)
end

local function applyLegacyZoom()
    if Config.Minimap.lockToPlayer ~= true then
        SetRadarZoom(math.floor(tonumber(Config.Minimap.legacyZoom) or 1100))
    end
end

local function hideNorthBlipOnce()
    if not Config.Minimap.hideNorthBlip or northBlipHidden then return end
    local northBlip = GetNorthRadarBlip()
    if DoesBlipExist(northBlip) then
        SetBlipAlpha(northBlip, 0)
        northBlipHidden = true
    end
end

local function getHideBarsMode()
    local mode = Config.Minimap and Config.Minimap.hideNativeBars
    if mode == false or mode == 'off' or mode == 'none' then return 'off' end
    if mode == 'lua' then return 'lua' end
    return 'gfx'
end

local function hideNativeBarsOnce()
    if getHideBarsMode() == 'off' then return end
    if not minimapScaleform then
        minimapScaleform = RequestScaleformMovie('minimap')
    end
    if not minimapScaleform then return end
    if not scaleformLoaded then
        if not HasScaleformMovieLoaded(minimapScaleform) then return end
        scaleformLoaded = true
    end
    BeginScaleformMovieMethod(minimapScaleform, 'SETUP_HEALTH_ARMOUR')
    ScaleformMovieMethodAddParamInt(3)
    EndScaleformMovieMethod()
end

function PulseMinimap.RefreshNativeBars()
    if radarVisible and not bigmapRefreshRunning then
        hideNativeBarsOnce()
    end
end

local function unlockMinimap()
    if not radarLocked then return end
    UnlockMinimapAngle()
    UnlockMinimapPosition()
    radarLocked = false
end

---@return table rect { x, y, width, height, resX, resY, safezone, aspect }
function PulseMinimap.GetDefaultViewportRect()
    local screen = getScreenMetrics()
    local width = (screen and screen.width) or 1920
    local height = (screen and screen.height) or 1080
    local safeLeft = (screen and screen.safe.left) or 0.0
    local safeBottom = (screen and screen.safe.bottom) or 0.0
    local diameterPx = PulseUtils.Clamp(math.min(width / 1920, height / 1080) * 188, 130, 260, 188)

    local normW = diameterPx / width
    local normH = diameterPx / height
    local leftX = safeLeft + (24.0 / width)
    local topY = 1.0 - safeBottom - normH - (168.0 / height)

    return {
        x = PulseUtils.Round(PulseUtils.Clamp(leftX, 0.0, 1.0 - normW, 0.018), 4),
        y = PulseUtils.Round(PulseUtils.Clamp(topY, 0.0, 1.0 - normH, 0.605), 4),
        width = PulseUtils.Round(normW, 4),
        height = PulseUtils.Round(normH, 4),
        resX = width,
        resY = height,
        safezone = (screen and screen.safezone) or 1.0,
        aspect = (screen and screen.aspect) or (16.0 / 9.0),
    }
end

local function getShapeAspect(shape)
    if shape == 'rectangle' then
        return 1.48
    end
    return 1.0
end

local function projectRadarLayout(rect, shape, borderRadius)
    local screen = getScreenMetrics()
    if not screen or not rect then return false end

    local activeShape = PulseConstants.MinimapShapes[shape] and shape or 'circle'
    local boxH = PulseUtils.Clamp(rect.height * screen.height, math.max(64, screen.height * 0.08), screen.height * 0.40, 188)
    local boxW = boxH * getShapeAspect(activeShape)
    local transform = screen.transform
    local scaleX = transform.sx * (screen.width / screen.height) / screen.aspect

    local cal = Config.Minimap.calibration or {}

    if activeShape == 'circle' then
        applyRadarMask('circle', boxW, boxH, 0)

        local maskScale = PulseUtils.Clamp(Config.Minimap.maskScale or 1.04, 0.85, 1.25, 1.04)
        local fitDiameter = boxH * maskScale
        local offX = PulseUtils.Clamp(cal.offsetX or 0.0, -0.5, 0.5, 0.0) * fitDiameter / screen.width
        local offY = PulseUtils.Clamp(cal.offsetY or 0.0, -0.5, 0.5, 0.0) * fitDiameter / screen.height

        local cx = rect.x + (boxW / screen.width) * 0.5 + offX
        local cy = rect.y + (boxH / screen.height) * 0.5 + offY

        local left = cx - (fitDiameter * 0.5) / screen.width
        local top = cy - (fitDiameter * 0.5) / screen.height

        local px = (left - transform.x) / scaleX
        local py = (top - transform.y) / transform.sy
        local pw = fitDiameter / (screen.width * scaleX)
        local ph = fitDiameter / (screen.height * transform.sy)

        SetMinimapClipType(1)
        SetMinimapComponentPosition('minimap', 'L', 'T', px, py, pw, ph)
        SetMinimapComponentPosition('minimap_mask', 'L', 'T', px, py, pw, ph)
        SetMinimapComponentPosition('minimap_blur', 'L', 'T', px, py, pw, ph)
        return true
    end

    -- Square & rectangle use a full-bleed runtime rounded-rect luminance mask (exact aspect & borderRadius)
    -- instead of vanilla radarmasksm (which only covers ~52.7% x 67.2% of minimap_blur with wide margins).
    applyRadarMask(activeShape, boxW, boxH, borderRadius)

    local offX = PulseUtils.Clamp(cal.offsetX or 0.0, -0.5, 0.5, 0.0) * boxH / screen.width
    local offY = PulseUtils.Clamp(cal.offsetY or 0.0, -0.5, 0.5, 0.0) * boxH / screen.height
    local baseLeft = rect.x + offX
    local baseTop = rect.y + offY

    -- Exact NUI aperture bounds for blip clipping (minimap_mask)
    local px = (baseLeft - transform.x) / scaleX
    local py = (baseTop - transform.y) / transform.sy
    local pw = boxW / (screen.width * scaleX)
    local ph = boxH / (screen.height * transform.sy)

    -- Expand minimap tile quad by +1px per side so tiles completely cover the AA rounded mask with zero hairline gap
    local mapLeft = baseLeft - 1.0 / screen.width
    local mapTop = baseTop - 1.0 / screen.height
    local mpx = (mapLeft - transform.x) / scaleX
    local mpy = (mapTop - transform.y) / transform.sy
    local mpw = (boxW + 2.0) / (screen.width * scaleX)
    local mph = (boxH + 2.0) / (screen.height * transform.sy)

    -- Compensate for the 2-texel black bilinear-clamp border in our 256x256 mask so the white edge lands flush on the NUI frame
    local padRatio = RECT_MASK_PAD / (RECT_MASK_SIZE - RECT_MASK_PAD * 2)
    local padW = boxW * padRatio
    local padH = boxH * padRatio
    local blurLeft = baseLeft - padW / screen.width
    local blurTop = baseTop - padH / screen.height
    local bpx = (blurLeft - transform.x) / scaleX
    local bpy = (blurTop - transform.y) / transform.sy
    local bpw = (boxW + padW * 2.0) / (screen.width * scaleX)
    local bph = (boxH + padH * 2.0) / (screen.height * transform.sy)

    SetMinimapClipType(0)
    SetMinimapComponentPosition('minimap', 'L', 'T', mpx, mpy, mpw, mph)
    SetMinimapComponentPosition('minimap_mask', 'L', 'T', px, py, pw, ph)
    SetMinimapComponentPosition('minimap_blur', 'L', 'T', bpx, bpy, bpw, bph)
    return true
end

local function flushBigmapRefresh()
    if refreshScheduled or bigmapRefreshRunning then return end
    refreshScheduled = true
    CreateThread(function()
        while running and GetGameTimer() < refreshDeadline do
            Wait(40)
        end
        refreshScheduled = false
        if not running or bigmapRefreshRunning then return end
        if IsPauseMenuActive() then
            -- Defer safely until pause menu closes so layout updates are never dropped
            pendingBigmapRefresh = true
            return
        end

        pendingBigmapRefresh = false
        bigmapRefreshRunning = true
        if currentSettingsRect then
            projectRadarLayout(currentSettingsRect, currentShape, currentBorderRadius)
        end
        DisplayRadar(false)
        SetRadarBigmapEnabled(true, false)
        Wait(45)
        SetRadarBigmapEnabled(false, false)
        if currentSettingsRect then
            projectRadarLayout(currentSettingsRect, currentShape, currentBorderRadius)
        end
        DisplayRadar(radarVisible)
        if not radarVisible then
            -- GTA V's bigmap-close transition can re-enable the small radar on the following frame;
            -- re-assert DisplayRadar(false) after 1 frame so hidden / vehicle-only radar never leaks.
            Wait(0)
            if not radarVisible then
                DisplayRadar(false)
            end
        end
        lastRadarApplied = radarVisible
        if radarVisible then
            applyLegacyZoom()
            hideNorthBlipOnce()
            hideNativeBarsOnce()
        end
        bigmapRefreshRunning = false
    end)
end

function PulseMinimap.OnPauseClosed()
    if pendingBigmapRefresh then
        refreshDeadline = GetGameTimer() + 50
        flushBigmapRefresh()
    elseif radarVisible then
        hideNativeBarsOnce()
        applyLegacyZoom()
    end
end

---@param minimapSettings table
---@param forceRefresh? boolean
---@return table appliedRect
function PulseMinimap.Apply(minimapSettings, forceRefresh)
    local def = PulseMinimap.GetDefaultViewportRect()
    local screen = getScreenMetrics()
    local resX = (screen and screen.width) or def.resX
    local resY = (screen and screen.height) or def.resY
    local nextShape = (minimapSettings and PulseConstants.MinimapShapes[minimapSettings.shape]) and minimapSettings.shape or 'circle'
    local aspectRatio = getShapeAspect(nextShape)
    local limits = PulseConstants.Limits
    local nextRadius = math.floor(PulseUtils.Clamp(
        minimapSettings and minimapSettings.borderRadius,
        limits.MinimapRadiusMin,
        limits.MinimapRadiusMax,
        currentBorderRadius
    ))

    local tx, ty, tw, th
    if minimapSettings and minimapSettings.customized then
        th = PulseUtils.Clamp(minimapSettings.height, limits.MinimapHeightMin, limits.MinimapHeightMax, def.height)
        tw = (th * aspectRatio * resY) / resX
        tx = PulseUtils.Clamp(minimapSettings.x, 0.0, math.max(0.0, 1.0 - tw), def.x)
        ty = PulseUtils.Clamp(minimapSettings.y, 0.0, math.max(0.0, 1.0 - th), def.y)
    else
        th = def.height
        tw = (th * aspectRatio * resY) / resX
        tx = PulseUtils.Clamp(def.x, 0.0, math.max(0.0, 1.0 - tw), def.x)
        ty = def.y
    end

    local sig = ('%s:%.4f:%.4f:%.4f:%.4f:%dx%d:%.3f'):format(nextShape, tx, ty, tw, th, resX, resY, def.safezone)
    currentShape = nextShape
    currentSettingsRect = { x = tx, y = ty, width = tw, height = th }

    if not forceRefresh and sig == lastApplySignature then
        -- Radius-only change on square/rectangle updates the GPU mask in-place with zero bigmap flash
        if nextRadius ~= currentBorderRadius then
            currentBorderRadius = nextRadius
            if currentShape ~= 'circle' and screen then
                local boxH = PulseUtils.Clamp(th * screen.height, math.max(64, screen.height * 0.08), screen.height * 0.40, 188)
                local boxW = boxH * aspectRatio
                applyRadarMask(currentShape, boxW, boxH, currentBorderRadius)
            end
        end
        return currentSettingsRect
    end

    currentBorderRadius = nextRadius
    lastApplySignature = sig

    projectRadarLayout(currentSettingsRect, currentShape, currentBorderRadius)
    applyLegacyZoom()
    hideNorthBlipOnce()
    hideNativeBarsOnce()

    refreshDeadline = GetGameTimer() + 110
    flushBigmapRefresh()

    PulseUtils.Debug('Minimap applied (%s r=%d): x=%.4f y=%.4f w=%.4f h=%.4f', currentShape, currentBorderRadius, tx, ty, tw, th)
    return currentSettingsRect
end

---@param visible boolean
---@param force? boolean
function PulseMinimap.SetVisible(visible, force)
    local nextState = visible == true
    local actualVisible = not IsRadarHidden()
    local changed = (nextState ~= radarVisible)
        or (nextState ~= lastRadarApplied)
        or (nextState ~= actualVisible)
        or (force == true)
    radarVisible = nextState
    if not bigmapRefreshRunning and changed then
        DisplayRadar(radarVisible)
        lastRadarApplied = radarVisible
        if radarVisible then
            applyLegacyZoom()
            hideNativeBarsOnce()
        end
    end
    if radarVisible then
        hideNorthBlipOnce()
    else
        unlockMinimap()
    end
end

---@param active boolean
---@param needHeading? boolean
---@param needWaypoint? boolean
---@param needStreet? boolean
function PulseMinimap.SetCompassActive(active, needHeading, needWaypoint, needStreet)
    compassActive = active == true
    if needHeading ~= nil then needCompassHeading = needHeading == true end
    if needWaypoint ~= nil then needCompassWaypoint = needWaypoint == true end
    if needStreet ~= nil then needCompassStreet = needStreet == true end
end

---@return boolean
function PulseMinimap.IsVisible()
    return radarVisible
end

local function readLocationInfo(playerCoords)
    local streetHash, crossingHash = GetStreetNameAtCoord(playerCoords.x, playerCoords.y, playerCoords.z)
    local street = (streetHash ~= 0 and GetStreetNameFromHashKey(streetHash)) or ''
    local crossing = (crossingHash ~= 0 and GetStreetNameFromHashKey(crossingHash)) or ''
    local zone = GetLabelText(GetNameOfZone(playerCoords.x, playerCoords.y, playerCoords.z))
    if not zone or zone == 'NULL' then
        zone = ''
    end
    return zone, street, crossing
end

local function readMetricPreference(now)
    if now >= nextMetricCheckAt then
        nextMetricCheckAt = now + 10000
        if ShouldUseMetricMeasurements then
            local okMetric, metricVal = pcall(ShouldUseMetricMeasurements)
            if okMetric and metricVal ~= nil then
                cachedUseMetric = (metricVal == true or metricVal == 1)
            end
        end
    end
    return cachedUseMetric
end

local function readWaypointInfo(playerCoords, now)
    if not IsWaypointActive() then
        return false, 0, 'm', 0, false
    end
    local blip = GetFirstBlipInfoId(BLIP_TYPE_WAYPOINT)
    if not DoesBlipExist(blip) then
        return false, 0, 'm', 0, false
    end
    local blipCoords = GetBlipCoords(blip)
    local dx = playerCoords.x - blipCoords.x
    local dy = playerCoords.y - blipCoords.y
    local dist = math.sqrt(dx * dx + dy * dy)
    local bearing = math.floor(((math.deg(math.atan(-dx, -dy)) + 360.0) % 360.0) * 2 + 0.5) / 2
    local range = tonumber(Config.Minimap.blipRange) or 0.0
    local offRadar = range > 0.0 and dist > range
    if readMetricPreference(now) then
        return true, math.floor(dist + 0.5), 'm', bearing, offRadar
    end
    return true, math.floor((dist / 1609.344) * 100 + 0.5) / 100, 'mi', bearing, offRadar
end

---@return table
function PulseMinimap.GetCompassState()
    if not compassSnapshotSeeded then
        local ped = cache.ped
        if ped and ped ~= 0 and DoesEntityExist(ped) then
            local rawHeading = (GetGameplayCamRot(2).z + 360.0) % 360.0
            local coords = GetEntityCoords(ped)
            local z, st, cr = readLocationInfo(coords)
            local wpActive, wpDist, wpUnit, wpBearing, wpOff = readWaypointInfo(coords, GetGameTimer())
            lastCompassSnapshot.heading = math.floor(rawHeading * 2 + 0.5) / 2
            lastCompassSnapshot.waypointActive = wpActive
            lastCompassSnapshot.waypointDistance = wpDist
            lastCompassSnapshot.waypointUnit = wpUnit
            lastCompassSnapshot.waypointBearing = wpBearing
            lastCompassSnapshot.waypointOffRadar = wpOff
            lastCompassSnapshot.zone = z
            lastCompassSnapshot.street = st
            lastCompassSnapshot.crossing = cr
            compassSnapshotSeeded = true
        end
    end
    return {
        heading = lastCompassSnapshot.heading,
        waypointActive = lastCompassSnapshot.waypointActive,
        waypointDistance = lastCompassSnapshot.waypointDistance,
        waypointUnit = lastCompassSnapshot.waypointUnit,
        waypointBearing = lastCompassSnapshot.waypointBearing,
        waypointOffRadar = lastCompassSnapshot.waypointOffRadar,
        zone = lastCompassSnapshot.zone,
        street = lastCompassSnapshot.street,
        crossing = lastCompassSnapshot.crossing,
    }
end

function PulseMinimap.StartLoops()
    applyZoomLevels()
    applyLegacyZoom()

    -- Scaleform bar suppression:
    -- 'gfx' (default): patched stream/minimap.gfx handles every frame natively at 0.00ms + one-shot loader backup.
    -- 'lua': optional per-frame Wait(0) fallback when stream/minimap.gfx is removed/overridden.
    local barsMode = getHideBarsMode()
    if barsMode ~= 'off' then
        minimapScaleform = RequestScaleformMovie('minimap')
        CreateThread(function()
            local deadline = GetGameTimer() + 8000
            while running and minimapScaleform and not scaleformLoaded and GetGameTimer() < deadline do
                if HasScaleformMovieLoaded(minimapScaleform) then
                    scaleformLoaded = true
                    hideNativeBarsOnce()
                    break
                end
                Wait(100)
            end
            if barsMode == 'lua' and scaleformLoaded then
                local BeginScaleformMovieMethod = BeginScaleformMovieMethod
                local ScaleformMovieMethodAddParamInt = ScaleformMovieMethodAddParamInt
                local EndScaleformMovieMethod = EndScaleformMovieMethod
                local IsRadarHidden = IsRadarHidden
                local Wait = Wait
                while running and minimapScaleform do
                    if not radarVisible or IsRadarHidden() then
                        Wait(500)
                    else
                        BeginScaleformMovieMethod(minimapScaleform, 'SETUP_HEALTH_ARMOUR')
                        ScaleformMovieMethodAddParamInt(3)
                        EndScaleformMovieMethod()
                        Wait(0)
                    end
                end
            end
        end)
    end

    -- Optional per-frame radar lock thread: ONLY created when Config.Minimap.lockToPlayer == true.
    -- When lockToPlayer == false (default), ZERO Wait(0) loops run -> literal 0.00ms idle!
    if Config.Minimap.lockToPlayer == true then
        local GetEntityCoords = GetEntityCoords
        local SetRadarAsExteriorThisFrame = SetRadarAsExteriorThisFrame
        local SetRadarZoomToDistance = SetRadarZoomToDistance
        local LockMinimapPosition = LockMinimapPosition
        local LockMinimapAngle = LockMinimapAngle
        local GetGameplayCamRot = GetGameplayCamRot
        local IsPauseMenuActive = IsPauseMenuActive
        local Wait = Wait
        local zoomDist = Config.Minimap.zoomDistance

        CreateThread(function()
            while running do
                if radarVisible and not IsPauseMenuActive() and not bigmapRefreshRunning then
                    local coords = GetEntityCoords(cache.ped)
                    SetRadarAsExteriorThisFrame()
                    if zoomDist then
                        SetRadarZoomToDistance(zoomDist)
                    end
                    LockMinimapPosition(coords.x, coords.y)
                    LockMinimapAngle(math.floor(GetGameplayCamRot(2).z + 0.5) % 360)
                    radarLocked = true
                    Wait(0)
                else
                    unlockMinimap()
                    Wait(400)
                end
            end
        end)
    end

    -- Adaptive throttled compass heading, far-waypoint edge pin & street/zone emitter
    -- Zero street queries while stationary; CompassBar smoothly interpolates headings via rAF
    CreateThread(function()
        local lastHeading = -999
        local lastCoords = nil
        local lastWpActive = false
        local lastWpDist = -1
        local lastWpUnit = 'm'
        local lastWpBearing = -1
        local lastWpOff = false
        local lastZone = ''
        local lastStreet = ''
        local lastCrossing = ''
        local locationSeeded = false
        local nextLocPollAt = 0
        local nextWpPollAt = 0
        local idleStreak = 0

        local GetGameplayCamRot = GetGameplayCamRot
        local GetEntityCoords = GetEntityCoords
        local GetGameTimer = GetGameTimer
        local IsPauseMenuActive = IsPauseMenuActive
        local Wait = Wait

        while running do
            if compassActive and (needCompassHeading or needCompassWaypoint or needCompassStreet) and not IsPauseMenuActive() and onCompassChange then
                local now = GetGameTimer()
                local heading = lastHeading < -100 and 0.0 or lastHeading
                local headingChanged = false
                if needCompassHeading then
                    local rawHeading = (GetGameplayCamRot(2).z + 360.0) % 360.0
                    heading = math.floor(rawHeading * 2 + 0.5) / 2
                    local headingDelta = lastHeading < -100 and 999.0 or math.abs(((heading - lastHeading) + 540.0) % 360.0 - 180.0)
                    headingChanged = headingDelta >= 0.5
                end

                local coords = nil
                local moved = false
                if needCompassStreet or needCompassWaypoint then
                    coords = GetEntityCoords(cache.ped)
                    moved = (not lastCoords) or (#(coords - lastCoords) > 0.65)
                end

                local locChanged = false
                if needCompassStreet and coords and (not locationSeeded or (moved and now >= nextLocPollAt)) then
                    local z, st, cr = readLocationInfo(coords)
                    locationSeeded = true
                    nextLocPollAt = now + 350
                    if z ~= lastZone or st ~= lastStreet or cr ~= lastCrossing then
                        lastZone, lastStreet, lastCrossing = z, st, cr
                        locChanged = true
                    end
                end

                local wpChanged = false
                if needCompassWaypoint and coords and (lastWpActive or moved or now >= nextWpPollAt) then
                    local wpActive, wpDist, wpUnit, wpBearing, wpOff = readWaypointInfo(coords, now)
                    nextWpPollAt = now + (wpActive and 120 or 500)
                    if wpActive ~= lastWpActive or wpDist ~= lastWpDist or wpUnit ~= lastWpUnit
                        or wpBearing ~= lastWpBearing or wpOff ~= lastWpOff then
                        lastWpActive, lastWpDist, lastWpUnit, lastWpBearing, lastWpOff = wpActive, wpDist, wpUnit, wpBearing, wpOff
                        wpChanged = true
                    end
                end

                -- Always advance lastCoords after sampling movement so stopping on the same street
                -- returns cleanly to idle backoff instead of staying stuck in moved=true at 65ms!
                if moved and coords then
                    lastCoords = coords
                end

                if headingChanged or locChanged or wpChanged then
                    lastHeading = heading
                    idleStreak = 0
                    lastCompassSnapshot.heading = heading
                    lastCompassSnapshot.waypointActive = lastWpActive
                    lastCompassSnapshot.waypointDistance = lastWpDist
                    lastCompassSnapshot.waypointUnit = lastWpUnit
                    lastCompassSnapshot.waypointBearing = lastWpBearing
                    lastCompassSnapshot.waypointOffRadar = lastWpOff
                    lastCompassSnapshot.zone = lastZone
                    lastCompassSnapshot.street = lastStreet
                    lastCompassSnapshot.crossing = lastCrossing
                    compassSnapshotSeeded = true
                    onCompassChange(lastCompassSnapshot)
                    Wait(Config.Ticks.compassMoveMs or 65)
                else
                    idleStreak = idleStreak + 1
                    local idleMs = Config.Ticks.compassIdleMs or 350
                    if moved then
                        Wait((needCompassWaypoint and lastWpActive) and (Config.Ticks.compassMoveMs or 65) or 140)
                    else
                        Wait(idleStreak >= 8 and math.max(idleMs, 500) or idleMs)
                    end
                end
            else
                idleStreak = 0
                Wait(500)
            end
        end
    end)
end

function PulseMinimap.Stop()
    running = false
    unlockMinimap()
    restoreRadarMask()
    if minimapScaleform then
        SetScaleformMovieAsNoLongerNeeded(minimapScaleform)
        minimapScaleform = nil
        scaleformLoaded = false
    end
    SetMinimapClipType(0)
    local northBlip = GetNorthRadarBlip()
    if DoesBlipExist(northBlip) then
        SetBlipAlpha(northBlip, 255)
    end
    northBlipHidden = false
end
