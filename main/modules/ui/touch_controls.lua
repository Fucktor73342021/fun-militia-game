-- ============================================================================
-- FUN MILITIA — Touch Controls (1280x720 Y-Up Virtual GUI Space)
-- Exact alignment with hud.gui twin-stick controls + action buttons.
-- ============================================================================
local M = {}

local JOYSTICK_CENTER_X = 140
local JOYSTICK_CENTER_Y = 130
local FIRE_CENTER_X     = 1140
local FIRE_CENTER_Y     = 130
local MAX_STICK_RADIUS  = 65
local DEADZONE          = 12

function M.new(screen_w, screen_h)
    local ctrl = {
        screen_w = screen_w or 1280,
        screen_h = screen_h or 720,

        input = {
            moveX = 0,
            moveY = 0, -- Sim Y-down: negative = up (jetpack), positive = down (crouch)
            jetpack = false,
            crouch = false,
            fire = false,
            melee = false,
            cookingGrenade = false,
            reload = false,
            swapWeapon = false,
            aimAngle = 0,
            cycleGrenade = false,
            pickup = false,
        },

        joystick = {
            active = false,
            touch_id = nil,
            center_x = JOYSTICK_CENTER_X,
            center_y = JOYSTICK_CENTER_Y,
            thumb_x = JOYSTICK_CENTER_X,
            thumb_y = JOYSTICK_CENTER_Y,
        },

        aim = {
            active = false,
            touch_id = nil,
            center_x = FIRE_CENTER_X,
            center_y = FIRE_CENTER_Y,
            thumb_x = FIRE_CENTER_X,
            thumb_y = FIRE_CENTER_Y,
            angle = 0,
            dist = 0,
        },

        -- Button definitions centered to match hud.gui (1280x720 Y-up)
        buttons = {
            zoom    = { cx = 135,  cy = 480, r = 48, pressed = false, touch_id = nil, toggle_pending = false },
            grenade = { cx = 320,  cy = 80,  r = 48, pressed = false, touch_id = nil },
            punch   = { cx = 960,  cy = 80,  r = 48, pressed = false, touch_id = nil },
            pickup  = { cx = 855,  cy = 80,  r = 40, pressed = false, touch_id = nil },
            reload  = { cx = 1040, cy = 245, r = 40, pressed = false, touch_id = nil },
            swap    = { cx = 1180, cy = 245, r = 40, pressed = false, touch_id = nil, pulse = false },
            menu    = { cx = 475,  cy = 676, r = 46, pressed = false, touch_id = nil, pulse = false },
        },
    }
    return ctrl
end

local function hit_circle(x, y, cx, cy, r)
    local dx = x - cx
    local dy = y - cy
    return (dx * dx + dy * dy) <= (r * r)
end

local function to_virtual_coords(ctrl, touch)
    -- Defold action.x / action.y are in 1280x720 display space (Y-up: 0 bottom, 720 top)
    if touch.x and touch.y then
        return touch.x, touch.y
    end
    local sx = touch.screen_x or 0
    local sy = touch.screen_y or 0
    return sx * (1280 / math.max(1, ctrl.screen_w)), sy * (720 / math.max(1, ctrl.screen_h))
end

function M.on_touch(ctrl, action)
    if not action then return end
    if action.touch then
        for _, touch in ipairs(action.touch) do
            M._process_single_touch(ctrl, touch)
        end
    else
        M._process_single_touch(ctrl, {
            id = 0,
            x = action.x,
            y = action.y,
            screen_x = action.screen_x,
            screen_y = action.screen_y,
            pressed = action.pressed,
            released = action.released,
        })
    end
end

function M._process_single_touch(ctrl, touch)
    local x, y = to_virtual_coords(ctrl, touch)
    local id = touch.id or 0

    if touch.pressed then
        -- 1. Check dedicated action buttons first
        for name, btn in pairs(ctrl.buttons) do
            if hit_circle(x, y, btn.cx, btn.cy, btn.r) then
                btn.pressed = true
                btn.touch_id = id
                if name == "zoom" then
                    btn.toggle_pending = true
                elseif name == "swap" then
                    btn.pulse = true
                elseif name == "menu" then
                    btn.pulse = true
                end
                return
            end
        end

        -- 2. Left side movement + jetpack joystick
        if x < 580 and y < 440 and not ctrl.joystick.active then
            ctrl.joystick.active = true
            ctrl.joystick.touch_id = id
            ctrl.joystick.center_x = JOYSTICK_CENTER_X
            ctrl.joystick.center_y = JOYSTICK_CENTER_Y
            ctrl.joystick.thumb_x = x
            ctrl.joystick.thumb_y = y
            return
        end

        -- 3. Right side twin-stick aim + fire joystick (or anywhere right of center)
        if x >= 580 and y < 600 and not ctrl.aim.active then
            ctrl.aim.active = true
            ctrl.aim.touch_id = id
            ctrl.aim.center_x = FIRE_CENTER_X
            ctrl.aim.center_y = FIRE_CENTER_Y
            ctrl.aim.thumb_x = x
            ctrl.aim.thumb_y = y
            return
        end
    elseif touch.released then
        if ctrl.joystick.touch_id == id then
            ctrl.joystick.active = false
            ctrl.joystick.touch_id = nil
            ctrl.joystick.thumb_x = JOYSTICK_CENTER_X
            ctrl.joystick.thumb_y = JOYSTICK_CENTER_Y
        end
        if ctrl.aim.touch_id == id then
            ctrl.aim.active = false
            ctrl.aim.touch_id = nil
            ctrl.aim.thumb_x = FIRE_CENTER_X
            ctrl.aim.thumb_y = FIRE_CENTER_Y
            ctrl.aim.dist = 0
        end
        for _, btn in pairs(ctrl.buttons) do
            if btn.touch_id == id then
                btn.pressed = false
                btn.touch_id = nil
            end
        end
    else
        if ctrl.joystick.touch_id == id then
            ctrl.joystick.thumb_x = x
            ctrl.joystick.thumb_y = y
        elseif ctrl.aim.touch_id == id then
            ctrl.aim.thumb_x = x
            ctrl.aim.thumb_y = y
        end
    end
end

function M.update(ctrl)
    local inp = ctrl.input

    -- Left joystick -> moveX / moveY (negated dy because Defold screen Y is Y-up while sim is Y-down)
    if ctrl.joystick.active then
        local dx = ctrl.joystick.thumb_x - ctrl.joystick.center_x
        local dy = ctrl.joystick.thumb_y - ctrl.joystick.center_y
        local dist = math.sqrt(dx * dx + dy * dy)
        if dist > MAX_STICK_RADIUS then
            local scale = MAX_STICK_RADIUS / dist
            dx = dx * scale
            dy = dy * scale
            ctrl.joystick.thumb_x = ctrl.joystick.center_x + dx
            ctrl.joystick.thumb_y = ctrl.joystick.center_y + dy
            dist = MAX_STICK_RADIUS
        end
        if dist > DEADZONE then
            local norm = dist / MAX_STICK_RADIUS
            inp.moveX = (dx / dist) * norm
            inp.moveY = -(dy / dist) * norm
            inp.jetpack = (inp.moveY < -0.25)
            inp.crouch = (inp.moveY > 0.68)
        else
            inp.moveX = 0
            inp.moveY = 0
            inp.jetpack = false
            inp.crouch = false
        end
    else
        inp.moveX = 0
        inp.moveY = 0
        inp.jetpack = false
        inp.crouch = false
    end

    -- Right twin-stick -> aimAngle + auto-fire
    if ctrl.aim.active then
        local dx = ctrl.aim.thumb_x - ctrl.aim.center_x
        local dy = ctrl.aim.thumb_y - ctrl.aim.center_y
        local dist = math.sqrt(dx * dx + dy * dy)
        ctrl.aim.dist = dist
        if dist > MAX_STICK_RADIUS then
            local scale = MAX_STICK_RADIUS / dist
            dx = dx * scale
            dy = dy * scale
            ctrl.aim.thumb_x = ctrl.aim.center_x + dx
            ctrl.aim.thumb_y = ctrl.aim.center_y + dy
        end
        if dist > 6 then
            inp.aimAngle = math.atan2(-dy, dx)
            ctrl.aim.angle = inp.aimAngle
        end
        -- Fire when dragged past inner deadzone or tapping directly on fire core
        inp.fire = (dist > 14) or (dist <= 40)
    else
        inp.fire = false
    end

    inp.melee = ctrl.buttons.punch.pressed
    inp.cookingGrenade = ctrl.buttons.grenade.pressed
    inp.reload = ctrl.buttons.reload.pressed
    inp.pickup = ctrl.buttons.pickup.pressed
    inp.swapWeapon = ctrl.buttons.swap.pulse
    ctrl.buttons.swap.pulse = false
end

function M.consume_zoom_toggle(ctrl)
    if ctrl.buttons.zoom.toggle_pending then
        ctrl.buttons.zoom.toggle_pending = false
        return true
    end
    return false
end

function M.consume_menu_tap(ctrl)
    if ctrl.buttons.menu.pulse then
        ctrl.buttons.menu.pulse = false
        return true
    end
    return false
end

function M.get_visual_state(ctrl)
    return {
        move_thumb_x = ctrl.joystick.thumb_x,
        move_thumb_y = ctrl.joystick.thumb_y,
        move_active = ctrl.joystick.active,
        fire_thumb_x = ctrl.aim.thumb_x,
        fire_thumb_y = ctrl.aim.thumb_y,
        fire_active = ctrl.aim.active,
    }
end

function M.get_input(ctrl)
    return ctrl.input
end

function M.resize(ctrl, screen_w, screen_h)
    ctrl.screen_w = screen_w or 1280
    ctrl.screen_h = screen_h or 720
end

return M
