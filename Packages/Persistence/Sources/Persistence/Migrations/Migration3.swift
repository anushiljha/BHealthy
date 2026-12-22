/// Migration 3: automatic plan updates. The address is typed on the You tab;
/// all three start empty, which means off.
enum Migration3 {
    static let identifier = "v3"

    static let sql = """
        ALTER TABLE settings ADD COLUMN plan_url TEXT
            CHECK (plan_url LIKE 'https://_%');
        ALTER TABLE settings ADD COLUMN plan_checked_at TEXT
            CHECK (plan_checked_at IS NULL OR julianday(plan_checked_at) IS NOT NULL);
        ALTER TABLE settings ADD COLUMN plan_digest TEXT
            CHECK (length(plan_digest) = 64);
        """
}
