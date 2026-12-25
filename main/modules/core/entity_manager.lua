-- ============================================================================
-- FUN MILITIA — Entity Manager (Defold Y-Up Sync)
-- Syncs players (with articulated weapon, muzzle flash, jetpack flame, HP bar),
-- projectiles, grenades, gas clouds, explosions, and pickups in Y-up coordinates.
-- ============================================================================
local entity_manager = {}

local FACTORY_URLS = {
    player  = "/game_controller#player_factory",
    bullet  = "/game_controller#bullet_factory",
    grenade = "/game_controller#grenade_factory",
    pickup  = "/game_controller#pickup_factory",
}

local entities = {
    players    = {},
    bullets    = {},
    grenades   = {},
    pickups    = {},
    gas_clouds = {},
    explosions = {},
}

local map_height = 7000
local bullet_sprites = {}

local WEAPON_SPRITE_MAP = {
    deagle = "pistol", revolver = "pistol", hunting_pistol = "pistol",
    tec9 = "smg", uzi = "smg", mp5 = "smg",
    m4 = "rifle", ak47 = "rifle", tar21 = "rifle",
    shotgun = "shotgun", sawed_off = "shotgun", spas12 = "shotgun",
    sniper = "sniper", m93ba = "sniper",
    rocket = "rocket",
    sawgun = "sawgun",
    flamethrower = "flamethrower",
}

local function sim_y_to_render_y(sim_y)
    return map_height - sim_y
end

local function parse_hex_rgb(hex)
    if type(hex) ~= "string" then return 0.18, 0.80, 0.44 end
    local clean = hex:gsub("#", "")
    if #clean < 6 then return 0.18, 0.80, 0.44 end
    local r = tonumber(clean:sub(1, 2), 16) or 46
    local g = tonumber(clean:sub(3, 4), 16) or 204
    local b = tonumber(clean:sub(5, 6), 16) or 113
    return r / 255, g / 255, b / 255
end

local function weapon_rotation_for_aim(sim_aim)
    local cos_a = math.cos(sim_aim)
    local facing = cos_a >= 0 and 1 or -1
    local render_aim = -sim_aim
    if facing == 1 then
        return render_aim, false
    end
    local delta = render_aim > 0 and (render_aim - math.pi) or (render_aim + math.pi)
    return delta, true
end

function entity_manager.init()
    entity_manager.clear_all()
end

function entity_manager.set_map_height(h)
    map_height = h or 7000
end

function entity_manager.clear_all()
    for _, ent in pairs(entities.players) do
        pcall(go.delete, ent.go_id)
        if ent.weapon_go_id then pcall(go.delete, ent.weapon_go_id) end
        if ent.muzzle_go_id then pcall(go.delete, ent.muzzle_go_id) end
    end
    for _, pool_name in ipairs({ "bullets", "grenades", "pickups", "gas_clouds", "explosions" }) do
        for _, ent in pairs(entities[pool_name]) do
            pcall(go.delete, ent.go_id)
        end
        entities[pool_name] = {}
    end
    entities.players = {}
end

function entity_manager.sync(players, bullets, grenades, pickups, alpha, gas_clouds, explosions)
    entity_manager.sync_players(players or {}, alpha or 1.0)
    entity_manager.sync_projectiles(bullets or {}, "bullets", FACTORY_URLS.bullet, alpha or 1.0)
    entity_manager.sync_projectiles(grenades or {}, "grenades", FACTORY_URLS.grenade, alpha or 1.0)
    entity_manager.sync_gas_clouds(gas_clouds or {})
    entity_manager.sync_explosions(explosions or {})
    entity_manager.sync_pickups(pickups or {})
end

function entity_manager.sync_players(players, alpha)
    local seen = {}

    for id, state in pairs(players) do
        seen[id] = true
        local ent = entities.players[id]

        if not ent then
            local ry = sim_y_to_render_y(state.y)
            local pos = vmath.vector3(state.x, ry, 0.5)
            local ok_p, go_id = pcall(factory.create, FACTORY_URLS.player, pos)
            if ok_p and go_id then
                local weapon_go_id = nil
                local ok_w, wid = pcall(factory.create, FACTORY_URLS.bullet, vmath.vector3(state.x, ry, 0.53))
                if ok_w and wid then
                    weapon_go_id = wid
                    pcall(sprite.play_flipbook, msg.url(nil, wid, "sprite"), "rifle")
                end

                local muzzle_go_id = nil
                local ok_m, mid = pcall(factory.create, FACTORY_URLS.bullet, vmath.vector3(state.x, ry, 0.54))
                if ok_m and mid then
                    muzzle_go_id = mid
                    local ms = msg.url(nil, mid, "sprite")
                    pcall(sprite.play_flipbook, ms, "muzzle_flash")
                    pcall(go.set, ms, "tint", vmath.vector4(1, 0.9, 0.4, 0))
                end

                ent = {
                    go_id = go_id,
                    weapon_go_id = weapon_go_id,
                    muzzle_go_id = muzzle_go_id,
                    prev_x = state.x,
                    prev_y = state.y,
                    last_weapon_id = "",
                    leg_phase = 0,
                }
                entities.players[id] = ent

                local label_url = msg.url(nil, go_id, "name_label")
                pcall(label.set_text, label_url, state.name or "Player")
            end
        end

        if ent then
            local interp_x = ent.prev_x + (state.x - ent.prev_x) * alpha
            local interp_sim_y = ent.prev_y + (state.y - ent.prev_y) * alpha
            local render_y = sim_y_to_render_y(interp_sim_y)
            ent.prev_x = state.x
            ent.prev_y = state.y

            go.set_position(vmath.vector3(interp_x, render_y, 0.5), ent.go_id)

            local sim_aim = state.aimAngle or 0
            local facing = (math.cos(sim_aim) >= 0) and 1 or -1
            local hflip = (facing == -1)

            local body_url = msg.url(nil, ent.go_id, "body")
            local head_url = msg.url(nil, ent.go_id, "head")
            local leg_f_url = msg.url(nil, ent.go_id, "leg_front")
            local leg_b_url = msg.url(nil, ent.go_id, "leg_back")
            local flame_l_url = msg.url(nil, ent.go_id, "jetpack_flame_l")
            local flame_r_url = msg.url(nil, ent.go_id, "jetpack_flame_r")
            local hp_bg_url = msg.url(nil, ent.go_id, "hp_bg")
            local hp_fill_url = msg.url(nil, ent.go_id, "hp_fill")
            local name_url = msg.url(nil, ent.go_id, "name_label")

            pcall(sprite.set_hflip, body_url, hflip)
            pcall(sprite.set_hflip, head_url, hflip)
            pcall(sprite.set_hflip, leg_f_url, hflip)
            pcall(sprite.set_hflip, leg_b_url, hflip)

            -- Crouch squash and slight flight tilt
            local body_scale_y = state.crouching and 0.62 or 0.78
            pcall(go.set, body_url, "scale", vmath.vector3(0.78, body_scale_y, 1))
            local head_scale_y = state.crouching and 0.62 or 0.72
            pcall(go.set, head_url, "scale", vmath.vector3(0.72, head_scale_y, 1))

            -- Running leg stride scale pulse
            local vx = math.abs(state.vx or 0)
            if vx > 15 and state.grounded then
                ent.leg_phase = ent.leg_phase + 0.32
                local stride = math.sin(ent.leg_phase) * 0.16
                pcall(go.set, leg_f_url, "scale", vmath.vector3(0.62 + stride, 0.62, 1))
                pcall(go.set, leg_b_url, "scale", vmath.vector3(0.62 - stride, 0.62, 1))
            else
                pcall(go.set, leg_f_url, "scale", vmath.vector3(0.62, 0.62, 1))
                pcall(go.set, leg_b_url, "scale", vmath.vector3(0.62, 0.62, 1))
            end

            -- Base color (team in TDM, custom avatar color in FFA/Survival)
            local tr, tg, tb = 0.20, 0.78, 0.45
            if state.team == "bravo" then
                tr, tg, tb = 0.25, 0.55, 1.0
            elseif state.team == "alpha" and state.color then
                tr, tg, tb = parse_hex_rgb(state.color)
            elseif state.color then
                tr, tg, tb = parse_hex_rgb(state.color)
            end

            local weapon_spr = ent.weapon_go_id and msg.url(nil, ent.weapon_go_id, "sprite") or nil
            local muzzle_spr = ent.muzzle_go_id and msg.url(nil, ent.muzzle_go_id, "sprite") or nil

            if state.dead then
                pcall(go.set, body_url, "tint", vmath.vector4(0.3, 0.3, 0.3, 0.25))
                pcall(go.set, head_url, "tint", vmath.vector4(0.3, 0.3, 0.3, 0.25))
                pcall(go.set, leg_f_url, "tint", vmath.vector4(0.3, 0.3, 0.3, 0.25))
                pcall(go.set, leg_b_url, "tint", vmath.vector4(0.3, 0.3, 0.3, 0.25))
                pcall(go.set, flame_l_url, "tint", vmath.vector4(1, 1, 1, 0))
                pcall(go.set, flame_r_url, "tint", vmath.vector4(1, 1, 1, 0))
                pcall(go.set, hp_bg_url, "tint", vmath.vector4(0, 0, 0, 0))
                pcall(go.set, hp_fill_url, "tint", vmath.vector4(0, 0, 0, 0))
                if weapon_spr then pcall(go.set, weapon_spr, "tint", vmath.vector4(0, 0, 0, 0)) end
                if muzzle_spr then pcall(go.set, muzzle_spr, "tint", vmath.vector4(0, 0, 0, 0)) end
            else
                local flash_hurt = (state.burnTimer and state.burnTimer > 0)
                local body_tint = flash_hurt and vmath.vector4(1.0, 0.45, 0.25, 1.0) or vmath.vector4(tr, tg, tb, 1.0)
                pcall(go.set, body_url, "tint", body_tint)
                pcall(go.set, head_url, "tint", vmath.vector4(1, 1, 1, 1))
                pcall(go.set, leg_f_url, "tint", body_tint)
                pcall(go.set, leg_b_url, "tint", vmath.vector4(tr * 0.8, tg * 0.8, tb * 0.8, 1))

                -- Overhead HP bar
                local hp_ratio = math.max(0, math.min(1, (state.hp or 300) / (state.maxHp or 300)))
                pcall(go.set, hp_bg_url, "tint", vmath.vector4(0.06, 0.08, 0.12, 0.85))
                local hr, hg, hb = 0.2, 0.9, 0.35
                if hp_ratio < 0.35 then hr, hg, hb = 0.95, 0.22, 0.22
                elseif hp_ratio < 0.65 then hr, hg, hb = 0.96, 0.72, 0.15 end
                pcall(go.set, hp_fill_url, "tint", vmath.vector4(hr, hg, hb, 0.95))
                pcall(go.set, hp_fill_url, "scale", vmath.vector3(5.0 * hp_ratio, 0.45, 1))

                -- Jetpack flame behind player's back
                if state.jetpacking then
                    local flicker = 0.85 + math.random() * 0.4
                    local active_flame = (facing == 1) and flame_l_url or flame_r_url
                    local inactive_flame = (facing == 1) and flame_r_url or flame_l_url
                    pcall(go.set, active_flame, "tint", vmath.vector4(1, 0.92, 0.65, 0.92))
                    pcall(go.set, active_flame, "scale", vmath.vector3(1.0, flicker, 1))
                    pcall(go.set, inactive_flame, "tint", vmath.vector4(1, 1, 1, 0))
                else
                    pcall(go.set, flame_l_url, "tint", vmath.vector4(1, 1, 1, 0))
                    pcall(go.set, flame_r_url, "tint", vmath.vector4(1, 1, 1, 0))
                end

                -- Weapon transform & flipbook
                if ent.weapon_go_id and weapon_spr then
                    local w_rot, w_hflip = weapon_rotation_for_aim(sim_aim)
                    local wx = interp_x + facing * 10
                    local wy = render_y + (state.crouching and -2 or 4)
                    go.set_position(vmath.vector3(wx, wy, 0.53), ent.weapon_go_id)
                    go.set_rotation(vmath.quat_rotation_z(w_rot), ent.weapon_go_id)
                    pcall(sprite.set_hflip, weapon_spr, w_hflip)
                    pcall(go.set, weapon_spr, "tint", vmath.vector4(1, 1, 1, 1))

                    if state.inventory and state.inventory.slots then
                        local active_slot = state.inventory.slots[state.inventory.activeSlot]
                        local w_id = active_slot and active_slot.id or "m4"
                        if w_id ~= ent.last_weapon_id then
                            ent.last_weapon_id = w_id
                            pcall(sprite.play_flipbook, weapon_spr, WEAPON_SPRITE_MAP[w_id] or "rifle")
                        end
                    end
                end

                -- Muzzle flash at barrel tip
                if ent.muzzle_go_id and muzzle_spr then
                    local mf = state.muzzleFlashTimer or 0
                    if mf > 0 then
                        local r_aim = -sim_aim
                        local mx = interp_x + math.cos(r_aim) * 34
                        local my = render_y + 4 + math.sin(r_aim) * 34
                        go.set_position(vmath.vector3(mx, my, 0.54), ent.muzzle_go_id)
                        go.set_rotation(vmath.quat_rotation_z(r_aim), ent.muzzle_go_id)
                        pcall(go.set, muzzle_spr, "tint", vmath.vector4(1, 0.9, 0.5, math.min(1, mf / 60)))
                    else
                        pcall(go.set, muzzle_spr, "tint", vmath.vector4(1, 1, 1, 0))
                    end
                end
            end

            if state.name and state.name ~= "" then
                pcall(label.set_text, name_url, state.name)
            end
        end
    end

    for id, ent in pairs(entities.players) do
        if not seen[id] then
            pcall(go.delete, ent.go_id)
            if ent.weapon_go_id then pcall(go.delete, ent.weapon_go_id) end
            if ent.muzzle_go_id then pcall(go.delete, ent.muzzle_go_id) end
            entities.players[id] = nil
        end
    end
end

function entity_manager.sync_projectiles(projectile_array, pool_name, factory_url, alpha)
    local pool = entities[pool_name]
    local seen = {}

    for i, proj in ipairs(projectile_array) do
        local id = tostring(proj.id or i)
        seen[id] = true
        local ent = pool[id]
        local ry = sim_y_to_render_y(proj.y)

        if not ent then
            local ok, go_id = pcall(factory.create, factory_url, vmath.vector3(proj.x, ry, 0.65))
            if ok and go_id then
                pool[id] = { go_id = go_id, anim = "" }
                ent = pool[id]
                local spr = msg.url(nil, go_id, "sprite")
                if pool_name == "grenades" then
                    local g_anim = "grenade_frag"
                    if proj.type == "gas" then g_anim = "grenade_gas"
                    elseif proj.type == "emp" then g_anim = "grenade_emp" end
                    pcall(sprite.play_flipbook, spr, g_anim)
                elseif pool_name == "bullets" then
                    local b_anim = "bullet"
                    if proj.weaponId == "rocket" then b_anim = "rocket_projectile"
                    elseif proj.weaponId == "sawgun" then b_anim = "saw_blade"
                    elseif proj.isFlame then b_anim = "flame" end
                    pcall(sprite.play_flipbook, spr, b_anim)
                end
            end
        end

        if ent then
            go.set_position(vmath.vector3(proj.x, ry, 0.65), ent.go_id)
            if proj.vx and proj.vy then
                local angle = math.atan2(-proj.vy, proj.vx)
                go.set_rotation(vmath.quat_rotation_z(angle), ent.go_id)
            end
        end
    end

    for id, ent in pairs(pool) do
        if not seen[id] then
            pcall(go.delete, ent.go_id)
            pool[id] = nil
        end
    end
end

function entity_manager.sync_gas_clouds(clouds)
    local pool = entities.gas_clouds
    local seen = {}

    for i, c in ipairs(clouds) do
        local id = tostring(c.id or i)
        seen[id] = true
        local ent = pool[id]
        local ry = sim_y_to_render_y(c.y)

        if not ent then
            local ok, go_id = pcall(factory.create, FACTORY_URLS.bullet, vmath.vector3(c.x, ry, 0.68))
            if ok and go_id then
                pool[id] = { go_id = go_id }
                ent = pool[id]
                local spr = msg.url(nil, go_id, "sprite")
                pcall(sprite.play_flipbook, spr, "explosion")
                local scale = ((c.radius or 100) * 2.0) / 64.0
                go.set_scale(vmath.vector3(scale, scale, 1), go_id)
                pcall(go.set, spr, "tint", vmath.vector4(0.30, 0.90, 0.35, 0.42))
            end
        end
    end

    for id, ent in pairs(pool) do
        if not seen[id] then
            pcall(go.delete, ent.go_id)
            pool[id] = nil
        end
    end
end

function entity_manager.sync_explosions(explosions)
    local pool = entities.explosions
    local seen = {}

    for i, e in ipairs(explosions) do
        local id = tostring(e.id or i)
        seen[id] = true
        local ent = pool[id]
        local ry = sim_y_to_render_y(e.y)

        if not ent then
            local ok, go_id = pcall(factory.create, FACTORY_URLS.bullet, vmath.vector3(e.x, ry, 0.72))
            if ok and go_id then
                pool[id] = { go_id = go_id }
                ent = pool[id]
                local spr = msg.url(nil, go_id, "sprite")
                pcall(sprite.play_flipbook, spr, "explosion")
                local scale = ((e.radius or 120) * 2.0) / 64.0
                go.set_scale(vmath.vector3(scale, scale, 1), go_id)
                if e.type == "emp" then
                    pcall(go.set, spr, "tint", vmath.vector4(0.3, 0.78, 1.0, 0.85))
                elseif e.type == "gas" then
                    pcall(go.set, spr, "tint", vmath.vector4(0.3, 0.9, 0.35, 0.75))
                else
                    pcall(go.set, spr, "tint", vmath.vector4(1.0, 0.65, 0.2, 0.95))
                end
            end
        end
    end

    for id, ent in pairs(pool) do
        if not seen[id] then
            pcall(go.delete, ent.go_id)
            pool[id] = nil
        end
    end
end

function entity_manager.sync_pickups(pickups)
    local pool = entities.pickups
    local seen = {}

    for i, pk in ipairs(pickups) do
        local id = tostring(pk.id or i)
        if pk.active ~= false then
            seen[id] = true
            local ent = pool[id]
            local ry = sim_y_to_render_y(pk.y)

            local anim_name = "weapon_pickup"
            if pk.type == "health" then anim_name = "health_pickup"
            elseif pk.type == "armor" then anim_name = "armor_pickup"
            elseif pk.type == "grenade" then anim_name = "grenade_pickup"
            elseif pk.type == "weapon" and pk.weaponId then
                anim_name = WEAPON_SPRITE_MAP[pk.weaponId] or "weapon_pickup"
            end

            if not ent then
                local ok, go_id = pcall(factory.create, FACTORY_URLS.pickup, vmath.vector3(pk.x, ry, 0.35))
                if ok and go_id then
                    pool[id] = { go_id = go_id, anim = anim_name }
                    ent = pool[id]
                    local spr = msg.url(nil, go_id, "sprite")
                    pcall(sprite.play_flipbook, spr, anim_name)
                end
            elseif ent.anim ~= anim_name then
                ent.anim = anim_name
                pcall(sprite.play_flipbook, msg.url(nil, ent.go_id, "sprite"), anim_name)
            end

            if ent then
                go.set_position(vmath.vector3(pk.x, ry, 0.35), ent.go_id)
            end
        end
    end

    for id, ent in pairs(pool) do
        if not seen[id] then
            pcall(go.delete, ent.go_id)
            pool[id] = nil
        end
    end
end

return entity_manager
