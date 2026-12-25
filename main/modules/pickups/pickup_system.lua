-- ============================================================================
-- FUN MILITIA — Pickup System
-- Handles weapon/health/armor/grenade pickups and dropped weapons
-- ============================================================================
local constants = require("main.modules.config.constants")
local WEAPON_CATALOG = constants.WEAPON_CATALOG
local HEALTH = constants.HEALTH

local M = {}

local pickup_id_counter = 0

--- Create pickups from map definition
function M.create_pickups(map)
    local pickups = {}
    if not map.pickupSpawns then return pickups end
    for _, spawn in ipairs(map.pickupSpawns) do
        pickup_id_counter = pickup_id_counter + 1
        pickups[#pickups + 1] = {
            id = "pk_" .. pickup_id_counter,
            x = spawn.x,
            y = spawn.y,
            vx = 0,
            vy = 0,
            type = spawn.type,
            weaponId = spawn.weaponId or "m4",
            clip = nil,
            reserve = nil,
            active = true,
            grounded = true,
            isDropped = false,
            respawnTimer = 0,
            ttl = nil
        }
    end
    return pickups
end

--- Update pickup physics and respawn timers
function M.update(pickups, map, dt, physics_ctrl)
    for _, pk in ipairs(pickups) do
        if not pk.active then
            pk.respawnTimer = pk.respawnTimer - dt
            if pk.respawnTimer <= 0 and not pk.isDropped then
                pk.active = true
            end
        else
            -- Dropped weapon TTL
            local expired = false
            if pk.isDropped and pk.ttl then
                pk.ttl = pk.ttl - dt
                if pk.ttl <= 0 then
                    pk.active = false
                    expired = true
                end
            end

            -- Gravity for non-grounded pickups
            if not expired and not pk.grounded then
                pk.vy = (pk.vy or 0) + 680 * dt
                pk.x = pk.x + (pk.vx or 0) * dt
                pk.y = pk.y + pk.vy * dt

                -- Ground check against landmasses
                if map and map.landmasses then
                    for _, lm in ipairs(map.landmasses) do
                        if pk.x >= lm.minX and pk.x <= lm.maxX then
                            local surf_y = physics_ctrl.get_slope_surface_y(lm, pk.x)
                            if surf_y and pk.y >= surf_y - 8 then
                                pk.y = surf_y - 8
                                pk.vy = 0
                                pk.vx = 0
                                pk.grounded = true
                                break
                            end
                        end
                    end
                end
            end
        end
    end
end

--- Attempt to pick up a nearby item
function M.try_pickup(player, pickups, inventory_sys, callbacks)
    for _, pk in ipairs(pickups) do
        if pk.active then
            local dx = pk.x - player.x
            local dy = pk.y - player.y
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist <= 60 then
                if pk.type == "weapon" then
                    local old_slot = inventory_sys.get_active_weapon_slot(player)
                    local old_id = old_slot.id
                    local old_clip = old_slot.clip
                    local old_reserve = old_slot.reserve

                    inventory_sys.replace_active_weapon(player, pk.weaponId)

                    -- Drop old weapon in pickup's place
                    pk.weaponId = old_id
                    pk.clip = old_clip
                    pk.reserve = old_reserve
                    pk.isDropped = true
                    pk.grounded = false
                    pk.vy = -145
                    pk.vx = (math.random() - 0.5) * 90
                    pk.ttl = 30.0

                elseif pk.type == "health" then
                    player.hp = math.min(HEALTH.MAX_HEALTH, player.hp + 75)
                    pk.active = false
                    pk.respawnTimer = 20

                elseif pk.type == "armor" then
                    player.armor = math.min(HEALTH.MAX_ARMOR, player.armor + 50)
                    pk.active = false
                    pk.respawnTimer = 25

                elseif pk.type == "grenade" then
                    player.inventory.grenades.frag = math.min(5, player.inventory.grenades.frag + 1)
                    pk.active = false
                    pk.respawnTimer = 30
                end

                if callbacks and callbacks.on_pickup then
                    callbacks.on_pickup(player, pk)
                end
                break
            end
        end
    end
end

return M
