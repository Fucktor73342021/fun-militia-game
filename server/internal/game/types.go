// ============================================================================
// FUN MILITIA — Game Types & Constants
// Shared between all server packages
// ============================================================================
package game

import "math"

// Physics constants (must match Lua constants exactly)
const (
	Gravity        = 760.0
	MaxRunSpeed    = 275.0
	CrouchSpeed    = 140.0
	GroundResponse = 18.0
	AirResponse    = 11.5
	PlayerHalfW    = 18.0
	PlayerHalfHStand  = 30.0
	PlayerHalfHCrouch = 22.0
	JumpVelocity   = -420.0
	WallSlideSpeed = 95.0
	MaxFallSpeed   = 850.0

	// Jetpack
	MaxFuel       = 100.0
	BurnRate      = 16.0
	RegenRate     = 38.0
	WallRegenRate = 52.0
	RegenDelay    = 0.65
	MaxAscentVel  = -355.0

	// Health
	MaxHealth       = 300.0
	MaxArmor        = 100.0
	HealthRegenDelay = 5.0
	HealthRegenRate = 38.0
	ArmorAbsorption = 0.65
	RespawnTime     = 3.0

	// Match
	FFAKillLimit    = 15
	TDMKillLimit    = 20
	SurvivalLives   = 3
	MatchTime       = 180.0
	PracticeTime    = 300.0
	ServerTickRate  = 30
	TickDuration    = 1.0 / float64(ServerTickRate)

	// Melee
	MeleeDamage   = 48.0
	MeleeRange    = 60.0
	MeleeCooldown = 450.0
	MeleeKnockback = 320.0

	// Map
	MapWidth  = 12000.0
	MapHeight = 7000.0
	GroundY   = 6200.0

	// Grenades
	GrenadeCookTime       = 1.5
	GrenadeFuseTime       = 3.0
	GrenadeFragDamage     = 140.0
	GrenadeFragRadius     = 120.0
	GrenadeGasDPS         = 8.0
	GrenadeGasDuration    = 4.2
	GrenadeGasRadius      = 100.0
	GrenadeEmpDisableTime = 5.0
	GrenadeEmpRadius      = 130.0
	GrenadeThrowSpeed     = 620.0
	GrenadeBounceDamping  = 0.45
)

// PlayerInput from client
type PlayerInput struct {
	Seq            int     `json:"seq"`
	MoveX          float64 `json:"moveX"`
	MoveY          float64 `json:"moveY"`
	Jetpack        bool    `json:"jetpack"`
	Crouch         bool    `json:"crouch"`
	Fire           bool    `json:"fire"`
	Melee          bool    `json:"melee"`
	CookingGrenade bool    `json:"cookingGrenade"`
	Reload         bool    `json:"reload"`
	SwapWeapon     bool    `json:"swapWeapon"`
	AimAngle       float64 `json:"aimAngle"`
	CycleGrenade   bool    `json:"cycleGrenade,omitempty"`
	Pickup         bool    `json:"pickup,omitempty"`
}

// WeaponDef defines a weapon's stats
type WeaponDef struct {
	ID             string  `json:"id"`
	Name           string  `json:"name"`
	Damage         float64 `json:"damage"`
	HeadMult       float64 `json:"headMult"`
	FireRateMs     float64 `json:"fireRateMs"`
	Auto           bool    `json:"auto"`
	MagSize        int     `json:"magSize"`
	ReserveMax     int     `json:"reserveMax"`
	ReloadMs       float64 `json:"reloadMs"`
	Speed          float64 `json:"speed"`
	Spread         float64 `json:"spread"`
	Pellets        int     `json:"pellets"`
	Range          float64 `json:"range"`
	ExplosiveRadius float64 `json:"explosiveRadius,omitempty"`
	Bounces        int     `json:"bounces,omitempty"`
	Flame          bool    `json:"flame,omitempty"`
}

// WeaponSlot in player inventory
type WeaponSlot struct {
	ID      string `json:"id"`
	Clip    int    `json:"clip"`
	Reserve int    `json:"reserve"`
}

// GrenadeInventory
type GrenadeInventory struct {
	Frag int `json:"frag"`
	Gas  int `json:"gas"`
	Emp  int `json:"emp"`
}

// PlayerInventory
type PlayerInventory struct {
	ActiveSlot      int              `json:"activeSlot"`
	Slots           [2]WeaponSlot    `json:"slots"`
	Grenades        GrenadeInventory `json:"grenades"`
	SelectedGrenade string           `json:"selectedGrenade"`
}

// PlayerState on the server
type PlayerState struct {
	ID              string          `json:"id"`
	Name            string          `json:"name"`
	Color           string          `json:"color"`
	Hat             string          `json:"hat"`
	Preset          string          `json:"preset"`
	X               float64         `json:"x"`
	Y               float64         `json:"y"`
	VX              float64         `json:"vx"`
	VY              float64         `json:"vy"`
	AimAngle        float64         `json:"aimAngle"`
	HP              float64         `json:"hp"`
	Armor           float64         `json:"armor"`
	Fuel            float64         `json:"fuel"`
	Grounded        bool            `json:"grounded"`
	Crouching       bool            `json:"crouching"`
	Jetpacking      bool            `json:"jetpacking"`
	TouchingWall    bool            `json:"touchingWall"`
	Dead            bool            `json:"dead"`
	RespawnTimer    float64         `json:"respawnTimer,omitempty"`
	Reloading       bool            `json:"reloading"`
	ReloadTimer     float64         `json:"reloadTimer,omitempty"`
	EmpTimer        float64         `json:"empTimer,omitempty"`
	BurnTimer       float64         `json:"burnTimer,omitempty"`
	MuzzleFlashTimer float64        `json:"muzzleFlashTimer,omitempty"`
	MeleeAnimTimer  float64         `json:"meleeAnimTimer,omitempty"`
	Kills           int             `json:"kills"`
	Deaths          int             `json:"deaths"`
	Lives           int             `json:"lives"`
	Eliminated      bool            `json:"eliminated"`
	Team            string          `json:"team"`
	IsBot           bool            `json:"isBot"`
	DamageDealt     float64         `json:"damageDealt"`
	Inventory       PlayerInventory `json:"inventory"`
	FuelIdleTimer   float64         `json:"-"`
	TimeSinceDamage float64         `json:"-"`
	LastFireTime    float64         `json:"-"`
	IsCooking       bool            `json:"-"`
	CookElapsed     float64         `json:"-"`
	LastBurnAttacker string         `json:"-"`
	AIThinkTimer    float64         `json:"-"`
	AIStrafeDir     float64         `json:"-"`
	DBPlayerID      string          `json:"-"`
}

// Grenade projectile
type Grenade struct {
	ID          string  `json:"id"`
	X           float64 `json:"x"`
	Y           float64 `json:"y"`
	VX          float64 `json:"vx"`
	VY          float64 `json:"vy"`
	Type        string  `json:"type"`
	OwnerID     string  `json:"ownerId"`
	FuseTimer   float64 `json:"fuseTimer"`
	BounceCount int     `json:"-"`
	Grounded    bool    `json:"grounded"`
}

// GasCloud active hazard area
type GasCloud struct {
	ID      string  `json:"id"`
	X       float64 `json:"x"`
	Y       float64 `json:"y"`
	Radius  float64 `json:"radius"`
	Life    float64 `json:"life"`
	MaxLife float64 `json:"maxLife"`
	OwnerID string  `json:"-"`
}

// ExplosionEvent broadcast for visual/audio effects
type ExplosionEvent struct {
	ID     string  `json:"id"`
	X      float64 `json:"x"`
	Y      float64 `json:"y"`
	Radius float64 `json:"radius"`
	Type   string  `json:"type"`
}

// Pickup item in the world
type Pickup struct {
	ID           string  `json:"id"`
	X            float64 `json:"x"`
	Y            float64 `json:"y"`
	VX           float64 `json:"-"`
	VY           float64 `json:"-"`
	Type         string  `json:"type"`
	WeaponID     string  `json:"weaponId,omitempty"`
	Active       bool    `json:"active"`
	Grounded     bool    `json:"-"`
	IsDropped    bool    `json:"-"`
	RespawnTimer float64 `json:"-"`
	TTL          float64 `json:"-"`
}

// Bullet projectile
type Bullet struct {
	ID              string  `json:"id"`
	X               float64 `json:"x"`
	Y               float64 `json:"y"`
	VX              float64 `json:"vx"`
	VY              float64 `json:"vy"`
	OwnerID         string  `json:"ownerId"`
	WeaponID        string  `json:"weaponId"`
	Damage          float64 `json:"-"`
	HeadMult        float64 `json:"-"`
	Range           float64 `json:"-"`
	DistTraveled    float64 `json:"-"`
	IsFlame         bool    `json:"isFlame,omitempty"`
	Bounces         int     `json:"-"`
	MaxBounces      int     `json:"-"`
	ExplosiveRadius float64 `json:"-"`
	Life            float64 `json:"-"`
}

// RoomConfig for creating a game room
type RoomConfig struct {
	Mode       string
	MapID      string
	MaxPlayers int
	Private    bool
}

// MatchState synchronized to clients
type MatchState struct {
	Mode          string         `json:"mode"`
	TimeRemaining float64        `json:"timeRemaining"`
	TeamScores    map[string]int `json:"teamScores"`
}

// Utility
func Hypot(x, y float64) float64 {
	return math.Sqrt(x*x + y*y)
}

func Clamp(v, lo, hi float64) float64 {
	if v < lo { return lo }
	if v > hi { return hi }
	return v
}

// Weapon catalog
var WeaponCatalog = map[string]WeaponDef{
	"deagle":         {ID: "deagle", Name: "DESERT EAGLE", Damage: 28, HeadMult: 1.5, FireRateMs: 220, Auto: false, MagSize: 15, ReserveMax: 90, ReloadMs: 1350, Speed: 1260, Spread: 0.03, Pellets: 1, Range: 1050},
	"revolver":       {ID: "revolver", Name: "MAGNUM", Damage: 42, HeadMult: 1.55, FireRateMs: 320, Auto: false, MagSize: 6, ReserveMax: 48, ReloadMs: 1400, Speed: 1320, Spread: 0.02, Pellets: 1, Range: 1150},
	"hunting_pistol": {ID: "hunting_pistol", Name: "HUNTING PISTOL", Damage: 46, HeadMult: 1.6, FireRateMs: 280, Auto: false, MagSize: 9, ReserveMax: 54, ReloadMs: 1500, Speed: 1480, Spread: 0.01, Pellets: 1, Range: 1400},
	"tec9":           {ID: "tec9", Name: "TEC-9", Damage: 17, HeadMult: 1.4, FireRateMs: 90, Auto: true, MagSize: 35, ReserveMax: 175, ReloadMs: 1500, Speed: 1180, Spread: 0.065, Pellets: 1, Range: 920},
	"uzi":            {ID: "uzi", Name: "MINI UZI", Damage: 15, HeadMult: 1.4, FireRateMs: 78, Auto: true, MagSize: 28, ReserveMax: 140, ReloadMs: 1450, Speed: 1120, Spread: 0.08, Pellets: 1, Range: 850},
	"mp5":            {ID: "mp5", Name: "MP5 TACTICAL", Damage: 20, HeadMult: 1.45, FireRateMs: 100, Auto: true, MagSize: 30, ReserveMax: 150, ReloadMs: 1550, Speed: 1240, Spread: 0.045, Pellets: 1, Range: 1020},
	"m4":             {ID: "m4", Name: "M4 CARBINE", Damage: 25, HeadMult: 1.5, FireRateMs: 115, Auto: true, MagSize: 30, ReserveMax: 150, ReloadMs: 1750, Speed: 1440, Spread: 0.032, Pellets: 1, Range: 1380},
	"ak47":           {ID: "ak47", Name: "AK-47", Damage: 31, HeadMult: 1.55, FireRateMs: 140, Auto: true, MagSize: 30, ReserveMax: 120, ReloadMs: 1900, Speed: 1390, Spread: 0.05, Pellets: 1, Range: 1320},
	"tar21":          {ID: "tar21", Name: "TAR-21", Damage: 27, HeadMult: 1.55, FireRateMs: 102, Auto: true, MagSize: 32, ReserveMax: 160, ReloadMs: 1680, Speed: 1480, Spread: 0.026, Pellets: 1, Range: 1420},
	"shotgun":        {ID: "shotgun", Name: "MOSSBERG 500", Damage: 17, HeadMult: 1.35, FireRateMs: 600, Auto: false, MagSize: 6, ReserveMax: 36, ReloadMs: 2050, Speed: 1100, Spread: 0.15, Pellets: 7, Range: 640},
	"sawed_off":      {ID: "sawed_off", Name: "SAWED-OFF", Damage: 19, HeadMult: 1.35, FireRateMs: 480, Auto: false, MagSize: 4, ReserveMax: 32, ReloadMs: 1800, Speed: 1040, Spread: 0.20, Pellets: 8, Range: 540},
	"spas12":         {ID: "spas12", Name: "SPAS-12", Damage: 16, HeadMult: 1.35, FireRateMs: 390, Auto: true, MagSize: 8, ReserveMax: 48, ReloadMs: 2000, Speed: 1140, Spread: 0.13, Pellets: 7, Range: 680},
	"sniper":         {ID: "sniper", Name: "AWP SNIPER", Damage: 96, HeadMult: 1.65, FireRateMs: 920, Auto: false, MagSize: 5, ReserveMax: 25, ReloadMs: 2400, Speed: 2280, Spread: 0.003, Pellets: 1, Range: 2250},
	"m93ba":          {ID: "m93ba", Name: "M93BA HEAVY", Damage: 115, HeadMult: 1.75, FireRateMs: 1080, Auto: false, MagSize: 5, ReserveMax: 25, ReloadMs: 2550, Speed: 2450, Spread: 0.002, Pellets: 1, Range: 2400},
	"rocket":         {ID: "rocket", Name: "SMAW ROCKET", Damage: 130, HeadMult: 1.1, FireRateMs: 1120, Auto: false, MagSize: 3, ReserveMax: 12, ReloadMs: 2650, Speed: 800, Spread: 0.012, Pellets: 1, Range: 1650, ExplosiveRadius: 140},
	"sawgun":         {ID: "sawgun", Name: "SAW GUN", Damage: 52, HeadMult: 1.35, FireRateMs: 360, Auto: false, MagSize: 8, ReserveMax: 40, ReloadMs: 2050, Speed: 940, Spread: 0.01, Pellets: 1, Range: 1850, Bounces: 3},
	"flamethrower":   {ID: "flamethrower", Name: "FLAMETHROWER", Damage: 10, HeadMult: 1.1, FireRateMs: 52, Auto: true, MagSize: 60, ReserveMax: 180, ReloadMs: 2250, Speed: 590, Spread: 0.22, Pellets: 2, Range: 370, Flame: true},
}

var LoadoutPresets = map[string][2]string{
	"infantry": {"m4", "uzi"},
	"cqb":      {"shotgun", "uzi"},
	"sniper":   {"sniper", "revolver"},
	"heavy":    {"rocket", "mp5"},
	"saw":      {"sawgun", "revolver"},
	"pyro":     {"flamethrower", "ak47"},
}
