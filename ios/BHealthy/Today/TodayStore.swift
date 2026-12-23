import CoreEngine
import Foundation
import Observation
import Persistence

/// What Home and Today show and the choices made on them: the gym, the lighter
/// week, the restart answer, body weight and its unit, your name and goal. The card and
/// Home's moment come from the rules engine each time they're drawn, from the
/// latest snapshot of the database.
@Observable
final class TodayStore {
    private(set) var snapshot: TodaySnapshot?
    private(set) var today = Day.on(.now)
    /// Why the last read or save failed, in a sentence.
    private(set) var problem: String?
    /// The restart answer holds for the day it was given; asking again after
    /// a relaunch costs one tap and stores nothing.
    private var restartAnswer: (day: Day, answer: RestartAnswer)?

    private let database: AppDatabase?

    init(database: AppDatabase?) {
        self.database = database
    }

    /// Reads everything again. A session left open on an earlier day is
    /// settled first, and one deleted 30 days ago goes for good, as the v0.1
    /// spec says.
    func refresh() async {
        today = Day.on(.now)
        guard let database else { return }
        do {
            try await database.settleOpenSession(before: today)
            try await database.removeOldDeletedSessions(at: .now)
            snapshot = try await database.todaySnapshot()
            problem = nil
        } catch {
            problem = "Today couldn't read your sessions: \(error.localizedDescription)"
        }
    }

    // MARK: What the plan and the settings pick

    func phase(in program: Program) -> Phase {
        snapshot?.settings.phase.flatMap { program.phase($0) } ?? program.phases[0]
    }

    func gym(in program: Program) -> Gym {
        snapshot?.settings.gym(on: today).flatMap { program.gym($0) } ?? program.defaultGym ?? program.gyms[0]
    }

    /// The plan as you do it at today's gym, with your kept swaps in place. Home and
    /// Today draw this one; a session starts from the plan as it's written.
    func planAsDone(_ program: Program) -> Program {
        program.applying(keptSwaps: snapshot?.keptSwaps ?? [], gym: gym(in: program).id)
    }

    /// What the engine works Today's card and Home's moment out from.
    func input(for program: Program) -> TodayInput {
        let gym = self.gym(in: program)
        let answer = restartAnswer.flatMap { $0.day == today ? $0.answer : nil }
        return TodayInput(
            phase: phase(in: program),
            gym: gym,
            history: snapshot?.finished.map(\.logged) ?? [],
            openSession: snapshot?.open?.logged,
            today: today,
            pick: snapshot?.settings.pickedWeek,
            restartAnswer: answer,
            steps: snapshot?.weightSteps[gym.id] ?? [:]
        )
    }

    func card(for program: Program) -> TodayCard {
        RulesEngine(program: program).today(input(for: program))
    }

    private var lastSession: StoredSession? {
        snapshot?.finished.last { $0.logged.counts }
    }

    /// Today's finished session, once there is one.
    var finishedToday: StoredSession? {
        lastSession.flatMap { $0.logged.day == today ? $0 : nil }
    }

    /// How long it ran, in whole minutes.
    var minutesToday: Int? { finishedToday?.minutes }

    // MARK: Choices

    func pickGym(_ gym: Gym) async {
        // The default gym is stored as no pick, so tomorrow starts there anyway.
        await save { database in
            try await database.setGym(gym.isDefault ? nil : gym.id, on: self.today)
        }
    }

    func startPickedWeek(_ type: WeekType, in phase: Phase) async {
        await save { database in
            try await database.setPickedWeek(.start(type.id, in: phase))
        }
    }

    /// Picks a week type for some sessions, such as one lighter one, or undoes it.
    func setPickedWeek(_ pick: WeekPick?) async {
        await save { database in
            try await database.setPickedWeek(pick)
        }
    }

    func setYourName(_ name: String) async {
        await save { database in
            try await database.setYourName(name)
        }
    }

    func setGoalWeight(_ pounds: Double?) async {
        await save { database in
            try await database.setGoalWeight(pounds)
        }
    }

    func setBodyWeightUnit(_ unit: BodyWeightUnit) async {
        await save { database in
            try await database.setBodyWeightUnit(unit)
        }
    }

    /// Moves to `phase`, picked by hand on the You tab.
    func setPhase(_ phase: Phase) async {
        let id = phase.id
        await save { database in
            try await database.setPhase(id)
        }
    }

    func endPickedWeek() async {
        await save { database in
            try await database.setPickedWeek(nil)
        }
    }

    func answerRestart(_ answer: RestartAnswer) {
        restartAnswer = (today, answer)
    }

    // MARK: The session

    /// Opens the session for `card`. Start lays out every slot of the workout,
    /// with your kept swaps in place, for the list to show; nothing is saved until
    /// you start from there. Resume opens the one already going. `program` is the
    /// plan as it's written.
    func openSession(for card: TodayCard, program: Program, planVersionID: Int64?) async -> SessionStore? {
        guard let database else { return nil }
        do {
            let now = try await database.todaySnapshot()
            snapshot = now
            problem = nil
            guard case .ready(let next) = card else {
                return try await SessionStore.load(database: database, program: program)
            }
            let gym = self.gym(in: program).id
            let plan = program.applying(keptSwaps: now.keptSwaps, gym: gym)
            guard let planVersionID, let workout = plan.workout(next.workout) else { return nil }
            return SessionStore(
                starting: SessionStart(
                    planVersionID: planVersionID,
                    day: today,
                    phase: phase(in: program).id,
                    rotationWorkout: next.rotationWorkout,
                    workout: next.workout,
                    gym: gym,
                    weekType: next.week.type.id,
                    pickedWeek: next.week.isPicked,
                    slots: Self.slots(of: workout, in: plan, week: next.week, loads: now.machineLoads[gym] ?? [:]),
                    startedAt: .now
                ),
                program: program,
                database: database,
                history: now.finished.map(\.logged),
                steps: now.weightSteps[gym] ?? [:],
                loads: now.machineLoads[gym] ?? [:]
            )
        } catch {
            problem = "The session didn't open: \(error.localizedDescription)"
            return nil
        }
    }

    /// Opens the session already going, for a tap on the Lock Screen. One from an
    /// earlier day is settled first, and then there's none.
    func resumeSession(program: Program) async -> SessionStore? {
        await refresh()
        guard let database, snapshot?.open != nil else { return nil }
        do {
            return try await SessionStore.load(database: database, program: program)
        } catch {
            problem = "The session didn't open: \(error.localizedDescription)"
            return nil
        }
    }

    /// Every slot of `workout` as this week sets it. `loads` is your plates or pin
    /// per exercise at the gym.
    static func slots(
        of workout: Workout, in program: Program, week: PlanWeek, loads: [String: Exercise.LoadedWith]
    ) -> [PlannedSlot] {
        let engine = RulesEngine(program: program)
        return workout.blocks.enumerated().flatMap { blockIndex, block in
            block.slots.enumerated().map { slotIndex, slot in
                PlannedSlot(
                    block: blockIndex,
                    slot: slotIndex,
                    exercise: slot.exercise,
                    target: slot.target,
                    plannedSets: engine.plan(for: slot, week: week).sets,
                    loadedWith: program.exercise(slot.exercise)?.loadedWith(picked: loads[slot.exercise])
                )
            }
        }
    }

    func logBodyWeight(_ pounds: Double) async {
        await save { database in
            try await database.logBodyWeight(pounds, on: self.today, at: .now)
        }
    }

    private func save(_ change: (AppDatabase) async throws -> Void) async {
        guard let database else { return }
        do {
            try await change(database)
            snapshot = try await database.todaySnapshot()
            problem = nil
        } catch {
            problem = "That didn't save: \(error.localizedDescription)"
        }
    }
}
