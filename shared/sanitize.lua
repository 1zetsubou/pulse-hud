PulseSanitize = {}

---@param input any
---@param fallback? table
---@return table
function PulseSanitize.Settings(input, fallback)
    local base = PulseUtils.DeepCopy(fallback or Config.Defaults)
    local src = type(input) == 'table' and input or {}
    local limits = PulseConstants.Limits

    -- Build a strictly whitelisted table so unknown / malicious keys never enter KVP or GlobalState
    local clean = {
        schemaVersion = Config.SchemaVersion,
        style = PulseConstants.Styles[src.style] and src.style or base.style,
        accentColor = PulseUtils.IsValidHexColor(src.accentColor) and src.accentColor or base.accentColor,
        globalOpacity = PulseUtils.Round(PulseUtils.Clamp(src.globalOpacity, limits.OpacityMin, limits.OpacityMax, base.globalOpacity), 2),
        detached = PulseUtils.ToBool(src.detached, base.detached),
        snapToGrid = PulseUtils.ToBool(src.snapToGrid, base.snapToGrid),
        gridSize = math.floor(PulseUtils.Clamp(src.gridSize, limits.GridSizeMin, limits.GridSizeMax, base.gridSize)),
        showGuides = PulseUtils.ToBool(src.showGuides, base.showGuides),
        cinematicMode = PulseUtils.ToBool(src.cinematicMode, base.cinematicMode),
        cinematicLetterbox = PulseUtils.ToBool(src.cinematicLetterbox, base.cinematicLetterbox),
        vignette = PulseUtils.ToBool(src.vignette, base.vignette ~= false),
        clockMode = PulseConstants.ClockModes[src.clockMode] and src.clockMode or base.clockMode,
        locale = PulseConstants.Locales[src.locale] and src.locale or base.locale,
        clusters = {},
        indicators = {},
    }

    -- Sanitize cluster anchors (whitelisted keys only)
    local srcClusters = type(src.clusters) == 'table' and src.clusters or {}
    for i = 1, #PulseConstants.Clusters do
        local id = PulseConstants.Clusters[i]
        local def = base.clusters[id]
        local raw = type(srcClusters[id]) == 'table' and srcClusters[id] or {}
        local entry = {
            x = PulseUtils.Round(PulseUtils.Clamp(raw.x, 0, 98, def.x), 2),
            y = PulseUtils.Round(PulseUtils.Clamp(raw.y, 0, 98, def.y), 2),
            scale = PulseUtils.Round(PulseUtils.Clamp(raw.scale, limits.ScaleMin, limits.ScaleMax, def.scale), 2),
            opacity = PulseUtils.Round(PulseUtils.Clamp(raw.opacity, limits.OpacityMin, limits.OpacityMax, def.opacity), 2),
            hidden = PulseUtils.ToBool(raw.hidden, def.hidden == true),
        }
        if id == 'status' then
            local dir = raw.direction
            if dir == 'column' or dir == 'grid' then
                dir = 'map'
            end
            entry.direction = PulseConstants.StatusLayouts[dir] and dir or (def.direction or 'row')
            entry.gap = math.floor(PulseUtils.Clamp(raw.gap, 2, 24, def.gap or 8))
        end
        clean.clusters[id] = entry
    end

    -- Sanitize individual indicators (whitelisted keys only)
    local srcIndicators = type(src.indicators) == 'table' and src.indicators or {}
    for i = 1, #PulseConstants.Indicators do
        local id = PulseConstants.Indicators[i]
        local def = base.indicators[id]
        local raw = type(srcIndicators[id]) == 'table' and srcIndicators[id] or {}
        local entry = {
            showMode = PulseConstants.ShowModes[raw.showMode] and raw.showMode or def.showMode,
            threshold = math.floor(PulseUtils.Clamp(raw.threshold, limits.ThresholdMin, limits.ThresholdMax, def.threshold)),
            color = PulseUtils.IsValidHexColor(raw.color) and raw.color or def.color,
            scale = PulseUtils.Round(PulseUtils.Clamp(raw.scale, limits.ScaleMin, limits.ScaleMax, def.scale), 2),
            opacity = PulseUtils.Round(PulseUtils.Clamp(raw.opacity, limits.OpacityMin, limits.OpacityMax, def.opacity), 2),
            x = PulseUtils.Round(PulseUtils.Clamp(raw.x, 0, 98, def.x), 2),
            y = PulseUtils.Round(PulseUtils.Clamp(raw.y, 0, 98, def.y), 2),
        }
        if type(raw.style) == 'string' and PulseConstants.Styles[raw.style] then
            entry.style = raw.style
        elseif type(def.style) == 'string' and PulseConstants.Styles[def.style] then
            entry.style = def.style
        end
        if id == 'mic' then
            entry.showRangePips = PulseUtils.ToBool(raw.showRangePips, def.showRangePips == true)
            entry.voiceRing = PulseUtils.ToBool(raw.voiceRing, def.voiceRing ~= false)
        end
        clean.indicators[id] = entry
    end

    -- Sanitize minimap settings
    local defMap = base.minimap
    local rawMap = type(src.minimap) == 'table' and src.minimap or {}
    local mapW = PulseUtils.Round(PulseUtils.Clamp(rawMap.width, limits.MinimapWidthMin, limits.MinimapWidthMax, defMap.width), 4)
    local mapH = PulseUtils.Round(PulseUtils.Clamp(rawMap.height, limits.MinimapHeightMin, limits.MinimapHeightMax, defMap.height), 4)
    clean.minimap = {
        shape = PulseConstants.MinimapShapes[rawMap.shape] and rawMap.shape or defMap.shape,
        visibility = PulseConstants.MinimapModes[rawMap.visibility] and rawMap.visibility or defMap.visibility,
        customized = PulseUtils.ToBool(rawMap.customized, defMap.customized),
        width = mapW,
        height = mapH,
        x = PulseUtils.Round(PulseUtils.Clamp(rawMap.x, 0, math.max(0.0, 1.0 - mapW), defMap.x), 4),
        y = PulseUtils.Round(PulseUtils.Clamp(rawMap.y, 0, math.max(0.0, 1.0 - mapH), defMap.y), 4),
        borderRadius = math.floor(PulseUtils.Clamp(rawMap.borderRadius, limits.MinimapRadiusMin, limits.MinimapRadiusMax, defMap.borderRadius)),
        showFrame = PulseUtils.ToBool(rawMap.showFrame, defMap.showFrame),
        frameOpacity = PulseUtils.Round(PulseUtils.Clamp(rawMap.frameOpacity, limits.OpacityMin, limits.OpacityMax, defMap.frameOpacity), 2),
        vitalsOnMap = PulseUtils.ToBool(rawMap.vitalsOnMap, defMap.vitalsOnMap),
        showCompass = PulseUtils.ToBool(rawMap.showCompass, defMap.showCompass),
        showWaypointPin = PulseUtils.ToBool(rawMap.showWaypointPin, defMap.showWaypointPin),
        showStreet = PulseUtils.ToBool(rawMap.showStreet, defMap.showStreet),
    }

    -- Sanitize speedometer settings
    local defSp = base.speedo
    local rawSp = type(src.speedo) == 'table' and src.speedo or {}
    local rawModels = type(rawSp.models) == 'table' and rawSp.models or {}
    local cleanModels = {}
    for i = 1, #PulseConstants.SpeedoVehicleTypes do
        local vt = PulseConstants.SpeedoVehicleTypes[i]
        local allowed = PulseConstants.SpeedoModelsByType and PulseConstants.SpeedoModelsByType[vt]
        if allowed and next(allowed) ~= nil then
            cleanModels[vt] = allowed[rawModels[vt]] and rawModels[vt] or defSp.models[vt]
        else
            cleanModels[vt] = PulseConstants.SpeedoModels[rawModels[vt]] and rawModels[vt] or defSp.models[vt]
        end
    end
    local rawSpCol = type(rawSp.colors) == 'table' and rawSp.colors or {}
    clean.speedo = {
        models = cleanModels,
        finish = PulseConstants.SpeedoFinishes[rawSp.finish] and rawSp.finish or defSp.finish,
        needle = PulseConstants.SpeedoNeedles[rawSp.needle] and rawSp.needle or defSp.needle,
        ticks = PulseConstants.SpeedoTicks[rawSp.ticks] and rawSp.ticks or defSp.ticks,
        numFont = PulseConstants.SpeedoNumFonts[rawSp.numFont] and rawSp.numFont or defSp.numFont,
        clockFont = PulseConstants.SpeedoNumFonts[rawSp.clockFont] and rawSp.clockFont or defSp.clockFont,
        showRpm = PulseUtils.ToBool(rawSp.showRpm, defSp.showRpm),
        showFuel = PulseUtils.ToBool(rawSp.showFuel, defSp.showFuel),
        showGear = PulseUtils.ToBool(rawSp.showGear, defSp.showGear),
        showLamps = PulseUtils.ToBool(rawSp.showLamps, defSp.showLamps),
        glow = PulseUtils.ToBool(rawSp.glow, defSp.glow),
        unit = PulseConstants.SpeedUnits[rawSp.unit] and rawSp.unit or defSp.unit,
        fuelDisplay = PulseConstants.SpeedoFuelDisplays[rawSp.fuelDisplay] and rawSp.fuelDisplay or defSp.fuelDisplay,
        tftTheme = PulseConstants.SpeedoTftThemes[rawSp.tftTheme] and rawSp.tftTheme or defSp.tftTheme,
        shiftLight = PulseUtils.ToBool(rawSp.shiftLight, defSp.shiftLight),
        crashPulse = PulseUtils.ToBool(rawSp.crashPulse, defSp.crashPulse),
        tripPops = PulseUtils.ToBool(rawSp.tripPops, defSp.tripPops),
        odometer = PulseUtils.ToBool(rawSp.odometer, defSp.odometer),
        showNitroLabel = PulseUtils.ToBool(rawSp.showNitroLabel, defSp.showNitroLabel == true),
        colors = {
            needle = PulseUtils.IsValidHexColor(rawSpCol.needle) and rawSpCol.needle or '',
            face = PulseUtils.IsValidHexColor(rawSpCol.face) and rawSpCol.face or '',
            numbers = PulseUtils.IsValidHexColor(rawSpCol.numbers) and rawSpCol.numbers or '',
            glow = PulseUtils.IsValidHexColor(rawSpCol.glow) and rawSpCol.glow or '',
        },
    }

    -- Sanitize playerInfo settings
    local defPi = base.playerInfo
    local rawPi = type(src.playerInfo) == 'table' and src.playerInfo or {}
    clean.playerInfo = {
        enabled = PulseUtils.ToBool(rawPi.enabled, defPi.enabled),
        style = PulseConstants.PlayerInfoStyles[rawPi.style] and rawPi.style or defPi.style,
        weaponStyle = PulseConstants.WeaponStyles[rawPi.weaponStyle] and rawPi.weaponStyle or defPi.weaponStyle,
        align = PulseConstants.PlayerInfoAligns[rawPi.align] and rawPi.align or defPi.align,
        showServerId = PulseUtils.ToBool(rawPi.showServerId, defPi.showServerId),
        showTime = PulseUtils.ToBool(rawPi.showTime, defPi.showTime),
        showJob = PulseUtils.ToBool(rawPi.showJob, defPi.showJob),
        showGang = PulseUtils.ToBool(rawPi.showGang, defPi.showGang),
        showCash = PulseUtils.ToBool(rawPi.showCash, defPi.showCash),
        showBank = PulseUtils.ToBool(rawPi.showBank, defPi.showBank),
        showDirtyMoney = PulseUtils.ToBool(rawPi.showDirtyMoney, defPi.showDirtyMoney),
        showWeapon = PulseUtils.ToBool(rawPi.showWeapon, defPi.showWeapon),
        hideZeroDirty = PulseUtils.ToBool(rawPi.hideZeroDirty, defPi.hideZeroDirty),
        hideNoGang = PulseUtils.ToBool(rawPi.hideNoGang, defPi.hideNoGang),
        showBalanceDelta = PulseUtils.ToBool(rawPi.showBalanceDelta, defPi.showBalanceDelta),
    }

    -- Sanitize Top Compass Bar settings
    local defCb = base.compassBar
    local rawCb = type(src.compassBar) == 'table' and src.compassBar or {}
    clean.compassBar = {
        visibility = PulseConstants.CompassBarModes[rawCb.visibility] and rawCb.visibility or defCb.visibility,
        alwaysMode = PulseConstants.CompassAlwaysModes[rawCb.alwaysMode] and rawCb.alwaysMode or defCb.alwaysMode,
        style = PulseConstants.CompassBarStyles[rawCb.style] and rawCb.style or defCb.style,
        showStreet = PulseUtils.ToBool(rawCb.showStreet, defCb.showStreet),
        showZone = PulseUtils.ToBool(rawCb.showZone, defCb.showZone),
        showDegrees = PulseUtils.ToBool(rawCb.showDegrees, defCb.showDegrees),
        showCrossing = PulseUtils.ToBool(rawCb.showCrossing, defCb.showCrossing),
    }

    -- Sanitize WebAudio feedback settings
    local defAu = base.audio
    local rawAu = type(src.audio) == 'table' and src.audio or {}
    clean.audio = {
        enabled = PulseUtils.ToBool(rawAu.enabled, defAu.enabled),
        volume = PulseUtils.Round(PulseUtils.Clamp(rawAu.volume, 0.05, 1.0, defAu.volume), 2),
        blinker = PulseUtils.ToBool(rawAu.blinker, defAu.blinker),
        seatbelt = PulseUtils.ToBool(rawAu.seatbelt, defAu.seatbelt),
        doorOpen = PulseUtils.ToBool(rawAu.doorOpen, defAu.doorOpen ~= false),
        lowFuel = PulseUtils.ToBool(rawAu.lowFuel, defAu.lowFuel),
        stall = PulseUtils.ToBool(rawAu.stall, defAu.stall),
    }

    -- Sanitize Vehicle Control Menu (Car Menu) theme settings
    local defVm = base.vehicleMenu or {
        scale = 1.0,
        bgOpacity = 0.55,
        bgColor = '#000000',
        buttonColor = '#222222',
        iconColor = '#ffffff',
        inactiveColor = '#4b5563',
        offColor = '#ef4444',
        onColor = '#45eb45',
    }
    local rawVm = type(src.vehicleMenu) == 'table' and src.vehicleMenu or {}
    clean.vehicleMenu = {
        scale = PulseUtils.Round(PulseUtils.Clamp(rawVm.scale, 0.75, 1.35, defVm.scale), 2),
        bgOpacity = PulseUtils.Round(PulseUtils.Clamp(rawVm.bgOpacity, 0.2, 1.0, defVm.bgOpacity), 2),
        bgColor = PulseUtils.IsValidHexColor(rawVm.bgColor) and rawVm.bgColor or defVm.bgColor,
        buttonColor = PulseUtils.IsValidHexColor(rawVm.buttonColor) and rawVm.buttonColor or defVm.buttonColor,
        iconColor = PulseUtils.IsValidHexColor(rawVm.iconColor) and rawVm.iconColor or defVm.iconColor,
        inactiveColor = PulseUtils.IsValidHexColor(rawVm.inactiveColor) and rawVm.inactiveColor or defVm.inactiveColor,
        offColor = PulseUtils.IsValidHexColor(rawVm.offColor) and rawVm.offColor or defVm.offColor,
        onColor = PulseUtils.IsValidHexColor(rawVm.onColor) and rawVm.onColor or defVm.onColor,
    }

    return clean
end
