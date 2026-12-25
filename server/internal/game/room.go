// ============================================================================
// FUN MILITIA — Game Room (Authoritative Server)
// Manages one game match: full map terrain, physics, combat, grenades, pickups, bots
// ============================================================================
package game

import (
	"fmt"
	"log"
	"math"
	"math/rand"
	"sync"
	"time"
)

type RoomStatus string

const (
	StatusWaiting RoomStatus = "WAITING"
	StatusPlaying RoomStatus = "PLAYING"
	StatusEnded   RoomStatus = "ENDED"
)

type SpawnPoint struct {
	X, Y float64
}

type KillFeedEntry struct {
	Killer string `json:"killer"`
	Victim string `json:"victim"`
	Weapon string `json:"weapon"`
}

// MatchParticipantRecord captures end-of-match stats for persistence.
type MatchParticipantRecord struct {
	DBPlayerID string
	Name       string
	Team       string
	Kills      int
	Deaths     int
	Score      int
	Won        bool
	IsBot      bool
}

// MatchEndSummary is passed to OnMatchEnd when a match finishes.
type MatchEndSummary struct {
	RoomCode        string
	Mode            string
	MapID           string
	WinnerName      string
	WinnerDBID      string
	DurationSeconds int
	Participants    []MatchParticipantRecord
}

// RoomSummary exposes safe public metadata for room listings.
type RoomSummary struct {
	Code       string `json:"code"`
	Mode       string `json:"mode"`
	MapID      string `json:"mapId"`
	Status     string `json:"status"`
	Players    int    `json:"players"`
	MaxPlayers int    `json:"maxPlayers"`
}

type Room struct {
	mu sync.RWMutex

	Code       string
	HostID     string
	Status     RoomStatus
	Config     RoomConfig
	GameMap    GameMap
	OnMatchEnd func(summary MatchEndSummary)

	clients    map[string]*Client
	players    map[string]*PlayerState
	bullets    []*Bullet
	grenades   []*Grenade
	gasClouds  []*GasCloud
	explosions []ExplosionEvent
	pickups    []*Pickup

	tickCount      int
	matchTimeLeft  float64
	startedAt      time.Time
	teamScores     map[string]int
	spawns         []SpawnPoint
	killFeed       []KillFeedEntry
	bulletIDCount  int
	grenadeIDCount int
	gasIDCount     int
	expIDCount     int

	ticker   *time.Ticker
	stopChan chan struct{}
}

func NewRoom(code, hostID string, config RoomConfig) *Room {
	if config.Mode == "" {
		config.Mode = "ffa"
	}
	if config.MapID == "" {
		config.MapID = "outpost"
	}
	if config.MaxPlayers < 2 {
		config.MaxPlayers = 6
	}
	if config.MaxPlayers > 8 {
		config.MaxPlayers = 8
	}

	gmap := GetMap(config.MapID)
	config.MapID = gmap.ID

	r := &Room{
		Code:          code,
		HostID:        hostID,
		Status:        StatusWaiting,
		Config:        config,
		GameMap:       gmap,
		clients:       make(map[string]*Client),
		players:       make(map[string]*PlayerState),
		bullets:       make([]*Bullet, 0, 256),
		grenades:      make([]*Grenade, 0, 32),
		gasClouds:     make([]*GasCloud, 0, 16),
		explosions:    make([]ExplosionEvent, 0, 16),
		pickups:       createMapPickups(gmap),
		teamScores:    map[string]int{"alpha": 0, "bravo": 0},
		matchTimeLeft: MatchTime,
		spawns:        gmap.Spawns,
		stopChan:      make(chan struct{}),
	}

	if config.Mode == "practice" {
		r.matchTimeLeft = PracticeTime
	}

	return r
}

func createMapPickups(gmap GameMap) []*Pickup {
	pickups := make([]*Pickup, 0, len(gmap.PickupSpawns))
	for i, sp := range gmap.PickupSpawns {
		weaponID := sp.WeaponID
		if weaponID == "" && sp.Type == "weapon" {
			weaponID = "m4"
		}
		pickups = append(pickups, &Pickup{
			ID:       fmt.Sprintf("pk_%d", i+1),
			X:        sp.X,
			Y:        sp.Y,
			Type:     sp.Type,
			WeaponID: weaponID,
			Active:   true,
			Grounded: true,
		})
	}
	return pickups
}

func (r *Room) GetPublicSummary() RoomSummary {
	r.mu.RLock()
	defer r.mu.RUnlock()
	return RoomSummary{
		Code:       r.Code,
		Mode:       r.Config.Mode,
		MapID:      r.Config.MapID,
		Status:     string(r.Status),
		Players:    len(r.clients),
		MaxPlayers: r.Config.MaxPlayers,
	}
}

func (r *Room) AddClient(client *Client) bool {
	r.mu.Lock()
	defer r.mu.Unlock()

	if len(r.clients) >= r.Config.MaxPlayers || r.Status == StatusEnded {
		return false
	}

	// If room is already playing with bots, free a bot slot when full of players+bots.
	if len(r.players) >= r.Config.MaxPlayers {
		for id, p := range r.players {
			if p.IsBot {
				delete(r.players, id)
				break
			}
		}
	}

	r.clients[client.ID] = client
	client.RoomCode = r.Code

	spawn := r.spawns[len(r.players)%len(r.spawns)]
	team := "alpha"
	if len(r.players)%2 == 1 {
		team = "bravo"
	}

	preset := client.Preset
	if preset == "" {
		preset = "infantry"
	}
	color := client.AvatarColor
	if color == "" {
		color = "#f59e0b"
	}
	hat := client.AvatarHat
	if hat == "" {
		hat = "helmet"
	}

	player := r.createPlayer(client.ID, client.PlayerName, color, hat,
		preset, spawn.X, spawn.Y-32, team, false)
	player.DBPlayerID = client.DBPlayerID

	// Apply explicit weapon overrides if supplied
	if client.Primary != "" {
		if wdef, ok := WeaponCatalog[client.Primary]; ok {
			player.Inventory.Slots[0] = WeaponSlot{ID: wdef.ID, Clip: wdef.MagSize, Reserve: wdef.ReserveMax}
		}
	}
	if client.Secondary != "" {
		if wdef, ok := WeaponCatalog[client.Secondary]; ok {
			player.Inventory.Slots[1] = WeaponSlot{ID: wdef.ID, Clip: wdef.MagSize, Reserve: wdef.ReserveMax}
		}
	}

	r.players[client.ID] = player

	r.broadcastExceptLocked(client.ID, map[string]interface{}{
		"type":   "PLAYER_JOINED",
		"player": r.serializePlayer(player),
	})

	client.SendJSON(map[string]interface{}{
		"type":     "ROOM_JOINED",
		"roomCode": r.Code,
		"playerId": client.ID,
		"players":  r.serializeAllPlayersLocked(),
		"pickups":  r.serializePickupsLocked(),
		"matchState": map[string]interface{}{
			"mode":          r.Config.Mode,
			"timeRemaining": r.matchTimeLeft,
			"teamScores":    r.teamScores,
		},
		"mapId": r.Config.MapID,
	})

	return true
}

func (r *Room) RemoveClient(clientID string) {
	r.mu.Lock()
	defer r.mu.Unlock()

	delete(r.clients, clientID)
	delete(r.players, clientID)

	r.broadcastLocked(map[string]interface{}{
		"type":     "PLAYER_LEFT",
		"playerId": clientID,
	})

	if clientID == r.HostID && len(r.clients) > 0 {
		for id := range r.clients {
			r.HostID = id
			break
		}
	}

	if len(r.clients) == 0 && r.Status != StatusEnded {
		r.stopLocked()
	}
}

func (r *Room) ClientCount() int {
	r.mu.RLock()
	defer r.mu.RUnlock()
	return len(r.clients)
}

func (r *Room) SetClientReady(clientID string) {
	r.mu.Lock()
	if c, ok := r.clients[clientID]; ok {
		c.SetReady(true)
	}
	shouldStart := r.Status == StatusWaiting && len(r.clients) >= 1
	r.mu.Unlock()

	if shouldStart {
		r.StartMatch()
	}
}

func (r *Room) StartMatch() {
	r.mu.Lock()
	defer r.mu.Unlock()

	if r.Status != StatusWaiting {
		return
	}
	r.Status = StatusPlaying
	r.startedAt = time.Now()
	r.matchTimeLeft = MatchTime
	if r.Config.Mode == "practice" {
		r.matchTimeLeft = PracticeTime
	}
	r.teamScores = map[string]int{"alpha": 0, "bravo": 0}
	r.bullets = r.bullets[:0]
	r.grenades = r.grenades[:0]
	r.gasClouds = r.gasClouds[:0]
	r.explosions = r.explosions[:0]
	r.pickups = createMapPickups(r.GameMap)
	r.killFeed = nil
	r.tickCount = 0

	// Reset connected players
	idx := 0
	for _, p := range r.players {
		spawn := r.spawns[idx%len(r.spawns)]
		r.respawnPlayerLocked(p, SpawnPoint{X: spawn.X, Y: spawn.Y - 32})
		idx++
	}

	// Fill remaining slots with bots (up to 5 bots)
	botNames := []string{"[BOT] Viper_X", "[BOT] BlitzKrieg", "[BOT] PyroMania", "[BOT] Nova_Six", "[BOT] RazorBack"}
	botPresets := []string{"cqb", "sniper", "pyro", "heavy", "saw"}
	botColors := []string{"#10b981", "#38bdf8", "#f43f5e", "#a855f7", "#eab308"}
	botCount := r.Config.MaxPlayers - len(r.clients)
	if botCount > 5 {
		botCount = 5
	}
	if botCount < 0 {
		botCount = 0
	}
	for i := 0; i < botCount; i++ {
		botID := fmt.Sprintf("bot_%d", i+1)
		spawn := r.spawns[(idx+i)%len(r.spawns)]
		team := "alpha"
		if (idx+i)%2 == 1 {
			team = "bravo"
		}
		bot := r.createPlayer(botID, botNames[i%len(botNames)], botColors[i%len(botColors)],
			"helmet", botPresets[i%len(botPresets)], spawn.X, spawn.Y-32, team, true)
		r.players[botID] = bot
	}

	r.broadcastLocked(map[string]interface{}{
		"type":    "MATCH_START",
		"mapId":   r.Config.MapID,
		"mode":    r.Config.Mode,
		"players": r.serializeAllPlayersLocked(),
		"pickups": r.serializePickupsLocked(),
	})

	log.Printf("[ROOM %s] Match started (%s/%s) with %d players (%d bots)",
		r.Code, r.Config.Mode, r.Config.MapID, len(r.players), botCount)

	r.ticker = time.NewTicker(time.Second / ServerTickRate)
	go r.tickLoop()
}

func (r *Room) tickLoop() {
	for {
		select {
		case <-r.stopChan:
			return
		case <-r.ticker.C:
			r.tick(TickDuration)
		}
	}
}

func (r *Room) tick(dt float64) {
	r.mu.Lock()
	defer r.mu.Unlock()

	if r.Status != StatusPlaying {
		return
	}
	r.tickCount++
	r.explosions = r.explosions[:0]
	nowMs := float64(time.Now().UnixMilli())

	// Process players
	for id, p := range r.players {
		if p.Dead {
			p.RespawnTimer -= dt
			if p.RespawnTimer <= 0 && !p.Eliminated {
				spawn := r.spawns[rand.Intn(len(r.spawns))]
				r.respawnPlayerLocked(p, SpawnPoint{X: spawn.X, Y: spawn.Y - 32})
			}
			continue
		}

		var input PlayerInput
		if p.IsBot {
			input = r.computeBotInput(p, dt)
		} else if client, ok := r.clients[id]; ok {
			input = client.GetLastInput()
		}

		// Sanitize input bounds
		input.MoveX = Clamp(input.MoveX, -1, 1)
		input.MoveY = Clamp(input.MoveY, -1, 1)

		r.updateJetpack(p, input, dt)
		r.updatePhysics(p, input, dt)
		if p.Dead {
			// Check survival/mode rules if killed by falling out of bounds
			r.checkMatchConditionsLocked()
			if r.Status != StatusPlaying {
				return
			}
			continue
		}

		r.updateHealth(p, dt)
		if p.Dead {
			r.checkMatchConditionsLocked()
			if r.Status != StatusPlaying {
				return
			}
			continue
		}

		r.updateWeapon(p, input, dt, nowMs)
		r.updateGrenadeInput(p, input, dt)
		if input.Pickup {
			r.tryPickup(p)
		}

		p.AimAngle = input.AimAngle

		// Melee
		if input.Melee && p.MeleeAnimTimer <= 0 {
			p.MeleeAnimTimer = MeleeCooldown
			for _, target := range r.players {
				if target.ID == p.ID || target.Dead {
					continue
				}
				dist := Hypot(target.X-p.X, target.Y-p.Y)
				if dist < MeleeRange {
					angle := math.Atan2(target.Y-p.Y, target.X-p.X)
					target.VX += math.Cos(angle) * MeleeKnockback
					target.VY += math.Sin(angle)*MeleeKnockback*0.6 - 100
					p.DamageDealt += MeleeDamage
					if r.applyDamage(target, MeleeDamage, p.ID, "Melee") {
						r.handleKill(p, target, "Melee")
					}
				}
			}
		}
		if p.MeleeAnimTimer > 0 {
			p.MeleeAnimTimer -= dt * 1000
		}
		if p.MuzzleFlashTimer > 0 {
			p.MuzzleFlashTimer -= dt * 1000
		}
		if r.Status != StatusPlaying {
			return
		}
	}

	r.updateBullets(dt)
	r.updateGrenades(dt)
	r.updateGasClouds(dt)
	r.updatePickups(dt)

	if r.Status != StatusPlaying {
		return
	}

	// Match timer (practice runs continuously until player leaves or hits timer)
	if r.Config.Mode != "practice" {
		r.matchTimeLeft -= dt
		if r.matchTimeLeft <= 0 {
			r.matchTimeLeft = 0
			r.endMatchLocked(r.computeTimeUpWinnerLocked())
			return
		}
	}

	r.broadcastGameStateLocked()
}

func (r *Room) computeTimeUpWinnerLocked() string {
	switch r.Config.Mode {
	case "tdm":
		alpha := r.teamScores["alpha"]
		bravo := r.teamScores["bravo"]
		if alpha > bravo {
			return "ALPHA TEAM WINS!"
		}
		if bravo > alpha {
			return "BRAVO TEAM WINS!"
		}
		return "DRAW!"
	case "survival":
		var alive []*PlayerState
		for _, p := range r.players {
			if !p.Eliminated {
				alive = append(alive, p)
			}
		}
		if len(alive) == 1 {
			return alive[0].Name + " SURVIVES!"
		}
		return "TIME UP!"
	default:
		var top *PlayerState
		for _, p := range r.players {
			if top == nil || p.Kills > top.Kills || (p.Kills == top.Kills && p.Deaths < top.Deaths) {
				top = p
			}
		}
		if top != nil {
			return fmt.Sprintf("%s wins with %d kills!", top.Name, top.Kills)
		}
		return "TIME UP!"
	}
}

func (r *Room) checkMatchConditionsLocked() {
	if r.Config.Mode == "survival" && r.Status == StatusPlaying {
		alive := 0
		var lastAlive *PlayerState
		for _, p := range r.players {
			if !p.Eliminated {
				alive++
				lastAlive = p
			}
		}
		if alive <= 1 && len(r.players) > 1 {
			name := "Unknown"
			if lastAlive != nil {
				name = lastAlive.Name
			}
			r.endMatchLocked("SURVIVAL CHAMPION: " + name + "!")
		}
	}
}

func (r *Room) updateJetpack(p *PlayerState, input PlayerInput, dt float64) {
	stickUp := 0.0
	if input.MoveY < -0.22 {
		stickUp = math.Min(1, (-input.MoveY-0.22)/0.78)
	}
	jetIntensity := stickUp
	if input.Jetpack {
		jetIntensity = math.Max(0.85, stickUp)
	}

	if jetIntensity > 0.05 && p.Fuel > 0.5 && p.EmpTimer <= 0 {
		p.Jetpacking = true
		p.Grounded = false
		targetVy := MaxAscentVel * jetIntensity
		p.VY += (targetVy - p.VY) * math.Min(1, dt*10.5)
		p.Fuel = math.Max(0, p.Fuel-BurnRate*(0.5+0.5*jetIntensity)*dt)
		p.FuelIdleTimer = 0
	} else {
		p.Jetpacking = false
		p.FuelIdleTimer += dt
		if p.FuelIdleTimer >= RegenDelay && p.EmpTimer <= 0 {
			rate := RegenRate
			if p.Grounded || p.TouchingWall {
				rate = WallRegenRate
			}
			p.Fuel = math.Min(MaxFuel, p.Fuel+rate*dt)
		}
	}
	if p.EmpTimer > 0 {
		p.EmpTimer = math.Max(0, p.EmpTimer-dt)
	}
}

func (r *Room) updatePhysics(p *PlayerState, input PlayerInput, dt float64) {
	p.Crouching = input.Crouch && p.Grounded && !input.Jetpack
	halfH := PlayerHalfHStand
	if p.Crouching {
		halfH = PlayerHalfHCrouch
	}

	targetSpeed := MaxRunSpeed
	if p.Crouching {
		targetSpeed = CrouchSpeed
	}
	desiredVx := input.MoveX * targetSpeed
	response := AirResponse
	if p.Grounded {
		response = GroundResponse
	}
	p.VX += (desiredVx - p.VX) * math.Min(1, dt*response)

	if !p.Grounded && !p.Jetpacking {
		p.VY += Gravity * dt
		p.VY = math.Min(p.VY, MaxFallSpeed)
	}
	if p.TouchingWall && p.VY > WallSlideSpeed {
		p.VY = WallSlideSpeed
	}
	if input.Jetpack && p.Grounded && !p.Jetpacking && p.Fuel > 0.5 {
		p.VY = JumpVelocity
		p.Grounded = false
	}

	p.X += p.VX * dt
	p.Y += p.VY * dt

	p.Grounded = false
	p.TouchingWall = false

	for _, lm := range r.GameMap.Landmasses {
		if p.X+PlayerHalfW >= lm.MinX && p.X-PlayerHalfW <= lm.MaxX {
			if surfaceY, ok := GetSlopeSurfaceY(lm, p.X); ok {
				bottomY := GetBottomSurfaceY(lm, p.X)
				feetY := p.Y + halfH
				headY := p.Y - halfH

				if feetY >= surfaceY && feetY <= surfaceY+45 && p.vyNonNeg() {
					p.Y = surfaceY - halfH
					p.VY = 0
					p.Grounded = true
				} else if headY <= bottomY && headY >= bottomY-35 && p.VY < 0 {
					p.Y = bottomY + halfH
					p.VY = 0
				}
			}

			// Wall collision (using clamped X so edges just outside MinX/MaxX still collide!)
			wallSurfY := GetSlopeSurfaceYClamped(lm, p.X)
			wallBotY := GetBottomSurfaceY(lm, p.X)
			if p.Y+halfH > wallSurfY+5 && p.Y-halfH < wallBotY-5 {
				if p.X+PlayerHalfW > lm.MinX && p.X < lm.MinX && p.VX > 0 {
					p.X = lm.MinX - PlayerHalfW
					p.VX = 0
					p.TouchingWall = true
				}
				if p.X-PlayerHalfW < lm.MaxX && p.X > lm.MaxX && p.VX < 0 {
					p.X = lm.MaxX + PlayerHalfW
					p.VX = 0
					p.TouchingWall = true
				}
			}
		}
	}

	if p.X < PlayerHalfW {
		p.X = PlayerHalfW
		p.VX = 0
		p.TouchingWall = true
	}
	if p.X > r.GameMap.Width-PlayerHalfW {
		p.X = r.GameMap.Width - PlayerHalfW
		p.VX = 0
		p.TouchingWall = true
	}
	if p.Y < -200 {
		p.Y = -200
		p.VY = 0
	}
	if p.Y > r.GameMap.Height+200 {
		p.HP = 0
		p.Dead = true
		p.RespawnTimer = RespawnTime
		p.Deaths++
		if r.Config.Mode == "survival" {
			p.Lives--
			if p.Lives <= 0 {
				p.Eliminated = true
				p.RespawnTimer = 99999
			}
		}
	}
}

func (p *PlayerState) vyNonNeg() bool {
	return p.VY >= -5
}

func (r *Room) updateHealth(p *PlayerState, dt float64) {
	if p.Dead {
		return
	}
	p.TimeSinceDamage += dt
	if p.TimeSinceDamage >= HealthRegenDelay && p.HP < MaxHealth {
		p.HP = math.Min(MaxHealth, p.HP+HealthRegenRate*dt)
	}
	if p.BurnTimer > 0 {
		p.BurnTimer -= dt
		if r.applyDamage(p, 12*dt, p.LastBurnAttacker, "Scorcher Burn") {
			if attacker, ok := r.players[p.LastBurnAttacker]; ok {
				r.handleKill(attacker, p, "Scorcher Burn")
			}
		}
	}
}

func (r *Room) updateWeapon(p *PlayerState, input PlayerInput, dt, nowMs float64) {
	slot := &p.Inventory.Slots[p.Inventory.ActiveSlot]
	wdef, ok := WeaponCatalog[slot.ID]
	if !ok {
		return
	}

	if p.Reloading {
		p.ReloadTimer -= dt * 1000
		if p.ReloadTimer <= 0 {
			needed := wdef.MagSize - slot.Clip
			taken := needed
			if taken > slot.Reserve {
				taken = slot.Reserve
			}
			slot.Clip += taken
			slot.Reserve -= taken
			p.Reloading = false
		}
		return
	}

	if input.Reload && slot.Clip < wdef.MagSize && slot.Reserve > 0 {
		p.Reloading = true
		p.ReloadTimer = wdef.ReloadMs
		return
	}
	if slot.Clip <= 0 && slot.Reserve > 0 {
		p.Reloading = true
		p.ReloadTimer = wdef.ReloadMs
		return
	}
	if input.SwapWeapon {
		p.Inventory.ActiveSlot = 1 - p.Inventory.ActiveSlot
		p.Reloading = false
		p.ReloadTimer = 0
		return
	}

	if input.Fire && slot.Clip > 0 {
		timeSince := nowMs - p.LastFireTime
		if timeSince >= wdef.FireRateMs {
			p.LastFireTime = nowMs
			slot.Clip--
			p.MuzzleFlashTimer = 80

			for i := 0; i < wdef.Pellets; i++ {
				spreadAngle := p.AimAngle + (rand.Float64()-0.5)*wdef.Spread*2
				r.bulletIDCount++
				b := &Bullet{
					ID:              fmt.Sprintf("b_%d", r.bulletIDCount),
					X:               p.X + math.Cos(p.AimAngle)*28,
					Y:               p.Y - 6 + math.Sin(p.AimAngle)*28,
					VX:              math.Cos(spreadAngle) * wdef.Speed,
					VY:              math.Sin(spreadAngle) * wdef.Speed,
					OwnerID:         p.ID,
					WeaponID:        wdef.ID,
					Damage:          wdef.Damage,
					HeadMult:        wdef.HeadMult,
					Range:           wdef.Range,
					IsFlame:         wdef.Flame,
					MaxBounces:      wdef.Bounces,
					ExplosiveRadius: wdef.ExplosiveRadius,
					Life:            0.35,
				}
				r.bullets = append(r.bullets, b)
			}
		}
	}
}

func (r *Room) updateGrenadeInput(p *PlayerState, input PlayerInput, dt float64) {
	if input.CycleGrenade {
		types := []string{"frag", "gas", "emp"}
		curIdx := 0
		for i, t := range types {
			if t == p.Inventory.SelectedGrenade {
				curIdx = i
				break
			}
		}
		for i := 1; i <= 3; i++ {
			next := types[(curIdx+i)%3]
			if grenadeCount(p.Inventory.Grenades, next) > 0 {
				p.Inventory.SelectedGrenade = next
				break
			}
		}
	}

	gType := p.Inventory.SelectedGrenade
	if gType == "" {
		gType = "frag"
	}
	count := grenadeCount(p.Inventory.Grenades, gType)

	if input.CookingGrenade && count > 0 {
		if !p.IsCooking {
			p.IsCooking = true
			p.CookElapsed = 0
		}
		p.CookElapsed += dt
		// Auto-release if overcooked past fuse time
		if p.CookElapsed >= GrenadeFuseTime {
			r.spawnGrenade(p, gType, p.CookElapsed)
			decrementGrenade(&p.Inventory.Grenades, gType)
			p.IsCooking = false
			p.CookElapsed = 0
		}
	} else if !input.CookingGrenade && p.IsCooking {
		if count > 0 {
			r.spawnGrenade(p, gType, p.CookElapsed)
			decrementGrenade(&p.Inventory.Grenades, gType)
		}
		p.IsCooking = false
		p.CookElapsed = 0
	}
}

func grenadeCount(inv GrenadeInventory, gType string) int {
	switch gType {
	case "gas":
		return inv.Gas
	case "emp":
		return inv.Emp
	default:
		return inv.Frag
	}
}

func decrementGrenade(inv *GrenadeInventory, gType string) {
	switch gType {
	case "gas":
		if inv.Gas > 0 {
			inv.Gas--
		}
	case "emp":
		if inv.Emp > 0 {
			inv.Emp--
		}
	default:
		if inv.Frag > 0 {
			inv.Frag--
		}
	}
}

func (r *Room) spawnGrenade(p *PlayerState, gType string, cookTime float64) {
	r.grenadeIDCount++
	fuse := math.Max(0, GrenadeFuseTime-cookTime)
	r.grenades = append(r.grenades, &Grenade{
		ID:        fmt.Sprintf("g_%d", r.grenadeIDCount),
		X:         p.X + math.Cos(p.AimAngle)*24,
		Y:         p.Y - 6 + math.Sin(p.AimAngle)*24,
		VX:        math.Cos(p.AimAngle)*GrenadeThrowSpeed + p.VX*0.3,
		VY:        math.Sin(p.AimAngle)*GrenadeThrowSpeed - 80 + p.VY*0.2,
		Type:      gType,
		OwnerID:   p.ID,
		FuseTimer: fuse,
	})
}

func (r *Room) updateBullets(dt float64) {
	alive := r.bullets[:0]
	for _, b := range r.bullets {
		b.X += b.VX * dt
		b.Y += b.VY * dt
		b.DistTraveled += Hypot(b.VX*dt, b.VY*dt)

		if b.IsFlame {
			b.VY += 180 * dt
			b.Life -= dt
			if b.Life <= 0 {
				continue
			}
		}
		if b.DistTraveled >= b.Range {
			if b.ExplosiveRadius > 0 {
				r.createExplosion(b.X, b.Y, b.ExplosiveRadius, b.Damage, b.OwnerID, "Rocket", "rocket")
			}
			continue
		}

		// Landmass terrain collision
		hitTerrain := false
		bounced := false
		for _, lm := range r.GameMap.Landmasses {
			if b.X >= lm.MinX && b.X <= lm.MaxX {
				if surfY, ok := GetSlopeSurfaceY(lm, b.X); ok {
					botY := GetBottomSurfaceY(lm, b.X)
					if b.Y >= surfY && b.Y <= botY {
						if b.Bounces < b.MaxBounces {
							b.Bounces++
							b.VY = -math.Abs(b.VY) * 0.7
							b.VX *= 0.85
							b.Y = surfY - 2
							bounced = true
						} else {
							if b.ExplosiveRadius > 0 {
								r.createExplosion(b.X, b.Y, b.ExplosiveRadius, b.Damage, b.OwnerID, "Rocket", "rocket")
							}
							hitTerrain = true
						}
						break
					}
				}
			}
		}
		if hitTerrain {
			continue
		}
		_ = bounced

		// Player hit detection
		hit := false
		for _, target := range r.players {
			if target.ID == b.OwnerID || target.Dead {
				continue
			}
			halfH := PlayerHalfHStand
			if target.Crouching {
				halfH = PlayerHalfHCrouch
			}
			if b.X >= target.X-PlayerHalfW && b.X <= target.X+PlayerHalfW &&
				b.Y >= target.Y-halfH && b.Y <= target.Y+halfH {

				isHead := b.Y < target.Y-halfH*0.4
				dmg := b.Damage
				if isHead {
					dmg *= b.HeadMult
				}

				if b.ExplosiveRadius > 0 {
					wName := "Explosive"
					if w, ok := WeaponCatalog[b.WeaponID]; ok {
						wName = w.Name
					}
					r.createExplosion(b.X, b.Y, b.ExplosiveRadius, b.Damage, b.OwnerID, wName, "rocket")
				} else {
					if b.IsFlame {
						target.BurnTimer = math.Max(target.BurnTimer, 1.5)
						target.LastBurnAttacker = b.OwnerID
					}
					weaponName := b.WeaponID
					if w, ok := WeaponCatalog[b.WeaponID]; ok {
						weaponName = w.Name
					}
					if attacker, ok := r.players[b.OwnerID]; ok {
						attacker.DamageDealt += dmg
					}
					if r.applyDamage(target, dmg, b.OwnerID, weaponName) {
						if attacker, ok := r.players[b.OwnerID]; ok {
							r.handleKill(attacker, target, weaponName)
						}
					}
				}
				hit = true
				break
			}
		}
		if !hit {
			alive = append(alive, b)
		}
	}
	r.bullets = alive
}

func (r *Room) updateGrenades(dt float64) {
	alive := r.grenades[:0]
	for _, g := range r.grenades {
		g.VY += 680 * dt
		g.X += g.VX * dt
		g.Y += g.VY * dt

		for _, lm := range r.GameMap.Landmasses {
			if g.X >= lm.MinX && g.X <= lm.MaxX {
				if surfY, ok := GetSlopeSurfaceY(lm, g.X); ok {
					botY := GetBottomSurfaceY(lm, g.X)
					if g.Y >= surfY-8 && g.Y <= botY {
						g.Y = surfY - 8
						g.VY = -math.Abs(g.VY) * GrenadeBounceDamping
						g.VX *= 0.7
						g.Grounded = math.Abs(g.VY) < 30
						g.BounceCount++
						break
					}
				}
			}
		}

		g.FuseTimer -= dt
		if g.FuseTimer <= 0 {
			switch g.Type {
			case "frag":
				r.createExplosion(g.X, g.Y, GrenadeFragRadius, GrenadeFragDamage, g.OwnerID, "Frag Grenade", "frag")
			case "gas":
				r.gasIDCount++
				r.gasClouds = append(r.gasClouds, &GasCloud{
					ID:      fmt.Sprintf("gas_%d", r.gasIDCount),
					X:       g.X,
					Y:       g.Y,
					Radius:  GrenadeGasRadius,
					Life:    GrenadeGasDuration,
					MaxLife: GrenadeGasDuration,
					OwnerID: g.OwnerID,
				})
			case "emp":
				for _, target := range r.players {
					if target.Dead {
						continue
					}
					if Hypot(target.X-g.X, target.Y-g.Y) < GrenadeEmpRadius {
						target.EmpTimer = GrenadeEmpDisableTime
						target.Jetpacking = false
						target.Fuel = math.Max(0, target.Fuel-30)
					}
				}
				r.expIDCount++
				r.explosions = append(r.explosions, ExplosionEvent{
					ID:     fmt.Sprintf("exp_%d", r.expIDCount),
					X:      g.X,
					Y:      g.Y,
					Radius: GrenadeEmpRadius,
					Type:   "emp",
				})
			}
			continue
		}
		alive = append(alive, g)
	}
	r.grenades = alive
}

func (r *Room) updateGasClouds(dt float64) {
	alive := r.gasClouds[:0]
	for _, c := range r.gasClouds {
		c.Life -= dt
		for _, target := range r.players {
			if target.Dead {
				continue
			}
			if Hypot(target.X-c.X, target.Y-c.Y) < c.Radius {
				dmg := GrenadeGasDPS * dt
				if attacker, ok := r.players[c.OwnerID]; ok {
					attacker.DamageDealt += dmg
				}
				if r.applyDamage(target, dmg, c.OwnerID, "Gas Grenade") {
					if attacker, ok := r.players[c.OwnerID]; ok {
						r.handleKill(attacker, target, "Gas Grenade")
					}
				}
			}
		}
		if c.Life > 0 {
			alive = append(alive, c)
		}
	}
	r.gasClouds = alive
}

func (r *Room) updatePickups(dt float64) {
	for _, pk := range r.pickups {
		if !pk.Active {
			if !pk.IsDropped {
				pk.RespawnTimer -= dt
				if pk.RespawnTimer <= 0 {
					pk.Active = true
				}
			}
			continue
		}
		if pk.IsDropped {
			pk.TTL -= dt
			if pk.TTL <= 0 {
				pk.Active = false
				continue
			}
		}
		if !pk.Grounded {
			pk.VY += 680 * dt
			pk.X += pk.VX * dt
			pk.Y += pk.VY * dt
			for _, lm := range r.GameMap.Landmasses {
				if pk.X >= lm.MinX && pk.X <= lm.MaxX {
					if surfY, ok := GetSlopeSurfaceY(lm, pk.X); ok && pk.Y >= surfY-8 {
						pk.Y = surfY - 8
						pk.VY = 0
						pk.VX = 0
						pk.Grounded = true
						break
					}
				}
			}
		}
	}
}

func (r *Room) tryPickup(p *PlayerState) {
	for _, pk := range r.pickups {
		if !pk.Active {
			continue
		}
		if Hypot(pk.X-p.X, pk.Y-p.Y) <= 60 {
			switch pk.Type {
			case "weapon":
				wdef, ok := WeaponCatalog[pk.WeaponID]
				if !ok {
					continue
				}
				old := p.Inventory.Slots[p.Inventory.ActiveSlot]
				p.Inventory.Slots[p.Inventory.ActiveSlot] = WeaponSlot{
					ID: wdef.ID, Clip: wdef.MagSize, Reserve: wdef.ReserveMax,
				}
				p.Reloading = false
				p.ReloadTimer = 0

				pk.WeaponID = old.ID
				pk.IsDropped = true
				pk.Grounded = false
				pk.VY = -145
				pk.VX = (rand.Float64() - 0.5) * 90
				pk.TTL = 30.0
			case "health":
				p.HP = math.Min(MaxHealth, p.HP+75)
				pk.Active = false
				pk.RespawnTimer = 20
			case "armor":
				p.Armor = math.Min(MaxArmor, p.Armor+50)
				pk.Active = false
				pk.RespawnTimer = 25
			case "grenade":
				if p.Inventory.Grenades.Frag < 5 {
					p.Inventory.Grenades.Frag++
				}
				pk.Active = false
				pk.RespawnTimer = 30
			}
			return
		}
	}
}

func (r *Room) createExplosion(x, y, radius, damage float64, ownerID, weaponName, expType string) {
	r.expIDCount++
	r.explosions = append(r.explosions, ExplosionEvent{
		ID:     fmt.Sprintf("exp_%d", r.expIDCount),
		X:      x,
		Y:      y,
		Radius: radius,
		Type:   expType,
	})
	for _, target := range r.players {
		if target.Dead {
			continue
		}
		dist := Hypot(target.X-x, target.Y-y)
		if dist < radius {
			falloff := 1 - dist/radius
			dmg := damage * falloff
			angle := math.Atan2(target.Y-y, target.X-x)
			target.VX += math.Cos(angle) * 350 * falloff
			target.VY += math.Sin(angle)*350*falloff - 200*falloff
			if attacker, ok := r.players[ownerID]; ok {
				attacker.DamageDealt += dmg
			}
			if r.applyDamage(target, dmg, ownerID, weaponName) {
				if attacker, ok := r.players[ownerID]; ok {
					r.handleKill(attacker, target, weaponName)
				}
			}
		}
	}
}

func (r *Room) applyDamage(target *PlayerState, raw float64, attackerID, weaponName string) bool {
	if target.Dead || raw <= 0 {
		return false
	}
	target.TimeSinceDamage = 0
	remaining := raw
	if target.Armor > 0 {
		absorbed := math.Min(target.Armor, remaining*ArmorAbsorption)
		target.Armor -= absorbed
		remaining -= absorbed
	}
	target.HP -= remaining
	if target.HP <= 0 {
		target.HP = 0
		target.Dead = true
		target.RespawnTimer = RespawnTime
		target.Deaths++
		return true
	}
	return false
}

func (r *Room) handleKill(killer, victim *PlayerState, weaponName string) {
	if killer.ID != victim.ID {
		killer.Kills++
	}
	r.killFeed = append(r.killFeed, KillFeedEntry{
		Killer: killer.Name, Victim: victim.Name, Weapon: weaponName,
	})
	r.broadcastLocked(map[string]interface{}{
		"type":       "KILL_FEED",
		"killerName": killer.Name,
		"victimName": victim.Name,
		"weapon":     weaponName,
	})

	switch r.Config.Mode {
	case "survival":
		victim.Lives--
		if victim.Lives <= 0 {
			victim.Eliminated = true
			victim.RespawnTimer = 99999
			r.checkMatchConditionsLocked()
		}
	case "tdm":
		team := killer.Team
		if killer.ID == victim.ID {
			if victim.Team == "alpha" {
				team = "bravo"
			} else {
				team = "alpha"
			}
		}
		r.teamScores[team]++
		if r.teamScores[team] >= TDMKillLimit {
			r.endMatchLocked(fmt.Sprintf("%s TEAM VICTORY!", team))
		}
	case "ffa":
		if killer.Kills >= FFAKillLimit {
			r.endMatchLocked(fmt.Sprintf("%s reached %d kills!", killer.Name, FFAKillLimit))
		}
	}
}

func (r *Room) endMatchLocked(reason string) {
	if r.Status == StatusEnded {
		return
	}
	r.Status = StatusEnded

	type ranking struct {
		Name   string `json:"name"`
		Kills  int    `json:"kills"`
		Deaths int    `json:"deaths"`
	}
	rankings := make([]ranking, 0, len(r.players))
	participants := make([]MatchParticipantRecord, 0, len(r.players))
	var topPlayer *PlayerState

	for _, p := range r.players {
		rankings = append(rankings, ranking{p.Name, p.Kills, p.Deaths})
		if topPlayer == nil || p.Kills > topPlayer.Kills || (p.Kills == topPlayer.Kills && p.Deaths < topPlayer.Deaths) {
			topPlayer = p
		}
	}

	// Sort rankings descending by kills
	for i := 0; i < len(rankings); i++ {
		for j := i + 1; j < len(rankings); j++ {
			if rankings[j].Kills > rankings[i].Kills ||
				(rankings[j].Kills == rankings[i].Kills && rankings[j].Deaths < rankings[i].Deaths) {
				rankings[i], rankings[j] = rankings[j], rankings[i]
			}
		}
	}

	winnerDBID := ""
	winnerTeam := ""
	if r.Config.Mode == "tdm" {
		if r.teamScores["alpha"] >= r.teamScores["bravo"] {
			winnerTeam = "alpha"
		} else {
			winnerTeam = "bravo"
		}
	} else if topPlayer != nil {
		winnerDBID = topPlayer.DBPlayerID
	}

	for _, p := range r.players {
		won := false
		if r.Config.Mode == "tdm" {
			won = p.Team == winnerTeam
		} else if topPlayer != nil {
			won = p.ID == topPlayer.ID
		}
		participants = append(participants, MatchParticipantRecord{
			DBPlayerID: p.DBPlayerID,
			Name:       p.Name,
			Team:       p.Team,
			Kills:      p.Kills,
			Deaths:     p.Deaths,
			Score:      p.Kills*100 - p.Deaths*25,
			Won:        won,
			IsBot:      p.IsBot,
		})
	}

	durationSec := int(time.Since(r.startedAt).Seconds())
	if durationSec < 1 {
		durationSec = 1
	}

	r.broadcastLocked(map[string]interface{}{
		"type":     "MATCH_END",
		"rankings": rankings,
		"winner":   reason,
	})
	r.stopLocked()

	if r.OnMatchEnd != nil {
		summary := MatchEndSummary{
			RoomCode:        r.Code,
			Mode:            r.Config.Mode,
			MapID:           r.Config.MapID,
			WinnerName:      reason,
			WinnerDBID:      winnerDBID,
			DurationSeconds: durationSec,
			Participants:    participants,
		}
		go r.OnMatchEnd(summary)
	}

	log.Printf("[ROOM %s] Match ended: %s", r.Code, reason)
}

func (r *Room) stopLocked() {
	if r.ticker != nil {
		r.ticker.Stop()
	}
	select {
	case r.stopChan <- struct{}{}:
	default:
	}
	r.Status = StatusEnded
}

func (r *Room) respawnPlayerLocked(p *PlayerState, spawn SpawnPoint) {
	p.X = spawn.X
	p.Y = spawn.Y
	p.VX = 0
	p.VY = 0
	p.HP = MaxHealth
	p.Armor = 50
	p.Fuel = MaxFuel
	p.Dead = false
	p.RespawnTimer = 0
	p.Reloading = false
	p.ReloadTimer = 0
	p.EmpTimer = 0
	p.BurnTimer = 0
	p.IsCooking = false
	p.CookElapsed = 0
	p.Grounded = false
	p.Crouching = false
	p.Jetpacking = false
	for i := range p.Inventory.Slots {
		if wdef, ok := WeaponCatalog[p.Inventory.Slots[i].ID]; ok {
			p.Inventory.Slots[i].Clip = wdef.MagSize
			p.Inventory.Slots[i].Reserve = wdef.ReserveMax
		}
	}
	p.Inventory.Grenades = GrenadeInventory{Frag: 2, Gas: 1, Emp: 1}
}

func (r *Room) createPlayer(id, name, color, hat, preset string, x, y float64, team string, isBot bool) *PlayerState {
	weapons := LoadoutPresets[preset]
	if weapons == [2]string{} {
		weapons = LoadoutPresets["infantry"]
	}
	pDef := WeaponCatalog[weapons[0]]
	sDef := WeaponCatalog[weapons[1]]

	return &PlayerState{
		ID: id, Name: name, Color: color, Hat: hat, Preset: preset,
		X: x, Y: y, HP: MaxHealth, Armor: 50, Fuel: MaxFuel,
		Lives: SurvivalLives, Team: team, IsBot: isBot,
		Inventory: PlayerInventory{
			ActiveSlot: 0,
			Slots: [2]WeaponSlot{
				{ID: pDef.ID, Clip: pDef.MagSize, Reserve: pDef.ReserveMax},
				{ID: sDef.ID, Clip: sDef.MagSize, Reserve: sDef.ReserveMax},
			},
			Grenades:        GrenadeInventory{Frag: 2, Gas: 1, Emp: 1},
			SelectedGrenade: "frag",
		},
	}
}

func (r *Room) computeBotInput(bot *PlayerState, dt float64) PlayerInput {
	input := PlayerInput{AimAngle: bot.AimAngle}

	var nearest *PlayerState
	minDist := math.MaxFloat64
	for _, other := range r.players {
		if other.ID == bot.ID || other.Dead {
			continue
		}
		if r.Config.Mode == "tdm" && other.Team == bot.Team {
			continue
		}
		d := Hypot(other.X-bot.X, other.Y-bot.Y)
		if d < minDist {
			minDist = d
			nearest = other
		}
	}

	bot.AIThinkTimer -= dt
	if bot.AIThinkTimer <= 0 {
		bot.AIThinkTimer = 0.25 + rand.Float64()*0.25
		if rand.Float64() < 0.5 {
			bot.AIStrafeDir = -1
		} else {
			bot.AIStrafeDir = 1
		}
	}

	if nearest != nil {
		dx := nearest.X - bot.X
		dy := nearest.Y - bot.Y
		targetAngle := math.Atan2(dy, dx)
		diff := math.Atan2(math.Sin(targetAngle-bot.AimAngle), math.Cos(targetAngle-bot.AimAngle))
		bot.AimAngle += diff * math.Min(1, dt*9.5)
		input.AimAngle = bot.AimAngle

		if math.Abs(dx) > 260 {
			input.MoveX = math.Copysign(1, dx)
		} else if math.Abs(dx) < 110 {
			input.MoveX = -math.Copysign(1, dx)
		} else {
			input.MoveX = bot.AIStrafeDir
		}

		if (dy < -55 || bot.TouchingWall) && bot.Fuel > 14 {
			input.Jetpack = true
		}
		if minDist < 62 {
			input.Melee = true
		}
		if minDist > 180 && minDist < 520 && rand.Float64() < 0.008 {
			input.CookingGrenade = true
		}
		if minDist < 1050 {
			input.Fire = true
		}

		slot := bot.Inventory.Slots[bot.Inventory.ActiveSlot]
		if slot.Clip <= 0 && slot.Reserve > 0 {
			input.Reload = true
		}
	} else {
		input.MoveX = bot.AIStrafeDir
	}

	if rand.Float64() < 0.02 {
		input.Pickup = true
	}
	return input
}

func (r *Room) serializePlayer(p *PlayerState) map[string]interface{} {
	mf := 0
	if p.MuzzleFlashTimer > 0 {
		mf = 1
	}
	return map[string]interface{}{
		"id": p.ID, "name": p.Name, "x": math.Round(p.X), "y": math.Round(p.Y),
		"vx": math.Round(p.VX), "vy": math.Round(p.VY),
		"aimAngle": math.Round(p.AimAngle*1000) / 1000,
		"hp": math.Round(p.HP), "armor": math.Round(p.Armor),
		"fuel": math.Round(p.Fuel), "grounded": p.Grounded,
		"crouching": p.Crouching, "jetpacking": p.Jetpacking,
		"dead": p.Dead, "kills": p.Kills, "deaths": p.Deaths,
		"lives": p.Lives, "eliminated": p.Eliminated, "team": p.Team,
		"muzzleFlashTimer": mf, "reloading": p.Reloading, "isBot": p.IsBot,
		"color": p.Color, "hat": p.Hat,
		"inventory": map[string]interface{}{
			"activeSlot": p.Inventory.ActiveSlot,
			"slots": []map[string]interface{}{
				{"id": p.Inventory.Slots[0].ID, "clip": p.Inventory.Slots[0].Clip, "reserve": p.Inventory.Slots[0].Reserve},
				{"id": p.Inventory.Slots[1].ID, "clip": p.Inventory.Slots[1].Clip, "reserve": p.Inventory.Slots[1].Reserve},
			},
			"grenades":        p.Inventory.Grenades,
			"selectedGrenade": p.Inventory.SelectedGrenade,
		},
	}
}

func (r *Room) serializeAllPlayersLocked() []map[string]interface{} {
	result := make([]map[string]interface{}, 0, len(r.players))
	for _, p := range r.players {
		result = append(result, r.serializePlayer(p))
	}
	return result
}

func (r *Room) serializePickupsLocked() []map[string]interface{} {
	result := make([]map[string]interface{}, 0, len(r.pickups))
	for _, pk := range r.pickups {
		result = append(result, map[string]interface{}{
			"id":       pk.ID,
			"x":        math.Round(pk.X),
			"y":        math.Round(pk.Y),
			"type":     pk.Type,
			"weaponId": pk.WeaponID,
			"active":   pk.Active,
		})
	}
	return result
}

func (r *Room) broadcastGameStateLocked() {
	players := r.serializeAllPlayersLocked()

	bullets := make([]map[string]interface{}, 0, len(r.bullets))
	for _, b := range r.bullets {
		bullets = append(bullets, map[string]interface{}{
			"id": b.ID, "x": math.Round(b.X), "y": math.Round(b.Y),
			"vx": math.Round(b.VX), "vy": math.Round(b.VY),
			"ownerId": b.OwnerID, "weaponId": b.WeaponID,
			"isFlame": b.IsFlame,
		})
	}

	grenades := make([]map[string]interface{}, 0, len(r.grenades))
	for _, g := range r.grenades {
		grenades = append(grenades, map[string]interface{}{
			"id": g.ID, "x": math.Round(g.X), "y": math.Round(g.Y),
			"vx": math.Round(g.VX), "vy": math.Round(g.VY),
			"type": g.Type, "fuseTimer": math.Round(g.FuseTimer*100) / 100,
			"grounded": g.Grounded,
		})
	}

	gasClouds := make([]map[string]interface{}, 0, len(r.gasClouds))
	for _, c := range r.gasClouds {
		gasClouds = append(gasClouds, map[string]interface{}{
			"id": c.ID, "x": math.Round(c.X), "y": math.Round(c.Y),
			"radius": c.Radius, "life": math.Round(c.Life*100) / 100,
			"maxLife": c.MaxLife,
		})
	}

	baseState := map[string]interface{}{
		"type":       "GAME_STATE",
		"tick":       r.tickCount,
		"players":    players,
		"bullets":    bullets,
		"grenades":   grenades,
		"gasClouds":  gasClouds,
		"explosions": r.explosions,
		"pickups":    r.serializePickupsLocked(),
		"matchState": map[string]interface{}{
			"mode":          r.Config.Mode,
			"timeRemaining": math.Round(r.matchTimeLeft),
			"teamScores":    r.teamScores,
		},
	}

	for _, client := range r.clients {
		state := make(map[string]interface{})
		for k, v := range baseState {
			state[k] = v
		}
		state["ack"] = client.GetLastInput().Seq
		_ = client.SendJSON(state)
	}
}

func (r *Room) broadcastLocked(msg map[string]interface{}) {
	for _, client := range r.clients {
		client.SendJSON(msg)
	}
}

func (r *Room) broadcastExceptLocked(excludeID string, msg map[string]interface{}) {
	for id, client := range r.clients {
		if id != excludeID {
			client.SendJSON(msg)
		}
	}
}

// BroadcastChat relays an in-room chat message to all connected clients.
func (r *Room) BroadcastChat(senderID, senderName, text string) {
	r.mu.RLock()
	defer r.mu.RUnlock()
	r.broadcastLocked(map[string]interface{}{
		"type":       "CHAT",
		"senderId":   senderID,
		"senderName": senderName,
		"text":       text,
		"timestamp":  time.Now().UnixMilli(),
	})
}
