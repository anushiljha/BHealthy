/// Migration 4: what the new live session remembers. A slot gains how its
/// weight was counted, the sets passed over and whether it waits for the end;
/// a gym gains your plates or pin, and the swaps you kept.
enum Migration4 {
    static let identifier = "v4"

    static let sql = """
        -- NULL in sessions from before this version.
        ALTER TABLE session_exercise ADD COLUMN loaded_with TEXT
            CHECK (loaded_with IN ('plates', 'pin', 'dumbbell'));
        ALTER TABLE session_exercise ADD COLUMN sets_skipped INTEGER NOT NULL DEFAULT 0
            CHECK (sets_skipped >= 0);
        ALTER TABLE session_exercise ADD COLUMN put_off INTEGER NOT NULL DEFAULT 0
            CHECK (put_off IN (0, 1));

        CREATE TABLE machine_load (
            exercise_id TEXT NOT NULL REFERENCES exercise (id),
            gym TEXT NOT NULL,
            loaded_with TEXT NOT NULL CHECK (loaded_with IN ('plates', 'pin')),
            PRIMARY KEY (exercise_id, gym)
        ) STRICT, WITHOUT ROWID;

        CREATE TABLE kept_swap (
            workout TEXT NOT NULL,
            gym TEXT NOT NULL,
            -- The plan's exercise, then the one done in its place.
            exercise_id TEXT NOT NULL REFERENCES exercise (id),
            swap_id TEXT NOT NULL REFERENCES exercise (id) CHECK (swap_id <> exercise_id),
            PRIMARY KEY (workout, gym, exercise_id)
        ) STRICT, WITHOUT ROWID;
        """
}
