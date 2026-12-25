-- ============================================================================
-- FUN MILITIA — Weapon Controller
-- Per-frame weapon fire / reload logic
-- Port from weapons.ts
-- ============================================================================
local constants = require("main.modules.config.constants")
local WEAPON_CATALOG = constants.WEAPON_CATALOG

local M = {}

local bullet_id_counter = 0

local math_cos = math.cos
local math_sin = math.sin
local math_random = math.random

--- Generate a unique bullet id string.
local function next_bullet_id()
    bullet_id_counter = bullet_id_counter + 1
    return "b_" .. bullet_id_counter
end

--- Per-frame weapon update for a single player.
-- @param player        Player state table
-- @param input         Input table for this frame (fire, reload, swapWeapon …)
-- @param dt            Delta time in seconds
-- @param now_ms        Current time in milliseconds
-- @param inventory_sys Inventory system module (for swap / active slot)
-- @param players       Array of all player states
-- @param bullets       Array to append new bullet tables to
-- @param on_kill       Optional callback(killer, victim, weapon_name)
function M.update(player, input, dt, now_ms, inventory_sys, players, bullets, on_kill)
    if player.dead then return end

    local slot = inventory_sys.get_active_weapon_slot(player)
    local w_def = WEAPON_CATALOG[slot.id]
    if not w_def then return end

    -- ----------------------------------------------------------------
    -- Reload handling
    -- ----------------------------------------------------------------
    if player.reloading then
        player.reloadTimer = player.reloadTimer - dt * 1000
        if player.reloadTimer <= 0 then
            local needed = w_def.magSize - slot.clip
            local taken = math.min(needed, slot.reserve)
            slot.clip = slot.clip + taken
            slot.reserve = slot.reserve - taken
            player.reloading = false
        end
        return -- can't do anything else while reloading
    end

    -- Manual reload request
    if input.reload and slot.clip < w_def.magSize and slot.reserve > 0 and not player.reloading then
        player.reloading = true
        player.reloadTimer = w_def.reloadMs
        return
    end

    -- Auto-reload on empty clip
    if slot.clip <= 0 and slot.reserve > 0 and not player.reloading then
        player.reloading = true
        player.reloadTimer = w_def.reloadMs
        return
    end

    -- ----------------------------------------------------------------
    -- Weapon swap
    -- ----------------------------------------------------------------
    if input.swapWeapon then
        inventory_sys.swap_weapon(player)
        return
    end

    -- ----------------------------------------------------------------
    -- Fire weapon
    -- ----------------------------------------------------------------
    if input.fire and slot.clip > 0 then
        local last_fire = player.lastFireTime or 0
        local time_since = now_ms - last_fire
        if time_since >= w_def.fireRateMs then
            player.lastFireTime = now_ms
            slot.clip = slot.clip - 1
            player.muzzleFlashTimer = 80

            for _ = 1, w_def.pellets do
                local spread_angle = player.aimAngle + (math_random() - 0.5) * w_def.spread * 2

                local bx = player.x + math_cos(player.aimAngle) * 28
                local by = player.y - 6 + math_sin(player.aimAngle) * 28
                local bvx = math_cos(spread_angle) * w_def.speed
                local bvy = math_sin(spread_angle) * w_def.speed

                local bullet = {
                    id           = next_bullet_id(),
                    x            = bx,
                    y            = by,
                    vx           = bvx,
                    vy           = bvy,
                    ownerId      = player.id,
                    weaponId     = w_def.id,
                    damage       = w_def.damage,
                    headMult     = w_def.headMult,
                    range        = w_def.range,
                    distTraveled = 0,
                    isFlame      = w_def.flame or false,
                    bounces      = w_def.bounces and 0 or nil,
                    maxBounces   = w_def.bounces,
                    explosiveRadius = w_def.explosiveRadius,
                    life         = w_def.flame and 0.35 or nil,
                    active       = true
                }
                bullets[#bullets + 1] = bullet
            end
        end
    end

    -- ----------------------------------------------------------------
    -- Muzzle flash countdown
    -- ----------------------------------------------------------------
    if player.muzzleFlashTimer and player.muzzleFlashTimer > 0 then
        player.muzzleFlashTimer = player.muzzleFlashTimer - dt * 1000
    end
end

return M
