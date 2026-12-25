// ============================================================================
// FUN MILITIA — Room Manager Unit Tests
// ============================================================================
package matchmaking

import (
	"testing"

	"funmilitia-server/internal/game"
)

func TestCreateRoom(t *testing.T) {
	rm := NewRoomManager()
	config := game.RoomConfig{
		Mode:       "ffa",
		MapID:      "outpost",
		MaxPlayers: 6,
		Private:    false,
	}

	room := rm.CreateRoom("host_1", config)
	if room == nil {
		t.Fatal("Expected room to be created, got nil")
	}

	if len(room.Code) != roomCodeLength {
		t.Errorf("Expected room code length %d, got %d (%s)", roomCodeLength, len(room.Code), room.Code)
	}

	if room.HostID != "host_1" {
		t.Errorf("Expected host 'host_1', got '%s'", room.HostID)
	}

	stats := rm.GetStats()
	if stats.TotalRooms != 1 {
		t.Errorf("Expected TotalRooms = 1, got %d", stats.TotalRooms)
	}
}

func TestJoinRoom(t *testing.T) {
	rm := NewRoomManager()
	config := game.RoomConfig{
		Mode:       "tdm",
		MapID:      "catacombs",
		MaxPlayers: 2,
	}

	room := rm.CreateRoom("host_1", config)
	client1 := game.NewClient("c1", nil)
	client1.PlayerName = "Soldier1"

	joinedRoom, err := rm.JoinRoom(room.Code, client1)
	if err != nil {
		t.Fatalf("Unexpected error joining room: %v", err)
	}
	if joinedRoom.Code != room.Code {
		t.Errorf("Expected room code %s, got %s", room.Code, joinedRoom.Code)
	}

	// Join with client 2 (fills room)
	client2 := game.NewClient("c2", nil)
	_, err = rm.JoinRoom(room.Code, client2)
	if err != nil {
		t.Fatalf("Failed to join non-full room: %v", err)
	}

	// Client 3 should be rejected because room is full
	client3 := game.NewClient("c3", nil)
	_, err = rm.JoinRoom(room.Code, client3)
	if err == nil {
		t.Error("Expected error when joining full room, got nil")
	}

	// Non-existent room code
	_, err = rm.JoinRoom("INVALID", client3)
	if err == nil {
		t.Error("Expected error for non-existent room code, got nil")
	}
}

func TestQuickMatch(t *testing.T) {
	rm := NewRoomManager()

	c1 := game.NewClient("qm_1", nil)
	r1 := rm.QuickMatch(c1)
	if r1 == nil {
		t.Fatal("Expected QuickMatch to create/join a room")
	}

	// Second client should join the same room
	c2 := game.NewClient("qm_2", nil)
	r2 := rm.QuickMatch(c2)
	if r2.Code != r1.Code {
		t.Errorf("Expected second client to join room %s, got %s", r1.Code, r2.Code)
	}
}
