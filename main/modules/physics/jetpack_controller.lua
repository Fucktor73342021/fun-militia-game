-- ============================================================================
-- FUN MILITIA — Jetpack Controller
-- Faithful port from the original TypeScript JetpackController
-- ============================================================================
local constants = require("main.modules.config.constants")
local JET = constants.JETPACK

local M = {}

--- Update jetpack state for a single player.
--- Handles thrust, fuel burn, fuel regen, and EMP disable.
---@param p     table  PlayerState (mutated in-place)
---@param input table  PlayerInput for this tick
---@param dt    number delta time in seconds
function M.update(p, input, dt)
    -- ---- Compute intensity --------------------------------------------------
    local stickUpIntensity = 0
    if input.moveY < -0.22 then
        stickUpIntensity = math.min(1, (-input.moveY - 0.22) / 0.78)
    end

    local jetIntensity
    if input.jetpack then
        jetIntensity = math.max(0.85, stickUpIntensity)
    else
        jetIntensity = stickUpIntensity
    end

    -- ---- Thrust / regen decision --------------------------------------------
    if jetIntensity > 0.05 and p.fuel > 0.5 and (p.empTimer or 0) <= 0 then
        p.jetpacking = true
        p.grounded = false

        -- Smooth critically-damped vertical velocity control
        local targetVy = JET.MAX_ASCENT_VEL * jetIntensity
        p.vy = p.vy + (targetVy - p.vy) * math.min(1, dt * 10.5)

        -- Burn fuel
        p.fuel = math.max(0, p.fuel - JET.BURN_RATE * (0.5 + 0.5 * jetIntensity) * dt)

        p.fuelIdleTimer = 0
    else
        p.jetpacking = false

        -- Accumulate idle time for regen delay
        p.fuelIdleTimer = (p.fuelIdleTimer or 0) + dt

        if p.fuelIdleTimer >= JET.REGEN_DELAY and (p.empTimer or 0) <= 0 then
            local rate = (p.grounded or p.touchingWall) and JET.WALL_REGEN_RATE or JET.REGEN_RATE
            p.fuel = math.min(JET.MAX_FUEL, p.fuel + rate * dt)
        end
    end

    -- ---- EMP timer countdown ------------------------------------------------
    if (p.empTimer or 0) > 0 then
        p.empTimer = math.max(0, p.empTimer - dt)
    end
end

return M
