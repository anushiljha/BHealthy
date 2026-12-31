/// Migration 7: walk-runs. A finished run keeps its stage's numbers as they were that
/// day, so it can be read without the plan it came from.
enum Migration7 {
    static let identifier = "v7"

    static let sql = """
        CREATE TABLE run (
            id INTEGER PRIMARY KEY,
            day TEXT NOT NULL CHECK (date(day) IS day),
            -- The stage's id in the plan, and what it asked for.
            stage TEXT NOT NULL CHECK (stage <> '' AND stage NOT GLOB '*[^a-z0-9-]*'),
            rounds INTEGER NOT NULL CHECK (rounds >= 1),
            jog_seconds INTEGER NOT NULL CHECK (jog_seconds >= 1),
            walk_seconds INTEGER NOT NULL CHECK (walk_seconds >= 0),
            -- What was done: the jogging alone, and everything without pauses.
            jogged_seconds INTEGER NOT NULL CHECK (jogged_seconds BETWEEN 1 AND rounds * jog_seconds),
            seconds INTEGER NOT NULL CHECK (seconds >= jogged_seconds),
            feel TEXT CHECK (feel IN ('manageable', 'hard', 'hurt')),
            started_at TEXT NOT NULL CHECK (julianday(started_at) IS NOT NULL),
            finished_at TEXT NOT NULL CHECK (julianday(finished_at) IS NOT NULL),
            -- When the row last changed, so a copy is due after an answer too.
            saved_at TEXT NOT NULL CHECK (julianday(saved_at) IS NOT NULL)
        ) STRICT;
        CREATE INDEX run_by_day ON run (day, started_at);
        """
}
