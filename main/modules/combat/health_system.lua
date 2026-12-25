-- ============================================================================
-- FUN MILITIA — Health System
-- Health, armor, damage, regen, burn, respawn
-- Port from health.ts
-- ============================================================================
local constants = require("main.modules.config.constants")
local HEALTH = constants.HEALTH

local M = {}

M.MAX_HEALTH      = HEALTH.MAX_HEALTH       -- 300
M.MAX_ARMOR       = HEALTH.MAX_ARMOR        -- 100
M.REGEN_DELAY     = HEALTH.REGEN_DELAY      -- 5.0
M.REGEN_RATE      = HEALTH.REGEN_RATE       -- 38
M.ARMOR_ABSORPTION = HEALTH.ARMOR_ABSORPTION -- 0.65
M.RESPAWN_TIME    = HEALTH.RESPAWN_TIME     -- 3.0

--- Per-frame health update for one player: regen + burn.
-- @param player  Player state table
-- @param dt      Delta time in seconds
function M.update(player, dt)
    if player.dead then return end

    -- Accumulate time since last damage for regen delay
    player.timeSinceDamage = (player.timeSinceDamage or 0) + dt

    -- Health regen after REGEN_DELAY seconds without taking damage
    if player.timeSinceDamage >= M.REGEN_DELAY and player.hp < M.MAX_HEALTH then
        player.hp = math.min(M.MAX_HEALTH, player.hp + M.REGEN_RATE * dt)
    end

    -- Burn timer damage (from flamethrower)
    if player.burnTimer and player.burnTimer > 0 then
        player.burnTimer = player.burnTimer - dt
        local killed = M.apply_damage(player, 12 * dt, player.lastBurnAttackerId or "", "Scorcher Burn")
        if killed then
            return true
        end
    end
    return false
end

--- Apply damage to a target, accounting for armor absorption.
-- @param target       Player state table
-- @param raw_amount   Damage before armor
-- @param attacker_id  Id of the attacking player (string)
-- @param weapon_name  Display name of the weapon
-- @return true if the target was killed, false otherwise
function M.apply_damage(target, raw_amount, attacker_id, weapon_name)
    if target.dead or raw_amount <= 0 then return false end

    target.timeSinceDamage = 0

    local remaining = raw_amount

    -- Armor absorbs 65 % of incoming damage
    if (target.armor or 0) > 0 then
        local absorbed = math.min(target.armor, remaining * M.ARMOR_ABSORPTION)
        target.armor = target.armor - absorbed
        remaining = remaining - absorbed
    end

    target.hp = target.hp - remaining
    target.lastHurtTime = socket and socket.gettime and (socket.gettime() * 1000) or os.clock() * 1000

    if target.hp <= 0 then
        target.hp = 0
        target.dead = true
        target.respawnTimer = M.RESPAWN_TIME
        target.deaths = (target.deaths or 0) + 1
        target.killedBy = attacker_id
        target.killedByWeapon = weapon_name or "Combat"
        return true -- eliminated
    end

    return false
end

return M
