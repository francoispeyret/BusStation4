-- Seule la tâche planifiée peut avancer cette version. Les numéros fournis
-- par les clients ne déterminent jamais le classement public par défaut.
CREATE TABLE live_release (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    major INTEGER NOT NULL CHECK (major BETWEEN 0 AND 999999999),
    minor INTEGER NOT NULL CHECK (minor BETWEEN 0 AND 999999999),
    patch INTEGER NOT NULL CHECK (patch BETWEEN 0 AND 999999999)
) STRICT;
