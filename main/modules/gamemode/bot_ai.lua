-- ============================================================================
-- FUN MILITIA — Bot AI Controller
-- Port from bot-manager.ts
-- ============================================================================
local M = {}

local TURN_RATES = {
    recruit = 5.5,
    veteran = 9.5,
    commando = 14.0
}

--- Create a new bot AI manager
function M.new(difficulty)
    return {
        difficulty = difficulty or "veteran"
    }
end

--- Compute bot input for one frame
function M.compute_input(bot_mgr, bot, all_players, game_mode, dt)
    local input = {
        moveX = 0,
        moveY = 0,
        jetpack = false,
        crouch = false,
        fire = false,
        melee = false,
        cookingGrenade = false,
        reload = false,
        swapWeapon = false,
        aimAngle = bot.aimAngle or 0,
        pickup = false,
        seq = 0
    }

    if bot.dead then return input end

    -- Find nearest live enemy
    local nearest_enemy = nil
    local min_dist = math.huge

    for _, other in ipairs(all_players) do
        if other.id ~= bot.id and not other.dead then
            local is_teammate = (game_mode == "tdm" and other.team == bot.team)
            if not is_teammate then
                local dx = other.x - bot.x
                local dy = other.y - bot.y
                local d = math.sqrt(dx * dx + dy * dy)
                if d < min_dist then
                    min_dist = d
                    nearest_enemy = other
                end
            end
        end
    end

    -- AI think timer for strafing direction changes
    bot.aiThinkTimer = (bot.aiThinkTimer or 0) - dt
    if bot.aiThinkTimer <= 0 then
        bot.aiThinkTimer = 0.25 + math.random() * 0.25
        bot.aiStrafeDir = math.random() < 0.5 and -1 or 1
    end

    if nearest_enemy then
        local dx = nearest_enemy.x - bot.x
        local dy = nearest_enemy.y - bot.y
        local target_angle = math.atan2(dy, dx)

        -- Smooth aim tracking
        local turn_rate = TURN_RATES[bot_mgr.difficulty] or TURN_RATES.veteran
        local diff = math.atan2(
            math.sin(target_angle - bot.aimAngle),
            math.cos(target_angle - bot.aimAngle)
        )
        bot.aimAngle = bot.aimAngle + diff * math.min(1, dt * turn_rate)
        input.aimAngle = bot.aimAngle

        -- Horizontal chase or tactical spacing
        if math.abs(dx) > 260 then
            input.moveX = dx > 0 and 1 or -1
        elseif math.abs(dx) < 110 then
            input.moveX = dx > 0 and -1 or 1
        else
            input.moveX = bot.aiStrafeDir or 1
        end

        -- Vertical jetpack engagement
        if dy < -55 and bot.fuel > 18 then
            input.jetpack = true
        elseif bot.touchingWall and bot.fuel > 12 then
            input.jetpack = true
        end

        -- Melee if ultra-close
        if min_dist < 62 then
            input.melee = true
        end

        -- Throw grenade occasionally at medium range
        if min_dist > 180 and min_dist < 520 and math.random() < 0.008 then
            input.cookingGrenade = true
        end

        -- Fire weapon when within effective sight range
        if min_dist < 1050 then
            input.fire = true
        end

        -- Auto-reload when low on ammo
        if bot.inventory then
            local slot = bot.inventory.slots[bot.inventory.activeSlot]
            if slot and slot.clip <= 0 and slot.reserve > 0 then
                input.reload = true
            end
        end
    else
        input.moveX = bot.aiStrafeDir or 1
    end

    -- Try to pick up nearby weapons
    input.pickup = math.random() < 0.02

    return input
end

return M
