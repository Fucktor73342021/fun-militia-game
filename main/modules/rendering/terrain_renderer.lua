-- ============================================================================
-- FUN MILITIA — Terrain Renderer
-- Renders terrain, platforms, and decorative elements for each map
-- ============================================================================

local constants = require("main.modules.config.constants")
local map_data = require("main.modules.maps.map_data")

local M = {}

-- Cached terrain draw data per map
local terrain_cache = {}

--- Build draw data for a map's terrain.
-- Generates a list of rectangles representing terrain surfaces.
-- @param map_id The map identifier (e.g., "outpost")
-- @return Table of draw commands for the terrain
function M.build_terrain(map_id)
    if terrain_cache[map_id] then
        return terrain_cache[map_id]
    end

    local data = map_data.get_map(map_id)
    if not data then
        return {}
    end

    local draws = {}

    -- Render each landmass
    for _, landmass in ipairs(data.landmasses or {}) do
        local topPts = landmass.topPts
        if topPts and #topPts >= 2 then
            -- Base terrain color based on map theme
            local base_r, base_g, base_b = 0.22, 0.18, 0.14
            if data.id == "catacombs" then
                base_r, base_g, base_b = 0.15, 0.13, 0.18
            elseif data.id == "hightower" then
                base_r, base_g, base_b = 0.18, 0.20, 0.22
            end

            -- Use minX/maxX/minY/maxY from the landmass definition
            local min_x = landmass.minX
            local max_x = landmass.maxX
            local min_y = landmass.minY
            local max_y = landmass.maxY

            -- Create terrain quad
            table.insert(draws, {
                type = "terrain",
                x = (min_x + max_x) / 2,
                y = (min_y + max_y) / 2,
                w = max_x - min_x,
                h = max_y - min_y,
                z = 0.15,
                r = base_r,
                g = base_g,
                b = base_b,
                a = 1.0,
                is_ground = landmass.isGround or false,
            })

            -- Surface detail strip (grass/rock on top edge)
            if landmass.hasSurfaceRocks then
                table.insert(draws, {
                    type = "surface",
                    x = (min_x + max_x) / 2,
                    y = min_y + 2,
                    w = max_x - min_x,
                    h = 4,
                    z = 0.16,
                    r = base_r * 1.3,
                    g = base_g * 1.5,
                    b = base_b * 1.2,
                    a = 1.0,
                })
            end
        end
    end

    terrain_cache[map_id] = draws
    return draws
end

--- Get pre-built terrain draw data.
-- @param map_id Map identifier
-- @return Cached terrain draw data
function M.get_terrain(map_id)
    return terrain_cache[map_id] or M.build_terrain(map_id)
end

--- Clear terrain cache (call when switching maps).
function M.clear_cache()
    terrain_cache = {}
end

return M
