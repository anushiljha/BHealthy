import CoreEngine
import DesignSystem
import DesignTokens
import Persistence

/// Everything Today draws, worked out once from the engine's card, the plan and the
/// log, so the debug page can draw it from made-up ones.
struct TodayModel {
    /// One lift of the workout, on the list and on the island.
    struct Lift: Identifiable {
        /// Its place among the workout's lifts, from 0, which also deals its plant.
        let number: Int
        let block: Int
        let exercise: Exercise
        let target: Target
        let sets: IntRange
        let loadedWith: Exercise.LoadedWith?
        let load: TodaysLoad
        var logged: [LoggedSet] = []
        var state = SessionLift.State.toDo

        var id: Int { number }
    }

    /// What the open session's order says: which lifts wait, and the set logged last.
    struct Order {
        let lifts: [SessionLift]
        let last: SetPosition?
    }

    /// Nil before a plan is in, and so are the card and the gym.
    let program: Program?
    let today: Day
    let card: TodayCard?
    let gym: Gym?
    /// How long today's finished session ran.
    let minutesToday: Int?
    /// The workout's lifts, or once it's done the ones that go up next time.
    let lifts: [Lift]
    /// The lift a session goes on with. Nil when nothing is left.
    let next: Lift?
    let island: TodayIsland

    init(today: Day) {
        program = nil
        self.today = today
        card = nil
        gym = nil
        minutesToday = nil
        lifts = []
        next = nil
        island = TodayIsland(key: "no plan", pose: .waving)
    }

    /// `program` is the plan as it's done at the gym, and `loads` your plates or pin
    /// there. `order` comes with an open session.
    init(
        program: Program, input: TodayInput, loads: [String: Exercise.LoadedWith] = [:],
        order: Order? = nil, minutesToday: Int? = nil
    ) {
        let engine = RulesEngine(program: program)
        let card = engine.today(input)
        self.program = program
        today = input.today
        self.card = card
        gym = input.gym
        self.minutesToday = minutesToday

        switch card {
        case .ready(let up):
            let lineup = program.workout(up.workout).map {
                engine.lineup(of: $0, week: up.week, history: input.history, steps: input.steps, loads: loads)
            } ?? []
            lifts = lineup.enumerated().compactMap { number, lift in
                program.exercise(lift.exercise).map {
                    Lift(
                        number: number, block: lift.block, exercise: $0, target: lift.target, sets: lift.sets,
                        loadedWith: lift.loadedWith, load: lift.load
                    )
                }
            }
            next = nil
            island = TodayIsland(
                key: "\(input.today) \(up.workout)", plots: lineup.map { _ in .soil }, pose: .idle
            )
        case .restart:
            lifts = []
            next = nil
            island = TodayIsland(key: "\(input.today) after a break", pose: .waving)
        case .sessionOpen(let session, let week):
            let states = order?.lifts.map(\.state) ?? session.exercises.map(\.state)
            let lifts = session.exercises.enumerated().compactMap { number, entry in
                program.exercise(entry.exercise).map { exercise in
                    Lift(
                        number: number, block: entry.block, exercise: exercise, target: entry.target,
                        sets: entry.plannedSets, loadedWith: entry.loadedWith,
                        load: engine.todaysLoad(
                            for: exercise, target: entry.target, week: week,
                            step: input.steps[exercise.id] ?? exercise.defaultStep, loadedWith: entry.loadedWith,
                            after: entry.sets, history: input.history.filter { $0.day <= session.day }
                        ),
                        logged: entry.sets,
                        state: states.indices.contains(number) ? states[number] : entry.state
                    )
                }
            }
            self.lifts = lifts
            let place = order.flatMap { RulesEngine.nextSet(in: $0.lifts, after: $0.last) }
            let number = order?.lifts.firstIndex { $0.block == place?.block && $0.slot == place?.slot }
            next = lifts.first { $0.number == number }
            island = TodayIsland(
                key: "\(session.day) \(session.workout)",
                plots: session.exercises.map(TodayIsland.Plot.init), pose: .idle
            )
        case .doneToday(let done):
            let entries = done.session.exercises
            lifts = done.goingUp.compactMap { step in
                guard let number = entries.firstIndex(where: { $0.exercise == step.exercise }),
                      let exercise = program.exercise(step.exercise)
                else { return nil }
                let entry = entries[number]
                return Lift(
                    number: number, block: 0, exercise: exercise, target: entry.target, sets: entry.plannedSets,
                    loadedWith: entry.loadedWith, load: TodaysLoad(weight: step.weight, change: step.change)
                )
            }
            next = nil
            island = TodayIsland(
                key: "\(done.session.day) \(done.session.workout)",
                plots: entries.map(TodayIsland.Plot.init), pose: .asleep, isDone: true
            )
        }
    }

    /// Changes when the list is another workout's, so it can fade across.
    var listKey: String {
        guard case .ready(let up) = card else { return island.key }
        return "\(island.key) \(gym?.id ?? "") \(up.week.type.id)"
    }
}

extension TodayModel.Order {
    init(_ live: LiveSession) {
        self.init(lifts: live.slots.map(\.lift), last: live.lastLogged)
    }
}

/// What stands on Today's island: a place per lift, and the cat.
struct TodayIsland: Equatable {
    enum Plot: Equatable {
        case soil, stone
        case plant(height: Double)

        init(_ entry: LoggedExercise) {
            switch entry.state {
            case .skipped: self = .stone
            case .finished: self = .plant(height: 1)
            case .toDo, .putOff: self = .soil
            case .halfDone:
                let share = Double(entry.sets.count) / Double(max(1, entry.plannedSets.high))
                self = entry.sets.isEmpty ? .soil : .plant(height: Plant.height(at: share))
            }
        }

        var height: Double {
            if case .plant(let height) = self { height } else { 0 }
        }
    }

    /// The workout and its day, which stay the same from its first set to its last.
    let key: String
    var plots: [Plot] = []
    var pose: Mascot.Pose
    var isDone = false

    /// Its plants, stones and soil, where they stand. The plants in `grows` grow as
    /// they appear.
    func patches(growing grows: [Int: IsleView.Grows] = [:]) -> [IsleView.Patch] {
        zip(plots, FloatingIsle.workout(plots.count)).enumerated().map { number, plot in
            // Its own id while it grows, so it's a new plant that appears.
            let id = grows[number] == nil ? number : number + plots.count
            return switch plot.0 {
            case .soil: IsleView.Patch(id: id, spot: plot.1, growth: .soil)
            case .stone: IsleView.Patch(id: id, spot: plot.1, growth: .stone)
            case .plant(let height):
                IsleView.Patch(
                    id: id, spot: plot.1, growth: .plant(.forLift(number)), height: height, grows: grows[number]
                )
            }
        }
    }

    /// How the plants that got taller since `before` grow: one after another, the
    /// front row first and each from the left.
    func growth(since before: TodayIsland) -> [Int: IsleView.Grows] {
        guard before.plots.count == plots.count else { return [:] }
        let spots = FloatingIsle.workout(plots.count)
        let taller = plots.indices
            .filter { plots[$0].height > before.plots[$0].height }
            .sorted { (-spots[$0].y, spots[$0].x) < (-spots[$1].y, spots[$1].x) }
        let gap = (Motion.growAllDuration - Motion.growDuration) / Double(max(1, taller.count - 1))
        return Dictionary(uniqueKeysWithValues: taller.enumerated().map { turn, number in
            (number, IsleView.Grows(from: before.plots[number].height, after: gap * Double(turn)))
        })
    }
}
