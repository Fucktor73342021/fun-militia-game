-- ============================================================================
-- FUN MILITIA — Inventory System
-- Player inventory / loadout management
-- Port from inventory.ts
-- ============================================================================
local constants = require("main.modules.config.constants")
local WEAPON_CATALOG  = constants.WEAPON_CATALOG
local LOADOUT_PRESETS = constants.LOADOUT_PRESETS

local M = {}

--- Create a fresh player inventory from a loadout preset key.
-- @param preset_key  One of the keys in LOADOUT_PRESETS (e.g. "infantry")
-- @return inventory table { activeSlot, slots, grenades, selectedGrenade }
function M.create_initial_inventory(preset_key)
    local preset = LOADOUT_PRESETS[preset_key] or LOADOUT_PRESETS.infantry
    local p_def  = WEAPON_CATALOG[preset.primary]
    local s_def  = WEAPON_CATALOG[preset.secondary]

    return {
        activeSlot = 0,
        slots = {
            [0] = { id = p_def.id, clip = p_def.magSize, reserve = p_def.reserveMax },
            [1] = { id = s_def.id, clip = s_def.magSize, reserve = s_def.reserveMax }
        },
        grenades = {
            frag = preset.frag,
            gas  = preset.gas,
            emp  = preset.emp
        },
        selectedGrenade = "frag"
    }
end

--- Get the weapon slot table for the player's currently active weapon.
function M.get_active_weapon_slot(player)
    return player.inventory.slots[player.inventory.activeSlot]
end

--- Get the weapon slot table for the player's holstered (secondary) weapon.
function M.get_holstered_weapon_slot(player)
    return player.inventory.slots[1 - player.inventory.activeSlot]
end

--- Toggle active weapon slot between 0 and 1, cancelling any reload.
function M.swap_weapon(player)
    player.inventory.activeSlot = 1 - player.inventory.activeSlot
    player.reloading = false
    player.reloadTimer = 0
end

--- Replace the currently active weapon with a new weapon (e.g. from a pickup).
-- @param player        Player state table
-- @param new_weapon_id Weapon id key from WEAPON_CATALOG
function M.replace_active_weapon(player, new_weapon_id)
    local w_def = WEAPON_CATALOG[new_weapon_id]
    if not w_def then return end
    player.inventory.slots[player.inventory.activeSlot] = {
        id      = w_def.id,
        clip    = w_def.magSize,
        reserve = w_def.reserveMax
    }
    player.reloading = false
    player.reloadTimer = 0
end

--- Cycle to the next available grenade type (frag → gas → emp), skipping
--- types with count == 0.
function M.cycle_grenade(player)
    local types = { "frag", "gas", "emp" }
    local cur_type = player.inventory.selectedGrenade
    local cur_idx = 1
    for i, t in ipairs(types) do
        if t == cur_type then cur_idx = i; break end
    end
    for i = 1, 3 do
        local next_type = types[((cur_idx - 1 + i) % 3) + 1]
        if player.inventory.grenades[next_type] > 0 then
            player.inventory.selectedGrenade = next_type
            return
        end
    end
end

return M
