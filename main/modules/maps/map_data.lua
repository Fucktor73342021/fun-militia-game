-- ============================================================================
-- FUN MILITIA — Map Definitions
-- 3 maps: outpost, catacombs, hightower
-- Each with terrain landmasses, spawn points, and pickup spawns
-- ============================================================================
local M = {}

-- ============================================================================
-- OUTPOST — Military base: flat areas with elevated platforms, guard towers
-- ============================================================================
M.outpost = {
    id = "outpost",
    name = "OUTPOST",
    width = 12000,
    height = 7000,

    spawns = {
        { x = 800,  y = 6100 },
        { x = 2400, y = 6100 },
        { x = 4000, y = 5400 },
        { x = 5500, y = 6100 },
        { x = 7000, y = 5000 },
        { x = 8500, y = 6100 },
        { x = 10000, y = 5400 },
        { x = 11200, y = 6100 }
    },

    landmasses = {
        -- Main ground
        {
            isGround = true,
            depth = 1200,
            topPts = {
                { x = 0,     y = 6200 },
                { x = 1600,  y = 6200 },
                { x = 2200,  y = 6150 },
                { x = 3400,  y = 6200 },
                { x = 5000,  y = 6200 },
                { x = 5800,  y = 6250 },
                { x = 7200,  y = 6200 },
                { x = 8400,  y = 6200 },
                { x = 9600,  y = 6150 },
                { x = 10800, y = 6200 },
                { x = 12000, y = 6200 }
            },
            minX = 0, maxX = 12000, minY = 6150, maxY = 7400,
            hasSurfaceRocks = true
        },
        -- Left guard tower base
        {
            isGround = false,
            depth = 60,
            topPts = {
                { x = 400,  y = 5500 },
                { x = 1200, y = 5500 }
            },
            botPts = {
                { x = 400,  y = 5560 },
                { x = 1200, y = 5560 }
            },
            minX = 400, maxX = 1200, minY = 5500, maxY = 5560,
            hasSurfaceRocks = false
        },
        -- Left guard tower top
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 500,  y = 4800 },
                { x = 1100, y = 4800 }
            },
            botPts = {
                { x = 500,  y = 4850 },
                { x = 1100, y = 4850 }
            },
            minX = 500, maxX = 1100, minY = 4800, maxY = 4850,
            hasSurfaceRocks = false
        },
        -- Central bunker platform (wide)
        {
            isGround = false,
            depth = 80,
            topPts = {
                { x = 3200, y = 5500 },
                { x = 4800, y = 5500 }
            },
            botPts = {
                { x = 3200, y = 5580 },
                { x = 4800, y = 5580 }
            },
            minX = 3200, maxX = 4800, minY = 5500, maxY = 5580,
            hasSurfaceRocks = true
        },
        -- Central elevated command post
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 3600, y = 4900 },
                { x = 4400, y = 4900 }
            },
            botPts = {
                { x = 3600, y = 4950 },
                { x = 4400, y = 4950 }
            },
            minX = 3600, maxX = 4400, minY = 4900, maxY = 4950,
            hasSurfaceRocks = false
        },
        -- Right watchtower platform
        {
            isGround = false,
            depth = 60,
            topPts = {
                { x = 6400, y = 5100 },
                { x = 7600, y = 5100 }
            },
            botPts = {
                { x = 6400, y = 5160 },
                { x = 7600, y = 5160 }
            },
            minX = 6400, maxX = 7600, minY = 5100, maxY = 5160,
            hasSurfaceRocks = false
        },
        -- Barracks platform left
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 8800, y = 5500 },
                { x = 10200, y = 5500 }
            },
            botPts = {
                { x = 8800, y = 5550 },
                { x = 10200, y = 5550 }
            },
            minX = 8800, maxX = 10200, minY = 5500, maxY = 5550,
            hasSurfaceRocks = true
        },
        -- Right guard tower top
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 10800, y = 4800 },
                { x = 11500, y = 4800 }
            },
            botPts = {
                { x = 10800, y = 4850 },
                { x = 11500, y = 4850 }
            },
            minX = 10800, maxX = 11500, minY = 4800, maxY = 4850,
            hasSurfaceRocks = false
        },
        -- Small ammo crate platform mid-left
        {
            isGround = false,
            depth = 40,
            topPts = {
                { x = 2000, y = 5800 },
                { x = 2800, y = 5800 }
            },
            botPts = {
                { x = 2000, y = 5840 },
                { x = 2800, y = 5840 }
            },
            minX = 2000, maxX = 2800, minY = 5800, maxY = 5840,
            hasSurfaceRocks = false
        },
        -- Sandbag ridge center-right
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 5600, y = 5800 },
                { x = 6200, y = 5750 },
                { x = 6800, y = 5800 }
            },
            botPts = {
                { x = 5600, y = 5850 },
                { x = 6200, y = 5800 },
                { x = 6800, y = 5850 }
            },
            minX = 5600, maxX = 6800, minY = 5750, maxY = 5850,
            hasSurfaceRocks = false
        }
    },

    pickupSpawns = {
        { x = 800,   y = 5440, type = "weapon",  weaponId = "shotgun" },
        { x = 4000,  y = 4840, type = "weapon",  weaponId = "sniper" },
        { x = 7000,  y = 5040, type = "weapon",  weaponId = "m4" },
        { x = 10500, y = 5440, type = "weapon",  weaponId = "rocket" },
        { x = 2400,  y = 6140, type = "health" },
        { x = 5500,  y = 6140, type = "health" },
        { x = 8500,  y = 6140, type = "armor" },
        { x = 3000,  y = 5440, type = "grenade" },
        { x = 9500,  y = 5440, type = "grenade" },
        { x = 6000,  y = 5690, type = "armor" }
    }
}

-- ============================================================================
-- CATACOMBS — Underground caves: stalactites, multiple levels, narrow passages
-- ============================================================================
M.catacombs = {
    id = "catacombs",
    name = "CATACOMBS",
    width = 12000,
    height = 7000,

    spawns = {
        { x = 600,   y = 6100 },
        { x = 2800,  y = 5200 },
        { x = 4200,  y = 6100 },
        { x = 5800,  y = 4400 },
        { x = 7200,  y = 5600 },
        { x = 8800,  y = 6100 },
        { x = 10200, y = 5200 },
        { x = 11400, y = 6100 }
    },

    landmasses = {
        -- Cave floor (uneven ground)
        {
            isGround = true,
            depth = 1200,
            topPts = {
                { x = 0,     y = 6200 },
                { x = 800,   y = 6200 },
                { x = 1400,  y = 6350 },
                { x = 2000,  y = 6200 },
                { x = 3000,  y = 6250 },
                { x = 3800,  y = 6100 },
                { x = 4600,  y = 6200 },
                { x = 5400,  y = 6300 },
                { x = 6200,  y = 6200 },
                { x = 7000,  y = 6150 },
                { x = 7800,  y = 6300 },
                { x = 8600,  y = 6200 },
                { x = 9400,  y = 6250 },
                { x = 10200, y = 6100 },
                { x = 11000, y = 6200 },
                { x = 12000, y = 6200 }
            },
            minX = 0, maxX = 12000, minY = 6100, maxY = 7400,
            hasSurfaceRocks = true
        },
        -- Left cave shelf (upper level)
        {
            isGround = false,
            depth = 70,
            topPts = {
                { x = 200,  y = 5300 },
                { x = 1000, y = 5250 },
                { x = 1800, y = 5300 }
            },
            botPts = {
                { x = 200,  y = 5370 },
                { x = 1000, y = 5320 },
                { x = 1800, y = 5370 }
            },
            minX = 200, maxX = 1800, minY = 5250, maxY = 5370,
            hasSurfaceRocks = true
        },
        -- Stalactite cluster left (hanging from ceiling - narrow)
        {
            isGround = false,
            depth = 600,
            topPts = {
                { x = 1500, y = 3200 },
                { x = 1700, y = 3200 }
            },
            botPts = {
                { x = 1550, y = 3800 },
                { x = 1650, y = 3800 }
            },
            minX = 1500, maxX = 1700, minY = 3200, maxY = 3800,
            hasSurfaceRocks = false
        },
        -- Mid-left cave bridge
        {
            isGround = false,
            depth = 60,
            topPts = {
                { x = 2200, y = 5300 },
                { x = 3400, y = 5300 }
            },
            botPts = {
                { x = 2200, y = 5360 },
                { x = 3400, y = 5360 }
            },
            minX = 2200, maxX = 3400, minY = 5300, maxY = 5360,
            hasSurfaceRocks = false
        },
        -- Central cavern upper platform
        {
            isGround = false,
            depth = 70,
            topPts = {
                { x = 4400, y = 4500 },
                { x = 5200, y = 4450 },
                { x = 6000, y = 4500 },
                { x = 6800, y = 4550 }
            },
            botPts = {
                { x = 4400, y = 4570 },
                { x = 5200, y = 4520 },
                { x = 6000, y = 4570 },
                { x = 6800, y = 4620 }
            },
            minX = 4400, maxX = 6800, minY = 4450, maxY = 4620,
            hasSurfaceRocks = true
        },
        -- Stalactite cluster center
        {
            isGround = false,
            depth = 500,
            topPts = {
                { x = 5400, y = 3000 },
                { x = 5700, y = 3000 }
            },
            botPts = {
                { x = 5450, y = 3500 },
                { x = 5650, y = 3500 }
            },
            minX = 5400, maxX = 5700, minY = 3000, maxY = 3500,
            hasSurfaceRocks = false
        },
        -- Mid-right narrow passage shelf
        {
            isGround = false,
            depth = 60,
            topPts = {
                { x = 6600, y = 5700 },
                { x = 7800, y = 5700 }
            },
            botPts = {
                { x = 6600, y = 5760 },
                { x = 7800, y = 5760 }
            },
            minX = 6600, maxX = 7800, minY = 5700, maxY = 5760,
            hasSurfaceRocks = false
        },
        -- Right cave upper shelf
        {
            isGround = false,
            depth = 70,
            topPts = {
                { x = 9600,  y = 5300 },
                { x = 10400, y = 5250 },
                { x = 11200, y = 5300 }
            },
            botPts = {
                { x = 9600,  y = 5370 },
                { x = 10400, y = 5320 },
                { x = 11200, y = 5370 }
            },
            minX = 9600, maxX = 11200, minY = 5250, maxY = 5370,
            hasSurfaceRocks = true
        },
        -- Stalactite cluster right
        {
            isGround = false,
            depth = 550,
            topPts = {
                { x = 9800,  y = 3100 },
                { x = 10100, y = 3100 }
            },
            botPts = {
                { x = 9850,  y = 3650 },
                { x = 10050, y = 3650 }
            },
            minX = 9800, maxX = 10100, minY = 3100, maxY = 3650,
            hasSurfaceRocks = false
        },
        -- Central cave pillar (ground stalagmite)
        {
            isGround = false,
            depth = 800,
            topPts = {
                { x = 3800, y = 5400 },
                { x = 4200, y = 5400 }
            },
            botPts = {
                { x = 3700, y = 6200 },
                { x = 4300, y = 6200 }
            },
            minX = 3700, maxX = 4300, minY = 5400, maxY = 6200,
            hasSurfaceRocks = false
        },
        -- Right narrow passage pillar
        {
            isGround = false,
            depth = 700,
            topPts = {
                { x = 8200, y = 5500 },
                { x = 8500, y = 5500 }
            },
            botPts = {
                { x = 8100, y = 6200 },
                { x = 8600, y = 6200 }
            },
            minX = 8100, maxX = 8600, minY = 5500, maxY = 6200,
            hasSurfaceRocks = false
        },
        -- Ceiling ledge far left (near top)
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 300,  y = 4200 },
                { x = 900,  y = 4200 }
            },
            botPts = {
                { x = 300,  y = 4250 },
                { x = 900,  y = 4250 }
            },
            minX = 300, maxX = 900, minY = 4200, maxY = 4250,
            hasSurfaceRocks = false
        }
    },

    pickupSpawns = {
        { x = 1000,  y = 5190, type = "weapon",  weaponId = "spas12" },
        { x = 5600,  y = 4390, type = "weapon",  weaponId = "tec9" },
        { x = 10400, y = 5190, type = "weapon",  weaponId = "flamethrower" },
        { x = 7200,  y = 5640, type = "weapon",  weaponId = "sawed_off" },
        { x = 2800,  y = 5240, type = "health" },
        { x = 8800,  y = 6140, type = "health" },
        { x = 600,   y = 6140, type = "armor" },
        { x = 5800,  y = 6240, type = "armor" },
        { x = 4200,  y = 6040, type = "grenade" },
        { x = 11400, y = 6140, type = "grenade" }
    }
}

-- ============================================================================
-- HIGHTOWER — Tall vertical map: many platforms at different heights, jetpack combat
-- ============================================================================
M.hightower = {
    id = "hightower",
    name = "HIGHTOWER",
    width = 12000,
    height = 7000,

    spawns = {
        { x = 1000, y = 6100 },
        { x = 3000, y = 5100 },
        { x = 5000, y = 4100 },
        { x = 7000, y = 3100 },
        { x = 9000, y = 4100 },
        { x = 11000, y = 5100 },
        { x = 6000, y = 2200 },
        { x = 4000, y = 6100 }
    },

    landmasses = {
        -- Ground level
        {
            isGround = true,
            depth = 1200,
            topPts = {
                { x = 0,     y = 6200 },
                { x = 2000,  y = 6200 },
                { x = 3000,  y = 6300 },
                { x = 4500,  y = 6200 },
                { x = 6000,  y = 6250 },
                { x = 7500,  y = 6200 },
                { x = 9000,  y = 6300 },
                { x = 10000, y = 6200 },
                { x = 12000, y = 6200 }
            },
            minX = 0, maxX = 12000, minY = 6200, maxY = 7400,
            hasSurfaceRocks = true
        },
        -- Level 1 left platform
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 400,  y = 5600 },
                { x = 1600, y = 5600 }
            },
            botPts = {
                { x = 400,  y = 5650 },
                { x = 1600, y = 5650 }
            },
            minX = 400, maxX = 1600, minY = 5600, maxY = 5650,
            hasSurfaceRocks = false
        },
        -- Level 1 right platform
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 10400, y = 5600 },
                { x = 11600, y = 5600 }
            },
            botPts = {
                { x = 10400, y = 5650 },
                { x = 11600, y = 5650 }
            },
            minX = 10400, maxX = 11600, minY = 5600, maxY = 5650,
            hasSurfaceRocks = false
        },
        -- Level 2 left-center
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 2200, y = 5200 },
                { x = 3800, y = 5200 }
            },
            botPts = {
                { x = 2200, y = 5250 },
                { x = 3800, y = 5250 }
            },
            minX = 2200, maxX = 3800, minY = 5200, maxY = 5250,
            hasSurfaceRocks = false
        },
        -- Level 2 right-center
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 8200,  y = 5200 },
                { x = 9800,  y = 5200 }
            },
            botPts = {
                { x = 8200,  y = 5250 },
                { x = 9800,  y = 5250 }
            },
            minX = 8200, maxX = 9800, minY = 5200, maxY = 5250,
            hasSurfaceRocks = false
        },
        -- Level 3 center-wide
        {
            isGround = false,
            depth = 60,
            topPts = {
                { x = 4200, y = 4700 },
                { x = 5400, y = 4650 },
                { x = 6600, y = 4650 },
                { x = 7800, y = 4700 }
            },
            botPts = {
                { x = 4200, y = 4760 },
                { x = 5400, y = 4710 },
                { x = 6600, y = 4710 },
                { x = 7800, y = 4760 }
            },
            minX = 4200, maxX = 7800, minY = 4650, maxY = 4760,
            hasSurfaceRocks = true
        },
        -- Level 4 left
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 1400, y = 4200 },
                { x = 2800, y = 4200 }
            },
            botPts = {
                { x = 1400, y = 4250 },
                { x = 2800, y = 4250 }
            },
            minX = 1400, maxX = 2800, minY = 4200, maxY = 4250,
            hasSurfaceRocks = false
        },
        -- Level 4 right
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 9200,  y = 4200 },
                { x = 10600, y = 4200 }
            },
            botPts = {
                { x = 9200,  y = 4250 },
                { x = 10600, y = 4250 }
            },
            minX = 9200, maxX = 10600, minY = 4200, maxY = 4250,
            hasSurfaceRocks = false
        },
        -- Level 5 center small
        {
            isGround = false,
            depth = 50,
            topPts = {
                { x = 5200, y = 3700 },
                { x = 6800, y = 3700 }
            },
            botPts = {
                { x = 5200, y = 3750 },
                { x = 6800, y = 3750 }
            },
            minX = 5200, maxX = 6800, minY = 3700, maxY = 3750,
            hasSurfaceRocks = false
        },
        -- Level 6 left perch
        {
            isGround = false,
            depth = 45,
            topPts = {
                { x = 3200, y = 3200 },
                { x = 4400, y = 3200 }
            },
            botPts = {
                { x = 3200, y = 3245 },
                { x = 4400, y = 3245 }
            },
            minX = 3200, maxX = 4400, minY = 3200, maxY = 3245,
            hasSurfaceRocks = false
        },
        -- Level 6 right perch
        {
            isGround = false,
            depth = 45,
            topPts = {
                { x = 7600, y = 3200 },
                { x = 8800, y = 3200 }
            },
            botPts = {
                { x = 7600, y = 3245 },
                { x = 8800, y = 3245 }
            },
            minX = 7600, maxX = 8800, minY = 3200, maxY = 3245,
            hasSurfaceRocks = false
        },
        -- The Hightower — top platform (the crown)
        {
            isGround = false,
            depth = 55,
            topPts = {
                { x = 5000, y = 2300 },
                { x = 5800, y = 2250 },
                { x = 6200, y = 2250 },
                { x = 7000, y = 2300 }
            },
            botPts = {
                { x = 5000, y = 2355 },
                { x = 5800, y = 2305 },
                { x = 6200, y = 2305 },
                { x = 7000, y = 2355 }
            },
            minX = 5000, maxX = 7000, minY = 2250, maxY = 2355,
            hasSurfaceRocks = true
        },
        -- Floating small platform mid-left
        {
            isGround = false,
            depth = 40,
            topPts = {
                { x = 600,  y = 4800 },
                { x = 1200, y = 4800 }
            },
            botPts = {
                { x = 600,  y = 4840 },
                { x = 1200, y = 4840 }
            },
            minX = 600, maxX = 1200, minY = 4800, maxY = 4840,
            hasSurfaceRocks = false
        },
        -- Floating small platform mid-right
        {
            isGround = false,
            depth = 40,
            topPts = {
                { x = 10800, y = 4800 },
                { x = 11400, y = 4800 }
            },
            botPts = {
                { x = 10800, y = 4840 },
                { x = 11400, y = 4840 }
            },
            minX = 10800, maxX = 11400, minY = 4800, maxY = 4840,
            hasSurfaceRocks = false
        },
        -- Central column base (ground stalagmite support for tower)
        {
            isGround = false,
            depth = 900,
            topPts = {
                { x = 5700, y = 5300 },
                { x = 6300, y = 5300 }
            },
            botPts = {
                { x = 5700, y = 6200 },
                { x = 6300, y = 6200 }
            },
            minX = 5700, maxX = 6300, minY = 5300, maxY = 6200,
            hasSurfaceRocks = false
        }
    },

    pickupSpawns = {
        { x = 6000,  y = 2190, type = "weapon",  weaponId = "m93ba" },
        { x = 3000,  y = 5140, type = "weapon",  weaponId = "tar21" },
        { x = 9000,  y = 5140, type = "weapon",  weaponId = "ak47" },
        { x = 1000,  y = 5540, type = "weapon",  weaponId = "sawgun" },
        { x = 5000,  y = 4590, type = "health" },
        { x = 7000,  y = 4590, type = "health" },
        { x = 2100,  y = 4140, type = "armor" },
        { x = 9900,  y = 4140, type = "armor" },
        { x = 6000,  y = 3640, type = "grenade" },
        { x = 11000, y = 5540, type = "grenade" }
    }
}

-- ============================================================================
-- Map lookup by id
-- ============================================================================
M.maps = {
    outpost   = M.outpost,
    catacombs = M.catacombs,
    hightower = M.hightower
}

function M.get_map(id)
    return M.maps[id] or M.outpost
end

function M.get_map_list()
    return { "outpost", "catacombs", "hightower" }
end

return M
