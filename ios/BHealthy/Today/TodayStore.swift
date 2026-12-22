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
    /// settled first, as the v0.1 spec says.
    func refresh() async {
        today = Day.on(.now)
        guard let database else { return }
        do {
            try await database.settleOpenSession(before: today)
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

    /// How long today's finished session ran, in whole minutes.
    var minutesToday: Int? {
        guard let last = lastSession, last.logged.day == today, let finished = last.finishedAt else { return nil }
        return max(1, Int((finished.timeIntervalSince(last.startedAt) / 60).rounded()))
    }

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

    /// Opens the session for `card`: Start saves a new one with every slot
    /// the workout lays out, so Today can count against its planned sets;
    /// Resume opens the one already going.
    func openSession(for card: TodayCard, program: Program, planVersionID: Int64?) async -> SessionStore? {
        guard let database else { return nil }
        do {
            if case .ready(let next) = card {
                guard let planVersionID, let workout = program.workout(next.workout) else { return nil }
                let engine = RulesEngine(program: program)
                var slots: [PlannedSlot] = []
                for (blockIndex, block) in workout.blocks.enumerated() {
                    for (slotIndex, slot) in block.slots.enumerated() {
                        slots.append(PlannedSlot(
                            block: blockIndex,
                            slot: slotIndex,
                            exercise: slot.exercise,
                            target: slot.target,
                            plannedSets: engine.plan(for: slot, week: next.week).sets
                        ))
                    }
                }
                _ = try await database.startSession(SessionStart(
                    planVersionID: planVersionID,
                    day: today,
                    phase: phase(in: program).id,
                    rotationWorkout: next.rotationWorkout,
                    workout: next.workout,
                    gym: gym(in: program).id,
                    weekType: next.week.type.id,
                    pickedWeek: next.week.isPicked,
                    slots: slots,
                    startedAt: .now
                ))
            }
            let session = try await SessionStore.load(database: database, program: program)
            snapshot = try await database.todaySnapshot()
            problem = nil
            return session
        } catch {
            problem = "The session didn't open: \(error.localizedDescription)"
            return nil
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
