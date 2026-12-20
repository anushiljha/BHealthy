import CoreEngine
import Foundation
import GRDB

/// What starting a session saves: where and when it runs, under which plan
/// version and week, and every slot the workout lays out with its target and
/// planned sets copied in.
public struct SessionStart: Sendable {
    public var planVersionID: Int64
    public var day: Day
    public var phase: String
    public var rotationWorkout: String
    public var workout: String
    public var gym: String
    public var weekType: String
    public var pickedWeek: Bool
    public var slots: [PlannedSlot]
    public var startedAt: Date

    public init(
        planVersionID: Int64, day: Day, phase: String, rotationWorkout: String, workout: String,
        gym: String, weekType: String, pickedWeek: Bool, slots: [PlannedSlot], startedAt: Date
    ) {
        self.planVersionID = planVersionID
        self.day = day
        self.phase = phase
        self.rotationWorkout = rotationWorkout
        self.workout = workout
        self.gym = gym
        self.weekType = weekType
        self.pickedWeek = pickedWeek
        self.slots = slots
        self.startedAt = startedAt
    }
}

/// One slot of the workout, as the day's week sets it.
public struct PlannedSlot: Sendable, Equatable {
    public var block: Int
    public var slot: Int
    public var exercise: String
    public var target: Target
    public var plannedSets: IntRange

    public init(block: Int, slot: Int, exercise: String, target: Target, plannedSets: IntRange) {
        self.block = block
        self.slot = slot
        self.exercise = exercise
        self.target = target
        self.plannedSets = plannedSets
    }
}

/// The session being logged, with everything its screen shows: each slot's
/// sets with their ids, notes and times.
public struct LiveSession: Sendable, Equatable {
    public let id: Int64
    public let planVersionID: Int64
    public let day: Day
    public let phase: String
    public let rotationWorkout: String
    public let workout: String
    public let gym: String
    public let weekType: String
    public let pickedWeek: Bool
    public let startedAt: Date
    /// Nil while the session is open.
    public let finishedAt: Date?
    /// In workout order: by block, then slot.
    public let slots: [LiveSlot]

    /// The slot at `block` and `slot`, if the session laid one out there.
    public func slot(block: Int, slot: Int) -> LiveSlot? {
        slots.first { $0.block == block && $0.slot == slot }
    }

    public var loggedSetCount: Int {
        slots.reduce(0) { $0 + $1.sets.count }
    }
}

public struct LiveSlot: Sendable, Equatable {
    /// The session_exercise row.
    public let id: Int64
    public let block: Int
    public let slot: Int
    public let exercise: String
    public let target: Target
    public let plannedSets: IntRange
    /// Numbered from 1, in order.
    public let sets: [LiveSet]

    /// The sets as the rules engine reads them.
    public var loggedSets: [LoggedSet] {
        sets.map(\.logged)
    }
}

public struct LiveSet: Sendable, Equatable {
    public let id: Int64
    public let number: Int
    public let weight: Double
    public let count: Int
    /// Reps left in the tank; 3 stands for "3 or more".
    public let rir: Int?
    public let note: String?
    public let loggedAt: Date
    public let drops: [Drop]

    public var logged: LoggedSet {
        LoggedSet(weight: weight, count: count, rir: rir, drops: drops)
    }
}

public enum SessionError: Error, Sendable, Equatable {
    /// Another session is open; it has to be finished or left first.
    case alreadyOpen
    /// The session or set isn't there any more.
    case notFound
}

extension AppDatabase {
    // MARK: Starting and reading

    /// Saves a new open session with all its slots, in one transaction.
    public func startSession(_ start: SessionStart) async throws -> LiveSession {
        try await writer.write { db in
            let open = try Bool.fetchOne(db, sql: "SELECT EXISTS (SELECT 1 FROM session WHERE finished_at IS NULL)")
            if open == true {
                throw SessionError.alreadyOpen
            }
            try db.execute(
                sql: """
                    INSERT INTO session (plan_version_id, day, phase, rotation_workout, workout, gym,
                                         week_type, picked_week, started_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                arguments: [
                    start.planVersionID, start.day.description, start.phase, start.rotationWorkout,
                    start.workout, start.gym, start.weekType, start.pickedWeek ? 1 : 0, start.startedAt,
                ]
            )
            let sessionID = db.lastInsertedRowID
            for slot in start.slots {
                try db.execute(
                    sql: """
                        INSERT INTO session_exercise (session_id, block, slot, exercise_id,
                            target_kind, target_low, target_high, target_single,
                            planned_sets_low, planned_sets_high)
                        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                    arguments: [
                        sessionID, slot.block, slot.slot, slot.exercise,
                        slot.target.kind.rawValue, slot.target.range.low, slot.target.range.high,
                        slot.target.range.isSingle ? 1 : 0,
                        slot.plannedSets.low, slot.plannedSets.high,
                    ]
                )
            }
            return try Self.liveSession(db, id: sessionID)
        }
    }

    /// The open session in full, if there is one.
    public func liveSession() async throws -> LiveSession? {
        try await writer.read { db in
            guard let id = try Int64.fetchOne(db, sql: "SELECT id FROM session WHERE finished_at IS NULL") else {
                return nil
            }
            return try Self.liveSession(db, id: id)
        }
    }

    // MARK: Sets

    /// Saves a set the moment it's logged, numbered after the slot's last.
    public func logSet(
        inSlot slotID: Int64, weight: Double, count: Int, drops: [Drop], at date: Date
    ) async throws -> LiveSession {
        try await writer.write { db in
            let sessionID = try Self.sessionID(db, ofSlot: slotID)
            let number = (try Int.fetchOne(
                db, sql: "SELECT max(number) FROM logged_set WHERE session_exercise_id = ?", arguments: [slotID]
            ) ?? 0) + 1
            try db.execute(
                sql: """
                    INSERT INTO logged_set (session_exercise_id, number, weight, count, logged_at)
                    VALUES (?, ?, ?, ?, ?)
                    """,
                arguments: [slotID, number, weight, count, date]
            )
            try Self.saveDrops(db, drops, forSet: db.lastInsertedRowID)
            return try Self.liveSession(db, id: sessionID)
        }
    }

    /// Changes a logged set's numbers and drops, keeping its RIR and note.
    public func updateSet(_ setID: Int64, weight: Double, count: Int, drops: [Drop]) async throws -> LiveSession {
        try await writer.write { db in
            let sessionID = try Self.sessionID(db, ofSet: setID)
            try db.execute(
                sql: "UPDATE logged_set SET weight = ?, count = ? WHERE id = ?",
                arguments: [weight, count, setID]
            )
            try db.execute(sql: "DELETE FROM set_drop WHERE set_id = ?", arguments: [setID])
            try Self.saveDrops(db, drops, forSet: setID)
            return try Self.liveSession(db, id: sessionID)
        }
    }

    /// Reps left in the tank, or nil to clear it. 3 stands for "3 or more".
    public func setRIR(_ rir: Int?, forSet setID: Int64) async throws -> LiveSession {
        try await writer.write { db in
            let sessionID = try Self.sessionID(db, ofSet: setID)
            try db.execute(sql: "UPDATE logged_set SET rir = ? WHERE id = ?", arguments: [rir, setID])
            return try Self.liveSession(db, id: sessionID)
        }
    }

    /// A one-line note on a set; blank text clears it.
    public func setNote(_ note: String?, forSet setID: Int64) async throws -> LiveSession {
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let stored = trimmed?.isEmpty == false ? trimmed : nil
        return try await writer.write { db in
            let sessionID = try Self.sessionID(db, ofSet: setID)
            try db.execute(sql: "UPDATE logged_set SET note = ? WHERE id = ?", arguments: [stored, setID])
            return try Self.liveSession(db, id: sessionID)
        }
    }

    /// Removes a set logged by mistake; the slot's later sets move up a number.
    public func removeSet(_ setID: Int64) async throws -> LiveSession {
        try await writer.write { db in
            let sessionID = try Self.sessionID(db, ofSet: setID)
            guard let row = try Row.fetchOne(
                db, sql: "SELECT session_exercise_id, number FROM logged_set WHERE id = ?", arguments: [setID]
            ) else { throw SessionError.notFound }
            let slotID: Int64 = row["session_exercise_id"]
            let number: Int = row["number"]
            // Its drops go with it (ON DELETE CASCADE).
            try db.execute(sql: "DELETE FROM logged_set WHERE id = ?", arguments: [setID])
            // One at a time from the lowest, so (slot, number) stays unique
            // at every step.
            let later = try Int64.fetchAll(
                db,
                sql: "SELECT id FROM logged_set WHERE session_exercise_id = ? AND number > ? ORDER BY number",
                arguments: [slotID, number]
            )
            for id in later {
                try db.execute(sql: "UPDATE logged_set SET number = number - 1 WHERE id = ?", arguments: [id])
            }
            return try Self.liveSession(db, id: sessionID)
        }
    }

    // MARK: Ending

    /// Saves the session as finished at `date`, and counts down a picked week
    /// it ran under. A session with no logged set is dropped instead. Returns
    /// whether it was saved.
    @discardableResult
    public func finishSession(_ id: Int64, at date: Date) async throws -> Bool {
        try await writer.write { db in
            guard try Self.dropIfEmpty(db, id) == false else { return false }
            try db.execute(
                sql: "UPDATE session SET finished_at = ? WHERE id = ? AND finished_at IS NULL",
                arguments: [date, id]
            )
            try Self.countDownPickedWeek(db, after: id)
            return true
        }
    }

    /// Leaving the screen keeps the session open, unless nothing was logged
    /// in it: then it's dropped. Returns whether it was dropped.
    @discardableResult
    public func leaveSession(_ id: Int64) async throws -> Bool {
        try await writer.write { db in try Self.dropIfEmpty(db, id) }
    }

    /// Your weight step for an exercise at a gym. The plan's own step, or
    /// nil, removes the row, so a later plan change to the step still applies.
    public func setWeightStep(_ step: Double?, planStep: Double, exercise: String, gym: String) async throws {
        try await writer.write { db in
            if let step, step != planStep {
                try db.execute(
                    sql: """
                        INSERT INTO weight_step (exercise_id, gym, step) VALUES (?, ?, ?)
                        ON CONFLICT (exercise_id, gym) DO UPDATE SET step = excluded.step
                        """,
                    arguments: [exercise, gym, step]
                )
            } else {
                try db.execute(
                    sql: "DELETE FROM weight_step WHERE exercise_id = ? AND gym = ?", arguments: [exercise, gym]
                )
            }
        }
    }

    // MARK: Helpers

    /// Drops an open session with no logged set. Returns whether it did.
    static func dropIfEmpty(_ db: Database, _ id: Int64) throws -> Bool {
        let hasSets = try Bool.fetchOne(db, sql: """
            SELECT EXISTS (
                SELECT 1 FROM logged_set
                JOIN session_exercise ON session_exercise.id = logged_set.session_exercise_id
                WHERE session_exercise.session_id = ?
            )
            """, arguments: [id]) ?? false
        guard !hasSets else { return false }
        try db.execute(sql: "DELETE FROM session WHERE id = ? AND finished_at IS NULL", arguments: [id])
        return db.changesCount > 0
    }

    /// A finished session that ran under the picked week takes one session
    /// off it; the last one ends the pick.
    static func countDownPickedWeek(_ db: Database, after sessionID: Int64) throws {
        guard let session = try Row.fetchOne(
            db, sql: "SELECT week_type, picked_week FROM session WHERE id = ?", arguments: [sessionID]
        ) else { return }
        let picked: Int = session["picked_week"]
        let weekType: String = session["week_type"]
        let settings = try Self.settings(db)
        guard picked == 1, let pick = settings.pickedWeek, pick.type == weekType else { return }
        let next = pick.afterSession()
        try db.execute(
            sql: "UPDATE settings SET picked_week_type = ?, picked_week_left = ? WHERE id = 1",
            arguments: [next?.type, next?.sessionsLeft]
        )
    }

    private static func saveDrops(_ db: Database, _ drops: [Drop], forSet setID: Int64) throws {
        for (index, drop) in drops.enumerated() {
            try db.execute(
                sql: "INSERT INTO set_drop (set_id, number, weight, count) VALUES (?, ?, ?, ?)",
                arguments: [setID, index + 1, drop.weight, drop.count]
            )
        }
    }

    private static func sessionID(_ db: Database, ofSlot slotID: Int64) throws -> Int64 {
        guard let id = try Int64.fetchOne(
            db, sql: "SELECT session_id FROM session_exercise WHERE id = ?", arguments: [slotID]
        ) else { throw SessionError.notFound }
        return id
    }

    private static func sessionID(_ db: Database, ofSet setID: Int64) throws -> Int64 {
        guard let id = try Int64.fetchOne(db, sql: """
            SELECT session_exercise.session_id
            FROM logged_set
            JOIN session_exercise ON session_exercise.id = logged_set.session_exercise_id
            WHERE logged_set.id = ?
            """, arguments: [setID]) else { throw SessionError.notFound }
        return id
    }

    /// The session with `id`, its slots, sets and drops: four queries.
    static func liveSession(_ db: Database, id: Int64) throws -> LiveSession {
        guard let row = try Row.fetchOne(db, sql: """
            SELECT id, plan_version_id, day, phase, rotation_workout, workout, gym, week_type,
                   picked_week, started_at, finished_at
            FROM session WHERE id = ?
            """, arguments: [id]) else { throw SessionError.notFound }

        var drops: [Int64: [Drop]] = [:]
        for dropRow in try Row.fetchAll(db, sql: """
            SELECT set_drop.set_id, set_drop.weight, set_drop.count
            FROM set_drop
            JOIN logged_set ON logged_set.id = set_drop.set_id
            JOIN session_exercise ON session_exercise.id = logged_set.session_exercise_id
            WHERE session_exercise.session_id = ?
            ORDER BY set_drop.set_id, set_drop.number
            """, arguments: [id]) {
            drops[dropRow["set_id"], default: []].append(Drop(weight: dropRow["weight"], count: dropRow["count"]))
        }

        var sets: [Int64: [LiveSet]] = [:]
        for setRow in try Row.fetchAll(db, sql: """
            SELECT logged_set.id, logged_set.session_exercise_id, logged_set.number, logged_set.weight,
                   logged_set.count, logged_set.rir, logged_set.note, logged_set.logged_at
            FROM logged_set
            JOIN session_exercise ON session_exercise.id = logged_set.session_exercise_id
            WHERE session_exercise.session_id = ?
            ORDER BY logged_set.session_exercise_id, logged_set.number
            """, arguments: [id]) {
            let setID: Int64 = setRow["id"]
            sets[setRow["session_exercise_id"], default: []].append(LiveSet(
                id: setID,
                number: setRow["number"],
                weight: setRow["weight"],
                count: setRow["count"],
                rir: setRow["rir"],
                note: setRow["note"],
                loggedAt: setRow["logged_at"],
                drops: drops[setID] ?? []
            ))
        }

        let slots = try Row.fetchAll(db, sql: """
            SELECT id, block, slot, exercise_id, target_kind, target_low, target_high, target_single,
                   planned_sets_low, planned_sets_high
            FROM session_exercise
            WHERE session_id = ?
            ORDER BY block, slot
            """, arguments: [id]).map { slotRow in
            let slotID: Int64 = slotRow["id"]
            return LiveSlot(
                id: slotID,
                block: slotRow["block"],
                slot: slotRow["slot"],
                exercise: slotRow["exercise_id"],
                target: try target(slotRow),
                plannedSets: IntRange(slotRow["planned_sets_low"], slotRow["planned_sets_high"]),
                sets: sets[slotID] ?? []
            )
        }

        let dayText: String = row["day"]
        guard let day = Day(isoText: dayText) else {
            throw DatabaseError(message: "Session \(id) has the day \(dayText), which isn't a date.")
        }
        let picked: Int = row["picked_week"]
        return LiveSession(
            id: id,
            planVersionID: row["plan_version_id"],
            day: day,
            phase: row["phase"],
            rotationWorkout: row["rotation_workout"],
            workout: row["workout"],
            gym: row["gym"],
            weekType: row["week_type"],
            pickedWeek: picked == 1,
            startedAt: row["started_at"],
            finishedAt: row["finished_at"],
            slots: slots
        )
    }
}
