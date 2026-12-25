// ============================================================================
// FUN MILITIA — Database Layer (PostgreSQL)
// Handles player accounts, progression, stats, match history, and leaderboards.
// ============================================================================
package db

import (
	"database/sql"
	"fmt"
	"log"
	"strings"
	"time"

	_ "github.com/lib/pq"
)

// Config holds PostgreSQL connection parameters.
type Config struct {
	Host     string
	Port     int
	User     string
	Password string
	DBName   string
	SSLMode  string
}

// Player represents a row in the players table.
type Player struct {
	ID           string    `json:"id"`
	FirebaseUID  string    `json:"firebaseUid,omitempty"`
	Username     string    `json:"username"`
	DisplayName  string    `json:"displayName"`
	AvatarConfig string    `json:"avatarConfig"`
	Level        int       `json:"level"`
	XP           int       `json:"xp"`
	Coins        int       `json:"coins"`
	Cash         int       `json:"cash"`
	CreatedAt    time.Time `json:"createdAt"`
	LastLogin    time.Time `json:"lastLogin"`
	Banned       bool      `json:"banned"`
}

// PlayerStats represents a row in the player_stats table.
type PlayerStats struct {
	PlayerID             string `json:"playerId"`
	Mode                 string `json:"mode"`
	Kills                int    `json:"kills"`
	Deaths               int    `json:"deaths"`
	Wins                 int    `json:"wins"`
	MatchesPlayed        int    `json:"matchesPlayed"`
	TotalPlaytimeSeconds int    `json:"totalPlaytimeSeconds"`
}

// LeaderboardEntry represents a single row in a leaderboard query.
type LeaderboardEntry struct {
	PlayerID    string `json:"playerId"`
	Username    string `json:"username"`
	DisplayName string `json:"displayName"`
	Level       int    `json:"level"`
	Kills       int    `json:"kills"`
	Deaths      int    `json:"deaths"`
	Wins        int    `json:"wins"`
	Matches     int    `json:"matches"`
}

// MatchRecord represents a recent match summary for API responses.
type MatchRecord struct {
	ID          string    `json:"id"`
	RoomCode    string    `json:"roomCode"`
	Mode        string    `json:"mode"`
	MapID       string    `json:"mapId"`
	StartedAt   time.Time `json:"startedAt"`
	EndedAt     time.Time `json:"endedAt"`
	PlayerCount int       `json:"playerCount"`
	WinnerName  string    `json:"winnerName,omitempty"`
}

// DB wraps a PostgreSQL connection pool and provides game-specific queries.
type DB struct {
	conn *sql.DB
}

// NewDB opens a PostgreSQL connection from Config, verifies connectivity, and runs migrations.
func NewDB(config Config) (*DB, error) {
	dsn := fmt.Sprintf(
		"host=%s port=%d user=%s password=%s dbname=%s sslmode=%s",
		config.Host, config.Port, config.User, config.Password, config.DBName, config.SSLMode,
	)
	return NewDBFromURL(dsn)
}

// NewDBFromURL opens a PostgreSQL connection from a connection URL/DSN (with retry for container cold starts).
func NewDBFromURL(dsn string) (*DB, error) {
	if strings.HasPrefix(dsn, "postgres://") || strings.HasPrefix(dsn, "postgresql://") {
		if !strings.Contains(dsn, "sslmode=") {
			sep := "?"
			if strings.Contains(dsn, "?") {
				sep = "&"
			}
			// Railway internal network uses disable or require depending on private vs public proxy;
			// railway.internal usually does not require TLS while external proxy uses TLS.
			if strings.Contains(dsn, ".railway.internal") || strings.Contains(dsn, "localhost") || strings.Contains(dsn, "127.0.0.1") {
				dsn += sep + "sslmode=disable"
			} else {
				dsn += sep + "sslmode=require"
			}
		}
	}

	conn, err := sql.Open("postgres", dsn)
	if err != nil {
		return nil, fmt.Errorf("failed to open database: %w", err)
	}

	var pingErr error
	for attempt := 1; attempt <= 5; attempt++ {
		pingErr = conn.Ping()
		if pingErr == nil {
			break
		}
		log.Printf("[DB] Ping attempt %d/5 failed: %v", attempt, pingErr)
		time.Sleep(time.Duration(attempt) * time.Second)
	}
	if pingErr != nil {
		conn.Close()
		return nil, fmt.Errorf("failed to ping database: %w", pingErr)
	}

	conn.SetMaxOpenConns(25)
	conn.SetMaxIdleConns(5)
	conn.SetConnMaxLifetime(5 * time.Minute)

	d := &DB{conn: conn}
	if err := d.RunMigrations(); err != nil {
		conn.Close()
		return nil, fmt.Errorf("failed to run migrations: %w", err)
	}

	log.Println("[DB] Connected and migrations applied")
	return d, nil
}

// Close shuts down the database connection pool.
func (d *DB) Close() error {
	return d.conn.Close()
}

// RunMigrations creates the required tables and indexes if they do not exist.
func (d *DB) RunMigrations() error {
	migration := `
	CREATE TABLE IF NOT EXISTS players (
		id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
		firebase_uid  TEXT UNIQUE,
		username      TEXT UNIQUE NOT NULL,
		display_name  TEXT,
		avatar_config JSONB DEFAULT '{}',
		level         INT DEFAULT 1,
		xp            INT DEFAULT 0,
		coins         INT DEFAULT 1120,
		cash          INT DEFAULT 71,
		created_at    TIMESTAMPTZ DEFAULT NOW(),
		last_login    TIMESTAMPTZ,
		banned        BOOLEAN DEFAULT FALSE
	);

	ALTER TABLE players ADD COLUMN IF NOT EXISTS level INT DEFAULT 1;
	ALTER TABLE players ADD COLUMN IF NOT EXISTS xp INT DEFAULT 0;
	ALTER TABLE players ADD COLUMN IF NOT EXISTS coins INT DEFAULT 1120;
	ALTER TABLE players ADD COLUMN IF NOT EXISTS cash INT DEFAULT 71;

	CREATE INDEX IF NOT EXISTS idx_players_firebase_uid ON players (firebase_uid);
	CREATE INDEX IF NOT EXISTS idx_players_username ON players (username);

	CREATE TABLE IF NOT EXISTS player_stats (
		player_id              UUID REFERENCES players (id) ON DELETE CASCADE,
		mode                   TEXT NOT NULL,
		kills                  INT DEFAULT 0,
		deaths                 INT DEFAULT 0,
		wins                   INT DEFAULT 0,
		matches_played         INT DEFAULT 0,
		total_playtime_seconds INT DEFAULT 0,
		PRIMARY KEY (player_id, mode)
	);

	CREATE INDEX IF NOT EXISTS idx_player_stats_kills ON player_stats (mode, kills DESC);

	CREATE TABLE IF NOT EXISTS match_history (
		id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
		room_code    TEXT,
		mode         TEXT,
		map_id       TEXT,
		started_at   TIMESTAMPTZ,
		ended_at     TIMESTAMPTZ,
		player_count INT,
		winner_id    UUID REFERENCES players (id) ON DELETE SET NULL
	);

	CREATE INDEX IF NOT EXISTS idx_match_history_started_at ON match_history (started_at DESC);

	CREATE TABLE IF NOT EXISTS match_participants (
		match_id  UUID REFERENCES match_history (id) ON DELETE CASCADE,
		player_id UUID REFERENCES players (id) ON DELETE CASCADE,
		team      TEXT,
		kills     INT DEFAULT 0,
		deaths    INT DEFAULT 0,
		score     INT DEFAULT 0,
		PRIMARY KEY (match_id, player_id)
	);
	`
	_, err := d.conn.Exec(migration)
	return err
}

// CreatePlayer inserts a new player account and returns the created Player.
func (d *DB) CreatePlayer(firebaseUID, username, displayName string) (*Player, error) {
	var fbArg interface{}
	if firebaseUID != "" {
		fbArg = firebaseUID
	}
	p := &Player{}
	err := d.conn.QueryRow(
		`INSERT INTO players (firebase_uid, username, display_name, last_login)
		 VALUES ($1, $2, $3, NOW())
		 RETURNING id, COALESCE(firebase_uid, ''), username, COALESCE(display_name, username),
		           avatar_config::text, level, xp, coins, cash, created_at, COALESCE(last_login, created_at), banned`,
		fbArg, username, displayName,
	).Scan(&p.ID, &p.FirebaseUID, &p.Username, &p.DisplayName,
		&p.AvatarConfig, &p.Level, &p.XP, &p.Coins, &p.Cash, &p.CreatedAt, &p.LastLogin, &p.Banned)
	if err != nil {
		return nil, fmt.Errorf("create player: %w", err)
	}
	return p, nil
}

// EnsurePlayer authenticates or creates a player by username (and optional firebaseUID), updating last_login.
func (d *DB) EnsurePlayer(firebaseUID, username, displayName, avatarConfig string) (*Player, error) {
	username = strings.TrimSpace(username)
	if username == "" {
		username = "Recruit"
	}
	if displayName == "" {
		displayName = username
	}
	if avatarConfig == "" {
		avatarConfig = "{}"
	}

	if firebaseUID != "" {
		if existing, err := d.GetPlayerByFirebaseUID(firebaseUID); err == nil {
			_ = d.UpdateLastLogin(existing.ID)
			return existing, nil
		}
	}
	if existing, err := d.GetPlayerByUsername(username); err == nil {
		_ = d.UpdateLastLogin(existing.ID)
		return existing, nil
	}

	var fbArg interface{}
	if firebaseUID != "" {
		fbArg = firebaseUID
	}
	p := &Player{}
	err := d.conn.QueryRow(
		`INSERT INTO players (firebase_uid, username, display_name, avatar_config, last_login)
		 VALUES ($1, $2, $3, $4::jsonb, NOW())
		 ON CONFLICT (username) DO UPDATE SET last_login = NOW(), display_name = EXCLUDED.display_name
		 RETURNING id, COALESCE(firebase_uid, ''), username, COALESCE(display_name, username),
		           avatar_config::text, level, xp, coins, cash, created_at, COALESCE(last_login, created_at), banned`,
		fbArg, username, displayName, avatarConfig,
	).Scan(&p.ID, &p.FirebaseUID, &p.Username, &p.DisplayName,
		&p.AvatarConfig, &p.Level, &p.XP, &p.Coins, &p.Cash, &p.CreatedAt, &p.LastLogin, &p.Banned)
	if err != nil {
		return nil, fmt.Errorf("ensure player: %w", err)
	}
	return p, nil
}

// GetPlayerByFirebaseUID retrieves a player by their Firebase UID.
func (d *DB) GetPlayerByFirebaseUID(uid string) (*Player, error) {
	p := &Player{}
	err := d.conn.QueryRow(
		`SELECT id, COALESCE(firebase_uid, ''), username, COALESCE(display_name, username),
		        avatar_config::text, level, xp, coins, cash, created_at, COALESCE(last_login, created_at), banned
		 FROM players WHERE firebase_uid = $1`, uid,
	).Scan(&p.ID, &p.FirebaseUID, &p.Username, &p.DisplayName,
		&p.AvatarConfig, &p.Level, &p.XP, &p.Coins, &p.Cash, &p.CreatedAt, &p.LastLogin, &p.Banned)
	if err != nil {
		return nil, fmt.Errorf("get player by firebase uid: %w", err)
	}
	return p, nil
}

// GetPlayerByUsername retrieves a player by their unique username.
func (d *DB) GetPlayerByUsername(username string) (*Player, error) {
	p := &Player{}
	err := d.conn.QueryRow(
		`SELECT id, COALESCE(firebase_uid, ''), username, COALESCE(display_name, username),
		        avatar_config::text, level, xp, coins, cash, created_at, COALESCE(last_login, created_at), banned
		 FROM players WHERE username = $1`, username,
	).Scan(&p.ID, &p.FirebaseUID, &p.Username, &p.DisplayName,
		&p.AvatarConfig, &p.Level, &p.XP, &p.Coins, &p.Cash, &p.CreatedAt, &p.LastLogin, &p.Banned)
	if err != nil {
		return nil, fmt.Errorf("get player by username: %w", err)
	}
	return p, nil
}

// UpdateLastLogin sets the last_login timestamp to NOW() for the given player.
func (d *DB) UpdateLastLogin(playerID string) error {
	_, err := d.conn.Exec(`UPDATE players SET last_login = NOW() WHERE id = $1`, playerID)
	if err != nil {
		return fmt.Errorf("update last login: %w", err)
	}
	return nil
}

// AddPlayerProgression awards XP and currencies, automatically leveling up every 500 XP.
func (d *DB) AddPlayerProgression(playerID string, deltaXP, deltaCoins, deltaCash int) (*Player, error) {
	p := &Player{}
	err := d.conn.QueryRow(
		`UPDATE players
		 SET xp = GREATEST(0, xp + $2),
		     coins = GREATEST(0, coins + $3),
		     cash = GREATEST(0, cash + $4),
		     level = 1 + (GREATEST(0, xp + $2) / 500)
		 WHERE id = $1
		 RETURNING id, COALESCE(firebase_uid, ''), username, COALESCE(display_name, username),
		           avatar_config::text, level, xp, coins, cash, created_at, COALESCE(last_login, created_at), banned`,
		playerID, deltaXP, deltaCoins, deltaCash,
	).Scan(&p.ID, &p.FirebaseUID, &p.Username, &p.DisplayName,
		&p.AvatarConfig, &p.Level, &p.XP, &p.Coins, &p.Cash, &p.CreatedAt, &p.LastLogin, &p.Banned)
	if err != nil {
		return nil, fmt.Errorf("add player progression: %w", err)
	}
	return p, nil
}

// GetPlayerStats retrieves stats for a player in a specific game mode.
func (d *DB) GetPlayerStats(playerID, mode string) (*PlayerStats, error) {
	s := &PlayerStats{}
	err := d.conn.QueryRow(
		`SELECT player_id, mode, kills, deaths, wins, matches_played, total_playtime_seconds
		 FROM player_stats WHERE player_id = $1 AND mode = $2`,
		playerID, mode,
	).Scan(&s.PlayerID, &s.Mode, &s.Kills, &s.Deaths, &s.Wins,
		&s.MatchesPlayed, &s.TotalPlaytimeSeconds)
	if err != nil {
		return nil, fmt.Errorf("get player stats: %w", err)
	}
	return s, nil
}

// UpdatePlayerStats sets absolute stat values for a player in a game mode.
func (d *DB) UpdatePlayerStats(playerID, mode string, kills, deaths, wins, matchesPlayed, playtime int) error {
	_, err := d.conn.Exec(
		`INSERT INTO player_stats (player_id, mode, kills, deaths, wins, matches_played, total_playtime_seconds)
		 VALUES ($1, $2, $3, $4, $5, $6, $7)
		 ON CONFLICT (player_id, mode)
		 DO UPDATE SET kills = $3, deaths = $4, wins = $5,
		               matches_played = $6, total_playtime_seconds = $7`,
		playerID, mode, kills, deaths, wins, matchesPlayed, playtime,
	)
	if err != nil {
		return fmt.Errorf("update player stats: %w", err)
	}
	return nil
}

// IncrementStats atomically increments stats for a player after a match.
func (d *DB) IncrementStats(playerID, mode string, kills, deaths int, won bool, playtimeSeconds int) error {
	winIncrement := 0
	if won {
		winIncrement = 1
	}
	_, err := d.conn.Exec(
		`INSERT INTO player_stats (player_id, mode, kills, deaths, wins, matches_played, total_playtime_seconds)
		 VALUES ($1, $2, $3, $4, $5, 1, $6)
		 ON CONFLICT (player_id, mode)
		 DO UPDATE SET kills = player_stats.kills + $3,
		               deaths = player_stats.deaths + $4,
		               wins = player_stats.wins + $5,
		               matches_played = player_stats.matches_played + 1,
		               total_playtime_seconds = player_stats.total_playtime_seconds + $6`,
		playerID, mode, kills, deaths, winIncrement, playtimeSeconds,
	)
	if err != nil {
		return fmt.Errorf("increment stats: %w", err)
	}
	return nil
}

// RecordMatch inserts a completed match record and returns its generated UUID.
func (d *DB) RecordMatch(roomCode, mode, mapID string, playerCount int, winnerID string) (string, error) {
	var matchID string
	var winnerArg interface{}
	if winnerID != "" {
		winnerArg = winnerID
	}
	err := d.conn.QueryRow(
		`INSERT INTO match_history (room_code, mode, map_id, started_at, ended_at, player_count, winner_id)
		 VALUES ($1, $2, $3, NOW(), NOW(), $4, $5)
		 RETURNING id`,
		roomCode, mode, mapID, playerCount, winnerArg,
	).Scan(&matchID)
	if err != nil {
		return "", fmt.Errorf("record match: %w", err)
	}
	return matchID, nil
}

// RecordMatchParticipant inserts a player's participation record for a match.
func (d *DB) RecordMatchParticipant(matchID, playerID, team string, kills, deaths, score int) error {
	_, err := d.conn.Exec(
		`INSERT INTO match_participants (match_id, player_id, team, kills, deaths, score)
		 VALUES ($1, $2, $3, $4, $5, $6)`,
		matchID, playerID, team, kills, deaths, score,
	)
	if err != nil {
		return fmt.Errorf("record match participant: %w", err)
	}
	return nil
}

// GetLeaderboard returns the top players by kills for a given game mode.
func (d *DB) GetLeaderboard(mode string, limit int) ([]LeaderboardEntry, error) {
	rows, err := d.conn.Query(
		`SELECT ps.player_id, p.username, COALESCE(p.display_name, p.username),
		        p.level, ps.kills, ps.deaths, ps.wins, ps.matches_played
		 FROM player_stats ps
		 JOIN players p ON p.id = ps.player_id
		 WHERE ps.mode = $1
		 ORDER BY ps.kills DESC, ps.wins DESC
		 LIMIT $2`,
		mode, limit,
	)
	if err != nil {
		return nil, fmt.Errorf("get leaderboard: %w", err)
	}
	defer rows.Close()

	entries := make([]LeaderboardEntry, 0)
	for rows.Next() {
		var e LeaderboardEntry
		if err := rows.Scan(&e.PlayerID, &e.Username, &e.DisplayName,
			&e.Level, &e.Kills, &e.Deaths, &e.Wins, &e.Matches); err != nil {
			return nil, fmt.Errorf("scan leaderboard row: %w", err)
		}
		entries = append(entries, e)
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("leaderboard rows iteration: %w", err)
	}
	return entries, nil
}

// GetRecentMatches returns the most recent completed matches.
func (d *DB) GetRecentMatches(limit int) ([]MatchRecord, error) {
	rows, err := d.conn.Query(
		`SELECT mh.id, COALESCE(mh.room_code, ''), COALESCE(mh.mode, ''), COALESCE(mh.map_id, ''),
		        COALESCE(mh.started_at, NOW()), COALESCE(mh.ended_at, NOW()), COALESCE(mh.player_count, 0),
		        COALESCE(p.display_name, p.username, '')
		 FROM match_history mh
		 LEFT JOIN players p ON p.id = mh.winner_id
		 ORDER BY mh.ended_at DESC
		 LIMIT $1`,
		limit,
	)
	if err != nil {
		return nil, fmt.Errorf("get recent matches: %w", err)
	}
	defer rows.Close()

	records := make([]MatchRecord, 0)
	for rows.Next() {
		var m MatchRecord
		if err := rows.Scan(&m.ID, &m.RoomCode, &m.Mode, &m.MapID,
			&m.StartedAt, &m.EndedAt, &m.PlayerCount, &m.WinnerName); err != nil {
			return nil, fmt.Errorf("scan recent match row: %w", err)
		}
		records = append(records, m)
	}
	return records, rows.Err()
}
