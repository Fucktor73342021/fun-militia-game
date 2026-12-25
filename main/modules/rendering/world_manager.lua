-- ============================================================================
-- FUN MILITIA — World Manager (Y-Up Defold Renderer)
-- Spawns upright visual terrain blocks, sloped grass strips, trees, rocks,
-- and multi-layer parallax backgrounds converted from Y-down map_data.
-- ============================================================================
local M = {}

local FACTORIES = {
    terrain    = "/game_controller#terrain_factory",
    background = "/game_controller#background_factory",
    deco       = "/game_controller#deco_factory",
}

local spawned = {
    terrain = {},
    backgrounds = {},
    deco = {},
}

local active_map_id = "outpost"
local active_map_height = 7000
local active_map_width = 12000

local function parse_hex_color(hex, alpha)
    if type(hex) ~= "string" then
        return vmath.vector4(1, 1, 1, alpha or 1)
    end
    local clean = hex:gsub("#", "")
    if #clean < 6 then
        return vmath.vector4(1, 1, 1, alpha or 1)
    end
    local r = tonumber(clean:sub(1, 2), 16) or 255
    local g = tonumber(clean:sub(3, 4), 16) or 255
    local b = tonumber(clean:sub(5, 6), 16) or 255
    return vmath.vector4(r / 255, g / 255, b / 255, alpha or 1)
end

local function sim_y_to_render_y(sim_y)
    return active_map_height - sim_y
end

local function eval_polyline_y(pts, x, fallback)
    if not pts or #pts < 2 then return fallback end
    local cx = math.max(pts[1].x, math.min(pts[#pts].x, x))
    for i = 1, #pts - 1 do
        local x1, y1 = pts[i].x, pts[i].y
        local x2, y2 = pts[i + 1].x, pts[i + 1].y
        if cx >= x1 and cx <= x2 then
            local t = (x2 == x1) and 0 or (cx - x1) / (x2 - x1)
            return y1 + t * (y2 - y1)
        end
    end
    return pts[#pts].y
end

local function get_surface_y_at(map, x)
    if not map or not map.landmasses then return 6200 end
    local best = 6200
    for _, lm in ipairs(map.landmasses) do
        if lm.isGround and lm.topPts and x >= lm.minX and x <= lm.maxX then
            best = eval_polyline_y(lm.topPts, x, best)
            break
        end
    end
    return best
end

function M.init()
    spawned.terrain = {}
    spawned.backgrounds = {}
    spawned.deco = {}
end

function M.get_map_height()
    return active_map_height
end

function M.clear_world()
    for _, go_id in ipairs(spawned.terrain) do
        pcall(go.delete, go_id)
    end
    for _, bg in ipairs(spawned.backgrounds) do
        pcall(go.delete, bg.id)
    end
    for _, go_id in ipairs(spawned.deco) do
        pcall(go.delete, go_id)
    end
    spawned.terrain = {}
    spawned.backgrounds = {}
    spawned.deco = {}
end

function M.spawn_world(map)
    M.clear_world()
    if not map then return end

    active_map_id = map.id or "outpost"
    active_map_height = map.height or 7000
    active_map_width = map.width or 12000

    local is_cavern = (active_map_id == "catacombs")
    local is_tower = (active_map_id == "hightower")

    local sky_tint = vmath.vector4(1, 1, 1, 1)
    local mountain_tint = vmath.vector4(1, 1, 1, 0.92)
    local terrain_tint = vmath.vector4(1, 1, 1, 1)
    local trim_tint = vmath.vector4(1, 1, 1, 1)

    if is_cavern then
        sky_tint = parse_hex_color(map.skyBot or "#2b1e36", 1.0)
        mountain_tint = vmath.vector4(0.32, 0.25, 0.42, 0.95)
        terrain_tint = vmath.vector4(0.68, 0.60, 0.72, 1.0)
        trim_tint = vmath.vector4(0.45, 0.50, 0.48, 0.95)
    elseif is_tower then
        sky_tint = parse_hex_color(map.skyTop or "#78909c", 1.0)
        mountain_tint = vmath.vector4(0.65, 0.75, 0.85, 0.95)
        terrain_tint = vmath.vector4(0.84, 0.88, 0.92, 1.0)
        trim_tint = vmath.vector4(0.55, 0.72, 0.60, 1.0)
    end

    -- 1. Sky backdrop + parallax mountain bands (multiple horizontal tiles across world)
    local sky_pos = vmath.vector3(active_map_width * 0.5, active_map_height * 0.5, 0.0)
    local ok_sky, sky_id = pcall(factory.create, FACTORIES.background, sky_pos)
    if ok_sky and sky_id then
        local spr = msg.url(nil, sky_id, "sprite")
        pcall(sprite.play_flipbook, spr, "sky_gradient")
        pcall(go.set, spr, "tint", sky_tint)
        go.set_scale(vmath.vector3(4.5, 3.8, 1), sky_id)
        table.insert(spawned.backgrounds, {
            id = sky_id,
            lock_camera = true,
            offset_x = 0,
            offset_y = 0,
            z = 0.0,
        })
    end

    local mountain_layers = {
        { anim = "mountains_far",  z = 0.04, base_y = 980,  parallax = 0.82, scale_x = 2.4, scale_y = 1.6, alpha = 0.75 },
        { anim = "mountains_mid",  z = 0.07, base_y = 860,  parallax = 0.60, scale_x = 2.2, scale_y = 1.4, alpha = 0.88 },
        { anim = "mountains_near", z = 0.10, base_y = 740,  parallax = 0.36, scale_x = 2.0, scale_y = 1.3, alpha = 1.0 },
    }
    for _, layer in ipairs(mountain_layers) do
        for tile_idx = -1, 1 do
            local tile_step = 1024 * layer.scale_x
            local bx = tile_idx * tile_step
            local ok_bg, bg_id = pcall(factory.create, FACTORIES.background, vmath.vector3(bx, layer.base_y, layer.z))
            if ok_bg and bg_id then
                local spr = msg.url(nil, bg_id, "sprite")
                pcall(sprite.play_flipbook, spr, layer.anim)
                pcall(go.set, spr, "tint", vmath.vector4(mountain_tint.x, mountain_tint.y, mountain_tint.z, layer.alpha))
                go.set_scale(vmath.vector3(layer.scale_x, layer.scale_y, 1), bg_id)
                table.insert(spawned.backgrounds, {
                    id = bg_id,
                    lock_camera = false,
                    parallax = layer.parallax,
                    tile_offset_x = bx,
                    base_y = layer.base_y,
                    z = layer.z,
                })
            end
        end
    end

    -- 2. Spawn landmass terrain segments accurately matching collision heights
    if map.landmasses then
        for _, lm in ipairs(map.landmasses) do
            local pts = lm.topPts
            if pts and #pts >= 2 then
                for i = 1, #pts - 1 do
                    local x1, y1 = pts[i].x, pts[i].y
                    local x2, y2 = pts[i + 1].x, pts[i + 1].y
                    local seg_w = x2 - x1
                    if seg_w > 4 then
                        local top_sim_y = math.min(y1, y2)
                        local cx_full = (x1 + x2) * 0.5
                        local bot_sim_y = lm.isGround and 7400 or eval_polyline_y(lm.botPts, cx_full, ((y1 + y2) * 0.5) + (lm.depth or 80))
                        local seg_h = math.max(24, bot_sim_y - top_sim_y)
                        local mid_sim_y = top_sim_y + seg_h * 0.5
                        local render_y = sim_y_to_render_y(mid_sim_y)

                        -- Subdivide long horizontal spans into <= 512px tiles so rock texture stays crisp
                        local max_tile_w = 512
                        local tile_count = math.max(1, math.ceil(seg_w / max_tile_w))
                        local tile_w = seg_w / tile_count
                        for ti = 1, tile_count do
                            local tx_mid = x1 + (ti - 0.5) * tile_w
                            local ok_t, t_id = pcall(factory.create, FACTORIES.terrain, vmath.vector3(tx_mid, render_y, 0.15))
                            if ok_t and t_id then
                                local spr = msg.url(nil, t_id, "ground")
                                if not lm.isGround and is_tower then
                                    pcall(sprite.play_flipbook, spr, "rock_tile")
                                    go.set_scale(vmath.vector3(tile_w / 128, seg_h / 128, 1), t_id)
                                else
                                    pcall(sprite.play_flipbook, spr, "ground_tile")
                                    go.set_scale(vmath.vector3(tile_w / 256, seg_h / 256, 1), t_id)
                                end
                                pcall(go.set, spr, "tint", terrain_tint)
                                table.insert(spawned.terrain, t_id)
                            end
                        end

                        -- Unstretched rotated grass/moss trim along the top slope
                        local dx = x2 - x1
                        local dy_sim = y2 - y1
                        local seg_len = math.sqrt(dx * dx + dy_sim * dy_sim)
                        local grass_sim_y = (y1 + y2) * 0.5
                        local grass_render_y = sim_y_to_render_y(grass_sim_y) - 6
                        local rot_z = -math.atan2(dy_sim, dx)

                        local ok_g, g_id = pcall(factory.create, FACTORIES.deco, vmath.vector3(cx_full, grass_render_y, 0.20))
                        if ok_g and g_id then
                            local gs = msg.url(nil, g_id, "sprite")
                            pcall(sprite.play_flipbook, gs, "grass_patch")
                            pcall(go.set, gs, "tint", lm.hasSurfaceRocks and trim_tint or vmath.vector4(trim_tint.x * 0.9, trim_tint.y * 0.95, trim_tint.z * 0.9, 0.9))
                            go.set_rotation(vmath.quat_rotation_z(rot_z), g_id)
                            go.set_scale(vmath.vector3(seg_len / 256, 0.85, 1), g_id)
                            table.insert(spawned.deco, g_id)
                        end
                    end
                end
            end
        end
    end

    -- 3. Upright surface decorations: trees and boulders (240px tall palm, 128px rock)
    if map.trees then
        for _, tx in ipairs(map.trees) do
            local surf_y = get_surface_y_at(map, tx)
            local scale = 1.15
            local render_y = sim_y_to_render_y(surf_y) + (240 * scale * 0.46)
            local ok_d, d_id = pcall(factory.create, FACTORIES.deco, vmath.vector3(tx, render_y, 0.22))
            if ok_d and d_id then
                local s = msg.url(nil, d_id, "sprite")
                pcall(sprite.play_flipbook, s, "palm_tree")
                if is_cavern then
                    pcall(go.set, s, "tint", vmath.vector4(0.55, 0.50, 0.68, 0.85))
                end
                go.set_scale(vmath.vector3(scale, scale, 1), d_id)
                table.insert(spawned.deco, d_id)
            end
        end
    end

    if map.rocks then
        for _, rx in ipairs(map.rocks) do
            local surf_y = get_surface_y_at(map, rx)
            local r_scale = 0.55 + ((rx % 3) * 0.16)
            local render_y = sim_y_to_render_y(surf_y) + (128 * r_scale * 0.34)
            local ok_r, r_id = pcall(factory.create, FACTORIES.deco, vmath.vector3(rx, render_y, 0.23))
            if ok_r and r_id then
                local s = msg.url(nil, r_id, "sprite")
                pcall(sprite.play_flipbook, s, "rock_tile")
                pcall(go.set, s, "tint", terrain_tint)
                go.set_scale(vmath.vector3(r_scale, r_scale, 1), r_id)
                table.insert(spawned.deco, r_id)
            end
        end
    end
end

function M.update(cam_sim_x, cam_sim_y)
    local cam_rx = cam_sim_x or 0
    local cam_ry = sim_y_to_render_y(cam_sim_y or (active_map_height * 0.5))

    for _, bg in ipairs(spawned.backgrounds) do
        if bg.lock_camera then
            pcall(go.set_position, vmath.vector3(cam_rx, cam_ry, bg.z), bg.id)
        else
            local px = cam_rx * (bg.parallax or 0.5) + (bg.tile_offset_x or 0)
            local py = (bg.base_y or 800) + (cam_ry - 800) * (1.0 - (bg.parallax or 0.5)) * 0.45
            pcall(go.set_position, vmath.vector3(px, py, bg.z), bg.id)
        end
    end
end

return M
