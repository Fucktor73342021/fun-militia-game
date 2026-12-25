-- ============================================================================
-- FUN MILITIA — HUD System
-- In-game heads-up display rendering
-- ============================================================================
local constants = require("main.modules.config.constants")
local HEALTH = constants.HEALTH

local M = {}

--- Create HUD state
function M.new()
    return {
        -- Kill feed
        kill_feed = {},
        max_kill_feed = 5,

        -- Respawn overlay
        respawn_timer = 0,
        show_respawn = false,

        -- Score display
        show_scoreboard = false,

        -- Notifications
        notifications = {},

        -- UI element references (set by the GUI)
        nodes = {},
    }
end

--- Add a kill to the feed
function M.add_kill(hud, killer_name, victim_name, weapon)
    hud.kill_feed[#hud.kill_feed + 1] = {
        killer = killer_name,
        victim = victim_name,
        weapon = weapon,
        time = 4.0, -- seconds to display
    }
    while #hud.kill_feed > hud.max_kill_feed do
        table.remove(hud.kill_feed, 1)
    end
end

--- Add a notification
function M.add_notification(hud, text, duration)
    hud.notifications[#hud.notifications + 1] = {
        text = text,
        time = duration or 3.0,
    }
end

--- Update HUD state
function M.update(hud, player, match_state, dt)
    -- Update kill feed timers
    for i = #hud.kill_feed, 1, -1 do
        hud.kill_feed[i].time = hud.kill_feed[i].time - dt
        if hud.kill_feed[i].time <= 0 then
            table.remove(hud.kill_feed, i)
        end
    end

    -- Update notifications
    for i = #hud.notifications, 1, -1 do
        hud.notifications[i].time = hud.notifications[i].time - dt
        if hud.notifications[i].time <= 0 then
            table.remove(hud.notifications, i)
        end
    end

    -- Respawn overlay
    if player and player.dead then
        hud.show_respawn = true
        hud.respawn_timer = player.respawnTimer or 0
    else
        hud.show_respawn = false
    end
end

--- Get HUD render data
function M.get_render_data(hud, player, match_state, inventory_sys)
    if not player then
        return { visible = false }
    end

    local active_weapon_id = ""
    local weapon_name = ""
    local clip = 0
    local reserve = 0

    if player.inventory then
        local slot = player.inventory.slots[player.inventory.activeSlot]
        if slot then
            active_weapon_id = slot.id
            clip = slot.clip
            reserve = slot.reserve
            local w_def = constants.WEAPON_CATALOG[slot.id]
            weapon_name = w_def and w_def.name or slot.id
        end
    end

    local grenades = player.inventory and player.inventory.grenades or { frag = 0, gas = 0, emp = 0 }
    local selected_grenade = player.inventory and player.inventory.selectedGrenade or "frag"

    -- Format match timer
    local time_remaining = match_state and match_state.timeRemaining or 0
    local minutes = math.floor(time_remaining / 60)
    local seconds = math.floor(time_remaining % 60)
    local timer_text = string.format("%d:%02d", minutes, seconds)

    return {
        visible = true,

        -- Health
        hp = math.floor(player.hp or 0),
        max_hp = HEALTH.MAX_HEALTH,
        hp_pct = (player.hp or 0) / HEALTH.MAX_HEALTH,

        -- Armor
        armor = math.floor(player.armor or 0),
        max_armor = HEALTH.MAX_ARMOR,
        armor_pct = (player.armor or 0) / HEALTH.MAX_ARMOR,

        -- Fuel
        fuel = math.floor(player.fuel or 0),
        fuel_pct = (player.fuel or 0) / 100,

        -- Weapon
        weapon_name = weapon_name,
        weapon_id = active_weapon_id,
        clip = clip,
        reserve = reserve,
        reloading = player.reloading or false,

        -- Grenades
        grenades = grenades,
        selected_grenade = selected_grenade,

        -- Score
        kills = player.kills or 0,
        deaths = player.deaths or 0,

        -- Match
        timer_text = timer_text,
        mode = match_state and match_state.mode or "ffa",
        team_scores = match_state and match_state.teamScores or { alpha = 0, bravo = 0 },

        -- Kill feed
        kill_feed = hud.kill_feed,

        -- Respawn
        show_respawn = hud.show_respawn,
        respawn_timer = hud.respawn_timer,

        -- Notifications
        notifications = hud.notifications,
    }
end

return M
