-- Horodatages du serveur en millisecondes depuis l’époque Unix.
CREATE TABLE runs (
    token_hash TEXT PRIMARY KEY NOT NULL,
    player_hash TEXT NOT NULL,
    coach TEXT NOT NULL,
    version TEXT NOT NULL,
    started_at INTEGER NOT NULL
) STRICT;

CREATE INDEX runs_expiry ON runs (started_at);

CREATE TABLE scores (
    id INTEGER PRIMARY KEY,
    player_hash TEXT NOT NULL UNIQUE,
    coach TEXT NOT NULL,
    version TEXT NOT NULL,
    name TEXT NOT NULL CHECK (name GLOB '[A-Z][A-Z][A-Z]'),
    score INTEGER NOT NULL CHECK (score >= 0),
    distance INTEGER NOT NULL CHECK (distance >= 0),
    duration INTEGER NOT NULL CHECK (duration > 0),
    posted_at INTEGER NOT NULL,
    hidden INTEGER NOT NULL DEFAULT 0 CHECK (hidden IN (0, 1))
) STRICT;

CREATE INDEX scores_ranking ON scores (score DESC, distance DESC, posted_at, id)
    WHERE hidden = 0;
