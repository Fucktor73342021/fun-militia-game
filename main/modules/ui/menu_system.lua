-- ============================================================================
-- FUN MILITIA — Menu System
-- Main menu, lobby, loadout selection, settings, match results
-- ============================================================================
local constants = require("main.modules.config.constants")

local M = {}

-- Menu screens
M.SCREEN = {
    MAIN_MENU = "main_menu",
    LOBBY = "lobby",
    LOADOUT = "loadout",
    SETTINGS = "settings",
    JOIN_ROOM = "join_room",
    CREATE_ROOM = "create_room",
    MATCH_RESULTS = "match_results",
    CREDITS = "credits",
}

--- Create menu state
function M.new()
    return {
        current_screen = M.SCREEN.MAIN_MENU,
        previous_screen = nil,

        -- Player profile
        player_name = "Soldier",
        player_uid = "",
        db_player_id = "",
        level = 1,
        xp = 0,
        coins = 1120,
        cash = 71,
        selected_primary = "m4",
        selected_secondary = "uzi",
        selected_preset = "infantry",
        selected_color = "#f59e0b",
        selected_hat = "helmet",
        selected_mode = "ffa",
        selected_map = "outpost",
        online_enabled = true,

        -- Room settings
        room_code_input = "",
        create_room_config = {
            mode = "ffa",
            map = "outpost",
            maxPlayers = 6,
            private = false,
        },

        -- Lobby state
        lobby_players = {},
        is_host = false,
        is_ready = false,
        room_code = "",

        -- Settings
        settings = {
            quality = 2,  -- 1=Low, 2=Medium, 3=High
            master_volume = 1.0,
            music_volume = 0.7,
            sfx_volume = 1.0,
            sensitivity = 1.0,
            show_fps = false,
        },

        -- Match results
        match_results = {
            rankings = {},
            winner = "",
        },

        -- UI state
        selected_button = 0,
        scroll_offset = 0,
    }
end

--- Navigate to a screen
function M.go_to(menu, screen)
    menu.previous_screen = menu.current_screen
    menu.current_screen = screen
    menu.selected_button = 0
    menu.scroll_offset = 0
end

--- Go back to previous screen
function M.go_back(menu)
    if menu.previous_screen then
        menu.current_screen = menu.previous_screen
        menu.previous_screen = nil
    else
        menu.current_screen = M.SCREEN.MAIN_MENU
    end
end

--- Get available weapons for loadout selection
function M.get_weapon_list()
    local weapons = {}
    for id, def in pairs(constants.WEAPON_CATALOG) do
        weapons[#weapons + 1] = {
            id = id,
            name = def.name,
            category = def.category,
            rarity = def.rarity,
            damage = def.damage,
            fireRate = def.fireRateMs,
            magSize = def.magSize,
        }
    end
    table.sort(weapons, function(a, b) return a.category < b.category end)
    return weapons
end

--- Get available maps
function M.get_map_list()
    return {
        { id = "outpost", name = "OUTPOST", description = "Military base with guard towers" },
        { id = "catacombs", name = "CATACOMBS", description = "Underground cave system" },
        { id = "hightower", name = "HIGHTOWER", description = "Vertical combat arena" },
    }
end

--- Get game modes
function M.get_mode_list()
    return {
        { id = "ffa", name = "FREE FOR ALL", description = "Every player for themselves" },
        { id = "tdm", name = "TEAM DEATHMATCH", description = "Alpha vs Bravo" },
        { id = "survival", name = "SURVIVAL", description = "Limited lives, last one standing" },
        { id = "practice", name = "PRACTICE", description = "No time limit, bots only" },
    }
end

--- Set match results for display
function M.set_match_results(menu, rankings, winner)
    menu.match_results.rankings = rankings
    menu.match_results.winner = winner
    M.go_to(menu, M.SCREEN.MATCH_RESULTS)
end

--- Apply settings
function M.apply_settings(menu, audio_manager)
    if audio_manager then
        audio_manager.set_master_volume(menu.settings.master_volume)
        audio_manager.set_music_volume(menu.settings.music_volume)
        audio_manager.set_sfx_volume(menu.settings.sfx_volume)
    end
end

--- Save settings to persistent storage
function M.save_settings(menu)
    local data = sys.serialize(menu.settings)
    local path = sys.get_save_file("fun_militia", "settings")
    sys.save(path, menu.settings)
end

--- Load settings from persistent storage
function M.load_settings(menu)
    local path = sys.get_save_file("fun_militia", "settings")
    local loaded = sys.load(path)
    if loaded and loaded.quality then
        menu.settings = loaded
    end
end

return M
