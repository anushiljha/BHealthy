/// What a new version of a plan changes about its exercises, shown before it
/// replaces the old one.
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

    /// In the new plan only, in its order.
    public let added: [Exercise]
    /// In the old plan only, in its order. Their history stays.
    public let dropped: [Exercise]
    /// The same id under a new name. Their history carries over.
    public let renamed: [Rename]

    public init(from old: Program, to new: Program) {
        let oldByID = Dictionary(old.exercises.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let newIDs = Set(new.exercises.map(\.id))
        added = new.exercises.filter { oldByID[$0.id] == nil }
        dropped = old.exercises.filter { !newIDs.contains($0.id) }
        renamed = new.exercises.compactMap { exercise in
            guard let before = oldByID[exercise.id], before.name != exercise.name else { return nil }
            return Rename(id: exercise.id, from: before.name, to: exercise.name)
        }
    }

    /// True when every exercise keeps its id and name.
    public var isEmpty: Bool {
        added.isEmpty && dropped.isEmpty && renamed.isEmpty
    }
}
