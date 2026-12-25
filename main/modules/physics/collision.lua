-- ============================================================================
-- FUN MILITIA — Collision Utilities
-- Shared helpers for AABB, point-in-landmass, circle-rect, and raycast tests
-- ============================================================================
local physics_ctrl = require("main.modules.physics.physics_controller")

local M = {}

-- ---------------------------------------------------------------------------
-- AABB overlap (origin-corner, width/height)
-- ---------------------------------------------------------------------------

--- Returns true when two axis-aligned bounding boxes overlap.
---@param ax number  left-x of box A
---@param ay number  top-y of box A
---@param aw number  width of box A
---@param ah number  height of box A
---@param bx number  left-x of box B
---@param by number  top-y of box B
---@param bw number  width of box B
---@param bh number  height of box B
---@return boolean
function M.aabb_overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
end

-- ---------------------------------------------------------------------------
-- Point-in-landmass
-- ---------------------------------------------------------------------------

--- Check whether world point (x, y) is inside a landmass.
--- "Inside" means between the top surface and bottom surface, and within
--- the horizontal span [minX, maxX].
---@param x  number
---@param y  number
---@param lm table  landmass
---@return boolean
function M.point_in_landmass(x, y, lm)
    if x < lm.minX or x > lm.maxX then return false end

    local surfaceY = physics_ctrl.get_slope_surface_y(lm, x)
    if not surfaceY then return false end

    local bottomY = physics_ctrl.get_bottom_surface_y(lm, x)
    return y >= surfaceY and y <= bottomY
end

-- ---------------------------------------------------------------------------
-- Circle-rect overlap  (for explosion radius checks)
-- ---------------------------------------------------------------------------

--- Returns true when a circle overlaps an axis-aligned rectangle.
--- Rectangle defined by top-left (rx, ry) and size (rw, rh).
---@param cx number  circle centre x
---@param cy number  circle centre y
---@param cr number  circle radius
---@param rx number  rect left-x
---@param ry number  rect top-y
---@param rw number  rect width
---@param rh number  rect height
---@return boolean
function M.circle_rect_overlap(cx, cy, cr, rx, ry, rw, rh)
    -- Find the closest point on the rect to the circle centre
    local closestX = math.max(rx, math.min(cx, rx + rw))
    local closestY = math.max(ry, math.min(cy, ry + rh))
    local dx = cx - closestX
    local dy = cy - closestY
    return (dx * dx + dy * dy) <= (cr * cr)
end

-- ---------------------------------------------------------------------------
-- Raycast against terrain
-- ---------------------------------------------------------------------------

--- Simple ray-march against all landmasses in the map.
--- Returns (hitX, hitY, landmass) on hit, or nil.
--- Uses a fixed step count (max 200 samples along the segment) for speed.
---@param x1  number  ray start x
---@param y1  number  ray start y
---@param x2  number  ray end x
---@param y2  number  ray end y
---@param map table   GameMap with .landmasses
---@return number|nil, number|nil, table|nil
function M.raycast_terrain(x1, y1, x2, y2, map)
    local dx = x2 - x1
    local dy = y2 - y1
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 0.001 then return nil end

    -- Step size: every ~8px or at most 200 steps
    local steps = math.min(200, math.ceil(dist / 8))
    local invSteps = 1 / steps

    for i = 0, steps do
        local t = i * invSteps
        local sx = x1 + dx * t
        local sy = y1 + dy * t

        for _, lm in ipairs(map.landmasses) do
            if sx >= lm.minX and sx <= lm.maxX then
                local surfaceY = physics_ctrl.get_slope_surface_y(lm, sx)
                if surfaceY then
                    local bottomY = physics_ctrl.get_bottom_surface_y(lm, sx)
                    if sy >= surfaceY and sy <= bottomY then
                        return sx, sy, lm
                    end
                end
            end
        end
    end

    return nil
end

return M
