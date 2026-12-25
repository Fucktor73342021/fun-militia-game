// ============================================================================
// FUN MILITIA — Room Manager (Matchmaking)
// Manages all active game rooms, room creation, joining, and cleanup.
// ============================================================================
package matchmaking

import (
	"fmt"
	"math/rand"
	"strings"
	"sync"
	"time"

	"funmilitia-server/internal/game"
)

// Room code character set — excludes ambiguous characters (0, 1, I, O).
const roomCodeChars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const roomCodeLength = 6

// RoomStats holds aggregate statistics about rooms for the health endpoint.
type RoomStats struct {
	TotalRooms   int `json:"totalRooms"`
	ActiveRooms  int `json:"activeRooms"`
	TotalClients int `json:"totalClients"`
}

// roomEntry wraps a Room with metadata tracked by the manager.
type roomEntry struct {
	room      *game.Room
	createdAt time.Time
}

// RoomManager maintains the mapping between room codes, clients, and game rooms.
// All exported methods are safe for concurrent use.
type RoomManager struct {
	mu          sync.RWMutex
	rooms       map[string]*roomEntry       // room code → room entry
	clientRooms map[string]string           // client ID → room code
	OnMatchEnd  func(summary game.MatchEndSummary)
}

// NewRoomManager creates an initialized RoomManager ready for use.
func NewRoomManager() *RoomManager {
	return &RoomManager{
		rooms:       make(map[string]*roomEntry),
		clientRooms: make(map[string]string),
	}
}

// CreateRoom generates a unique room code and creates a new game room
// with the given host and configuration. The host is NOT automatically
// added as a client — call JoinRoom or Room.AddClient separately.
func (rm *RoomManager) CreateRoom(hostID string, config game.RoomConfig) *game.Room {
	rm.mu.Lock()
	defer rm.mu.Unlock()

	code := rm.generateCodeLocked()
	room := game.NewRoom(code, hostID, config)
	room.OnMatchEnd = rm.OnMatchEnd
	rm.rooms[code] = &roomEntry{
		room:      room,
		createdAt: time.Now(),
	}
	return room
}

// JoinRoom adds a client to an existing room identified by its room code.
// Returns the room on success, or an error if the room does not exist or is full.
func (rm *RoomManager) JoinRoom(roomCode string, client *game.Client) (*game.Room, error) {
	rm.mu.Lock()
	defer rm.mu.Unlock()

	normalized := strings.ToUpper(strings.TrimSpace(roomCode))
	entry, ok := rm.rooms[normalized]
	if !ok {
		return nil, fmt.Errorf("room %s not found", normalized)
	}

	if !entry.room.AddClient(client) {
		return nil, fmt.Errorf("room %s is full or has ended", normalized)
	}

	rm.clientRooms[client.ID] = normalized
	return entry.room, nil
}

// QuickMatch finds the first available non-full, non-private, non-ended room
// that is in WAITING or PLAYING status. If no suitable room exists, a new one
// is created with default settings (FFA, outpost, 6 players). The client is
// automatically added to the matched room.
func (rm *RoomManager) QuickMatch(client *game.Client) *game.Room {
	rm.mu.Lock()
	defer rm.mu.Unlock()

	// Search for an existing joinable room.
	for _, entry := range rm.rooms {
		r := entry.room
		if r.Config.Private {
			continue
		}
		if r.Status == game.StatusEnded {
			continue
		}
		if r.Status != game.StatusWaiting && r.Status != game.StatusPlaying {
			continue
		}
		if r.ClientCount() >= r.Config.MaxPlayers {
			continue
		}

		if r.AddClient(client) {
			rm.clientRooms[client.ID] = r.Code
			return r
		}
	}

	// No suitable room found — create a new one with defaults.
	code := rm.generateCodeLocked()
	defaultConfig := game.RoomConfig{
		Mode:       "ffa",
		MapID:      "outpost",
		MaxPlayers: 6,
		Private:    false,
	}
	room := game.NewRoom(code, client.ID, defaultConfig)
	room.OnMatchEnd = rm.OnMatchEnd
	rm.rooms[code] = &roomEntry{
		room:      room,
		createdAt: time.Now(),
	}
	room.AddClient(client)
	rm.clientRooms[client.ID] = code
	return room
}

// ListPublicRooms returns summaries of all non-private active/waiting rooms.
func (rm *RoomManager) ListPublicRooms() []game.RoomSummary {
	rm.mu.RLock()
	defer rm.mu.RUnlock()

	list := make([]game.RoomSummary, 0, len(rm.rooms))
	for _, entry := range rm.rooms {
		if entry.room.Config.Private || entry.room.Status == game.StatusEnded {
			continue
		}
		list = append(list, entry.room.GetPublicSummary())
	}
	return list
}

// RemoveClient removes a client from their current room, cleaning up all
// internal mappings. Safe to call even if the client is not in any room.
func (rm *RoomManager) RemoveClient(clientID string) {
	rm.mu.Lock()
	defer rm.mu.Unlock()

	roomCode, ok := rm.clientRooms[clientID]
	if !ok {
		return
	}
	delete(rm.clientRooms, clientID)

	entry, ok := rm.rooms[roomCode]
	if !ok {
		return
	}
	entry.room.RemoveClient(clientID)
}

// GetClientRoom returns the Room that the given client is currently in,
// or nil if the client is not in any room.
func (rm *RoomManager) GetClientRoom(clientID string) *game.Room {
	rm.mu.RLock()
	defer rm.mu.RUnlock()

	roomCode, ok := rm.clientRooms[clientID]
	if !ok {
		return nil
	}
	entry, ok := rm.rooms[roomCode]
	if !ok {
		return nil
	}
	return entry.room
}

// Cleanup removes rooms that have ended with zero clients, and empty rooms
// that have been idle for more than 30 seconds. Should be called periodically.
func (rm *RoomManager) Cleanup() {
	rm.mu.Lock()
	defer rm.mu.Unlock()

	now := time.Now()
	for code, entry := range rm.rooms {
		clientCount := entry.room.ClientCount()

		if clientCount == 0 && entry.room.Status == game.StatusEnded {
			delete(rm.rooms, code)
			continue
		}

		if clientCount == 0 && now.Sub(entry.createdAt) > 30*time.Second {
			delete(rm.rooms, code)
			continue
		}
	}
}

// RoomCount returns the total number of rooms currently tracked.
func (rm *RoomManager) RoomCount() int {
	rm.mu.RLock()
	defer rm.mu.RUnlock()
	return len(rm.rooms)
}

// GetStats returns aggregate statistics about rooms and connected clients.
func (rm *RoomManager) GetStats() RoomStats {
	rm.mu.RLock()
	defer rm.mu.RUnlock()

	stats := RoomStats{
		TotalRooms:   len(rm.rooms),
		TotalClients: len(rm.clientRooms),
	}
	for _, entry := range rm.rooms {
		if entry.room.Status == game.StatusWaiting || entry.room.Status == game.StatusPlaying {
			stats.ActiveRooms++
		}
	}
	return stats
}

// generateCodeLocked produces a unique 6-character alphanumeric room code.
// Must be called with rm.mu held.
func (rm *RoomManager) generateCodeLocked() string {
	for {
		code := make([]byte, roomCodeLength)
		for i := range code {
			code[i] = roomCodeChars[rand.Intn(len(roomCodeChars))]
		}
		candidate := string(code)
		if _, exists := rm.rooms[candidate]; !exists {
			return candidate
		}
	}
}
