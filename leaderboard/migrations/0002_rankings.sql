-- Une course peut détenir plusieurs records. Chaque onglet conserve ses
-- initiales, son bus et sa date, même si un autre record progresse ensuite.
ALTER TABLE scores RENAME TO previous_scores;

CREATE TABLE scores (
    id INTEGER PRIMARY KEY,
    player_hash TEXT NOT NULL,
    metric TEXT NOT NULL CHECK (metric IN ('score', 'distance', 'difficulty', 'speedrun')),
    coach TEXT NOT NULL,
    version TEXT NOT NULL,
    name TEXT NOT NULL CHECK (name GLOB '[A-Z][A-Z][A-Z]'),
    score INTEGER NOT NULL CHECK (score >= 0),
    distance INTEGER NOT NULL CHECK (distance >= 0),
    difficulty INTEGER CHECK (difficulty > 0 AND difficulty % 5 = 0),
    speedrun INTEGER CHECK (speedrun > 0 AND speedrun <= duration * 1000),
    duration INTEGER NOT NULL CHECK (duration > 0),
    posted_at INTEGER NOT NULL,
    hidden INTEGER NOT NULL DEFAULT 0 CHECK (hidden IN (0, 1)),
    -- Le même ordre sert à la mise à jour et aux deux classements.
    priority INTEGER GENERATED ALWAYS AS (CASE metric
        WHEN 'score' THEN score
        WHEN 'distance' THEN distance
        WHEN 'difficulty' THEN difficulty
        WHEN 'speedrun' THEN -speedrun
    END) VIRTUAL NOT NULL,
    tiebreak INTEGER GENERATED ALWAYS AS (CASE WHEN metric = 'score' THEN distance ELSE 0 END) VIRTUAL,
    UNIQUE (player_hash, metric, version)
) STRICT;

-- Garder les identifiants de modération. Les anciennes parties ne mesuraient
-- ni la difficulté maximale ni le temps de victoire contre tous les boss.
INSERT INTO scores (id, player_hash, metric, coach, version, name, score, distance, duration, posted_at, hidden)
SELECT id, player_hash, 'score', coach, version, name, score, distance, duration, posted_at, hidden
FROM previous_scores;

INSERT INTO scores (player_hash, metric, coach, version, name, score, distance, duration, posted_at)
SELECT player_hash, 'distance', coach, version, name, score, distance, duration, posted_at
FROM previous_scores ORDER BY id;

DROP TABLE previous_scores;

CREATE INDEX scores_live ON scores (metric, version, priority DESC, tiebreak DESC, posted_at, id);
CREATE INDEX scores_legacy ON scores (metric, priority DESC, tiebreak DESC, posted_at, id);
CREATE INDEX scores_profile ON scores (player_hash, metric, priority DESC, tiebreak DESC, posted_at, id);
CREATE INDEX scores_hidden ON scores (player_hash) WHERE hidden = 1;
