-- ============================================================================
-- FUN MILITIA — Match Manager
-- Game mode logic: FFA, TDM, Survival, Practice
-- ============================================================================
local constants = require("main.modules.config.constants")
local MATCH = constants.MATCH

local M = {}

--- Create a new match manager
function M.new(mode, map_id)
    return {
        mode = mode or "ffa",
        map_id = map_id or "outpost",
        state = {
            mode = mode or "ffa",
            timeRemaining = (mode == "practice") and MATCH.PRACTICE_TIME or MATCH.MATCH_TIME,
            killLimit = MATCH.FFA_KILL_LIMIT,
            teamKillLimit = MATCH.TDM_KILL_LIMIT,
            teamScores = { alpha = 0, bravo = 0 }
        },
        status = "WAITING", -- WAITING, PLAYING, ENDED
        kill_feed = {},
    }
end

--- Start a new match
function M.start_match(manager, players, map)
    manager.status = "PLAYING"
    manager.state.timeRemaining = (manager.mode == "practice") and MATCH.PRACTICE_TIME or MATCH.MATCH_TIME
    manager.state.teamScores = { alpha = 0, bravo = 0 }
    manager.kill_feed = {}

    -- Reset all player scores
    for _, p in ipairs(players) do
        p.kills = 0
        p.deaths = 0
        p.damageDealt = 0
        p.lives = MATCH.SURVIVAL_LIVES
        p.eliminated = false
    end
end

--- Handle a kill event, returns match_end_reason or nil
function M.handle_kill(manager, killer, victim, weapon_name)
    -- Track kill (deaths already incremented by health_system.apply_damage)
    if killer.id ~= victim.id then
        killer.kills = killer.kills + 1
    end

    -- Kill feed
    manager.kill_feed[#manager.kill_feed + 1] = {
        killer = killer.name,
        victim = victim.name,
        weapon = weapon_name,
        time = os.clock()
    }
    -- Keep only last 10
    while #manager.kill_feed > 10 do
        table.remove(manager.kill_feed, 1)
    end

    -- Mode-specific logic
    if manager.mode == "survival" then
        victim.lives = math.max(0, victim.lives - 1)
        if victim.lives <= 0 then
            victim.eliminated = true
            victim.respawnTimer = 99999
        end
        -- Check if only one player remains
        -- (caller should provide all players for this check)
        return nil -- Caller handles survival check

    elseif manager.mode == "tdm" then
        local scoring_team
        if killer.id ~= victim.id then
            scoring_team = killer.team
        else
            scoring_team = (victim.team == "alpha") and "bravo" or "alpha"
        end
        manager.state.teamScores[scoring_team] = manager.state.teamScores[scoring_team] + 1
        if manager.state.teamScores[scoring_team] >= MATCH.TDM_KILL_LIMIT then
            return scoring_team:upper() .. " TEAM VICTORY!"
        end

    elseif manager.mode == "ffa" then
        if killer.kills >= MATCH.FFA_KILL_LIMIT then
            return killer.name .. " reached " .. MATCH.FFA_KILL_LIMIT .. " kills!"
        end
    end

    return nil
end

--- Check survival mode win condition
function M.check_survival_winner(manager, players)
    if manager.mode ~= "survival" then return nil end
    local alive = {}
    for _, p in ipairs(players) do
        if not p.eliminated then
            alive[#alive + 1] = p
        end
    end
    if #alive <= 1 then
        local winner = alive[1]
        return "SURVIVAL CHAMPION: " .. (winner and winner.name or "Unknown") .. "!"
    end
    return nil
end

--- Get sorted rankings
function M.get_rankings(players)
    local sorted = {}
    for _, p in ipairs(players) do
        sorted[#sorted + 1] = { name = p.name, kills = p.kills, deaths = p.deaths }
    end
    table.sort(sorted, function(a, b)
        if a.kills ~= b.kills then return a.kills > b.kills end
        return a.deaths < b.deaths
    end)
    return sorted
end

--- End the match
function M.end_match(manager, reason)
    manager.status = "ENDED"
    return reason
end

--- Get the current match state for network replication
function M.get_match_state(manager)
    return {
        mode = manager.mode,
        timeRemaining = math.floor(manager.state.timeRemaining),
        teamScores = manager.state.teamScores
    }
end

return M
