-- ============================================================================
-- FUN MILITIA — Core Simulation Tick
-- Runs the game loop: physics, jetpack, weapons, projectiles, pickups, match
-- Equivalent to simulation.ts — runs identically on server and client
-- ============================================================================
local constants = require("main.modules.config.constants")
local physics_controller = require("main.modules.physics.physics_controller")
local jetpack_controller = require("main.modules.physics.jetpack_controller")
local health_system = require("main.modules.combat.health_system")
local melee_system = require("main.modules.combat.melee_system")
local inventory_system = require("main.modules.weapons.inventory_system")
local weapon_controller = require("main.modules.weapons.weapon_controller")
local projectile_manager = require("main.modules.combat.projectile_manager")
local pickup_system = require("main.modules.pickups.pickup_system")

local WEAPON_CATALOG = constants.WEAPON_CATALOG
local HEALTH = constants.HEALTH
local MATCH = constants.MATCH
local GRENADES = constants.GRENADES

local M = {}

--- Create a new simulation instance
-- @param callbacks Table with optional callbacks: on_kill, on_pickup, on_match_end, on_grenade_thrown
-- @return simulation instance
function M.new(callbacks)
    local sim = {
        callbacks = callbacks or {},
        tick = 0,
    }

    -- Initialize projectile manager
    projectile_manager.init(health_system, physics_controller, callbacks and callbacks.on_kill or nil)

    return sim
end

--- Default neutral input (no buttons pressed)
function M.default_input()
    return {
        seq = 0,
        moveX = 0,
        moveY = 0,
        jetpack = false,
        crouch = false,
        fire = false,
        melee = false,
        cookingGrenade = false,
        reload = false,
        swapWeapon = false,
        aimAngle = 0,
        cycleGrenade = false,
        pickup = false
    }
end

--- Create a full player state table
function M.create_player_state(id, name, color, hat, preset, x, y, team, is_bot)
    local inv = inventory_system.create_initial_inventory(preset)
    return {
        id = id,
        name = name,
        color = color,
        hat = hat,
        avatar = nil,
        preset = preset,
        x = x,
        y = y,
        vx = 0,
        vy = 0,
        aimAngle = 0,
        hp = HEALTH.MAX_HEALTH,
        maxHp = HEALTH.MAX_HEALTH,
        armor = 50,
        fuel = 100,
        grounded = false,
        crouching = false,
        jetpacking = false,
        touchingWall = false,
        dead = false,
        respawnTimer = 0,
        reloading = false,
        reloadTimer = 0,
        isCooking = false,
        cookElapsed = 0,
        empTimer = 0,
        burnTimer = 0,
        muzzleFlashTimer = 0,
        meleeAnimTimer = 0,
        kills = 0,
        deaths = 0,
        damageDealt = 0,
        lives = MATCH.SURVIVAL_LIVES,
        maxLives = MATCH.SURVIVAL_LIVES,
        eliminated = false,
        team = team,
        ping = 0,
        inventory = inv,
        fuelIdleTimer = 0,
        timeSinceDamage = 0,
        lastHurtTime = 0,
        lastFireTime = 0,
        isBot = is_bot or false,
        aiThinkTimer = 0,
        aiStrafeDir = 1,
    }
end

--- Respawn a player at a random spawn point
function M.respawn_player(player, map)
    local spawn = map.spawns[math.random(#map.spawns)]
    player.x = spawn.x
    player.y = spawn.y - 32
    player.vx = 0
    player.vy = 0
    player.hp = HEALTH.MAX_HEALTH
    player.armor = 50
    player.fuel = 100
    player.dead = false
    player.respawnTimer = 0
    player.reloading = false
    player.reloadTimer = 0
    player.empTimer = 0
    player.burnTimer = 0
    player.grounded = false
    player.crouching = false
    player.jetpacking = false
    player.isCooking = false
    player.cookElapsed = 0
    player.meleeAnimTimer = 0

    -- Refill ammo
    for slot_idx = 0, 1 do
        local slot = player.inventory.slots[slot_idx]
        if slot then
            local w_def = WEAPON_CATALOG[slot.id]
            if w_def then
                slot.clip = w_def.magSize
                slot.reserve = w_def.reserveMax
            end
        end
    end
    player.inventory.grenades = { frag = 2, gas = 1, emp = 1 }
    player.inventory.selectedGrenade = "frag"
end

--- Main simulation step
-- @param sim Simulation instance from M.new()
-- @param players Array of player state tables
-- @param inputs Map of player_id -> input table
-- @param pickups Array of pickup objects
-- @param match_state Match state table {mode, timeRemaining, killLimit, teamScores}
-- @param map Map data table
-- @param dt Fixed delta time
-- @param now_ms Current time in milliseconds
function M.step(sim, players, inputs, pickups, match_state, map, dt, now_ms)
    sim.tick = sim.tick + 1

    -- Update each player
    for _, p in ipairs(players) do
        if p.dead then
            p.respawnTimer = p.respawnTimer - dt
            if p.respawnTimer <= 0 and not p.eliminated then
                M.respawn_player(p, map)
            end
        else
            local input = inputs[p.id] or M.default_input()

            -- Update aim angle from input
            p.aimAngle = input.aimAngle or p.aimAngle

            -- Jetpack (EMP disabling handled inside jetpack_controller)
            jetpack_controller.update(p, input, dt)

            -- Physics
            physics_controller.step_player_physics(p, input, dt, map)

            -- Health regen & burn damage
            local burn_killed = health_system.update(p, dt)
            if burn_killed and sim.callbacks.on_kill and p.killedBy then
                for _, attacker in ipairs(players) do
                    if attacker.id == p.killedBy then
                        sim.callbacks.on_kill(attacker, p, p.killedByWeapon or "Scorcher Burn")
                        break
                    end
                end
            end

            -- Melee cooldown tick
            melee_system.update_cooldown(p, dt)

            -- Melee attack
            if input.melee then
                melee_system.try_melee(p, players, health_system, sim.callbacks.on_kill)
            end

            -- Grenade cycling
            if input.cycleGrenade then
                inventory_system.cycle_grenade(p)
            end

            -- Grenade cooking
            if input.cookingGrenade then
                local g_type = p.inventory.selectedGrenade or "frag"
                local g_count = p.inventory.grenades and p.inventory.grenades[g_type] or 0
                if g_count > 0 then
                    if not p.isCooking then
                        p.isCooking = true
                        p.cookElapsed = 0
                    end
                    p.cookElapsed = p.cookElapsed + dt
                end
            end

            -- Handle grenade release
            if not input.cookingGrenade and p.isCooking then
                local g_type = p.inventory.selectedGrenade or "frag"
                local g_count = p.inventory.grenades and p.inventory.grenades[g_type] or 0
                if g_count > 0 then
                    projectile_manager.spawn_grenade(p, g_type, p.cookElapsed)
                    p.inventory.grenades[g_type] = g_count - 1
                    if sim.callbacks.on_grenade_thrown then
                        sim.callbacks.on_grenade_thrown(p, g_type, p.cookElapsed)
                    end
                end
                p.isCooking = false
                p.cookElapsed = 0
            end

            -- Weapons (fire, reload, swap)
            weapon_controller.update(p, input, dt, now_ms,
                inventory_system, players,
                projectile_manager.bullets, sim.callbacks.on_kill)

            -- Pickup collection
            if input.pickup then
                pickup_system.try_pickup(p, pickups, inventory_system, sim.callbacks)
            end
        end
    end

    -- Update projectiles (bullets, grenades, gas, explosions)
    projectile_manager.update(dt, players, map)

    -- Update pickups (dropped weapon physics, respawn timers)
    pickup_system.update(pickups, map, dt, physics_controller)

    -- Match timer
    if match_state.mode ~= "practice" then
        match_state.timeRemaining = match_state.timeRemaining - dt
        if match_state.timeRemaining <= 0 then
            match_state.timeRemaining = 0
            M.end_match_by_time(sim, players, match_state)
        end
    end
end

--- End match when timer runs out
function M.end_match_by_time(sim, players, match_state)
    local winner = ""
    if match_state.mode == "tdm" then
        local alpha = match_state.teamScores.alpha
        local bravo = match_state.teamScores.bravo
        if alpha > bravo then
            winner = "ALPHA TEAM WINS!"
        elseif bravo > alpha then
            winner = "BRAVO TEAM WINS!"
        else
            winner = "DRAW!"
        end
    elseif match_state.mode == "survival" then
        local alive = {}
        for _, p in ipairs(players) do
            if not p.eliminated then alive[#alive + 1] = p end
        end
        if #alive == 1 then
            winner = alive[1].name .. " SURVIVES!"
        else
            winner = "TIME UP!"
        end
    else
        -- FFA: sort by kills
        local sorted = {}
        for _, p in ipairs(players) do sorted[#sorted + 1] = p end
        table.sort(sorted, function(a, b) return a.kills > b.kills end)
        local top = sorted[1]
        winner = (top and top.name or "Nobody") .. " wins with " .. (top and top.kills or 0) .. " kills!"
    end

    if sim.callbacks.on_match_end then
        sim.callbacks.on_match_end(winner)
    end
end

return M
