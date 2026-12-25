-- ============================================================================
-- FUN MILITIA — Game Constants
-- Direct port from the original TypeScript constants
-- ============================================================================
local M = {}

-- ============================================================================
-- WEAPON CATALOG
-- All weapon definitions with exact stats from the original game
-- ============================================================================
M.WEAPON_CATALOG = {
    deagle = {
        id = "deagle", name = "DESERT EAGLE", category = "Handguns", rarity = "Common",
        damage = 28, headMult = 1.5, fireRateMs = 220, auto = false,
        magSize = 15, reserveMax = 90, reloadMs = 1350, speed = 1260,
        spread = 0.03, pellets = 1, zoom = 1.35, range = 1050,
        sfx = "pistol"
    },
    revolver = {
        id = "revolver", name = "MAGNUM", category = "Handguns", rarity = "Common",
        damage = 42, headMult = 1.55, fireRateMs = 320, auto = false,
        magSize = 6, reserveMax = 48, reloadMs = 1400, speed = 1320,
        spread = 0.02, pellets = 1, zoom = 1.5, range = 1150,
        sfx = "pistol"
    },
    hunting_pistol = {
        id = "hunting_pistol", name = "HUNTING PISTOL", category = "Handguns", rarity = "Common",
        damage = 46, headMult = 1.6, fireRateMs = 280, auto = false,
        magSize = 9, reserveMax = 54, reloadMs = 1500, speed = 1480,
        spread = 0.01, pellets = 1, zoom = 1.85, range = 1400,
        laserSight = true, sfx = "pistol"
    },
    tec9 = {
        id = "tec9", name = "TEC-9", category = "SMGs", rarity = "Rare",
        damage = 17, headMult = 1.4, fireRateMs = 90, auto = true,
        magSize = 35, reserveMax = 175, reloadMs = 1500, speed = 1180,
        spread = 0.065, pellets = 1, zoom = 1.4, range = 920,
        sfx = "pistol"
    },
    uzi = {
        id = "uzi", name = "MINI UZI", category = "SMGs", rarity = "Common",
        damage = 15, headMult = 1.4, fireRateMs = 78, auto = true,
        magSize = 28, reserveMax = 140, reloadMs = 1450, speed = 1120,
        spread = 0.08, pellets = 1, zoom = 1.25, range = 850,
        sfx = "pistol"
    },
    mp5 = {
        id = "mp5", name = "MP5 TACTICAL", category = "SMGs", rarity = "Rare",
        damage = 20, headMult = 1.45, fireRateMs = 100, auto = true,
        magSize = 30, reserveMax = 150, reloadMs = 1550, speed = 1240,
        spread = 0.045, pellets = 1, zoom = 1.45, range = 1020,
        sfx = "rifle"
    },
    m4 = {
        id = "m4", name = "M4 CARBINE", category = "Rifles", rarity = "Rare",
        damage = 25, headMult = 1.5, fireRateMs = 115, auto = true,
        magSize = 30, reserveMax = 150, reloadMs = 1750, speed = 1440,
        spread = 0.032, pellets = 1, zoom = 1.7, range = 1380,
        sfx = "rifle"
    },
    ak47 = {
        id = "ak47", name = "AK-47", category = "Rifles", rarity = "Common",
        damage = 31, headMult = 1.55, fireRateMs = 140, auto = true,
        magSize = 30, reserveMax = 120, reloadMs = 1900, speed = 1390,
        spread = 0.05, pellets = 1, zoom = 1.5, range = 1320,
        sfx = "rifle"
    },
    tar21 = {
        id = "tar21", name = "TAR-21", category = "Rifles", rarity = "Epic",
        damage = 27, headMult = 1.55, fireRateMs = 102, auto = true,
        magSize = 32, reserveMax = 160, reloadMs = 1680, speed = 1480,
        spread = 0.026, pellets = 1, zoom = 1.75, range = 1420,
        sfx = "rifle"
    },
    shotgun = {
        id = "shotgun", name = "MOSSBERG 500", category = "Shotguns", rarity = "Common",
        damage = 17, headMult = 1.35, fireRateMs = 600, auto = false,
        magSize = 6, reserveMax = 36, reloadMs = 2050, speed = 1100,
        spread = 0.15, pellets = 7, zoom = 1.2, range = 640,
        sfx = "shotgun"
    },
    sawed_off = {
        id = "sawed_off", name = "SAWED-OFF", category = "Shotguns", rarity = "Rare",
        damage = 19, headMult = 1.35, fireRateMs = 480, auto = false,
        magSize = 4, reserveMax = 32, reloadMs = 1800, speed = 1040,
        spread = 0.20, pellets = 8, zoom = 1.15, range = 540,
        sfx = "shotgun"
    },
    spas12 = {
        id = "spas12", name = "SPAS-12", category = "Shotguns", rarity = "Epic",
        damage = 16, headMult = 1.35, fireRateMs = 390, auto = true,
        magSize = 8, reserveMax = 48, reloadMs = 2000, speed = 1140,
        spread = 0.13, pellets = 7, zoom = 1.25, range = 680,
        sfx = "shotgun"
    },
    sniper = {
        id = "sniper", name = "AWP SNIPER", category = "Snipers", rarity = "Rare",
        damage = 96, headMult = 1.65, fireRateMs = 920, auto = false,
        magSize = 5, reserveMax = 25, reloadMs = 2400, speed = 2280,
        spread = 0.003, pellets = 1, zoom = 2.35, range = 2250,
        laserSight = true, sfx = "sniper"
    },
    m93ba = {
        id = "m93ba", name = "M93BA HEAVY", category = "Snipers", rarity = "Epic",
        damage = 115, headMult = 1.75, fireRateMs = 1080, auto = false,
        magSize = 5, reserveMax = 25, reloadMs = 2550, speed = 2450,
        spread = 0.002, pellets = 1, zoom = 2.6, range = 2400,
        laserSight = true, sfx = "sniper"
    },
    rocket = {
        id = "rocket", name = "SMAW ROCKET", category = "Special", rarity = "Epic",
        damage = 130, headMult = 1.1, fireRateMs = 1120, auto = false,
        magSize = 3, reserveMax = 12, reloadMs = 2650, speed = 800,
        spread = 0.012, pellets = 1, zoom = 1.45, range = 1650,
        explosiveRadius = 140, sfx = "rocket"
    },
    sawgun = {
        id = "sawgun", name = "SAW GUN", category = "Special", rarity = "Epic",
        damage = 52, headMult = 1.35, fireRateMs = 360, auto = false,
        magSize = 8, reserveMax = 40, reloadMs = 2050, speed = 940,
        spread = 0.01, pellets = 1, zoom = 1.4, range = 1850,
        bounces = 3, sfx = "saw"
    },
    flamethrower = {
        id = "flamethrower", name = "FLAMETHROWER", category = "Special", rarity = "Rare",
        damage = 10, headMult = 1.1, fireRateMs = 52, auto = true,
        magSize = 60, reserveMax = 180, reloadMs = 2250, speed = 590,
        spread = 0.22, pellets = 2, zoom = 1.15, range = 370,
        flame = true, sfx = "flame"
    }
}

-- ============================================================================
-- LOADOUT PRESETS
-- ============================================================================
M.LOADOUT_PRESETS = {
    infantry = { primary = "m4", secondary = "uzi", frag = 2, gas = 1, emp = 1 },
    cqb      = { primary = "shotgun", secondary = "uzi", frag = 2, gas = 2, emp = 0 },
    sniper   = { primary = "sniper", secondary = "revolver", frag = 2, gas = 0, emp = 2 },
    heavy    = { primary = "rocket", secondary = "mp5", frag = 3, gas = 1, emp = 0 },
    saw      = { primary = "sawgun", secondary = "revolver", frag = 2, gas = 2, emp = 0 },
    pyro     = { primary = "flamethrower", secondary = "ak47", frag = 2, gas = 1, emp = 1 }
}

-- ============================================================================
-- PHYSICS CONSTANTS
-- ============================================================================
M.PHYSICS = {
    GRAVITY = 760,
    MAX_RUN_SPEED = 275,
    CROUCH_SPEED = 140,
    GROUND_RESPONSE = 18.0,
    AIR_RESPONSE = 11.5,
    PLAYER_HALF_W = 18,
    PLAYER_HALF_H_STAND = 30,
    PLAYER_HALF_H_CROUCH = 22,
    JUMP_VELOCITY = -420,
    WALL_SLIDE_SPEED = 95,
    MAX_FALL_SPEED = 850
}

-- ============================================================================
-- JETPACK CONSTANTS
-- ============================================================================
M.JETPACK = {
    MAX_FUEL = 100,
    BURN_RATE = 16,
    REGEN_RATE = 38,
    WALL_REGEN_RATE = 52,
    REGEN_DELAY = 0.65,
    MAX_ASCENT_VEL = -355
}

-- ============================================================================
-- HEALTH CONSTANTS
-- ============================================================================
M.HEALTH = {
    MAX_HEALTH = 300,
    MAX_ARMOR = 100,
    REGEN_DELAY = 5.0,
    REGEN_RATE = 38,
    ARMOR_ABSORPTION = 0.65,
    RESPAWN_TIME = 3.0
}

-- ============================================================================
-- MATCH CONSTANTS
-- ============================================================================
M.MATCH = {
    FFA_KILL_LIMIT = 15,
    TDM_KILL_LIMIT = 20,
    SURVIVAL_LIVES = 3,
    MATCH_TIME = 180,
    PRACTICE_TIME = 300,
    SERVER_TICK_RATE = 30,
    TICK_MS = 1000 / 30
}

-- ============================================================================
-- GRENADE CONSTANTS
-- ============================================================================
M.GRENADES = {
    COOK_TIME = 1.5,
    FUSE_TIME = 3.0,
    FRAG_DAMAGE = 140,
    FRAG_RADIUS = 120,
    GAS_DPS = 8,
    GAS_DURATION = 4.2,
    GAS_RADIUS = 100,
    EMP_DISABLE_TIME = 5.0,
    EMP_RADIUS = 130,
    THROW_SPEED = 620,
    BOUNCE_DAMPING = 0.45
}

-- ============================================================================
-- MELEE CONSTANTS
-- ============================================================================
M.MELEE = {
    DAMAGE = 48,
    RANGE = 60,
    COOLDOWN_MS = 450,
    KNOCKBACK = 320
}

-- ============================================================================
-- MAP DIMENSIONS
-- ============================================================================
M.MAP_WIDTH = 12000
M.MAP_HEIGHT = 7000

-- ============================================================================
-- BOT CALLSIGNS
-- ============================================================================
M.BOT_CALLSIGNS = {
    { name = "[BOT] Viper_X",    color = "#10b981", hat = "beret",   preset = "cqb" },
    { name = "[BOT] BlitzKrieg", color = "#38bdf8", hat = "goggles", preset = "sniper" },
    { name = "[BOT] PyroMania",  color = "#f43f5e", hat = "bandana", preset = "pyro" },
    { name = "[BOT] Nova_Six",   color = "#a855f7", hat = "helmet",  preset = "heavy" },
    { name = "[BOT] RazorBack",  color = "#eab308", hat = "buzzcut", preset = "saw" },
    { name = "[BOT] ShadowFox",  color = "#14b8a6", hat = "goggles", preset = "infantry" },
    { name = "[BOT] IronClad",   color = "#f97316", hat = "helmet",  preset = "heavy" }
}

-- ============================================================================
-- QUALITY LEVELS
-- ============================================================================
M.QUALITY = {
    LOW = 1,
    MEDIUM = 2,
    HIGH = 3
}

-- ============================================================================
-- NETWORK CONSTANTS
-- ============================================================================
M.NETWORK = {
    DEFAULT_PORT = 8080,
    MAX_PLAYERS_PER_ROOM = 8,
    HEARTBEAT_INTERVAL = 5.0,
    RECONNECT_TIMEOUT = 30.0,
    INTERPOLATION_DELAY = 0.1,   -- 100ms interpolation buffer
    INPUT_BUFFER_SIZE = 64
}

return M
