-- ============================================================================
-- FUN MILITIA — Parallax Background System
-- Multi-layer scrolling backgrounds with mountain silhouettes
-- ============================================================================

local M = {}

-- Background layer configuration
-- Each layer has: image, scroll_factor (0=static, 1=moves with camera),
-- y_offset, scale, tint, repeat_x
M.LAYERS = {
    {
        id = "sky",
        image = "sky_gradient",
        atlas = "environment",
        scroll_x = 0.0,
        scroll_y = 0.0,
        y_offset = 0.0,
        z = 0.01,
        scale = vmath.vector3(4, 3, 1),
        tint = vmath.vector4(1, 1, 1, 1),
        repeat_x = true,
    },
    {
        id = "mountains_far",
        image = "mountains_far",
        atlas = "environment",
        scroll_x = 0.05,
        scroll_y = 0.02,
        y_offset = -100,
        z = 0.02,
        scale = vmath.vector3(4, 2.5, 1),
        tint = vmath.vector4(0.6, 0.65, 0.8, 0.7),
        repeat_x = true,
    },
    {
        id = "mountains_mid",
        image = "mountains_mid",
        atlas = "environment",
        scroll_x = 0.12,
        scroll_y = 0.04,
        y_offset = -180,
        z = 0.04,
        scale = vmath.vector3(3.5, 2.2, 1),
        tint = vmath.vector4(0.5, 0.55, 0.7, 0.8),
        repeat_x = true,
    },
    {
        id = "mountains_near",
        image = "mountains_near",
        atlas = "environment",
        scroll_x = 0.22,
        scroll_y = 0.06,
        y_offset = -260,
        z = 0.06,
        scale = vmath.vector3(3, 2, 1),
        tint = vmath.vector4(0.35, 0.4, 0.55, 0.9),
        repeat_x = true,
    },
}

-- State
local layers_active = {}
local camera_x = 0
local camera_y = 0

--- Initialize the parallax system.
-- Creates game objects for each background layer.
-- @param factory_url The URL of the sprite factory (or nil to use draw commands)
function M.init()
    layers_active = {}
    camera_x = 0
    camera_y = 0
end

--- Update parallax positions based on camera.
-- Call this every frame after camera position is updated.
-- @param cam_x Camera world X position
-- @param cam_y Camera world Y position
-- @param screen_w Screen width in pixels
-- @param screen_h Screen height in pixels
function M.update(cam_x, cam_y, screen_w, screen_h)
    camera_x = cam_x
    camera_y = cam_y
end

--- Get render data for all background layers.
-- Returns a list of draw commands for the renderer.
-- @param cam_x Camera world X
-- @param cam_y Camera world Y
-- @param view_w View width
-- @param view_h View height
-- @return Table of draw commands: {image, atlas, x, y, z, sx, sy, tint}
function M.get_draw_data(cam_x, cam_y, view_w, view_h)
    local draws = {}
    for _, layer in ipairs(M.LAYERS) do
        -- Calculate parallax offset
        local offset_x = cam_x * layer.scroll_x
        local offset_y = cam_y * layer.scroll_y

        -- Base position centered on camera
        local base_x = cam_x - offset_x
        local base_y = cam_y - offset_y + layer.y_offset

        if layer.repeat_x then
            -- Tile horizontally to fill view
            local img_w = 512 * layer.scale.x -- approximate image width after scale
            local start_x = base_x - (view_w / 2) - img_w
            local end_x = base_x + (view_w / 2) + img_w

            local tile_x = start_x - (start_x % img_w)
            while tile_x < end_x do
                table.insert(draws, {
                    image = layer.image,
                    atlas = layer.atlas,
                    x = tile_x + img_w / 2,
                    y = base_y,
                    z = layer.z,
                    sx = layer.scale.x,
                    sy = layer.scale.y,
                    tint = layer.tint,
                })
                tile_x = tile_x + img_w
            end
        else
            table.insert(draws, {
                image = layer.image,
                atlas = layer.atlas,
                x = base_x,
                y = base_y,
                z = layer.z,
                sx = layer.scale.x,
                sy = layer.scale.y,
                tint = layer.tint,
            })
        end
    end
    return draws
end

--- Cleanup parallax resources.
function M.cleanup()
    layers_active = {}
end

return M
