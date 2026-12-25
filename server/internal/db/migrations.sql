-- ============================================================================
-- FUN MILITIA — Database Migrations
-- PostgreSQL schema for player accounts, progression, stats, and match history
-- ============================================================================

-- Player accounts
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

-- Player stats (per game mode)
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

-- Match history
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

-- Match participants
CREATE TABLE IF NOT EXISTS match_participants (
    match_id  UUID REFERENCES match_history (id) ON DELETE CASCADE,
    player_id UUID REFERENCES players (id) ON DELETE CASCADE,
    team      TEXT,
    kills     INT DEFAULT 0,
    deaths    INT DEFAULT 0,
    score     INT DEFAULT 0,
    PRIMARY KEY (match_id, player_id)
);
