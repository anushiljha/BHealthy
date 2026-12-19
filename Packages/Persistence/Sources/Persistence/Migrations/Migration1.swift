/// Migration 1: the first schema. docs/SCHEMA.md explains each table, key and
/// index, and draws them. Shipped migrations are never edited; a change to the
/// schema is a new migration.
enum Migration1 {
    static let identifier = "v1"

    static let sql = """
        -- 'BHLY' in the file header, so a restore can tell a BHealthy database
        -- from any other SQLite file.
        PRAGMA application_id = 1112034393;

        CREATE TABLE plan_version (
            id INTEGER PRIMARY KEY,
            imported_at TEXT NOT NULL CHECK (julianday(imported_at) IS NOT NULL),
            -- The plan file as imported, in the program spec's JSON format.
            document TEXT NOT NULL CHECK (json_valid(document)),
            name TEXT NOT NULL
                GENERATED ALWAYS AS (json_extract(document, '$.name')) VIRTUAL,
            spec_version TEXT NOT NULL
                GENERATED ALWAYS AS (json_extract(document, '$.spec_version')) VIRTUAL
        ) STRICT;

        CREATE TABLE exercise (
            id TEXT PRIMARY KEY CHECK (id <> '' AND id NOT GLOB '*[^a-z0-9-]*'),
            name TEXT NOT NULL CHECK (name <> ''),
            load TEXT NOT NULL
                CHECK (load IN ('per_hand', 'total', 'assistance', 'bodyweight')),
            -- The newest plan version that has it. Older than the newest import
            -- means it's no longer in the plan; its history stays.
            last_plan_version_id INTEGER NOT NULL REFERENCES plan_version (id)
        ) STRICT, WITHOUT ROWID;

        CREATE TABLE session (
            id INTEGER PRIMARY KEY,
            plan_version_id INTEGER NOT NULL REFERENCES plan_version (id),
            day TEXT NOT NULL CHECK (date(day) IS day),
            -- Ids from that plan version's document, as they were that day.
            phase TEXT NOT NULL,
            rotation_workout TEXT NOT NULL,
            workout TEXT NOT NULL,
            gym TEXT NOT NULL,
            week_type TEXT NOT NULL,
            picked_week INTEGER NOT NULL CHECK (picked_week IN (0, 1)),
            started_at TEXT NOT NULL CHECK (julianday(started_at) IS NOT NULL),
            -- NULL while the session is open.
            finished_at TEXT
                CHECK (finished_at IS NULL OR julianday(finished_at) IS NOT NULL),
            -- Set when it moves to Recently deleted; only a finished session can.
            deleted_at TEXT
                CHECK (deleted_at IS NULL OR julianday(deleted_at) IS NOT NULL),
            CHECK (deleted_at IS NULL OR finished_at IS NOT NULL)
        ) STRICT;

        -- At most one open session: every open row has the same key, 1.
        CREATE UNIQUE INDEX session_open ON session (finished_at IS NULL)
            WHERE finished_at IS NULL;

        -- The sessions list, newest first, and the rotation's last session.
        CREATE INDEX session_by_day ON session (day)
            WHERE deleted_at IS NULL;

        CREATE TABLE session_exercise (
            id INTEGER PRIMARY KEY,
            session_id INTEGER NOT NULL REFERENCES session (id) ON DELETE CASCADE,
            -- The slot's place in the workout: block 0 is superset A, and slot 1
            -- in it is A2.
            block INTEGER NOT NULL CHECK (block >= 0),
            slot INTEGER NOT NULL CHECK (slot >= 0),
            exercise_id TEXT NOT NULL REFERENCES exercise (id),
            -- The slot's target and planned sets that day, copied from the plan
            -- so a later plan never rewrites what happened.
            target_kind TEXT NOT NULL
                CHECK (target_kind IN ('reps', 'seconds', 'meters', 'steps')),
            target_low INTEGER NOT NULL CHECK (target_low >= 1),
            target_high INTEGER NOT NULL CHECK (target_high >= target_low),
            -- 1 when the plan wrote one number, such as 15, which has its own
            -- fail and top marks.
            target_single INTEGER NOT NULL
                CHECK (target_single IN (0, 1) AND (target_single = 0 OR target_high = target_low)),
            planned_sets_low INTEGER NOT NULL CHECK (planned_sets_low >= 1),
            planned_sets_high INTEGER NOT NULL CHECK (planned_sets_high >= planned_sets_low),
            UNIQUE (session_id, block, slot)
        ) STRICT;

        -- An exercise's history, and its last time.
        CREATE INDEX session_exercise_by_exercise ON session_exercise (exercise_id);

        CREATE TABLE logged_set (
            id INTEGER PRIMARY KEY,
            session_exercise_id INTEGER NOT NULL
                REFERENCES session_exercise (id) ON DELETE CASCADE,
            number INTEGER NOT NULL CHECK (number >= 1),
            -- Pounds, in the exercise's load: one dumbbell, the total, the
            -- assistance, or added weight.
            weight REAL NOT NULL CHECK (weight >= 0),
            -- Reps, or seconds, meters or steps if that's the target. Drops
            -- don't add to it.
            count INTEGER NOT NULL CHECK (count >= 0),
            -- Reps left in the tank; 3 stands for "3 or more".
            rir INTEGER CHECK (rir >= 0),
            note TEXT CHECK (note <> ''),
            logged_at TEXT NOT NULL CHECK (julianday(logged_at) IS NOT NULL),
            UNIQUE (session_exercise_id, number)
        ) STRICT;

        CREATE TABLE set_drop (
            set_id INTEGER NOT NULL REFERENCES logged_set (id) ON DELETE CASCADE,
            number INTEGER NOT NULL CHECK (number >= 1),
            weight REAL NOT NULL CHECK (weight >= 0),
            count INTEGER NOT NULL CHECK (count >= 0),
            PRIMARY KEY (set_id, number)
        ) STRICT, WITHOUT ROWID;

        CREATE TABLE body_weight (
            day TEXT PRIMARY KEY CHECK (date(day) IS day),
            pounds REAL NOT NULL CHECK (pounds > 0),
            logged_at TEXT NOT NULL CHECK (julianday(logged_at) IS NOT NULL)
        ) STRICT, WITHOUT ROWID;

        -- Your weight step for an exercise at a gym, where it differs from the
        -- plan's.
        CREATE TABLE weight_step (
            exercise_id TEXT NOT NULL REFERENCES exercise (id),
            gym TEXT NOT NULL,
            step REAL NOT NULL CHECK (step > 0),
            PRIMARY KEY (exercise_id, gym)
        ) STRICT, WITHOUT ROWID;

        -- Exactly one row.
        CREATE TABLE settings (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            -- The phase you're in; NULL means the plan's first.
            phase TEXT,
            -- The gym picked on Today, for that day only; NULL, or another
            -- day, means the plan's default gym.
            gym TEXT,
            gym_day TEXT CHECK (date(gym_day) IS gym_day),
            -- A week type picked by hand, and how many sessions it has left.
            picked_week_type TEXT,
            picked_week_left INTEGER CHECK (picked_week_left >= 1),
            last_backup_at TEXT
                CHECK (last_backup_at IS NULL OR julianday(last_backup_at) IS NOT NULL),
            CHECK ((gym IS NULL) = (gym_day IS NULL)),
            CHECK ((picked_week_type IS NULL) = (picked_week_left IS NULL))
        ) STRICT;

        INSERT INTO settings (id) VALUES (1);
        """
}
