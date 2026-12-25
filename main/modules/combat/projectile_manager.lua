-- ============================================================================
-- FUN MILITIA — Projectile Manager
-- Bullets, grenades, gas clouds, explosions
-- Port from projectiles.ts
-- ============================================================================
local constants = require("main.modules.config.constants")
local WEAPON_CATALOG = constants.WEAPON_CATALOG
local GRENADES       = constants.GRENADES
local PHYSICS        = constants.PHYSICS

local M = {}

-- ============================================================================
-- State containers
-- ============================================================================
M.bullets    = {}   -- active bullet pool
M.grenades   = {}   -- in-flight grenades
M.gas_clouds = {}   -- active gas clouds
M.explosions = {}   -- visual explosion markers

-- External references set by init()
local health_sys   = nil
local physics_ctrl = nil
local on_kill_cb   = nil

local grenade_id_counter = 0

local math_cos   = math.cos
local math_sin   = math.sin
local math_abs   = math.abs
local math_min   = math.min
local math_max   = math.max
local math_sqrt  = math.sqrt
local math_atan2 = math.atan2

-- ============================================================================
-- Object pool helpers (reuse bullet tables to avoid GC churn)
-- ============================================================================
local bullet_pool = {}

local function acquire_bullet()
    local n = #bullet_pool
    if n > 0 then
        local b = bullet_pool[n]
        bullet_pool[n] = nil
        return b
    end
    return {}
end

local function release_bullet(b)
    bullet_pool[#bullet_pool + 1] = b
end

-- ============================================================================
-- Init — supply external systems
-- ============================================================================
--- Initialise the projectile manager with external dependencies.
-- @param hs         health_system module
-- @param pc         physics controller module (for terrain queries)
-- @param kill_cb    optional on_kill(killer, victim, weapon_name) callback
function M.init(hs, pc, kill_cb)
    health_sys   = hs
    physics_ctrl = pc
    on_kill_cb   = kill_cb
end

-- ============================================================================
-- Grenade spawning
-- ============================================================================
--- Spawn a grenade from a player.
-- @param player    Player state table
-- @param gtype     "frag" | "gas" | "emp"
-- @param cook_time Seconds the grenade was cooked
function M.spawn_grenade(player, gtype, cook_time)
    grenade_id_counter = grenade_id_counter + 1
    local speed = GRENADES.THROW_SPEED
    local angle = player.aimAngle

    M.grenades[#M.grenades + 1] = {
        id          = "g_" .. grenade_id_counter,
        x           = player.x + math_cos(angle) * 24,
        y           = player.y - 6 + math_sin(angle) * 24,
        vx          = math_cos(angle) * speed + player.vx * 0.3,
        vy          = math_sin(angle) * speed - 80 + player.vy * 0.2,
        type        = gtype,
        ownerId     = player.id,
        fuseTimer   = math_max(0, GRENADES.FUSE_TIME - cook_time),
        cookTime    = cook_time,
        bounceCount = 0,
        grounded    = false
    }
end

-- ============================================================================
-- Main update
-- ============================================================================
--- Update all projectiles for one frame.
-- @param dt       Delta time in seconds
-- @param players  Array of all player states
-- @param map      Map table with .landmasses array
function M.update(dt, players, map)
    M._update_bullets(dt, players, map)
    M._update_grenades(dt, players, map)
    M._update_gas_clouds(dt, players)
    M._update_explosions(dt)
end

-- ============================================================================
-- Explosion helper (shared by bullets + grenades)
-- ============================================================================
local function create_explosion(x, y, radius, damage, owner_id, players, weapon_name)
    M.explosions[#M.explosions + 1] = { x = x, y = y, radius = radius, life = 0.5, maxLife = 0.5 }

    for i = 1, #players do
        local target = players[i]
        if not target.dead then
            local dx = target.x - x
            local dy = target.y - y
            local dist = math_sqrt(dx * dx + dy * dy)
            if dist < radius then
                local falloff = 1 - (dist / radius)
                local dmg = damage * falloff

                -- Explosion knockback
                local angle = math_atan2(dy, dx)
                target.vx = target.vx + math_cos(angle) * 350 * falloff
                target.vy = target.vy + math_sin(angle) * 350 * falloff - 200 * falloff

                local attacker = nil
                for j = 1, #players do
                    if players[j].id == owner_id then attacker = players[j]; break end
                end

                local killed = health_sys.apply_damage(target, dmg, owner_id, weapon_name)
                if attacker then
                    attacker.damageDealt = (attacker.damageDealt or 0) + dmg
                end
                if killed and on_kill_cb and attacker then
                    on_kill_cb(attacker, target, weapon_name)
                end
            end
        end
    end
end

-- ============================================================================
-- Bullet update
-- ============================================================================
function M._update_bullets(dt, players, map)
    local kept = 0
    local bullets = M.bullets
    local count = #bullets

    for i = 1, count do
        local b = bullets[i]
        local remove = false

        -- Movement
        b.x = b.x + b.vx * dt
        b.y = b.y + b.vy * dt
        local dx = b.vx * dt
        local dy = b.vy * dt
        b.distTraveled = b.distTraveled + math_sqrt(dx * dx + dy * dy)

        -- Flame particles: gravity + decay
        if b.isFlame then
            b.vy = b.vy + 180 * dt
            b.life = (b.life or 0.35) - dt
            if b.life <= 0 then remove = true end
        end

        -- Range check
        if not remove and b.distTraveled >= b.range then
            if b.explosiveRadius then
                create_explosion(b.x, b.y, b.explosiveRadius, b.damage, b.ownerId, players, "Rocket")
            end
            remove = true
        end

        -- Terrain collision
        if not remove and map and map.landmasses then
            for li = 1, #map.landmasses do
                local lm = map.landmasses[li]
                if b.x >= lm.minX and b.x <= lm.maxX then
                    local surfY = physics_ctrl.get_slope_surface_y(lm, b.x)
                    if surfY then
                        local botY = physics_ctrl.get_bottom_surface_y(lm, b.x)
                        if b.y >= surfY and b.y <= botY then
                            -- Bouncing projectile (sawgun)
                            if b.bounces ~= nil and b.maxBounces ~= nil and b.bounces < b.maxBounces then
                                b.bounces = b.bounces + 1
                                b.vy = -math_abs(b.vy) * 0.7
                                b.vx = b.vx * 0.85
                            else
                                if b.explosiveRadius then
                                    create_explosion(b.x, b.y, b.explosiveRadius, b.damage, b.ownerId, players, "Rocket")
                                end
                                remove = true
                            end
                            break
                        end
                    end
                end
            end
        end

        -- Player hit detection
        if not remove then
            for pi = 1, #players do
                local target = players[pi]
                if target.id ~= b.ownerId and not target.dead then
                    local halfW = PHYSICS.PLAYER_HALF_W
                    local halfH = target.crouching and PHYSICS.PLAYER_HALF_H_CROUCH or PHYSICS.PLAYER_HALF_H_STAND

                    if b.x >= target.x - halfW and b.x <= target.x + halfW and
                       b.y >= target.y - halfH and b.y <= target.y + halfH then

                        -- Headshot: upper 30 % of body
                        local is_headshot = b.y < target.y - halfH * 0.4
                        local dmg = is_headshot and (b.damage * b.headMult) or b.damage

                        if b.explosiveRadius then
                            local wname = WEAPON_CATALOG[b.weaponId] and WEAPON_CATALOG[b.weaponId].name or "Explosive"
                            create_explosion(b.x, b.y, b.explosiveRadius, b.damage, b.ownerId, players, wname)
                        else
                            -- Flamethrower burn effect
                            if b.isFlame then
                                target.burnTimer = math_max(target.burnTimer or 0, 1.5)
                                target.lastBurnAttackerId = b.ownerId
                            end

                            local attacker = nil
                            for j = 1, #players do
                                if players[j].id == b.ownerId then attacker = players[j]; break end
                            end
                            local weapon_name = WEAPON_CATALOG[b.weaponId] and WEAPON_CATALOG[b.weaponId].name or "Unknown"
                            local killed = health_sys.apply_damage(target, dmg, b.ownerId, weapon_name)
                            if attacker then
                                attacker.damageDealt = (attacker.damageDealt or 0) + dmg
                            end
                            if killed and on_kill_cb and attacker then
                                on_kill_cb(attacker, target, weapon_name)
                            end
                        end

                        remove = true
                        break
                    end
                end
            end
        end

        -- Keep or pool
        if remove then
            release_bullet(b)
        else
            kept = kept + 1
            bullets[kept] = b
        end
    end

    -- Trim the array
    for i = kept + 1, count do
        bullets[i] = nil
    end
end

-- ============================================================================
-- Grenade update
-- ============================================================================
function M._update_grenades(dt, players, map)
    local kept = 0
    local grenades = M.grenades
    local count = #grenades

    for i = 1, count do
        local g = grenades[i]
        local remove = false

        -- Grenade gravity (680)
        g.vy = g.vy + 680 * dt
        g.x = g.x + g.vx * dt
        g.y = g.y + g.vy * dt

        -- Terrain bounce
        if map and map.landmasses then
            for li = 1, #map.landmasses do
                local lm = map.landmasses[li]
                if g.x >= lm.minX and g.x <= lm.maxX then
                    local surfY = physics_ctrl.get_slope_surface_y(lm, g.x)
                    if surfY and g.y >= surfY - 8 then
                        g.y = surfY - 8
                        g.vy = -math_abs(g.vy) * GRENADES.BOUNCE_DAMPING
                        g.vx = g.vx * 0.7
                        g.grounded = math_abs(g.vy) < 30
                        g.bounceCount = g.bounceCount + 1
                    end
                end
            end
        end

        -- Fuse countdown
        g.fuseTimer = g.fuseTimer - dt
        if g.fuseTimer <= 0 then
            if g.type == "frag" then
                create_explosion(g.x, g.y, GRENADES.FRAG_RADIUS, GRENADES.FRAG_DAMAGE, g.ownerId, players, "Frag Grenade")

            elseif g.type == "gas" then
                M.gas_clouds[#M.gas_clouds + 1] = {
                    x       = g.x,
                    y       = g.y,
                    radius  = GRENADES.GAS_RADIUS,
                    life    = GRENADES.GAS_DURATION,
                    maxLife = GRENADES.GAS_DURATION,
                    ownerId = g.ownerId
                }

            elseif g.type == "emp" then
                -- EMP: disable jetpack, drain fuel, set emp timer
                for pi = 1, #players do
                    local target = players[pi]
                    if not target.dead then
                        local ddx = target.x - g.x
                        local ddy = target.y - g.y
                        local dist = math_sqrt(ddx * ddx + ddy * ddy)
                        if dist < GRENADES.EMP_RADIUS then
                            target.empTimer = GRENADES.EMP_DISABLE_TIME
                            target.jetpacking = false
                            target.fuel = math_max(0, (target.fuel or 0) - 30)
                        end
                    end
                end
                M.explosions[#M.explosions + 1] = {
                    x = g.x, y = g.y,
                    radius = GRENADES.EMP_RADIUS,
                    life = 0.4, maxLife = 0.4
                }
            end
            remove = true
        end

        if remove then
            -- nothing to pool for grenades
        else
            kept = kept + 1
            grenades[kept] = g
        end
    end

    for i = kept + 1, count do
        grenades[i] = nil
    end
end

-- ============================================================================
-- Gas cloud update
-- ============================================================================
function M._update_gas_clouds(dt, players)
    local kept = 0
    local clouds = M.gas_clouds
    local count = #clouds

    for i = 1, count do
        local cloud = clouds[i]
        cloud.life = cloud.life - dt

        -- Damage players inside gas
        for pi = 1, #players do
            local target = players[pi]
            if not target.dead then
                local dx = target.x - cloud.x
                local dy = target.y - cloud.y
                local dist = math_sqrt(dx * dx + dy * dy)
                if dist < cloud.radius then
                    local dmg = GRENADES.GAS_DPS * dt
                    local attacker = nil
                    for j = 1, #players do
                        if players[j].id == cloud.ownerId then attacker = players[j]; break end
                    end
                    if attacker then
                        attacker.damageDealt = (attacker.damageDealt or 0) + dmg
                    end
                    local killed = health_sys.apply_damage(target, dmg, cloud.ownerId, "Gas Grenade")
                    if killed and on_kill_cb and attacker then
                        on_kill_cb(attacker, target, "Gas Grenade")
                    end
                end
            end
        end

        if cloud.life > 0 then
            kept = kept + 1
            clouds[kept] = cloud
        end
    end

    for i = kept + 1, count do
        clouds[i] = nil
    end
end

-- ============================================================================
-- Explosion visual lifetime update
-- ============================================================================
function M._update_explosions(dt)
    local kept = 0
    local explosions = M.explosions
    local count = #explosions

    for i = 1, count do
        local e = explosions[i]
        e.life = e.life - dt
        if e.life > 0 then
            kept = kept + 1
            explosions[kept] = e
        end
    end

    for i = kept + 1, count do
        explosions[i] = nil
    end
end

return M
