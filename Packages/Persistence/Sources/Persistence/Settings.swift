import CoreEngine
import Foundation
import GRDB

/// The settings row: the choices Today and You make that outlive a screen.
public struct AppSettings: Sendable, Equatable {
    /// The phase you're in; nil means the plan's first.
    public let phase: String?
    /// The gym picked on Today, which holds for `gymDay` only.
    public let gym: String?
    public let gymDay: Day?
    /// A week type picked by hand, such as a lighter week, and its sessions left.
    public let pickedWeek: WeekPick?
    public let lastBackupAt: Date?
    /// For Home's greeting; nil leaves it out.
    public let yourName: String?
    /// Pounds, for the flag on Home's body-weight line.
    public let goalWeight: Double?
    /// What body weight is shown and typed in; the weights stay in pounds.
    public let bodyWeightUnit: BodyWeightUnit
    /// Automatic plan updates; nil means off.
    public let planSource: PlanSource?

    /// The longest name the greeting has room for.
    public static let nameLimit = 40

    /// The gym picked for `day`, or nil when the plan's default applies.
    public func gym(on day: Day) -> String? {
        gymDay == day ? gym : nil
    }
}

extension AppDatabase {
    public func settings() async throws -> AppSettings {
        try await writer.read { db in try Self.settings(db) }
    }

    /// Picks the gym for `day`. Nil goes back to the plan's default.
    public func setGym(_ gym: String?, on day: Day) async throws {
        try await writer.write { db in
            try db.execute(
                sql: "UPDATE settings SET gym = ?, gym_day = ? WHERE id = 1",
                arguments: [gym, gym == nil ? nil : day.description]
            )
        }
    }

    /// Moves you to the phase with id `phase`, changed by hand on the You tab.
    public func setPhase(_ phase: String) async throws {
        try await writer.write { db in
            try db.execute(sql: "UPDATE settings SET phase = ? WHERE id = 1", arguments: [phase])
        }
    }

    /// Starts a picked week, changes its sessions left, or ends it with nil.
    public func setPickedWeek(_ pick: WeekPick?) async throws {
        try await writer.write { db in
            try db.execute(
                sql: "UPDATE settings SET picked_week_type = ?, picked_week_left = ? WHERE id = 1",
                arguments: [pick?.type, pick?.sessionsLeft]
            )
        }
    }

    /// Saves your name, trimmed and cut to the limit. Nothing typed clears it.
    public func setYourName(_ name: String) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        // SQLite counts code points, so the cut does too.
        let kept = String(String.UnicodeScalarView(trimmed.unicodeScalars.prefix(AppSettings.nameLimit)))
        try await writer.write { db in
            try db.execute(
                sql: "UPDATE settings SET your_name = ? WHERE id = 1",
                arguments: [kept.isEmpty ? nil : kept]
            )
        }
    }

    /// Saves the goal weight in pounds, or clears it with nil.
    public func setGoalWeight(_ pounds: Double?) async throws {
        try await writer.write { db in
            try db.execute(sql: "UPDATE settings SET goal_weight = ? WHERE id = 1", arguments: [pounds])
        }
    }

    /// Picks what body weight is shown and typed in. No weight changes.
    public func setBodyWeightUnit(_ unit: BodyWeightUnit) async throws {
        try await writer.write { db in
            try db.execute(sql: "UPDATE settings SET body_weight_unit = ? WHERE id = 1", arguments: [unit.rawValue])
        }
    }

    /// Your weight steps where they differ from the plan's: by gym, then exercise.
    public func weightSteps() async throws -> [String: [String: Double]] {
        try await writer.read { db in try Self.weightSteps(db) }
    }

    static func settings(_ db: Database) throws -> AppSettings {
        guard let row = try Row.fetchOne(db, sql: """
            SELECT phase, gym, gym_day, picked_week_type, picked_week_left, last_backup_at,
                   your_name, goal_weight, body_weight_unit, plan_url, plan_checked_at, plan_digest
            FROM settings WHERE id = 1
            """) else {
            throw DatabaseError(message: "The settings row is missing.")
        }
        let gymDay: String? = row["gym_day"]
        let pickedType: String? = row["picked_week_type"]
        let pickedLeft: Int? = row["picked_week_left"]
        var pick: WeekPick?
        if let pickedType, let pickedLeft, pickedLeft > 0 {
            pick = WeekPick(type: pickedType, sessionsLeft: pickedLeft)
        }
        var source: PlanSource?
        if let address: String = row["plan_url"], let checkedAt: Date = row["plan_checked_at"] {
            source = PlanSource(address: address, checkedAt: checkedAt, digest: row["plan_digest"])
        }
        let unit: String = row["body_weight_unit"]
        return AppSettings(
            phase: row["phase"],
            gym: row["gym"],
            gymDay: gymDay.flatMap(Day.init(isoText:)),
            pickedWeek: pick,
            lastBackupAt: row["last_backup_at"],
            yourName: row["your_name"],
            goalWeight: row["goal_weight"],
            // The column's check allows only the two units.
            bodyWeightUnit: BodyWeightUnit(rawValue: unit) ?? .pounds,
            planSource: source
        )
    }

    static func weightSteps(_ db: Database) throws -> [String: [String: Double]] {
        var steps: [String: [String: Double]] = [:]
        for row in try Row.fetchAll(db, sql: "SELECT exercise_id, gym, step FROM weight_step") {
            steps[row["gym"], default: [:]][row["exercise_id"]] = row["step"]
        }
        return steps
    }
}
