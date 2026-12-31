/// Migration 8: the home routine. A row says that it was done and how much of it, and not
/// which moves, so it can be read without the plan it came from.
enum Migration8 {
    static let identifier = "v8"

    static let sql = """
        CREATE TABLE routine (
            id INTEGER PRIMARY KEY,
            day TEXT NOT NULL CHECK (date(day) IS day),
            moves INTEGER NOT NULL CHECK (moves >= 1),
            moves_done INTEGER NOT NULL CHECK (moves_done BETWEEN 1 AND moves),
            started_at TEXT NOT NULL CHECK (julianday(started_at) IS NOT NULL),
            finished_at TEXT NOT NULL CHECK (julianday(finished_at) IS NOT NULL),
            saved_at TEXT NOT NULL CHECK (julianday(saved_at) IS NOT NULL)
        ) STRICT;
        CREATE INDEX routine_by_day ON routine (day, started_at);
        """
}
