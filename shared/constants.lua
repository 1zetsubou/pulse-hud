PulseConstants = {
    SchemaVersion = 1,
    KvpKey = 'pulse_hud:layout:v1',

    Styles = {
        squircle = true,
        rings = true,
        bars = true,
        minimal = true,
        slim = true,
        gauges = true,
        hex = true,
        pills = true,
        iconfill = true,
        numbers = true,
        cells = true,
        arcs = true,
        tiles = true,
        dots = true,
        inspired = true,
    },

    StatusLayouts = {
        row = true,
        map = true,
    },

    ShowModes = {
        always = true,
        dynamic = true,
        vehicle = true,
        hidden = true,
    },

    MinimapModes = {
        always = true,
        vehicle = true,
        hidden = true,
    },

    MinimapShapes = {
        circle = true,
        square = true,
        rectangle = true,
    },

    CompassBarModes = {
        always = true,
        foot = true,
        vehicle = true,
        hidden = true,
    },

    CompassAlwaysModes = {
        auto = true,
        foot = true,
        vehicle = true,
    },

    CompassBarStyles = {
        tape = true,
        minimal = true,
        pill = true,
        tactical = true,
    },

    ClockModes = {
        game = true,
        real = true,
    },

    Locales = {
        auto = true,
        en = true,
        id = true,
        es = true,
        ['pt-br'] = true,
        fr = true,
        de = true,
        tr = true,
        ru = true,
        zh = true,
        ja = true,
    },

    PlayerInfoStyles = {
        masonry = true,
        stack = true,
        card = true,
        minimal = true,
        banner = true,
        skew = true,
        bento = true,
        split = true,
    },

    PlayerInfoAligns = {
        left = true,
        center = true,
        right = true,
    },

    WeaponStyles = {
        modern = true,
        capsule = true,
        tactical = true,
        skew = true,
        split = true,
        minimal = true,
        compact = true,
    },

    SpeedUnits = {
        kmh = true,
        mph = true,
    },

    SpeedoModels = {
        lfa = true,
        s2000 = true,
        vintage = true,
        miata = true,
        moto_lcd = true,
        moto_tft = true,
        moto_round = true,
        moto_triumph = true,
        moto_retro = true,
        moto_matic = true,
        moto_pcx = true,
        ev_sport = true,
        ev_orb = true,
        ev_drive = true,
        ev_dual = true,
        ev_pcx = true,
        cycle_modern = true,
        cycle_computer = true,
        cycle_minimal = true,
        boat_modern = true,
        boat_minimal = true,
        air_analogue = true,
        air_digital = true,
    },

    SpeedoModelsByType = {
        car = {
            lfa = true,
            s2000 = true,
            vintage = true,
            miata = true,
        },
        ev = {
            ev_sport = true,
            ev_orb = true,
            ev_drive = true,
            ev_dual = true,
            ev_pcx = true,
        },
        bike = {
            moto_lcd = true,
            moto_tft = true,
            moto_round = true,
            moto_triumph = true,
            moto_retro = true,
            moto_matic = true,
            moto_pcx = true,
        },
        cycle = {
            cycle_modern = true,
            cycle_computer = true,
            cycle_minimal = true,
        },
        boat = {
            boat_modern = true,
            boat_minimal = true,
        },
        air = {
            air_analogue = true,
            air_digital = true,
        },
    },

    SpeedoVehicleTypes = {
        'car',
        'ev',
        'bike',
        'cycle',
        'boat',
        'air',
    },

    SpeedoFinishes = {
        default = true,
        dark = true,
        glass = true,
        light = true,
        carbon = true,
        brushed = true,
        frosted = true,
        neon = true,
        wood = true,
    },

    SpeedoNeedles = {
        default = true,
        slim = true,
        bold = true,
        glow = true,
    },

    SpeedoTicks = {
        all = true,
        major = true,
        none = true,
    },

    SpeedoFuelDisplays = {
        percent = true,
        range = true,
    },

    SpeedoTftThemes = {
        auto = true,
        day = true,
        night = true,
    },

    SpeedoNumFonts = {
        default = true,
        digital = true,
        wide = true,
        scifi = true,
        tech = true,
        racing = true,
        condensed = true,
        sport = true,
        poster = true,
        block = true,
        extended = true,
        rounded = true,
        mono = true,
        terminal = true,
        pixel = true,
    },

    Indicators = {
        'health',
        'armor',
        'hunger',
        'thirst',
        'stress',
        'stamina',
        'mic',
        'fuel',
    },

    StatusClusterItems = {
        'health',
        'armor',
        'hunger',
        'thirst',
        'stress',
        'stamina',
    },

    Clusters = {
        'status',
        'mic',
        'fuel',
        'stamina',
        'speedo',
        'telemetry',
        'podFuel',
        'podTemp',
        'playerInfo',
        'weapon',
        'compass',
        'compassFoot',
    },

    Limits = {
        ScaleMin = 0.6,
        ScaleMax = 1.6,
        OpacityMin = 0.2,
        OpacityMax = 1.0,
        ThresholdMin = 0,
        ThresholdMax = 100,
        GridSizeMin = 4,
        GridSizeMax = 40,
        MinimapWidthMin = 0.025,
        MinimapWidthMax = 0.45,
        MinimapHeightMin = 0.10,
        MinimapHeightMax = 0.32,
        MinimapRadiusMin = 0,
        MinimapRadiusMax = 24,
    },
}
