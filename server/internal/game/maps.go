// ============================================================================
// FUN MILITIA — Authoritative Map Geometry & Spawn Definitions
// Matches client main/modules/maps/map_data.lua 1:1
// ============================================================================
package game

import "math"

// Point represents a 2D vertex in Y-down map coordinates.
type Point struct {
	X float64
	Y float64
}

// Landmass represents a terrain polygon (ground or floating platform/wall).
type Landmass struct {
	IsGround bool
	Depth    float64
	TopPts   []Point
	BotPts   []Point
	MinX     float64
	MaxX     float64
	MinY     float64
	MaxY     float64
}

// PickupSpawn defines a map pickup spawn location.
type PickupSpawn struct {
	X        float64
	Y        float64
	Type     string
	WeaponID string
}

// GameMap holds all geometry and spawn definitions for a map.
type GameMap struct {
	ID           string
	Name         string
	Width        float64
	Height       float64
	Spawns       []SpawnPoint
	Landmasses   []Landmass
	PickupSpawns []PickupSpawn
}

// GetSlopeSurfaceY returns the interpolated top-surface Y at x, or (0, false) if x is outside TopPts.
func GetSlopeSurfaceY(lm Landmass, x float64) (float64, bool) {
	pts := lm.TopPts
	if len(pts) < 2 || x < pts[0].X || x > pts[len(pts)-1].X {
		return 0, false
	}
	for i := 0; i < len(pts)-1; i++ {
		x1, y1 := pts[i].X, pts[i].Y
		x2, y2 := pts[i+1].X, pts[i+1].Y
		if x >= x1 && x <= x2 {
			t := 0.0
			if x2 != x1 {
				t = (x - x1) / (x2 - x1)
			}
			return y1 + t*(y2-y1), true
		}
	}
	return 0, false
}

// GetBottomSurfaceY returns the interpolated bottom-surface Y at x (clamped to BotPts range).
func GetBottomSurfaceY(lm Landmass, x float64) float64 {
	if lm.IsGround {
		return 7400
	}
	pts := lm.BotPts
	if len(pts) < 2 {
		return lm.MinY + lm.Depth
	}
	cx := math.Max(pts[0].X, math.Min(pts[len(pts)-1].X, x))
	for i := 0; i < len(pts)-1; i++ {
		x1, y1 := pts[i].X, pts[i].Y
		x2, y2 := pts[i+1].X, pts[i+1].Y
		if cx >= x1 && cx <= x2 {
			t := 0.0
			if x2 != x1 {
				t = (cx - x1) / (x2 - x1)
			}
			return y1 + t*(y2-y1)
		}
	}
	return pts[len(pts)-1].Y
}

// GetSlopeSurfaceYClamped returns the top-surface Y at clamped x inside [TopPts[0].X, TopPts[last].X].
func GetSlopeSurfaceYClamped(lm Landmass, x float64) float64 {
	pts := lm.TopPts
	if len(pts) == 0 {
		return lm.MinY
	}
	cx := math.Max(pts[0].X, math.Min(pts[len(pts)-1].X, x))
	if y, ok := GetSlopeSurfaceY(lm, cx); ok {
		return y
	}
	return lm.MinY
}

var MapCatalog = map[string]GameMap{
	"outpost": {
		ID:     "outpost",
		Name:   "OUTPOST",
		Width:  MapWidth,
		Height: MapHeight,
		Spawns: []SpawnPoint{
			{X: 800, Y: 6100},
			{X: 2400, Y: 6100},
			{X: 4000, Y: 5400},
			{X: 5500, Y: 6100},
			{X: 7000, Y: 5000},
			{X: 8500, Y: 6100},
			{X: 10000, Y: 5400},
			{X: 11200, Y: 6100},
		},
		Landmasses: []Landmass{
			{
				IsGround: true, Depth: 1200, MinX: 0, MaxX: 12000, MinY: 6150, MaxY: 7400,
				TopPts: []Point{
					{0, 6200}, {1600, 6200}, {2200, 6150}, {3400, 6200},
					{5000, 6200}, {5800, 6250}, {7200, 6200}, {8400, 6200},
					{9600, 6150}, {10800, 6200}, {12000, 6200},
				},
			},
			{
				Depth: 60, MinX: 400, MaxX: 1200, MinY: 5500, MaxY: 5560,
				TopPts: []Point{{400, 5500}, {1200, 5500}},
				BotPts: []Point{{400, 5560}, {1200, 5560}},
			},
			{
				Depth: 50, MinX: 500, MaxX: 1100, MinY: 4800, MaxY: 4850,
				TopPts: []Point{{500, 4800}, {1100, 4800}},
				BotPts: []Point{{500, 4850}, {1100, 4850}},
			},
			{
				Depth: 80, MinX: 3200, MaxX: 4800, MinY: 5500, MaxY: 5580,
				TopPts: []Point{{3200, 5500}, {4800, 5500}},
				BotPts: []Point{{3200, 5580}, {4800, 5580}},
			},
			{
				Depth: 50, MinX: 3600, MaxX: 4400, MinY: 4900, MaxY: 4950,
				TopPts: []Point{{3600, 4900}, {4400, 4900}},
				BotPts: []Point{{3600, 4950}, {4400, 4950}},
			},
			{
				Depth: 60, MinX: 6400, MaxX: 7600, MinY: 5100, MaxY: 5160,
				TopPts: []Point{{6400, 5100}, {7600, 5100}},
				BotPts: []Point{{6400, 5160}, {7600, 5160}},
			},
			{
				Depth: 50, MinX: 8800, MaxX: 10200, MinY: 5500, MaxY: 5550,
				TopPts: []Point{{8800, 5500}, {10200, 5500}},
				BotPts: []Point{{8800, 5550}, {10200, 5550}},
			},
			{
				Depth: 50, MinX: 10800, MaxX: 11500, MinY: 4800, MaxY: 4850,
				TopPts: []Point{{10800, 4800}, {11500, 4800}},
				BotPts: []Point{{10800, 4850}, {11500, 4850}},
			},
			{
				Depth: 40, MinX: 2000, MaxX: 2800, MinY: 5800, MaxY: 5840,
				TopPts: []Point{{2000, 5800}, {2800, 5800}},
				BotPts: []Point{{2000, 5840}, {2800, 5840}},
			},
			{
				Depth: 50, MinX: 5600, MaxX: 6800, MinY: 5750, MaxY: 5850,
				TopPts: []Point{{5600, 5800}, {6200, 5750}, {6800, 5800}},
				BotPts: []Point{{5600, 5850}, {6200, 5800}, {6800, 5850}},
			},
		},
		PickupSpawns: []PickupSpawn{
			{X: 800, Y: 5440, Type: "weapon", WeaponID: "shotgun"},
			{X: 4000, Y: 4840, Type: "weapon", WeaponID: "sniper"},
			{X: 7000, Y: 5040, Type: "weapon", WeaponID: "m4"},
			{X: 10500, Y: 5440, Type: "weapon", WeaponID: "rocket"},
			{X: 2400, Y: 6140, Type: "health"},
			{X: 5500, Y: 6140, Type: "health"},
			{X: 8500, Y: 6140, Type: "armor"},
			{X: 3000, Y: 5440, Type: "grenade"},
			{X: 9500, Y: 5440, Type: "grenade"},
			{X: 6000, Y: 5690, Type: "armor"},
		},
	},
	"catacombs": {
		ID:     "catacombs",
		Name:   "CATACOMBS",
		Width:  MapWidth,
		Height: MapHeight,
		Spawns: []SpawnPoint{
			{X: 600, Y: 6100},
			{X: 2800, Y: 5200},
			{X: 4200, Y: 6100},
			{X: 5800, Y: 4400},
			{X: 7200, Y: 5600},
			{X: 8800, Y: 6100},
			{X: 10200, Y: 5200},
			{X: 11400, Y: 6100},
		},
		Landmasses: []Landmass{
			{
				IsGround: true, Depth: 1200, MinX: 0, MaxX: 12000, MinY: 6100, MaxY: 7400,
				TopPts: []Point{
					{0, 6200}, {800, 6200}, {1400, 6350}, {2000, 6200},
					{3000, 6250}, {3800, 6100}, {4600, 6200}, {5400, 6300},
					{6200, 6200}, {7000, 6150}, {7800, 6300}, {8600, 6200},
					{9400, 6250}, {10200, 6100}, {11000, 6200}, {12000, 6200},
				},
			},
			{
				Depth: 70, MinX: 200, MaxX: 1800, MinY: 5250, MaxY: 5370,
				TopPts: []Point{{200, 5300}, {1000, 5250}, {1800, 5300}},
				BotPts: []Point{{200, 5370}, {1000, 5320}, {1800, 5370}},
			},
			{
				Depth: 600, MinX: 1500, MaxX: 1700, MinY: 3200, MaxY: 3800,
				TopPts: []Point{{1500, 3200}, {1700, 3200}},
				BotPts: []Point{{1550, 3800}, {1650, 3800}},
			},
			{
				Depth: 60, MinX: 2200, MaxX: 3400, MinY: 5300, MaxY: 5360,
				TopPts: []Point{{2200, 5300}, {3400, 5300}},
				BotPts: []Point{{2200, 5360}, {3400, 5360}},
			},
			{
				Depth: 70, MinX: 4400, MaxX: 6800, MinY: 4450, MaxY: 4620,
				TopPts: []Point{{4400, 4500}, {5200, 4450}, {6000, 4500}, {6800, 4550}},
				BotPts: []Point{{4400, 4570}, {5200, 4520}, {6000, 4570}, {6800, 4620}},
			},
			{
				Depth: 500, MinX: 5400, MaxX: 5700, MinY: 3000, MaxY: 3500,
				TopPts: []Point{{5400, 3000}, {5700, 3000}},
				BotPts: []Point{{5450, 3500}, {5650, 3500}},
			},
			{
				Depth: 60, MinX: 6600, MaxX: 7800, MinY: 5700, MaxY: 5760,
				TopPts: []Point{{6600, 5700}, {7800, 5700}},
				BotPts: []Point{{6600, 5760}, {7800, 5760}},
			},
			{
				Depth: 70, MinX: 9600, MaxX: 11200, MinY: 5250, MaxY: 5370,
				TopPts: []Point{{9600, 5300}, {10400, 5250}, {11200, 5300}},
				BotPts: []Point{{9600, 5370}, {10400, 5320}, {11200, 5370}},
			},
			{
				Depth: 550, MinX: 9800, MaxX: 10100, MinY: 3100, MaxY: 3650,
				TopPts: []Point{{9800, 3100}, {10100, 3100}},
				BotPts: []Point{{9850, 3650}, {10050, 3650}},
			},
			{
				Depth: 800, MinX: 3700, MaxX: 4300, MinY: 5400, MaxY: 6200,
				TopPts: []Point{{3800, 5400}, {4200, 5400}},
				BotPts: []Point{{3700, 6200}, {4300, 6200}},
			},
			{
				Depth: 700, MinX: 8100, MaxX: 8600, MinY: 5500, MaxY: 6200,
				TopPts: []Point{{8200, 5500}, {8500, 5500}},
				BotPts: []Point{{8100, 6200}, {8600, 6200}},
			},
			{
				Depth: 50, MinX: 300, MaxX: 900, MinY: 4200, MaxY: 4250,
				TopPts: []Point{{300, 4200}, {900, 4200}},
				BotPts: []Point{{300, 4250}, {900, 4250}},
			},
		},
		PickupSpawns: []PickupSpawn{
			{X: 1000, Y: 5190, Type: "weapon", WeaponID: "spas12"},
			{X: 5600, Y: 4390, Type: "weapon", WeaponID: "tec9"},
			{X: 10400, Y: 5190, Type: "weapon", WeaponID: "flamethrower"},
			{X: 7200, Y: 5640, Type: "weapon", WeaponID: "sawed_off"},
			{X: 2800, Y: 5240, Type: "health"},
			{X: 8800, Y: 6140, Type: "health"},
			{X: 600, Y: 6140, Type: "armor"},
			{X: 5800, Y: 6240, Type: "armor"},
			{X: 4200, Y: 6040, Type: "grenade"},
			{X: 11400, Y: 6140, Type: "grenade"},
		},
	},
	"hightower": {
		ID:     "hightower",
		Name:   "HIGHTOWER",
		Width:  MapWidth,
		Height: MapHeight,
		Spawns: []SpawnPoint{
			{X: 1000, Y: 6100},
			{X: 3000, Y: 5100},
			{X: 5000, Y: 4100},
			{X: 7000, Y: 3100},
			{X: 9000, Y: 4100},
			{X: 11000, Y: 5100},
			{X: 6000, Y: 2200},
			{X: 4000, Y: 6100},
		},
		Landmasses: []Landmass{
			{
				IsGround: true, Depth: 1200, MinX: 0, MaxX: 12000, MinY: 6200, MaxY: 7400,
				TopPts: []Point{
					{0, 6200}, {2000, 6200}, {3000, 6300}, {4500, 6200},
					{6000, 6250}, {7500, 6200}, {9000, 6300}, {10000, 6200}, {12000, 6200},
				},
			},
			{
				Depth: 50, MinX: 400, MaxX: 1600, MinY: 5600, MaxY: 5650,
				TopPts: []Point{{400, 5600}, {1600, 5600}},
				BotPts: []Point{{400, 5650}, {1600, 5650}},
			},
			{
				Depth: 50, MinX: 10400, MaxX: 11600, MinY: 5600, MaxY: 5650,
				TopPts: []Point{{10400, 5600}, {11600, 5600}},
				BotPts: []Point{{10400, 5650}, {11600, 5650}},
			},
			{
				Depth: 50, MinX: 2200, MaxX: 3800, MinY: 5200, MaxY: 5250,
				TopPts: []Point{{2200, 5200}, {3800, 5200}},
				BotPts: []Point{{2200, 5250}, {3800, 5250}},
			},
			{
				Depth: 50, MinX: 8200, MaxX: 9800, MinY: 5200, MaxY: 5250,
				TopPts: []Point{{8200, 5200}, {9800, 5200}},
				BotPts: []Point{{8200, 5250}, {9800, 5250}},
			},
			{
				Depth: 60, MinX: 4200, MaxX: 7800, MinY: 4650, MaxY: 4760,
				TopPts: []Point{{4200, 4700}, {5400, 4650}, {6600, 4650}, {7800, 4700}},
				BotPts: []Point{{4200, 4760}, {5400, 4710}, {6600, 4710}, {7800, 4760}},
			},
			{
				Depth: 50, MinX: 1400, MaxX: 2800, MinY: 4200, MaxY: 4250,
				TopPts: []Point{{1400, 4200}, {2800, 4200}},
				BotPts: []Point{{1400, 4250}, {2800, 4250}},
			},
			{
				Depth: 50, MinX: 9200, MaxX: 10600, MinY: 4200, MaxY: 4250,
				TopPts: []Point{{9200, 4200}, {10600, 4200}},
				BotPts: []Point{{9200, 4250}, {10600, 4250}},
			},
			{
				Depth: 50, MinX: 5200, MaxX: 6800, MinY: 3700, MaxY: 3750,
				TopPts: []Point{{5200, 3700}, {6800, 3700}},
				BotPts: []Point{{5200, 3750}, {6800, 3750}},
			},
			{
				Depth: 45, MinX: 3200, MaxX: 4400, MinY: 3200, MaxY: 3245,
				TopPts: []Point{{3200, 3200}, {4400, 3200}},
				BotPts: []Point{{3200, 3245}, {4400, 3245}},
			},
			{
				Depth: 45, MinX: 7600, MaxX: 8800, MinY: 3200, MaxY: 3245,
				TopPts: []Point{{7600, 3200}, {8800, 3200}},
				BotPts: []Point{{7600, 3245}, {8800, 3245}},
			},
			{
				Depth: 55, MinX: 5000, MaxX: 7000, MinY: 2250, MaxY: 2355,
				TopPts: []Point{{5000, 2300}, {5800, 2250}, {6200, 2250}, {7000, 2300}},
				BotPts: []Point{{5000, 2355}, {5800, 2305}, {6200, 2305}, {7000, 2355}},
			},
			{
				Depth: 40, MinX: 600, MaxX: 1200, MinY: 4800, MaxY: 4840,
				TopPts: []Point{{600, 4800}, {1200, 4800}},
				BotPts: []Point{{600, 4840}, {1200, 4840}},
			},
			{
				Depth: 40, MinX: 10800, MaxX: 11400, MinY: 4800, MaxY: 4840,
				TopPts: []Point{{10800, 4800}, {11400, 4800}},
				BotPts: []Point{{10800, 4840}, {11400, 4840}},
			},
			{
				Depth: 900, MinX: 5700, MaxX: 6300, MinY: 5300, MaxY: 6200,
				TopPts: []Point{{5700, 5300}, {6300, 5300}},
				BotPts: []Point{{5700, 6200}, {6300, 6200}},
			},
		},
		PickupSpawns: []PickupSpawn{
			{X: 6000, Y: 2190, Type: "weapon", WeaponID: "m93ba"},
			{X: 3000, Y: 5140, Type: "weapon", WeaponID: "tar21"},
			{X: 9000, Y: 5140, Type: "weapon", WeaponID: "ak47"},
			{X: 1000, Y: 5540, Type: "weapon", WeaponID: "sawgun"},
			{X: 5000, Y: 4590, Type: "health"},
			{X: 7000, Y: 4590, Type: "health"},
			{X: 2100, Y: 4140, Type: "armor"},
			{X: 9900, Y: 4140, Type: "armor"},
			{X: 6000, Y: 3640, Type: "grenade"},
			{X: 11000, Y: 5540, Type: "grenade"},
		},
	},
}

// GetMap returns the GameMap by ID, defaulting to outpost.
func GetMap(id string) GameMap {
	if m, ok := MapCatalog[id]; ok {
		return m
	}
	return MapCatalog["outpost"]
}
