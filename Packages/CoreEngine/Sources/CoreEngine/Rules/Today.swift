/// What Today's card shows, in the states of docs/specs/today-and-history.md
/// and the v0.1 spec. The app turns these values into words and drawings;
/// every number on the card comes from here.
public enum TodayCard: Sendable, Equatable {
    /// A session was started and not finished: Resume in place of Start.
    case sessionOpen(LoggedSession, week: PlanWeek)
    /// A session was finished today.
    case doneToday(DoneToday)
    /// It's been a while since the last session: start over, or carry on?
    /// No Start until it's answered.
    case restart(RestartQuestion, carryOn: UpNext)
    /// The usual case: the next workout and Start.
    case ready(UpNext)
}

/// The workout to start, and the week it falls in.
public struct UpNext: Sendable, Equatable {
    /// The rotation entry it counts as, such as "a".
    public let rotationWorkout: String
    /// The workout to do at today's gym: the entry, or the gym's substitute.
    public let workout: String
    public let week: PlanWeek
    /// The picked week running, such as a lighter week, with its sessions left.
    public let pick: WeekPick?
}

/// A session finished today, what it added up to, and what comes next.
public struct DoneToday: Sendable, Equatable {
    public let session: LoggedSession
    /// The plan week, with the week type the session ran under.
    public let week: PlanWeek
    /// The exercises whose next suggestion adds a step, in workout order.
    public let goingUp: [StepUp]
    /// The workout after this one, for the mascot's line.
    public let next: NextWorkout
}

/// "Leg press +2.5 lb": an exercise that goes up next time, and by how much.
/// The change is negative on an assist machine, where going up means less help.
public struct StepUp: Sendable, Equatable {
    public let exercise: String
    public let change: Double

    public init(exercise: String, change: Double) {
        self.exercise = exercise
        self.change = change
    }
}

/// The answer to the restart question.
public enum RestartAnswer: Sendable, Equatable {
    /// Back to the first workout in the rotation.
    case startOver
    /// The workout that was next anyway.
    case carryOn
}

/// Everything Today's card depends on. The app reads it from the database
/// and the clock; the engine never does.
public struct TodayInput: Sendable {
    public var phase: Phase
    public var gym: Gym
    /// Finished sessions, oldest first.
    public var history: [LoggedSession]
    /// The session started and not finished, if there is one.
    public var openSession: LoggedSession?
    public var today: Day
    public var pick: WeekPick?
    public var restartAnswer: RestartAnswer?
    /// Your weight step per exercise at this gym, where it differs from the
    /// plan's.
    public var steps: [String: Double]

    public init(
        phase: Phase,
        gym: Gym,
        history: [LoggedSession],
        openSession: LoggedSession? = nil,
        today: Day,
        pick: WeekPick? = nil,
        restartAnswer: RestartAnswer? = nil,
        steps: [String: Double] = [:]
    ) {
        self.phase = phase
        self.gym = gym
        self.history = history
        self.openSession = openSession
        self.today = today
        self.pick = pick
        self.restartAnswer = restartAnswer
        self.steps = steps
    }
}

extension RulesEngine {
    /// Today's card. An open session comes first, since it has to be finished
    /// before anything else starts; then a session finished today; then the
    /// restart question, until it's answered; then the next workout.
    public func today(_ input: TodayInput) -> TodayCard {
        let counted = input.history.filter(\.counts)
        let week = planWeek(on: input.today, history: counted, pick: input.pick)

        if let open = input.openSession {
            return .sessionOpen(open, week: self.week(of: open, number: week.number, otherwise: week.type))
        }

        let next = nextWorkout(in: input.phase, at: input.gym, history: counted, today: input.today)
        if let done = counted.last, done.day == input.today {
            return .doneToday(DoneToday(
                session: done,
                week: self.week(of: done, number: week.number, otherwise: week.type),
                goingUp: goingUp(after: done, week: week, gym: input.gym, steps: input.steps, history: counted),
                next: next
            ))
        }

        let carryOn = UpNext(rotationWorkout: next.rotationWorkout, workout: next.workout, week: week, pick: input.pick)
        guard let restart = next.restart else {
            return .ready(carryOn)
        }
        switch input.restartAnswer {
        case nil:
            return .restart(restart, carryOn: carryOn)
        case .carryOn:
            return .ready(carryOn)
        case .startOver:
            return .ready(UpNext(
                rotationWorkout: restart.rotationWorkout, workout: restart.workout, week: week, pick: input.pick
            ))
        }
    }

    /// Week `number`, with the week type `session` ran under; `otherwise` if
    /// the plan no longer has that type.
    private func week(of session: LoggedSession, number: Int, otherwise: WeekType) -> PlanWeek {
        PlanWeek(number: number, type: program.weekType(session.weekType) ?? otherwise, isPicked: session.pickedWeek)
    }

    /// The exercises in `session` that go up a step next time, each once, in
    /// the order they were done. An exercise the plan no longer has is left out.
    func goingUp(
        after session: LoggedSession,
        week: PlanWeek,
        gym: Gym,
        steps: [String: Double],
        history: [LoggedSession]
    ) -> [StepUp] {
        var seen: Set<String> = []
        var result: [StepUp] = []
        for entry in session.exercises where !entry.sets.isEmpty && !seen.contains(entry.exercise) {
            seen.insert(entry.exercise)
            guard let exercise = program.exercise(entry.exercise) else { continue }
            let suggestion = suggestion(
                for: exercise,
                target: entry.target,
                week: week,
                step: steps[exercise.id] ?? exercise.defaultStep,
                loadedWith: entry.loadedWith,
                history: history
            )
            guard suggestion.reason == .addStep, let weight = suggestion.weight else { continue }
            result.append(StepUp(exercise: exercise.id, change: weight - Weights.working(entry.sets)))
        }
        return result
    }
}

extension LoggedSession {
    /// Every set logged, drops not counted separately.
    public var loggedSetCount: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }

    /// The sets that fell short of their target's fail mark.
    public var failedSetCount: Int {
        exercises.reduce(0) { total, entry in
            total + entry.sets.filter { entry.target.isFailed($0.count) }.count
        }
    }

    /// The most sets the plan asked for that day, the top of each slot's range,
    /// less the ones you skipped.
    public var plannedSetCount: Int {
        exercises.reduce(0) { $0 + $1.plannedSets.high - $1.skippedSets }
    }
}

extension Workout {
    /// The letter on its medallion: the last word of its name when that's one
    /// character ("Workout A" gives "A"), else the name's first character.
    public var letter: String {
        let words = name.split(separator: " ")
        if let last = words.last, last.count == 1 {
            return last.uppercased()
        }
        return name.first.map { String($0).uppercased() } ?? "?"
    }

    /// The letter of the block at `index`: A, B, C… as on the braid.
    public static func blockLetter(_ index: Int) -> String {
        Place.blockLetter(index)
    }

    /// Blocks of two or more exercises.
    public var supersetCount: Int {
        blocks.filter { $0.slots.count > 1 }.count
    }

    /// Blocks of one exercise done as straight sets.
    public var singleCount: Int {
        blocks.filter { $0.slots.count == 1 }.count
    }
}
