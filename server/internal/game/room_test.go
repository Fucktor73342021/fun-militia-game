// ============================================================================
// FUN MILITIA — Game Room & Simulation Unit Tests
// ============================================================================
package game

import (
	"testing"
)

func TestWeaponCatalogCompleteness(t *testing.T) {
	expectedWeapons := []string{
		"deagle", "revolver", "hunting_pistol",
		"tec9", "uzi", "mp5",
		"m4", "ak47", "tar21",
		"shotgun", "sawed_off", "spas12",
		"sniper", "m93ba",
		"rocket", "sawgun", "flamethrower",
	}

	for _, id := range expectedWeapons {
		w, ok := WeaponCatalog[id]
		if !ok {
			t.Errorf("Missing weapon in WeaponCatalog: %s", id)
			continue
		}
		if w.Damage <= 0 {
			t.Errorf("Weapon %s has invalid damage: %f", id, w.Damage)
		}
		if w.MagSize <= 0 {
			t.Errorf("Weapon %s has invalid mag size: %d", id, w.MagSize)
		}
		if w.FireRateMs <= 0 {
			t.Errorf("Weapon %s has invalid fire rate: %f", id, w.FireRateMs)
		}
		if w.Speed <= 0 {
			t.Errorf("Weapon %s has invalid speed: %f", id, w.Speed)
		}
	}
}

func TestHealthAndArmorAbsorption(t *testing.T) {
	p := &PlayerState{
		ID:    "test_p",
		HP:    300.0,
		Armor: 100.0,
	}

	// Raw damage 100
	// Armor absorbs 65% = 65, HP takes 35
	damage := 100.0
	absorption := ArmorAbsorption
	absorbed := damage * absorption
	hpDamage := damage - absorbed

	p.Armor -= absorbed
	p.HP -= hpDamage

	if p.Armor != 35.0 {
		t.Errorf("Expected armor 35.0, got %f", p.Armor)
	}
	if p.HP != 265.0 {
		t.Errorf("Expected HP 265.0, got %f", p.HP)
	}
}

func TestPhysicsConstantsMatching(t *testing.T) {
	// Verify critical constants match client specifications
	if MaxHealth != 300.0 {
		t.Errorf("MaxHealth must be 300.0, got %f", MaxHealth)
	}
	if MaxArmor != 100.0 {
		t.Errorf("MaxArmor must be 100.0, got %f", MaxArmor)
	}
	if MaxFuel != 100.0 {
		t.Errorf("MaxFuel must be 100.0, got %f", MaxFuel)
	}
	if Gravity != 760.0 {
		t.Errorf("Gravity must be 760.0, got %f", Gravity)
	}
	if FFAKillLimit != 15 {
		t.Errorf("FFAKillLimit must be 15, got %d", FFAKillLimit)
	}
	if TDMKillLimit != 20 {
		t.Errorf("TDMKillLimit must be 20, got %d", TDMKillLimit)
	}
	if SurvivalLives != 3 {
		t.Errorf("SurvivalLives must be 3, got %d", SurvivalLives)
	}
}

func TestRoomLifecycle(t *testing.T) {
	config := RoomConfig{
		Mode:       "ffa",
		MapID:      "outpost",
		MaxPlayers: 4,
	}
	room := NewRoom("TEST01", "host_player", config)

	if room.Status != StatusWaiting {
		t.Errorf("Expected status WAITING, got %s", room.Status)
	}

	c1 := NewClient("p1", nil)
	c1.PlayerName = "Hero"
	added := room.AddClient(c1)
	if !added {
		t.Fatal("Failed to add client to room")
	}

	if len(room.clients) != 1 {
		t.Errorf("Expected 1 client, got %d", len(room.clients))
	}
	if len(room.players) != 1 {
		t.Errorf("Expected 1 player, got %d", len(room.players))
	}

	// Verify player state
	p1 := room.players["p1"]
	if p1.HP != MaxHealth {
		t.Errorf("Expected player HP %f, got %f", MaxHealth, p1.HP)
	}
	if p1.Fuel != MaxFuel {
		t.Errorf("Expected player Fuel %f, got %f", MaxFuel, p1.Fuel)
	}
}

func TestSoloReadyStartsMatchWithBots(t *testing.T) {
	config := RoomConfig{
		Mode:       "ffa",
		MapID:      "outpost",
		MaxPlayers: 4,
	}
	room := NewRoom("SOLO01", "p1", config)
	c1 := NewClient("p1", nil)
	c1.PlayerName = "SoloPlayer"
	if !room.AddClient(c1) {
		t.Fatal("AddClient failed")
	}

	room.SetClientReady("p1")
	defer room.stopLocked()

	if room.Status != StatusPlaying {
		t.Fatalf("Expected StatusPlaying after solo ready, got %s", room.Status)
	}
	if len(room.players) < 4 {
		t.Errorf("Expected bots to fill room up to MaxPlayers (4), got %d players", len(room.players))
	}
	summary := room.GetPublicSummary()
	if summary.Code != "SOLO01" || summary.MapID != "outpost" {
		t.Errorf("Unexpected RoomSummary: %+v", summary)
	}
}

func TestTerrainPlatformAndWallCollision(t *testing.T) {
	room := NewRoom("PHYS01", "p1", RoomConfig{Mode: "ffa", MapID: "outpost", MaxPlayers: 2})
	c1 := NewClient("p1", nil)
	room.AddClient(c1)
	p := room.players["p1"]

	// Place above main outpost ground plateau around x=1000
	p.X = 1000
	p.Y = 5800
	p.VX = 0
	p.VY = 100
	p.Grounded = false

	surfY, ok := GetSlopeSurfaceY(room.GameMap.Landmasses[0], p.X)
	if !ok {
		t.Fatal("Expected main landmass to cover x=1000")
	}
	p.Y = surfY - PlayerHalfHStand + 2
	room.updatePhysics(p, PlayerInput{}, TickDuration)
	if !p.Grounded {
		t.Errorf("Expected player to ground on outpost surface (y=%.1f, surfY=%.1f)", p.Y, surfY)
	}

	// Place right outside a bunker wall and run horizontally into it
	lm := room.GameMap.Landmasses[1]
	p.X = lm.MinX - PlayerHalfW + 3
	p.Y = (GetSlopeSurfaceYClamped(lm, lm.MinX) + GetBottomSurfaceY(lm, lm.MinX)) * 0.5
	p.VX = 250
	p.VY = 0
	room.updatePhysics(p, PlayerInput{MoveX: 1}, TickDuration)
	if p.X > lm.MinX-PlayerHalfW+0.01 {
		t.Errorf("Expected player stopped at MinX=%.1f wall, got X=%.2f", lm.MinX-PlayerHalfW, p.X)
	}
	if !p.TouchingWall {
		t.Errorf("Expected TouchingWall=true against landmass wall")
	}
}

func TestGrenadeAndPickupMechanics(t *testing.T) {
	room := NewRoom("COMB01", "p1", RoomConfig{Mode: "ffa", MapID: "outpost", MaxPlayers: 4})
	c1 := NewClient("p1", nil)
	c2 := NewClient("p2", nil)
	room.AddClient(c1)
	room.AddClient(c2)

	p1 := room.players["p1"]
	p2 := room.players["p2"]
	p1.X, p1.Y = 1000, 6150
	p2.X, p2.Y = 1020, 6150
	p1.HP, p2.HP = MaxHealth, MaxHealth

	// Gas grenade spawn & damage
	room.spawnGrenade(p1, "gas", GrenadeFuseTime)
	room.updateGrenades(TickDuration)
	if len(room.gasClouds) != 1 {
		t.Fatalf("Expected gas grenade to spawn 1 GasCloud, got %d", len(room.gasClouds))
	}
	room.updateGasClouds(0.5)
	if p2.HP >= MaxHealth {
		t.Errorf("Expected GasCloud to deal damage to nearby enemy, HP remained %.1f", p2.HP)
	}

	// EMP grenade disables target jetpack
	room.spawnGrenade(p1, "emp", GrenadeFuseTime)
	room.updateGrenades(TickDuration)
	if p2.EmpTimer <= 0 {
		t.Errorf("Expected EMP grenade to set EmpTimer > 0 on nearby player")
	}

	// Health pickup restores HP
	p2.HP = 150
	room.pickups = []*Pickup{{
		ID: "pk_hp", X: p2.X, Y: p2.Y, Type: "health", Active: true, Grounded: true,
	}}
	room.tryPickup(p2)
	if p2.HP != 225 {
		t.Errorf("Expected health pickup +75 HP (225), got %.1f", p2.HP)
	}
}
