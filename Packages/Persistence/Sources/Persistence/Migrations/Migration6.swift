/// Migration 6: any number of weigh-ins a day, and a mark on a workout that was
/// added on a later day than it was done.
///
/// `body_weight` had the day as its key, so it's made again with one of its own and
/// every weigh-in copied across.
enum Migration6 {
    static let identifier = "v6"

    static let sql = """
        CREATE TABLE weigh_in (
            id INTEGER PRIMARY KEY,
            day TEXT NOT NULL CHECK (date(day) IS day),
            pounds REAL NOT NULL CHECK (pounds > 0),
            logged_at TEXT NOT NULL CHECK (julianday(logged_at) IS NOT NULL)
        ) STRICT;
        INSERT INTO weigh_in (day, pounds, logged_at)
            SELECT day, pounds, logged_at FROM body_weight ORDER BY day;
        DROP TABLE body_weight;
        ALTER TABLE weigh_in RENAME TO body_weight;
        CREATE INDEX body_weight_by_day ON body_weight (day, logged_at);

        ALTER TABLE session ADD COLUMN added_later INTEGER NOT NULL DEFAULT 0
            CHECK (added_later IN (0, 1));
        """
}
