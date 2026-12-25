package main

import (
	"bytes"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"funmilitia-server/internal/game"
)

func TestHealthAndRoomsEndpoints(t *testing.T) {
	srv := NewServer(nil)
	mux := http.NewServeMux()
	srv.setupRoutes(mux)

	// Root info endpoint
	req := httptest.NewRequest(http.MethodGet, "/", nil)
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("GET / expected 200, got %d", rec.Code)
	}

	// CORS preflight
	reqOpt := httptest.NewRequest(http.MethodOptions, "/api/health", nil)
	recOpt := httptest.NewRecorder()
	mux.ServeHTTP(recOpt, reqOpt)
	if recOpt.Code != http.StatusNoContent {
		t.Fatalf("OPTIONS /api/health expected 204, got %d", recOpt.Code)
	}
	if recOpt.Header().Get("Access-Control-Allow-Origin") != "*" {
		t.Errorf("Expected wildcard CORS header")
	}

	// Health JSON
	reqHealth := httptest.NewRequest(http.MethodGet, "/api/health", nil)
	recHealth := httptest.NewRecorder()
	mux.ServeHTTP(recHealth, reqHealth)
	if recHealth.Code != http.StatusOK {
		t.Fatalf("GET /api/health expected 200, got %d", recHealth.Code)
	}
	var healthPayload map[string]interface{}
	if err := json.Unmarshal(recHealth.Body.Bytes(), &healthPayload); err != nil {
		t.Fatalf("Invalid health JSON: %v", err)
	}
	if healthPayload["status"] != "ok" {
		t.Errorf("Expected status=ok, got %v", healthPayload["status"])
	}

	// Create a public room and verify /api/rooms lists it
	srv.rooms.CreateRoom("host_1", game.RoomConfig{
		Mode:       "tdm",
		MapID:      "catacombs",
		MaxPlayers: 6,
		Private:    false,
	})
	reqRooms := httptest.NewRequest(http.MethodGet, "/api/rooms", nil)
	recRooms := httptest.NewRecorder()
	mux.ServeHTTP(recRooms, reqRooms)
	if recRooms.Code != http.StatusOK {
		t.Fatalf("GET /api/rooms expected 200, got %d", recRooms.Code)
	}
	var roomsPayload struct {
		Count int                `json:"count"`
		Rooms []game.RoomSummary `json:"rooms"`
	}
	if err := json.Unmarshal(recRooms.Body.Bytes(), &roomsPayload); err != nil {
		t.Fatalf("Invalid rooms JSON: %v", err)
	}
	if roomsPayload.Count != 1 || roomsPayload.Rooms[0].MapID != "catacombs" {
		t.Errorf("Unexpected /api/rooms payload: %+v", roomsPayload)
	}
}

func TestPlayerAuthAndLeaderboardFallback(t *testing.T) {
	srv := NewServer(nil)
	mux := http.NewServeMux()
	srv.setupRoutes(mux)

	body := bytes.NewBufferString(`{"uid":"local_123","username":"Ranger","displayName":"Ranger"}`)
	req := httptest.NewRequest(http.MethodPost, "/api/players/auth", body)
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("POST /api/players/auth expected 200, got %d", rec.Code)
	}
	var authResp struct {
		DBConnected bool                   `json:"dbConnected"`
		Player      map[string]interface{} `json:"player"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &authResp); err != nil {
		t.Fatalf("Invalid auth JSON: %v", err)
	}
	if authResp.Player["username"] != "Ranger" {
		t.Errorf("Expected username Ranger, got %v", authResp.Player["username"])
	}

	reqLB := httptest.NewRequest(http.MethodGet, "/api/leaderboard?mode=ffa", nil)
	recLB := httptest.NewRecorder()
	mux.ServeHTTP(recLB, reqLB)
	if recLB.Code != http.StatusOK {
		t.Fatalf("GET /api/leaderboard expected 200, got %d", recLB.Code)
	}

	reqMatches := httptest.NewRequest(http.MethodGet, "/api/matches", nil)
	recMatches := httptest.NewRecorder()
	mux.ServeHTTP(recMatches, reqMatches)
	if recMatches.Code != http.StatusOK {
		t.Fatalf("GET /api/matches expected 200, got %d", recMatches.Code)
	}
}
