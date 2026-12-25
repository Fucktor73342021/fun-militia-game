// ============================================================================
// FUN MILITIA — Game Client (WebSocket Connection Handler)
// ============================================================================
package game

import (
	"encoding/json"
	"log"
	"sync"

	"github.com/gorilla/websocket"
)

type Client struct {
	ID         string
	Conn       *websocket.Conn
	PlayerName string
	DBPlayerID string
	AvatarColor string
	AvatarHat   string
	Preset     string
	RoomCode   string
	Primary    string
	Secondary  string

	mu        sync.Mutex
	lastInput PlayerInput
	ready     bool
}

func NewClient(id string, conn *websocket.Conn) *Client {
	return &Client{
		ID:          id,
		Conn:        conn,
		PlayerName:  "Player",
		AvatarColor: "#f59e0b",
		AvatarHat:   "helmet",
		Preset:      "infantry",
		Primary:     "m4",
		Secondary:   "deagle",
	}
}

func (c *Client) SendJSON(v interface{}) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.Conn == nil {
		return nil
	}
	data, err := json.Marshal(v)
	if err != nil {
		return err
	}
	return c.Conn.WriteMessage(websocket.TextMessage, data)
}

func (c *Client) SetLastInput(input PlayerInput) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.lastInput = input
}

func (c *Client) GetLastInput() PlayerInput {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.lastInput
}

func (c *Client) SetReady(ready bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.ready = ready
}

func (c *Client) IsReady() bool {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.ready
}

func (c *Client) Close() {
	if err := c.Conn.Close(); err != nil {
		log.Printf("[CLIENT] Error closing %s: %v", c.ID, err)
	}
}
