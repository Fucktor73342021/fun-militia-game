-- ============================================================================
-- FUN MILITIA — Physics Controller
-- Faithful port from the original TypeScript PhysicsController
-- ============================================================================
local constants = require("main.modules.config.constants")
local PHY = constants.PHYSICS

local M = {}

-- ---------------------------------------------------------------------------
-- Terrain surface helpers (linear interpolation along polyline points)
-- ---------------------------------------------------------------------------

--- Get the top-surface Y at position `x` by linearly interpolating along
--- the landmass topPts polyline. Returns nil if x is outside the polyline.
---@param lm table  landmass with .topPts (array of {x, y} pairs)
---@param x  number world-x position
---@return number|nil
function M.get_slope_surface_y(lm, x)
    local pts = lm.topPts
    if not pts or #pts < 2 then return nil end
    if x < pts[1].x or x > pts[#pts].x then return nil end

    for i = 1, #pts - 1 do
        local x1, y1 = pts[i].x, pts[i].y
        local x2, y2 = pts[i + 1].x, pts[i + 1].y
        if x >= x1 and x <= x2 then
            local t = (x2 == x1) and 0 or (x - x1) / (x2 - x1)
            return y1 + t * (y2 - y1)
        end
    end
    return nil
end

--- Clamped top-surface Y for edge/wall collisions when player center is outside [minX, maxX].
function M.get_slope_surface_y_clamped(lm, x)
    local pts = lm.topPts
    if not pts or #pts < 1 then return lm.minY or lm.y or 6200 end
    local cx = math.max(pts[1].x, math.min(pts[#pts].x, x))
    return M.get_slope_surface_y(lm, cx) or pts[1].y
end

--- Get the bottom-surface Y at position `x` by linearly interpolating along
--- the landmass botPts polyline. Falls back to sensible defaults when
--- botPts is absent.
---@param lm table  landmass with optional .botPts, .isGround, .minY/.y, .depth
---@param x  number world-x position
---@return number
function M.get_bottom_surface_y(lm, x)
    if lm.isGround then return 7400 end

    local pts = lm.botPts
    if not pts or #pts < 2 then
        return (lm.minY or lm.y) + (lm.depth or 170)
    end

    -- Clamp x into the botPts range
    local cx = math.max(pts[1].x, math.min(pts[#pts].x, x))

    for i = 1, #pts - 1 do
        local x1, y1 = pts[i].x, pts[i].y
        local x2, y2 = pts[i + 1].x, pts[i + 1].y
        if cx >= x1 and cx <= x2 then
            local t = (x2 == x1) and 0 or (cx - x1) / (x2 - x1)
            return y1 + t * (y2 - y1)
        end
    end
    return pts[#pts].y
end

-- ---------------------------------------------------------------------------
-- AABB overlap test  (origin-corner, width/height convention)
-- ---------------------------------------------------------------------------

--- Returns true when two axis-aligned bounding boxes overlap.
---@return boolean
function M.aabb_overlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
end

-- ---------------------------------------------------------------------------
-- Main physics step  (direct port of stepSingle)
-- ---------------------------------------------------------------------------

--- Advance a single player's physics by `dt` seconds.
---@param p     table  PlayerState (mutated in-place)
---@param input table  PlayerInput for this tick
---@param dt    number delta time in seconds
---@param map   table  GameMap with .landmasses, .width, .height
function M.step_player_physics(p, input, dt, map)
    local halfW = PHY.PLAYER_HALF_W
    local halfH = p.crouching and PHY.PLAYER_HALF_H_CROUCH or PHY.PLAYER_HALF_H_STAND

    -- Crouching: only when grounded and not jetpacking
    p.crouching = (input.crouch and p.grounded and not input.jetpack) and true or false

    -- Recalculate halfH after crouching state change
    halfH = p.crouching and PHY.PLAYER_HALF_H_CROUCH or PHY.PLAYER_HALF_H_STAND

    -- ---- Horizontal movement ------------------------------------------------
    local targetSpeed = p.crouching and PHY.CROUCH_SPEED or PHY.MAX_RUN_SPEED
    local desiredVx = input.moveX * targetSpeed
    local response = p.grounded and PHY.GROUND_RESPONSE or PHY.AIR_RESPONSE
    p.vx = p.vx + (desiredVx - p.vx) * math.min(1, dt * response)

    -- ---- Gravity ------------------------------------------------------------
    if not p.grounded and not p.jetpacking then
        p.vy = p.vy + PHY.GRAVITY * dt
        if p.vy > PHY.MAX_FALL_SPEED then
            p.vy = PHY.MAX_FALL_SPEED
        end
    end

    -- ---- Wall slide ---------------------------------------------------------
    if p.touchingWall and p.vy > PHY.WALL_SLIDE_SPEED then
        p.vy = PHY.WALL_SLIDE_SPEED
    end

    -- ---- Jump (initial lift-off) --------------------------------------------
    if input.jetpack and p.grounded and not p.jetpacking and p.fuel > 0.5 then
        p.vy = PHY.JUMP_VELOCITY
        p.grounded = false
    end

    -- ---- Integrate position -------------------------------------------------
    p.x = p.x + p.vx * dt
    p.y = p.y + p.vy * dt

    -- ---- Collision against landmasses ---------------------------------------
    p.grounded = false
    p.touchingWall = false

    for _, lm in ipairs(map.landmasses) do
        -- Broad phase
        if p.x + halfW >= lm.minX and p.x - halfW <= lm.maxX then
            local surfaceY = M.get_slope_surface_y(lm, p.x)
            if surfaceY then
                local bottomY = M.get_bottom_surface_y(lm, p.x)
                local feetY = p.y + halfH
                local headY = p.y - halfH

                -- Ground collision (player feet vs top surface)
                if feetY >= surfaceY and feetY <= surfaceY + 45 and p.vy >= -5 then
                    p.y = surfaceY - halfH
                    p.vy = 0
                    p.grounded = true
                -- Ceiling collision (player head vs bottom surface)
                elseif headY <= bottomY and headY >= bottomY - 35 and p.vy < 0 then
                    p.y = bottomY + halfH
                    if p.vy < 0 then p.vy = 0 end
                end
            end

            -- Wall collision (use clamped surface so edges outside [minX, maxX] still stop the player)
            local wallSurfY = M.get_slope_surface_y_clamped(lm, p.x)
            local wallBotY = M.get_bottom_surface_y(lm, p.x)
            if p.y + halfH > wallSurfY + 5 and p.y - halfH < wallBotY - 5 then
                -- Left wall
                if p.x + halfW > lm.minX and p.x < lm.minX and p.vx > 0 then
                    p.x = lm.minX - halfW
                    p.vx = 0
                    p.touchingWall = true
                end
                -- Right wall
                if p.x - halfW < lm.maxX and p.x > lm.maxX and p.vx < 0 then
                    p.x = lm.maxX + halfW
                    p.vx = 0
                    p.touchingWall = true
                end
            end
        end
    end

    -- ---- World boundaries ---------------------------------------------------
    if p.x < halfW then
        p.x = halfW
        p.vx = 0
        p.touchingWall = true
    end
    if p.x > map.width - halfW then
        p.x = map.width - halfW
        p.vx = 0
        p.touchingWall = true
    end
    if p.y < -200 then
        p.y = -200
        p.vy = 0
    end
    if p.y > map.height + 200 then
        -- Fell off map — death
        p.hp = 0
        p.dead = true
        p.respawnTimer = 3.0
        p.deaths = (p.deaths or 0) + 1
    end
end

return M
