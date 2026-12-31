/// What a new version of a plan changes about its exercises and workouts, shown
/// before it replaces the old one, or after when it came by itself.
///
/// Logged sets point at exercise ids, so an id that changes by mistake would
/// split an exercise's history in two. Listing what's added and dropped by
/// name makes that slip visible before anything is saved.
public struct PlanChanges: Sendable {
    public struct Rename: Sendable, Equatable {
        public let id: String
        public let from: String
        public let to: String
    }

    /// An exercise that kept its name but got another id.
    public struct ChangedID: Sendable, Equatable {
        public let name: String
        public let from: String
        public let to: String
    }

    /// In the new plan only, in its order.
    public let added: [Exercise]
    /// In the old plan only, in its order. Their history stays.
    public let dropped: [Exercise]
    /// The same id under a new name. Their history carries over.
    public let renamed: [Rename]
    /// Added and dropped at once under one name, capitals and spaces aside:
    /// the slip that would split its history.
    public let changedIDs: [ChangedID]
    /// Workouts the new plan adds or writes differently, by name. Re-pairing
    /// two lifts adds and drops no exercise, so only this shows it.
    public let changedWorkouts: [String]
    public let droppedWorkouts: [String]
    /// Whether the running plan is new, gone or written differently.
    public let changesWalkRun: Bool
    /// Whether the home routine is.
    public let changesRoutine: Bool

    public init(from old: Program, to new: Program) {
        let oldByID = Dictionary(old.exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let newIDs = Set(new.exercises.map(\.id))
        added = new.exercises.filter { oldByID[$0.id] == nil }
        dropped = old.exercises.filter { !newIDs.contains($0.id) }
        renamed = new.exercises.compactMap { exercise in
            guard let before = oldByID[exercise.id], before.name != exercise.name else { return nil }
            return Rename(id: exercise.id, from: before.name, to: exercise.name)
        }

        let droppedByName = Dictionary(dropped.map { (Self.plain($0.name), $0.id) }, uniquingKeysWith: { first, _ in first })
        changedIDs = added.compactMap { exercise in
            guard let before = droppedByName[Self.plain(exercise.name)] else { return nil }
            return ChangedID(name: exercise.name, from: before, to: exercise.id)
        }
        changedWorkouts = new.workouts.filter { old.workout($0.id) != $0 }.map(\.name)
        droppedWorkouts = old.workouts.filter { new.workout($0.id) == nil }.map(\.name)
        changesWalkRun = old.walkRun != new.walkRun
        changesRoutine = old.routine != new.routine
    }

    private static func plain(_ name: String) -> String {
        name.filter { !$0.isWhitespace }.lowercased()
    }

    /// True when every exercise keeps its id and name.
    public var isEmpty: Bool {
        added.isEmpty && dropped.isEmpty && renamed.isEmpty
    }
}
