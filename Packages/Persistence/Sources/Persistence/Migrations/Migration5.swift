/// Migration 5: whether body weight is shown and typed in pounds or kilograms,
/// picked on the You tab. The weights themselves stay in pounds.
enum Migration5 {
    static let identifier = "v5"

    static let sql = """
        ALTER TABLE settings ADD COLUMN body_weight_unit TEXT NOT NULL DEFAULT 'lb'
            CHECK (body_weight_unit IN ('lb', 'kg'));
        """
}
