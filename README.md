# Fun Militia — Native Android 2D Jetpack Shooter & Multiplayer Stack

Original 2D multiplayer jetpack arena shooter built natively for Android (`com.funmilitia.game`, Defold engine + LuaJIT + WebSocket extension) backed by an authoritative 30Hz Go game server (`server/`) with PostgreSQL persistence and a companion live-ops web portal (`web/`).

## Repository Structure

```text
FunMilitiaNative/
├── game.project            # Defold project config (1280x720, com.funmilitia.game, API 21-34)
├── main/                   # Game scenes, GUI screens, physics, weapons, bots, multiplayer sync
│   ├── game_controller.script
│   ├── camera.script
│   ├── gui/                # main_menu, hud, loadout, settings, match_results
│   ├── game_objects/       # player, weapon/terrain/projectile/pickup game objects
│   └── modules/            # config, maps, physics, combat, weapons, gamemode, audio, network, ui
├── assets/                 # Original/procedural atlases, fonts, PNGs, WAV/OGG audio
├── server/                 # Authoritative 30Hz Go WebSocket + REST server + PostgreSQL migrations
│   ├── cmd/main.go
│   ├── internal/
│   │   ├── db/             # PostgreSQL schema & queries (players, stats, matches, leaderboard)
│   │   ├── game/           # Map polygons, physics, grenades, gas, EMP, pickups, AI bots
│   │   └── matchmaking/    # Public/private room manager & QuickMatch
│   ├── Dockerfile
│   └── .env.example
└── web/                    # Companion Vercel web portal (server health, rooms, leaderboard, matches)
```

## Features

- **Maps:** Outpost, Catacombs, Hightower (sloped terrain polylines, multi-tier platforms, bunkers, pickups).
- **Modes:** Free-For-All (FFA), Team Deathmatch (TDM), Survival (3 lives), Practice (Offline Bots).
- **Arsenal (17 Weapons + 3 Grenades):** Pistols (`deagle`, `revolver`, `hunting_pistol`), SMGs (`tec9`, `uzi`, `mp5`), Rifles (`m4`, `ak47`, `tar21`), Shotguns (`shotgun`, `sawed_off`, `spas12`), Snipers (`sniper`, `m93ba`), Heavy/Special (`rocket`, `sawgun` ricochet, `flamethrower` burn), plus Frag, Toxic Gas, and EMP grenades.
- **Mobile Twin-Stick Controls:** Left stick for movement + vertical jetpack thrust/crouch; right stick for 360-degree aiming and firing; dedicated Zoom, Grenade, Punch/Melee, Reload, Swap, Pickup, and Menu controls.

## Development & Verification

### 1. Go Server + PostgreSQL

```bash
cd server
cp .env.example .env
# Edit DATABASE_URL and PORT as needed
go test -v ./...
go run ./cmd
```

REST endpoints exposed on the server:
- `GET /health`, `GET /api/health`
- `GET /api/rooms`
- `POST /api/players/auth`
- `POST /api/players/progression`
- `GET /api/leaderboard?mode=ffa&limit=25`
- `GET /api/matches?limit=20`
- `WS /ws`

### 2. Defold Android Build (APK & AAB)

Requires JDK 25 (bundled with Defold) and `bob.jar`:

```powershell
java.exe -jar bob.jar --root . --platform arm64-android --architectures armv7-android,arm64-android --bundle-format apk,aab --keystore release.keystore --keystore-pass <pass> resolve build bundle
```

### 3. Companion Web Portal (`web/`)

Static portal configurable via `web/config.js` or `?api=<backend-url>`. Deploy directly via Vercel CLI from `web/`:

```bash
cd web
vercel --prod
```
