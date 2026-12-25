-- ============================================================================
-- FUN MILITIA — Player Renderer
-- Draws player characters, weapons, jetpack effects, muzzle flashes
-- Uses Defold's msg.post for sprite/label manipulation
-- ============================================================================
local constants = require("main.modules.config.constants")
local PHYSICS = constants.PHYSICS

local M = {}

-- Color string to Defold vector4 conversion
local color_cache = {}
local function hex_to_color(hex)
    if color_cache[hex] then return color_cache[hex] end
    hex = hex:gsub("#", "")
    local r = tonumber(hex:sub(1, 2), 16) / 255
    local g = tonumber(hex:sub(3, 4), 16) / 255
    local b = tonumber(hex:sub(5, 6), 16) / 255
    local c = vmath.vector4(r, g, b, 1.0)
    color_cache[hex] = c
    return c
end

--- Get render data for a player (position, rotation, scale, etc.)
function M.get_player_visual(player, anim_data, quality_level)
    if not player then return nil end

    local result = {
        -- Position
        x = player.x,
        y = player.y,

        -- Body
        facing = anim_data and anim_data.facing or 1,
        body_tilt = anim_data and anim_data.body_tilt or 0,
        body_color = hex_to_color(player.color or "#f59e0b"),
        alpha = player.dead and 0.3 or 1.0,

        -- Scale (landing squash)
        scale_x = 1.0,
        scale_y = 1.0,

        -- Weapon
        weapon_id = "",
        aim_angle = player.aimAngle or 0,
        weapon_recoil = anim_data and anim_data.weapon_recoil or 0,
        show_muzzle_flash = anim_data and anim_data.muzzle_flash_alpha > 0.1,

        -- Jetpack
        show_exhaust = anim_data and anim_data.exhaust_intensity > 0.1,
        exhaust_intensity = anim_data and anim_data.exhaust_intensity or 0,

        -- Aerial flip
        flip_rotation = anim_data and anim_data.flip_rotation or 0,

        -- Damage flash
        damage_flash = anim_data and anim_data.damage_flash or 0,

        -- Leg animation phase
        leg_phase = anim_data and anim_data.leg_phase or 0,

        -- State for sprite selection
        anim_state = anim_data and anim_data.state or "idle",

        -- Death
        death_rotation = anim_data and anim_data.death_rotation or 0,
        is_dead = player.dead,

        -- Info
        name = player.name,
        is_bot = player.isBot,
        team = player.team,
    }

    -- Landing squash/stretch
    if anim_data and anim_data.landing_squash > 0 then
        local squash = anim_data.landing_squash / 0.15
        result.scale_x = 1.0 + squash * 0.15
        result.scale_y = 1.0 - squash * 0.12
    end

    -- Get active weapon for rendering
    if player.inventory then
        local slot = player.inventory.slots[player.inventory.activeSlot]
        if slot then
            result.weapon_id = slot.id
        end
    end

    return result
end

--- Get render data for all bullets
function M.get_bullet_visuals(bullets, quality_level)
    local visuals = {}
    for _, b in ipairs(bullets) do
        local v = {
            x = b.x,
            y = b.y,
            is_flame = b.isFlame,
            weapon_id = b.weaponId,
        }

        -- Bullet trail direction
        local speed = math.sqrt(b.vx * b.vx + b.vy * b.vy)
        if speed > 0 then
            v.angle = math.atan2(b.vy, b.vx)
            v.trail_length = math.min(20, speed * 0.012)
        else
            v.angle = 0
            v.trail_length = 4
        end

        -- Flame particles are larger and orange
        if b.isFlame then
            v.size = 6 + math.random() * 4
            v.color = vmath.vector4(1.0, 0.5 + math.random() * 0.3, 0.1, 0.7 + (b.life or 0) * 0.8)
        else
            v.size = 3
            local w_def = constants.WEAPON_CATALOG[b.weaponId]
            v.color = w_def and hex_to_color(w_def.color or "#ffffff") or vmath.vector4(1, 1, 0.7, 1)
        end

        visuals[#visuals + 1] = v
    end
    return visuals
end

--- Get render data for explosions
function M.get_explosion_visuals(explosions)
    local visuals = {}
    for _, e in ipairs(explosions) do
        local progress = 1.0 - (e.life / e.maxLife)
        visuals[#visuals + 1] = {
            x = e.x,
            y = e.y,
            radius = e.radius * (0.3 + progress * 0.7),
            alpha = 1.0 - progress,
            progress = progress,
        }
    end
    return visuals
end

--- Get render data for gas clouds
function M.get_gas_cloud_visuals(gas_clouds)
    local visuals = {}
    for _, c in ipairs(gas_clouds) do
        local alpha = math.min(0.4, c.life / c.maxLife * 0.4)
        visuals[#visuals + 1] = {
            x = c.x,
            y = c.y,
            radius = c.radius,
            alpha = alpha,
        }
    end
    return visuals
end

--- Get render data for grenades
function M.get_grenade_visuals(grenades)
    local visuals = {}
    for _, g in ipairs(grenades) do
        visuals[#visuals + 1] = {
            x = g.x,
            y = g.y,
            type = g.type,
            fuse_pct = g.fuseTimer / constants.GRENADES.FUSE_TIME,
            grounded = g.grounded,
        }
    end
    return visuals
end

--- Get render data for pickups
function M.get_pickup_visuals(pickups)
    local visuals = {}
    for _, pk in ipairs(pickups) do
        if pk.active then
            visuals[#visuals + 1] = {
                x = pk.x,
                y = pk.y,
                type = pk.type,
                weapon_id = pk.weaponId,
                bob_offset = math.sin(os.clock() * 3 + pk.x * 0.01) * 4,
            }
        end
    end
    return visuals
end

--- Get render data for terrain/map backgrounds
function M.get_terrain_render_data(map, camera_x, camera_y, view_w, view_h, quality_level)
    if not map then return {} end

    local visible_landmasses = {}
    local margin = 200

    for _, lm in ipairs(map.landmasses) do
        -- Frustum culling
        if lm.maxX >= camera_x - view_w * 0.5 - margin and
           lm.minX <= camera_x + view_w * 0.5 + margin then
            visible_landmasses[#visible_landmasses + 1] = {
                topPts = lm.topPts,
                botPts = lm.botPts,
                isGround = lm.isGround,
                depth = lm.depth,
                minX = lm.minX,
                maxX = lm.maxX,
                minY = lm.minY,
                maxY = lm.maxY,
                hasSurfaceRocks = lm.hasSurfaceRocks and quality_level >= 2,
            }
        end
    end

    return visible_landmasses
end

--- Generate parallax background layer data
function M.get_parallax_layers(camera_x, camera_y, map_width, quality_level)
    local layers = {}

    -- Layer 1: Far mountains (slowest parallax)
    layers[#layers + 1] = {
        name = "far_mountains",
        parallax_x = 0.1,
        parallax_y = 0.05,
        offset_x = camera_x * 0.1,
        offset_y = camera_y * 0.05,
        z = -0.9,
        color = vmath.vector4(0.12, 0.15, 0.25, 1.0),
    }

    -- Layer 2: Mid mountains
    layers[#layers + 1] = {
        name = "mid_mountains",
        parallax_x = 0.25,
        parallax_y = 0.1,
        offset_x = camera_x * 0.25,
        offset_y = camera_y * 0.1,
        z = -0.8,
        color = vmath.vector4(0.18, 0.22, 0.32, 1.0),
    }

    -- Layer 3: Near mountains / hills
    if quality_level >= 2 then
        layers[#layers + 1] = {
            name = "near_hills",
            parallax_x = 0.45,
            parallax_y = 0.2,
            offset_x = camera_x * 0.45,
            offset_y = camera_y * 0.2,
            z = -0.7,
            color = vmath.vector4(0.22, 0.28, 0.38, 1.0),
        }
    end

    -- Layer 4: Foreground decorations (quality HIGH only)
    if quality_level >= 3 then
        layers[#layers + 1] = {
            name = "foreground_decor",
            parallax_x = 0.6,
            parallax_y = 0.3,
            offset_x = camera_x * 0.6,
            offset_y = camera_y * 0.3,
            z = -0.5,
            color = vmath.vector4(0.28, 0.33, 0.42, 1.0),
        }
    end

    return layers
end

return M
