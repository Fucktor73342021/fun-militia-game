-- ============================================================================
-- FUN MILITIA — Melee System
-- Melee attack with range check, cooldown, knockback, damage
-- Port from weapons.ts (melee section)
-- ============================================================================
local constants = require("main.modules.config.constants")
local MELEE = constants.MELEE

local M = {}

local math_cos   = math.cos
local math_sin   = math.sin
local math_sqrt  = math.sqrt
local math_atan2 = math.atan2

--- Attempt a melee attack from the given player against all other players.
-- Call once per frame when input.melee is pressed and cooldown has elapsed.
-- @param player          Attacking player state table
-- @param players         Array of all player states
-- @param health_system   Health system module (with apply_damage)
-- @param on_kill_callback Optional callback(killer, victim, weapon_name)
function M.try_melee(player, players, health_system, on_kill_callback)
    if player.dead then return end

    -- Cooldown check (450 ms)
    if (player.meleeAnimTimer or 0) > 0 then return end

    player.meleeAnimTimer = MELEE.COOLDOWN_MS  -- 450

    for i = 1, #players do
        local target = players[i]
        if target.id ~= player.id and not target.dead then
            local dx = target.x - player.x
            local dy = target.y - player.y
            local dist = math_sqrt(dx * dx + dy * dy)

            if dist < MELEE.RANGE then  -- 60 units
                -- Knockback
                local angle = math_atan2(dy, dx)
                target.vx = (target.vx or 0) + math_cos(angle) * MELEE.KNOCKBACK          -- 320
                target.vy = (target.vy or 0) + math_sin(angle) * MELEE.KNOCKBACK * 0.6 - 100

                -- Damage: 48
                local killed = health_system.apply_damage(target, MELEE.DAMAGE, player.id, "Melee")
                if killed and on_kill_callback then
                    on_kill_callback(player, target, "Melee")
                end
            end
        end
    end
end

--- Tick down the melee cooldown timer (call every frame).
-- @param player  Player state table
-- @param dt      Delta time in seconds
function M.update_cooldown(player, dt)
    if player.meleeAnimTimer and player.meleeAnimTimer > 0 then
        player.meleeAnimTimer = player.meleeAnimTimer - dt * 1000
    end
end

return M
