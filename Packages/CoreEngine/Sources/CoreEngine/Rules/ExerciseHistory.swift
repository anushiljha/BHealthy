/// One exercise at one target, session by session: what the history screen
/// draws (docs/specs/today-and-history.md).
public struct ExerciseHistory: Sendable, Equatable {
    /// One session of it.
    public struct Entry: Sendable, Equatable {
        public let day: Day
        public let weekType: String
        /// Done in a picked week, such as a lighter one. It's shown beside the
        /// climb and never moves it.
        public let isPickedWeek: Bool
        public let logged: LoggedExercise
        /// The weight most of its sets were done at.
        public let weight: Double
        /// The change in weight since the ordinary session before. Nil in the
        /// first one and in a picked week.
        public let weightChange: Double?
        /// The change in the final set's count since the ordinary session
        /// before. Nil in the first one and in a picked week.
        public let finalChange: Int?

        /// The final set's reps, or seconds, meters or steps. It fills the bead.
        public var finalCount: Int { logged.sets.last?.count ?? 0 }

        public var hasFailedSet: Bool {
            logged.sets.contains { logged.target.isFailed($0.count) }
        }

        /// Whether the working weight moved from the session before.
        public var isNewWeight: Bool {
            abs(weightChange ?? 0) > RulesEngine.weightTolerance
        }
    }

    public let exercise: String
    public let load: Exercise.Load
    public let target: Target
    /// What its weights count: what it loaded with in the latest ordinary session.
    public let loadedWith: Exercise.LoadedWith
    /// Every session at this target with a logged set, oldest first, but for the
    /// ones that counted the weight another way: one side never joins a climb of
    /// full numbers.
    public let entries: [Entry]
    /// What the next ordinary session starts from. Nil when no workout has the
    /// exercise any more, so there is no next time.
    public let next: Suggestion?

    /// The sessions the climb is made of.
    public var climb: [Entry] { entries.filter { !$0.isPickedWeek } }

    /// How much stronger the latest ordinary session is than the first, in
    /// pounds. On an assist machine less help counts as more. Nil until there
    /// are two to compare.
    public var gain: Double? {
        let climb = self.climb
        guard climb.count > 1, let first = climb.first, let last = climb.last else { return nil }
        return stronger(last.weight - first.weight)
    }

    /// How many times the weight went up, or the help went down.
    public var stepsUp: Int {
        climb.count { stronger($0.weightChange ?? 0) > RulesEngine.weightTolerance }
    }

    /// How many more reps, or seconds, meters or steps, the latest ordinary
    /// session's final set has than the first's. Nil until there are two.
    public var countGain: Int? {
        let climb = self.climb
        guard climb.count > 1, let first = climb.first, let last = climb.last else { return nil }
        return last.finalCount - first.finalCount
    }

    /// How many times the final set's count went up.
    public var countStepsUp: Int {
        climb.count { ($0.finalChange ?? 0) > 0 }
    }

    /// Whether every weight is 0, as on push-ups with nothing added. The climb
    /// is then in the counts, not the weight.
    public var isUnloaded: Bool {
        load == .bodyweight && entries.allSatisfy { $0.weight <= RulesEngine.weightTolerance }
    }

    /// A change in weight as a change in strength: less help on an assist
    /// machine is a gain.
    public func stronger(_ change: Double) -> Double {
        load == .assistance ? -change : change
    }
}

extension RulesEngine {
    /// `exercise` at `target`, session by session. `step` is your step for it
    /// at today's gym, and only shapes what comes next. A lighter week that is
    /// running doesn't: the climb goes on from the last ordinary session.
    public func exerciseHistory(
        for exercise: Exercise, target: Target, step: Double, history: [LoggedSession]
    ) -> ExerciseHistory {
        let done = history.flatMap { session in
            session.exercises
                .filter { $0.exercise == exercise.id && $0.target == target && !$0.sets.isEmpty }
                .map { (session: session, logged: $0) }
        }
        let latest = done.last { !$0.session.pickedWeek } ?? done.last
        let loadedWith = latest?.logged.loadedWith ?? exercise.defaultLoadedWith

        var entries: [ExerciseHistory.Entry] = []
        var before: ExerciseHistory.Entry?
        for (session, logged) in done where exercise.counts(logged, as: loadedWith) {
            let weight = Weights.working(logged.sets)
            let compared = session.pickedWeek ? nil : before
            let entry = ExerciseHistory.Entry(
                day: session.day,
                weekType: session.weekType,
                isPickedWeek: session.pickedWeek,
                logged: logged,
                weight: weight,
                weightChange: compared.map { weight - $0.weight },
                finalChange: compared.map { (logged.sets.last?.count ?? 0) - $0.finalCount }
            )
            entries.append(entry)
            if !session.pickedWeek { before = entry }
        }

        // Only whether a week was picked matters to a suggestion's weight.
        let ordinaryWeek = PlanWeek(number: 1, type: program.weeks.types[0], isPicked: false)
        return ExerciseHistory(
            exercise: exercise.id,
            load: exercise.load,
            target: target,
            loadedWith: loadedWith,
            entries: entries,
            next: program.uses(exercise.id)
                ? suggestion(
                    for: exercise, target: target, week: ordinaryWeek, step: step, loadedWith: loadedWith,
                    history: history
                )
                : nil
        )
    }

    /// The targets an exercise's history can show: the plan's, in workout
    /// order, then any it was logged at that the plan has since changed, latest
    /// first, so an edit to the plan never hides a session.
    public func targets(for exercise: String, history: [LoggedSession]) -> [Target] {
        let planned = program.workouts
            .flatMap(\.blocks).flatMap(\.slots)
            .filter { $0.exercise == exercise }
            .map(\.target)
        let logged = history.reversed()
            .flatMap(\.exercises)
            .filter { $0.exercise == exercise && !$0.sets.isEmpty }
            .map(\.target)
        var seen: Set<Target> = []
        return (planned + logged).filter { seen.insert($0).inserted }
    }

    /// The workouts that ask for `exercise` at `target`, in the plan's order.
    public func workouts(with exercise: String, at target: Target) -> [Workout] {
        program.workouts.filter { workout in
            workout.blocks.contains { block in
                block.slots.contains { $0.exercise == exercise && $0.target == target }
            }
        }
    }
}

extension Program {
    /// Whether any workout asks for `exercise` or offers it as a swap. The plan
    /// can list one that none does.
    public func uses(_ exercise: String) -> Bool {
        workouts.flatMap(\.blocks).flatMap(\.slots).contains {
            $0.exercise == exercise || $0.swaps.contains(exercise)
        }
    }
}

extension Target {
    /// How full a set's bead is, from 0 to 1: a third, two thirds, then full
    /// across 10–12 reps. A failed set is 0.
    public func fill(_ count: Int) -> Double {
        guard !isFailed(count) else { return 0 }
        let filled = Double(count - failsBelow + 1) / Double(topFrom - failsBelow + 1)
        return min(1, filled)
    }
}
