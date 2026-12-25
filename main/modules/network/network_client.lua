-- ============================================================================
-- FUN MILITIA — Network Client
-- WebSocket client for multiplayer communication
-- Handles connection, input sending, state receiving, reconnection
-- ============================================================================
local constants = require("main.modules.config.constants")
local NET = constants.NETWORK

local M = {}

-- Connection state
local STATE = {
    DISCONNECTED = "disconnected",
    CONNECTING = "connecting",
    CONNECTED = "connected",
    IN_ROOM = "in_room",
    PLAYING = "playing",
    RECONNECTING = "reconnecting"
}

M.STATE = STATE

--- Create a new network client
function M.new()
    return {
        state = STATE.DISCONNECTED,
        ws = nil,
        server_url = nil,
        player_id = nil,
        room_code = nil,
        last_ack_seq = 0,
        ping = 0,
        last_ping_time = 0,
        heartbeat_timer = 0,
        reconnect_timer = 0,
        reconnect_attempts = 0,
        max_reconnect_attempts = 5,

        -- Received state buffer for interpolation
        state_buffer = {},
        max_buffer_size = 30,

        -- Input sequence counter
        input_seq = 0,

        -- Pending inputs for reconciliation
        pending_inputs = {},

        -- Callbacks
        on_room_joined = nil,
        on_game_state = nil,
        on_player_joined = nil,
        on_player_left = nil,
        on_kill_feed = nil,
        on_match_start = nil,
        on_match_end = nil,
        on_error = nil,
        on_pong = nil,
        on_chat = nil,
    }
end

--- Connect to server
function M.connect(client, server_url)
    client.server_url = server_url
    client.state = STATE.CONNECTING

    -- Defold WebSocket connection
    local params = {
        protocol = "binary"
    }

    local ok, err = pcall(function()
        client.ws = websocket.connect(server_url, params, function(self, conn, data)
            M._on_ws_message(client, data)
        end)
    end)

    if not ok then
        print("[NET] WebSocket connect failed: " .. tostring(err))
        client.state = STATE.DISCONNECTED
        if client.on_error then
            client.on_error("CONNECT_FAILED", tostring(err))
        end
    end
end

--- Disconnect from server
function M.disconnect(client)
    if client.ws then
        pcall(function()
            websocket.disconnect(client.ws)
        end)
        client.ws = nil
    end
    client.state = STATE.DISCONNECTED
    client.room_code = nil
    client.player_id = nil
end

--- Send a message to the server (JSON encoded)
function M.send(client, msg)
    if not client.ws then return false end
    local ok, encoded = pcall(json.encode, msg)
    if ok then
        pcall(function()
            websocket.send(client.ws, encoded)
        end)
        return true
    end
    return false
end

--- Create a room
function M.create_room(client, config, player_name, avatar_config, loadout_weapons, db_player_id, preset)
    return M.send(client, {
        type = "CREATE_ROOM",
        playerName = player_name or "Host",
        dbPlayerId = db_player_id or "",
        preset = preset or "infantry",
        avatarConfig = avatar_config or {},
        loadoutWeapons = loadout_weapons or { primary = "m4", secondary = "deagle" },
        config = {
            mode = config.mode or "ffa",
            map = config.map or "outpost",
            maxPlayers = config.maxPlayers or 6,
            private = config.private or false
        }
    })
end

--- Join a room by code
function M.join_room(client, room_code, player_name, avatar_config, loadout_weapons, db_player_id, preset)
    return M.send(client, {
        type = "JOIN",
        roomCode = room_code,
        playerName = player_name or "Soldier",
        dbPlayerId = db_player_id or "",
        preset = preset or "infantry",
        avatarConfig = avatar_config or {},
        loadoutWeapons = loadout_weapons or { primary = "m4", secondary = "deagle" }
    })
end

--- Quick match
function M.quick_match(client, player_name, avatar_config, loadout_weapons, db_player_id, preset)
    return M.send(client, {
        type = "QUICK_MATCH",
        playerName = player_name or "Soldier",
        dbPlayerId = db_player_id or "",
        preset = preset or "infantry",
        avatarConfig = avatar_config or {},
        loadoutWeapons = loadout_weapons or { primary = "m4", secondary = "deagle" }
    })
end

--- Send player input
function M.send_input(client, input)
    client.input_seq = client.input_seq + 1
    input.seq = client.input_seq

    -- Store for reconciliation
    client.pending_inputs[#client.pending_inputs + 1] = {
        seq = input.seq,
        input = input,
        time = socket and socket.gettime() or os.clock()
    }

    -- Trim old pending inputs
    while #client.pending_inputs > NET.INPUT_BUFFER_SIZE do
        table.remove(client.pending_inputs, 1)
    end

    return M.send(client, {
        type = "INPUT",
        input = input
    })
end

--- Send ready signal
function M.send_ready(client)
    return M.send(client, { type = "READY" })
end

--- Send leave signal
function M.send_leave(client)
    return M.send(client, { type = "LEAVE" })
end

--- Send ping
function M.send_ping(client)
    client.last_ping_time = socket and socket.gettime() or os.clock()
    return M.send(client, {
        type = "PING",
        t = math.floor(client.last_ping_time * 1000)
    })
end

--- Update network client (call each frame)
function M.update(client, dt)
    -- Heartbeat
    client.heartbeat_timer = client.heartbeat_timer + dt
    if client.heartbeat_timer >= NET.HEARTBEAT_INTERVAL then
        client.heartbeat_timer = 0
        if client.state ~= STATE.DISCONNECTED then
            M.send_ping(client)
        end
    end

    -- Reconnection
    if client.state == STATE.RECONNECTING then
        client.reconnect_timer = client.reconnect_timer - dt
        if client.reconnect_timer <= 0 then
            if client.reconnect_attempts < client.max_reconnect_attempts then
                client.reconnect_attempts = client.reconnect_attempts + 1
                M.connect(client, client.server_url)
            else
                client.state = STATE.DISCONNECTED
                if client.on_error then
                    client.on_error("RECONNECT_FAILED", "Max reconnect attempts reached")
                end
            end
        end
    end
end

--- Handle incoming WebSocket messages
function M._on_ws_message(client, data)
    local event = data.event
    if event == (websocket and websocket.EVENT_CONNECTED) or event == "connected" then
        client.state = STATE.CONNECTED
        client.reconnect_attempts = 0
        print("[NET] Connected to server")
        if client.on_connected then
            client.on_connected()
        end
        return
    end

    if event == (websocket and websocket.EVENT_DISCONNECTED) or event == "disconnected" then
        print("[NET] Disconnected from server")
        if client.state == STATE.PLAYING or client.state == STATE.IN_ROOM then
            client.state = STATE.RECONNECTING
            client.reconnect_timer = 2.0
        else
            client.state = STATE.DISCONNECTED
        end
        return
    end

    if event == (websocket and websocket.EVENT_MESSAGE) or event == "message" then
        local ok, msg = pcall(json.decode, data.message)
        if not ok then return end
        M._handle_message(client, msg)
        return
    end

    if event == (websocket and websocket.EVENT_ERROR) or event == "error" then
        print("[NET] WebSocket error: " .. tostring(data.error or data.message))
        if client.on_error then
            client.on_error("WS_ERROR", tostring(data.error or data.message))
        end
        return
    end
end

--- Route parsed messages to appropriate handlers
function M._handle_message(client, msg)
    local msg_type = msg.type

    if msg_type == "ROOM_JOINED" then
        client.player_id = msg.playerId
        client.room_code = msg.roomCode
        client.state = STATE.IN_ROOM
        if client.on_room_joined then
            client.on_room_joined(msg)
        end

    elseif msg_type == "GAME_STATE" then
        -- Buffer state for interpolation
        local buf = client.state_buffer
        buf[#buf + 1] = {
            tick = msg.tick,
            time = socket and socket.gettime() or os.clock(),
            data = msg
        }
        while #buf > client.max_buffer_size do
            table.remove(buf, 1)
        end

        -- Acknowledge and reconcile
        client.last_ack_seq = msg.ack or 0
        M._reconcile_inputs(client)

        if client.on_game_state then
            client.on_game_state(msg)
        end

    elseif msg_type == "PLAYER_JOINED" then
        if client.on_player_joined then
            client.on_player_joined(msg.player)
        end

    elseif msg_type == "PLAYER_LEFT" then
        if client.on_player_left then
            client.on_player_left(msg.playerId)
        end

    elseif msg_type == "KILL_FEED" then
        if client.on_kill_feed then
            client.on_kill_feed(msg.killerName, msg.victimName, msg.weapon)
        end

    elseif msg_type == "MATCH_START" then
        client.state = STATE.PLAYING
        if client.on_match_start then
            client.on_match_start(msg)
        end

    elseif msg_type == "MATCH_END" then
        client.state = STATE.IN_ROOM
        if client.on_match_end then
            client.on_match_end(msg)
        end

    elseif msg_type == "PONG" then
        local now = socket and socket.gettime() or os.clock()
        client.ping = math.floor((now - client.last_ping_time) * 1000)
        if client.on_pong then
            client.on_pong(client.ping)
        end

    elseif msg_type == "CHAT" then
        if client.on_chat then
            client.on_chat(msg.senderName, msg.text)
        end

    elseif msg_type == "ERROR" then
        if client.on_error then
            client.on_error(msg.code, msg.message)
        end
    end
end

--- Reconcile pending inputs after server ack
function M._reconcile_inputs(client)
    local ack = client.last_ack_seq
    local new_pending = {}
    for _, entry in ipairs(client.pending_inputs) do
        if entry.seq > ack then
            new_pending[#new_pending + 1] = entry
        end
    end
    client.pending_inputs = new_pending
end

--- Get interpolated remote player state
function M.get_interpolated_state(client, render_time)
    local buf = client.state_buffer
    if #buf < 2 then
        return buf[#buf] and buf[#buf].data or nil
    end

    -- Find two states to interpolate between
    local delay = NET.INTERPOLATION_DELAY
    local target_time = render_time - delay

    for i = #buf - 1, 1, -1 do
        if buf[i].time <= target_time and buf[i + 1].time >= target_time then
            local t0 = buf[i].time
            local t1 = buf[i + 1].time
            local alpha = (target_time - t0) / (t1 - t0)
            alpha = math.max(0, math.min(1, alpha))
            return buf[i + 1].data, alpha, buf[i].data
        end
    end

    return buf[#buf].data
end

return M
