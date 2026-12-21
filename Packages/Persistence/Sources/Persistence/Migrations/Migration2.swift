/// Migration 2: your name for Home's greeting, and a goal for body weight.
/// Both are typed on the You tab and start empty.
enum Migration2 {
    static let identifier = "v2"

    static let sql = """
        ALTER TABLE settings ADD COLUMN your_name TEXT
            CHECK (length(your_name) BETWEEN 1 AND 40);
        ALTER TABLE settings ADD COLUMN goal_weight REAL
            CHECK (goal_weight > 0);
        """
}
