// ============================================================================
// FUN MILITIA — Authoritative Game Server (Go)
// Main entry point: HTTP REST APIs, WebSocket upgrade, matchmaking & PostgreSQL
// ============================================================================
package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/gorilla/websocket"

	"funmilitia-server/internal/db"
	"funmilitia-server/internal/game"
	"funmilitia-server/internal/matchmaking"
)

var upgrader = websocket.Upgrader{
	ReadBufferSize:  4096,
	WriteBufferSize: 4096,
	CheckOrigin: func(r *http.Request) bool {
		return true
	},
}

type Server struct {
	mu        sync.RWMutex
	rooms     *matchmaking.RoomManager
	clients   map[string]*game.Client
	database  *db.DB
	startedAt time.Time
	nextID    int
}

func NewServer(database *db.DB) *Server {
	s := &Server{
		rooms:     matchmaking.NewRoomManager(),
		clients:   make(map[string]*game.Client),
		database:  database,
		startedAt: time.Now(),
		nextID:    1,
	}
	s.rooms.OnMatchEnd = s.handleMatchEnd
	return s
}

func (s *Server) handleMatchEnd(summary game.MatchEndSummary) {
	if s.database == nil {
		return
	}

	winnerDBID := summary.WinnerDBID
	matchID, err := s.database.RecordMatch(
		summary.RoomCode,
		summary.Mode,
		summary.MapID,
		len(summary.Participants),
		winnerDBID,
	)
	if err != nil {
		log.Printf("[DB] RecordMatch error: %v", err)
		return
	}

	for _, p := range summary.Participants {
		if p.IsBot || p.DBPlayerID == "" {
			continue
		}
		if err := s.database.RecordMatchParticipant(matchID, p.DBPlayerID, p.Team, p.Kills, p.Deaths, p.Score); err != nil {
			log.Printf("[DB] RecordMatchParticipant error (%s): %v", p.DBPlayerID, err)
		}
		if err := s.database.IncrementStats(p.DBPlayerID, summary.Mode, p.Kills, p.Deaths, p.Won, summary.DurationSeconds); err != nil {
			log.Printf("[DB] IncrementStats error (%s): %v", p.DBPlayerID, err)
		}
		xpEarned := 40 + p.Kills*25
		coinsEarned := 20 + p.Kills*10
		if p.Won {
			xpEarned += 75
			coinsEarned += 50
		}
		if _, err := s.database.AddPlayerProgression(p.DBPlayerID, xpEarned, coinsEarned, 0); err != nil {
			log.Printf("[DB] AddPlayerProgression error (%s): %v", p.DBPlayerID, err)
		}
	}
}

func (s *Server) handleWebSocket(w http.ResponseWriter, r *http.Request) {
	conn, err := upgrader.Upgrade(w, r, nil)
	if err != nil {
		log.Printf("[WS] Upgrade error: %v", err)
		return
	}

	s.mu.Lock()
	clientID := fmt.Sprintf("p_%d_%d", s.nextID, time.Now().UnixMilli()%10000)
	s.nextID++
	client := game.NewClient(clientID, conn)
	s.clients[clientID] = client
	s.mu.Unlock()

	log.Printf("[WS] Client connected: %s from %s", clientID, r.RemoteAddr)
	go s.clientReadLoop(client)
}

func (s *Server) clientReadLoop(client *game.Client) {
	defer func() {
		s.removeClient(client)
		client.Close()
	}()

	client.Conn.SetReadDeadline(time.Now().Add(60 * time.Second))
	client.Conn.SetPongHandler(func(string) error {
		client.Conn.SetReadDeadline(time.Now().Add(60 * time.Second))
		return nil
	})

	for {
		_, message, err := client.Conn.ReadMessage()
		if err != nil {
			if websocket.IsUnexpectedCloseError(err, websocket.CloseGoingAway, websocket.CloseNormalClosure) {
				log.Printf("[WS] Read error for %s: %v", client.ID, err)
			}
			return
		}

		client.Conn.SetReadDeadline(time.Now().Add(60 * time.Second))
		s.handleMessage(client, message)
	}
}

func (s *Server) handleMessage(client *game.Client, raw []byte) {
	var baseMsg map[string]json.RawMessage
	if err := json.Unmarshal(raw, &baseMsg); err != nil {
		log.Printf("[MSG] JSON parse error from %s: %v", client.ID, err)
		return
	}

	msgTypeRaw, ok := baseMsg["type"]
	if !ok {
		return
	}

	var msgType string
	json.Unmarshal(msgTypeRaw, &msgType)

	switch msgType {
	case "CREATE_ROOM":
		s.handleCreateRoom(client, baseMsg)
	case "JOIN":
		s.handleJoinRoom(client, baseMsg)
	case "QUICK_MATCH":
		s.handleQuickMatch(client, baseMsg)
	case "INPUT":
		s.handleInput(client, baseMsg)
	case "READY":
		s.handleReady(client)
	case "LEAVE":
		s.handleLeaveRoom(client)
	case "PING":
		s.handlePing(client, baseMsg)
	case "CHAT":
		s.handleChat(client, baseMsg)
	default:
		log.Printf("[MSG] Unknown message type from %s: %s", client.ID, msgType)
	}
}

type clientJoinMeta struct {
	PlayerName   string `json:"playerName"`
	DBPlayerID   string `json:"dbPlayerId"`
	FirebaseUID  string `json:"firebaseUid"`
	Preset       string `json:"preset"`
	AvatarConfig struct {
		Color string `json:"color"`
		Hat   string `json:"hat"`
	} `json:"avatarConfig"`
	LoadoutWeapons struct {
		Primary   string `json:"primary"`
		Secondary string `json:"secondary"`
	} `json:"loadoutWeapons"`
}

func (s *Server) applyClientMetadata(client *game.Client, msg map[string]json.RawMessage) {
	raw, _ := json.Marshal(msg)
	var meta clientJoinMeta
	json.Unmarshal(raw, &meta)

	if name := strings.TrimSpace(meta.PlayerName); name != "" {
		if len(name) > 24 {
			name = name[:24]
		}
		client.PlayerName = name
	}
	if meta.DBPlayerID != "" {
		client.DBPlayerID = meta.DBPlayerID
	} else if client.DBPlayerID == "" && meta.FirebaseUID != "" && s.database != nil {
		if p, err := s.database.EnsurePlayer(meta.FirebaseUID, client.PlayerName, client.PlayerName, "{}"); err == nil && p != nil {
			client.DBPlayerID = p.ID
		}
	}
	if meta.AvatarConfig.Color != "" {
		client.AvatarColor = meta.AvatarConfig.Color
	}
	if meta.AvatarConfig.Hat != "" {
		client.AvatarHat = meta.AvatarConfig.Hat
	}
	if meta.Preset != "" {
		client.Preset = meta.Preset
	}
	if meta.LoadoutWeapons.Primary != "" {
		client.Primary = meta.LoadoutWeapons.Primary
	}
	if meta.LoadoutWeapons.Secondary != "" {
		client.Secondary = meta.LoadoutWeapons.Secondary
	}
}

func (s *Server) leaveCurrentRoomOnly(client *game.Client) {
	if client.RoomCode != "" {
		s.rooms.RemoveClient(client.ID)
		client.RoomCode = ""
		client.SetReady(false)
	}
}

func (s *Server) handleCreateRoom(client *game.Client, msg map[string]json.RawMessage) {
	s.leaveCurrentRoomOnly(client)
	s.applyClientMetadata(client, msg)

	var config struct {
		Mode       string `json:"mode"`
		Map        string `json:"map"`
		MaxPlayers int    `json:"maxPlayers"`
		Private    bool   `json:"private"`
	}
	if configRaw, ok := msg["config"]; ok {
		json.Unmarshal(configRaw, &config)
	}

	if config.Mode == "" {
		config.Mode = "ffa"
	}
	if config.Map == "" {
		config.Map = "outpost"
	}
	if config.MaxPlayers < 2 {
		config.MaxPlayers = 6
	}
	if config.MaxPlayers > 8 {
		config.MaxPlayers = 8
	}

	room := s.rooms.CreateRoom(client.ID, game.RoomConfig{
		Mode:       config.Mode,
		MapID:      config.Map,
		MaxPlayers: config.MaxPlayers,
		Private:    config.Private,
	})

	if _, err := s.rooms.JoinRoom(room.Code, client); err != nil {
		client.SendJSON(map[string]interface{}{
			"type":    "ERROR",
			"code":    "CREATE_FAILED",
			"message": err.Error(),
		})
		return
	}

	client.RoomCode = room.Code
	log.Printf("[ROOM] Created room %s by %s (mode=%s map=%s max=%d)",
		room.Code, client.ID, config.Mode, config.Map, config.MaxPlayers)
}

func (s *Server) handleJoinRoom(client *game.Client, msg map[string]json.RawMessage) {
	s.leaveCurrentRoomOnly(client)
	s.applyClientMetadata(client, msg)

	var joinData struct {
		RoomCode string `json:"roomCode"`
	}
	raw, _ := json.Marshal(msg)
	json.Unmarshal(raw, &joinData)

	room, err := s.rooms.JoinRoom(joinData.RoomCode, client)
	if err != nil {
		client.SendJSON(map[string]interface{}{
			"type":    "ERROR",
			"code":    "JOIN_FAILED",
			"message": err.Error(),
		})
		return
	}

	client.RoomCode = room.Code
	log.Printf("[ROOM] %s joined room %s (%d/%d)",
		client.PlayerName, room.Code, room.ClientCount(), room.Config.MaxPlayers)
}

func (s *Server) handleQuickMatch(client *game.Client, msg map[string]json.RawMessage) {
	s.leaveCurrentRoomOnly(client)
	s.applyClientMetadata(client, msg)

	room := s.rooms.QuickMatch(client)
	client.RoomCode = room.Code

	log.Printf("[MATCHMAKING] %s matched to room %s", client.PlayerName, room.Code)
}

func (s *Server) handleInput(client *game.Client, msg map[string]json.RawMessage) {
	if inputRaw, ok := msg["input"]; ok {
		var input game.PlayerInput
		json.Unmarshal(inputRaw, &input)
		client.SetLastInput(input)
	}
}

func (s *Server) handleReady(client *game.Client) {
	room := s.rooms.GetClientRoom(client.ID)
	if room != nil {
		room.SetClientReady(client.ID)
	}
}

func (s *Server) handleLeaveRoom(client *game.Client) {
	s.leaveCurrentRoomOnly(client)
}

func (s *Server) handleChat(client *game.Client, msg map[string]json.RawMessage) {
	var chatData struct {
		Text    string `json:"text"`
		Message string `json:"message"`
	}
	raw, _ := json.Marshal(msg)
	json.Unmarshal(raw, &chatData)

	text := strings.TrimSpace(chatData.Text)
	if text == "" {
		text = strings.TrimSpace(chatData.Message)
	}
	if text == "" {
		return
	}
	if len(text) > 200 {
		text = text[:200]
	}

	room := s.rooms.GetClientRoom(client.ID)
	if room != nil {
		room.BroadcastChat(client.ID, client.PlayerName, text)
	}
}

func (s *Server) handlePing(client *game.Client, msg map[string]json.RawMessage) {
	var t float64
	if tRaw, ok := msg["t"]; ok {
		json.Unmarshal(tRaw, &t)
	}
	client.SendJSON(map[string]interface{}{
		"type":       "PONG",
		"t":          t,
		"serverTime": time.Now().UnixMilli(),
	})
}

func (s *Server) removeClient(client *game.Client) {
	s.mu.Lock()
	delete(s.clients, client.ID)
	s.mu.Unlock()

	s.leaveCurrentRoomOnly(client)
}

func (s *Server) startCleanup() {
	ticker := time.NewTicker(30 * time.Second)
	go func() {
		for range ticker.C {
			s.rooms.Cleanup()
			s.mu.RLock()
			log.Printf("[STATUS] Clients: %d, Rooms: %d",
				len(s.clients), s.rooms.RoomCount())
			s.mu.RUnlock()
		}
	}()
}

func (s *Server) startKeepalive() {
	ticker := time.NewTicker(30 * time.Second)
	go func() {
		for range ticker.C {
			s.mu.RLock()
			for _, client := range s.clients {
				client.Conn.WriteMessage(websocket.PingMessage, nil)
			}
			s.mu.RUnlock()
		}
	}()
}

func withCORS(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Access-Control-Allow-Origin", "*")
		w.Header().Set("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
		w.Header().Set("Access-Control-Allow-Headers", "Content-Type, Authorization")
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		next(w, r)
	}
}

func (s *Server) writeHealth(w http.ResponseWriter, r *http.Request) {
	stats := s.rooms.GetStats()
	json.NewEncoder(w).Encode(map[string]interface{}{
		"status":        "ok",
		"service":       "fun-militia-server",
		"dbConnected":   s.database != nil,
		"totalRooms":    stats.TotalRooms,
		"activeRooms":   stats.ActiveRooms,
		"totalClients":  stats.TotalClients,
		"uptimeSeconds": int(time.Since(s.startedAt).Seconds()),
		"serverTime":    time.Now().UTC().Format(time.RFC3339),
	})
}

func (s *Server) handleListRooms(w http.ResponseWriter, r *http.Request) {
	rooms := s.rooms.ListPublicRooms()
	json.NewEncoder(w).Encode(map[string]interface{}{
		"rooms": rooms,
		"count": len(rooms),
	})
}

func (s *Server) handlePlayerAuth(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		w.WriteHeader(http.StatusMethodNotAllowed)
		json.NewEncoder(w).Encode(map[string]string{"error": "method not allowed"})
		return
	}

	var req struct {
		UID          string          `json:"uid"`
		Username     string          `json:"username"`
		DisplayName  string          `json:"displayName"`
		AvatarConfig json.RawMessage `json:"avatarConfig"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		w.WriteHeader(http.StatusBadRequest)
		json.NewEncoder(w).Encode(map[string]string{"error": "invalid json"})
		return
	}

	if strings.TrimSpace(req.UID) == "" {
		w.WriteHeader(http.StatusBadRequest)
		json.NewEncoder(w).Encode(map[string]string{"error": "uid is required"})
		return
	}

	avatarStr := "{}"
	if len(req.AvatarConfig) > 0 {
		avatarStr = string(req.AvatarConfig)
	}

	if s.database == nil {
		name := strings.TrimSpace(req.DisplayName)
		if name == "" {
			name = strings.TrimSpace(req.Username)
		}
		if name == "" {
			name = "Soldier"
		}
		json.NewEncoder(w).Encode(map[string]interface{}{
			"dbConnected": false,
			"player": map[string]interface{}{
				"id":          req.UID,
				"firebaseUid": req.UID,
				"username":    name,
				"displayName": name,
				"level":       1,
				"xp":          0,
				"coins":       500,
				"cash":        25,
			},
		})
		return
	}

	player, err := s.database.EnsurePlayer(req.UID, req.Username, req.DisplayName, avatarStr)
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}

	json.NewEncoder(w).Encode(map[string]interface{}{
		"dbConnected": true,
		"player":      player,
	})
}

func (s *Server) handlePlayerProgression(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		w.WriteHeader(http.StatusMethodNotAllowed)
		json.NewEncoder(w).Encode(map[string]string{"error": "method not allowed"})
		return
	}

	var req struct {
		PlayerID   string `json:"playerId"`
		DeltaXP    int    `json:"deltaXp"`
		DeltaCoins int    `json:"deltaCoins"`
		DeltaCash  int    `json:"deltaCash"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		w.WriteHeader(http.StatusBadRequest)
		json.NewEncoder(w).Encode(map[string]string{"error": "invalid json"})
		return
	}
	if req.PlayerID == "" {
		w.WriteHeader(http.StatusBadRequest)
		json.NewEncoder(w).Encode(map[string]string{"error": "playerId is required"})
		return
	}

	if s.database == nil {
		json.NewEncoder(w).Encode(map[string]interface{}{"dbConnected": false})
		return
	}

	player, err := s.database.AddPlayerProgression(req.PlayerID, req.DeltaXP, req.DeltaCoins, req.DeltaCash)
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}

	json.NewEncoder(w).Encode(map[string]interface{}{
		"dbConnected": true,
		"player":      player,
	})
}

func (s *Server) handleLeaderboard(w http.ResponseWriter, r *http.Request) {
	mode := r.URL.Query().Get("mode")
	if mode == "" {
		mode = "ffa"
	}
	limit := 25
	if lStr := r.URL.Query().Get("limit"); lStr != "" {
		if parsed, err := strconv.Atoi(lStr); err == nil && parsed > 0 && parsed <= 100 {
			limit = parsed
		}
	}

	if s.database == nil {
		json.NewEncoder(w).Encode(map[string]interface{}{
			"mode":        mode,
			"dbConnected": false,
			"entries":     []db.LeaderboardEntry{},
		})
		return
	}

	entries, err := s.database.GetLeaderboard(mode, limit)
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	if entries == nil {
		entries = []db.LeaderboardEntry{}
	}

	json.NewEncoder(w).Encode(map[string]interface{}{
		"mode":        mode,
		"dbConnected": true,
		"entries":     entries,
	})
}

func (s *Server) handleMatches(w http.ResponseWriter, r *http.Request) {
	limit := 20
	if lStr := r.URL.Query().Get("limit"); lStr != "" {
		if parsed, err := strconv.Atoi(lStr); err == nil && parsed > 0 && parsed <= 100 {
			limit = parsed
		}
	}

	if s.database == nil {
		json.NewEncoder(w).Encode(map[string]interface{}{
			"dbConnected": false,
			"matches":     []db.MatchRecord{},
		})
		return
	}

	matches, err := s.database.GetRecentMatches(limit)
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(map[string]string{"error": err.Error()})
		return
	}
	if matches == nil {
		matches = []db.MatchRecord{}
	}

	json.NewEncoder(w).Encode(map[string]interface{}{
		"dbConnected": true,
		"matches":     matches,
	})
}

func (s *Server) setupRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/", withCORS(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/" {
			w.WriteHeader(http.StatusNotFound)
			json.NewEncoder(w).Encode(map[string]string{"error": "not found"})
			return
		}
		json.NewEncoder(w).Encode(map[string]interface{}{
			"service":     "Fun Militia Game Server",
			"status":      "ok",
			"dbConnected": s.database != nil,
			"websocket":   "/ws",
			"endpoints": []string{
				"/health",
				"/api/health",
				"/api/rooms",
				"/api/players/auth",
				"/api/players/progression",
				"/api/leaderboard",
				"/api/matches",
			},
		})
	}))
	mux.HandleFunc("/ws", s.handleWebSocket)
	mux.HandleFunc("/health", withCORS(s.writeHealth))
	mux.HandleFunc("/api/health", withCORS(s.writeHealth))
	mux.HandleFunc("/api/rooms", withCORS(s.handleListRooms))
	mux.HandleFunc("/api/players/auth", withCORS(s.handlePlayerAuth))
	mux.HandleFunc("/api/players/progression", withCORS(s.handlePlayerProgression))
	mux.HandleFunc("/api/leaderboard", withCORS(s.handleLeaderboard))
	mux.HandleFunc("/api/matches", withCORS(s.handleMatches))
}

func connectDatabaseFromEnv() *db.DB {
	dsn := strings.TrimSpace(os.Getenv("DATABASE_URL"))
	if dsn == "" {
		host := strings.TrimSpace(os.Getenv("PGHOST"))
		user := strings.TrimSpace(os.Getenv("PGUSER"))
		pass := os.Getenv("PGPASSWORD")
		name := strings.TrimSpace(os.Getenv("PGDATABASE"))
		portStr := strings.TrimSpace(os.Getenv("PGPORT"))
		if host != "" && user != "" && name != "" {
			port := 5432
			if p, err := strconv.Atoi(portStr); err == nil && p > 0 {
				port = p
			}
			sslMode := strings.TrimSpace(os.Getenv("PGSSLMODE"))
			if sslMode == "" {
				sslMode = "require"
			}
			database, err := db.NewDB(db.Config{
				Host:     host,
				Port:     port,
				User:     user,
				Password: pass,
				DBName:   name,
				SSLMode:  sslMode,
			})
			if err != nil {
				log.Printf("[DB] PostgreSQL unavailable via PG* env: %v (running in memory-only mode)", err)
				return nil
			}
			log.Printf("[DB] PostgreSQL connected and migrations applied")
			return database
		}
		log.Printf("[DB] DATABASE_URL not set; running in memory-only mode")
		return nil
	}

	database, err := db.NewDBFromURL(dsn)
	if err != nil {
		log.Printf("[DB] PostgreSQL connection failed: %v (running in memory-only mode)", err)
		return nil
	}
	log.Printf("[DB] PostgreSQL connected and migrations applied")
	return database
}

func main() {
	portFlag := flag.Int("port", 8080, "Server port")
	flag.Parse()

	port := *portFlag
	if envPort := strings.TrimSpace(os.Getenv("PORT")); envPort != "" {
		if parsed, err := strconv.Atoi(envPort); err == nil && parsed > 0 {
			port = parsed
		}
	}

	database := connectDatabaseFromEnv()
	if database != nil {
		defer database.Close()
	}

	server := NewServer(database)
	server.startCleanup()
	server.startKeepalive()

	mux := http.NewServeMux()
	server.setupRoutes(mux)

	addr := fmt.Sprintf(":%d", port)
	log.Printf("[FUN MILITIA SERVER] Starting on %s (db=%v)", addr, database != nil)
	if err := http.ListenAndServe(addr, mux); err != nil {
		log.Fatalf("Server failed: %v", err)
	}
}
