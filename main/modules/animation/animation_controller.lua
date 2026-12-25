-- ============================================================================
-- FUN MILITIA — Animation State Machine
-- Character animation states and transitions for jetpack combat
-- ============================================================================
local M = {}

-- Animation states
local STATES = {
    IDLE = "idle",
    WALK = "walk",
    RUN = "run",
    JUMP = "jump",
    FALL = "fall",
    JETPACK = "jetpack",
    JETPACK_UP = "jetpack_up",
    JETPACK_HOVER = "jetpack_hover",
    CROUCH = "crouch",
    AERIAL_FLIP = "aerial_flip",
    SHOOT = "shoot",
    RELOAD = "reload",
    MELEE = "melee",
    DAMAGE = "damage",
    DEATH = "death",
    LANDING = "landing",
}
M.STATES = STATES

--- Create a new animation controller for a player
function M.new()
    return {
        current_state = STATES.IDLE,
        previous_state = STATES.IDLE,
        state_time = 0,
        facing = 1,  -- 1 = right, -1 = left

        -- Body rotation for flight dynamics
        body_tilt = 0,
        target_tilt = 0,

        -- Leg animation
        leg_phase = 0,           -- oscillation phase for leg movement
        leg_speed = 0,           -- speed of leg oscillation

        -- Aerial flip tracking
        flip_rotation = 0,       -- current flip angle
        flip_target = 0,         -- target flip angle (2*pi for full flip)
        is_flipping = false,
        flip_direction = 1,      -- 1 = forward, -1 = backward

        -- Jetpack exhaust
        exhaust_intensity = 0,
        thrust_particles_timer = 0,

        -- Weapon animation
        weapon_recoil = 0,
        muzzle_flash_alpha = 0,

        -- Landing squash
        landing_squash = 0,

        -- Damage flash
        damage_flash = 0,

        -- Death animation
        death_timer = 0,
        death_velocity = { x = 0, y = 0 },
        death_rotation = 0,
    }
end

--- Update animation state based on player state
function M.update(anim, player, input, dt)
    anim.previous_state = anim.current_state
    anim.state_time = anim.state_time + dt

    -- Determine facing direction from aim angle
    if player.aimAngle then
        local cos_aim = math.cos(player.aimAngle)
        if cos_aim > 0.1 then
            anim.facing = 1
        elseif cos_aim < -0.1 then
            anim.facing = -1
        end
    end

    -- Determine animation state
    local new_state = STATES.IDLE

    if player.dead then
        new_state = STATES.DEATH
    elseif player.meleeAnimTimer and player.meleeAnimTimer > 0 then
        new_state = STATES.MELEE
    elseif player.reloading then
        new_state = STATES.RELOAD
    elseif anim.is_flipping then
        new_state = STATES.AERIAL_FLIP
    elseif player.jetpacking then
        if player.vy < -100 then
            new_state = STATES.JETPACK_UP
        else
            new_state = STATES.JETPACK_HOVER
        end
    elseif not player.grounded then
        if player.vy < -50 then
            new_state = STATES.JUMP
        else
            new_state = STATES.FALL
        end
    elseif player.crouching then
        new_state = STATES.CROUCH
    elseif math.abs(player.vx) > 200 then
        new_state = STATES.RUN
    elseif math.abs(player.vx) > 20 then
        new_state = STATES.WALK
    elseif anim.landing_squash > 0 then
        new_state = STATES.LANDING
    end

    -- State transition
    if new_state ~= anim.current_state then
        anim.current_state = new_state
        anim.state_time = 0
    end

    -- Landing detection
    if not anim.was_grounded and player.grounded and anim.previous_vy and anim.previous_vy > 200 then
        anim.landing_squash = 0.15  -- 150ms landing animation
    end
    if anim.landing_squash > 0 then
        anim.landing_squash = anim.landing_squash - dt
    end
    anim.was_grounded = player.grounded
    anim.previous_vy = player.vy

    -- Body tilt during flight
    if player.jetpacking or not player.grounded then
        -- Tilt based on horizontal velocity
        anim.target_tilt = math.max(-0.4, math.min(0.4, player.vx * 0.001))
    else
        anim.target_tilt = 0
    end
    anim.body_tilt = anim.body_tilt + (anim.target_tilt - anim.body_tilt) * math.min(1, dt * 8)

    -- Leg animation during flight
    if player.jetpacking or (not player.grounded and not anim.is_flipping) then
        anim.leg_speed = 3.0 + math.abs(player.vx) * 0.005
        anim.leg_phase = anim.leg_phase + anim.leg_speed * dt
    elseif player.grounded then
        -- Leg animation synced to movement
        anim.leg_speed = math.abs(player.vx) * 0.02
        anim.leg_phase = anim.leg_phase + anim.leg_speed * dt
    end

    -- Jetpack exhaust
    if player.jetpacking then
        anim.exhaust_intensity = math.min(1, anim.exhaust_intensity + dt * 6)
        anim.thrust_particles_timer = anim.thrust_particles_timer + dt
    else
        anim.exhaust_intensity = math.max(0, anim.exhaust_intensity - dt * 4)
        anim.thrust_particles_timer = 0
    end

    -- Aerial flip
    M._update_flip(anim, player, input, dt)

    -- Weapon recoil
    if player.muzzleFlashTimer and player.muzzleFlashTimer > 0 then
        anim.weapon_recoil = 3.0
        anim.muzzle_flash_alpha = 1.0
    end
    anim.weapon_recoil = math.max(0, anim.weapon_recoil - dt * 30)
    anim.muzzle_flash_alpha = math.max(0, anim.muzzle_flash_alpha - dt * 15)

    -- Damage flash
    if player.timeSinceDamage and player.timeSinceDamage < 0.15 then
        anim.damage_flash = 1.0
    end
    anim.damage_flash = math.max(0, anim.damage_flash - dt * 8)

    -- Death animation
    if player.dead then
        anim.death_timer = anim.death_timer + dt
        anim.death_rotation = anim.death_rotation + 5.0 * dt * anim.flip_direction
    else
        anim.death_timer = 0
        anim.death_rotation = 0
    end
end

--- Update aerial flip logic
function M._update_flip(anim, player, input, dt)
    -- Trigger backflip: rapid direction change while airborne with jetpack
    if not anim.is_flipping and player.jetpacking and not player.grounded then
        -- Detect direction reversal
        if input and input.moveX ~= 0 then
            local moving_opposite = (input.moveX > 0 and player.vx < -100) or
                                   (input.moveX < 0 and player.vx > 100)
            if moving_opposite and player.fuel > 15 then
                anim.is_flipping = true
                anim.flip_rotation = 0
                anim.flip_target = math.pi * 2
                anim.flip_direction = input.moveX > 0 and 1 or -1
            end
        end
    end

    -- Animate flip
    if anim.is_flipping then
        local flip_speed = 8.0  -- radians per second
        anim.flip_rotation = anim.flip_rotation + flip_speed * dt

        if anim.flip_rotation >= anim.flip_target then
            anim.flip_rotation = 0
            anim.is_flipping = false
        end

        -- Cancel flip on landing
        if player.grounded then
            anim.flip_rotation = 0
            anim.is_flipping = false
        end
    end
end

--- Get the render data for this animation state
function M.get_render_data(anim, player)
    local cos_aim = math.cos(player.aimAngle or 0)
    local sin_aim = math.sin(player.aimAngle or 0)

    return {
        state = anim.current_state,
        facing = anim.facing,
        body_tilt = anim.body_tilt,
        leg_phase = anim.leg_phase,
        flip_rotation = anim.is_flipping and (anim.flip_rotation * anim.flip_direction) or 0,
        exhaust_intensity = anim.exhaust_intensity,
        weapon_recoil = anim.weapon_recoil,
        muzzle_flash_alpha = anim.muzzle_flash_alpha,
        landing_squash = anim.landing_squash,
        damage_flash = anim.damage_flash,
        death_rotation = anim.death_rotation,
        aim_cos = cos_aim,
        aim_sin = sin_aim,
    }
end

return M
