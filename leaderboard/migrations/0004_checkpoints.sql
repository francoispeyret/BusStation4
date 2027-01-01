-- Le ticket de reprise hérite du temps de conduite validé au checkpoint.
-- Les tickets déjà en cours ont tous été émis pour un départ sans reprise.
ALTER TABLE runs ADD COLUMN base_duration INTEGER NOT NULL DEFAULT 0 CHECK (base_duration >= 0);

-- Le fichier reste sur l'ordinateur du joueur. D1 garde une seule
-- empreinte de checkpoint par profil, y compris après expiration du ticket.
CREATE TABLE checkpoints (
    player_hash TEXT PRIMARY KEY NOT NULL,
    checkpoint_hash TEXT NOT NULL,
    coach TEXT NOT NULL,
    version TEXT NOT NULL,
    duration INTEGER NOT NULL CHECK (duration > 0),
    token_hash TEXT NOT NULL,
    started_at INTEGER NOT NULL
) STRICT;

-- Inclure le type de course dans l'unicité sans perdre les identifiants
-- de modération. Avant cette migration, aucune reprise ne pouvait publier.
ALTER TABLE scores RENAME TO previous_scores;
CREATE TABLE scores (
    id INTEGER PRIMARY KEY,
    player_hash TEXT NOT NULL,
    metric TEXT NOT NULL CHECK (metric IN ('score', 'distance', 'difficulty', 'speedrun')),
    coach TEXT NOT NULL,
    version TEXT NOT NULL,
    resumed INTEGER NOT NULL DEFAULT 0 CHECK (resumed IN (0, 1)),
    name TEXT NOT NULL CHECK (name GLOB '[A-Z][A-Z][A-Z]'),
    score INTEGER NOT NULL CHECK (score >= 0),
    distance INTEGER NOT NULL CHECK (distance >= 0),
    difficulty INTEGER CHECK (difficulty > 0 AND difficulty % 5 = 0),
    speedrun INTEGER CHECK (speedrun > 0 AND speedrun <= duration * 1000),
    duration INTEGER NOT NULL CHECK (duration > 0),
    posted_at INTEGER NOT NULL,
    hidden INTEGER NOT NULL DEFAULT 0 CHECK (hidden IN (0, 1)),
    priority INTEGER GENERATED ALWAYS AS (CASE metric
        WHEN 'score' THEN score
        WHEN 'distance' THEN distance
        WHEN 'difficulty' THEN difficulty
        WHEN 'speedrun' THEN -speedrun
    END) VIRTUAL NOT NULL,
    tiebreak INTEGER GENERATED ALWAYS AS (CASE WHEN metric = 'score' THEN distance ELSE 0 END) VIRTUAL,
    UNIQUE (player_hash, metric, version, resumed)
) STRICT;

INSERT INTO scores (id, player_hash, metric, coach, version, name, score, distance,
                    difficulty, speedrun, duration, posted_at, hidden)
SELECT id, player_hash, metric, coach, version, name, score, distance,
       difficulty, speedrun, duration, posted_at, hidden FROM previous_scores;
DROP TABLE previous_scores;

CREATE INDEX scores_live ON scores (metric, resumed, version, priority DESC, tiebreak DESC, posted_at, id);
CREATE INDEX scores_legacy ON scores (metric, resumed, priority DESC, tiebreak DESC, posted_at, id);
CREATE INDEX scores_profile ON scores (player_hash, metric, resumed, priority DESC, tiebreak DESC, posted_at, id);
CREATE INDEX scores_hidden ON scores (player_hash) WHERE hidden = 1;
