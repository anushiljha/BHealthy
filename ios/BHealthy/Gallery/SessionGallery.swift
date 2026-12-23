#if DEBUG
import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The live session at different moments, each one real but in a database of its
/// own on the sample plan, so nothing here reaches your log. Debug builds only.
struct SessionGallery: View {
    @State private var opened: SessionExample?
    @State private var problem: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Live session")
                    .typeStyle(TypeScale.title)
                ForEach(SessionExample.Moment.allCases, id: \.self) { moment in
                    Button(moment.rawValue) {
                        Task {
                            do {
                                opened = try await SessionExample(moment)
                            } catch {
                                problem = "\(error)"
                            }
                        }
                    }
                    .medallion(.secondary, .icon(.next))
                }
                if let problem {
                    Text(problem)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.warn)
                }
            }
            .pageInsets()
        }
        .background(.page)
        .fullScreenCover(item: $opened) { $0.screen }
    }
}

/// One moment of a session, reached the way you would reach it.
struct SessionExample: Identifiable {
    enum Moment: String, CaseIterable {
        case start = "Before it starts"
        case move = "The warm-up"
        case lighterSet = "The lighter sets"
        case lift = "A lift's card"
        case logged = "Two sets logged"
        case typing = "Typing a weight"
        case changing = "Changing a set"
        case drop = "A drop"
        case swapped = "A swapped lift"
        case pin = "A pin stack"
        case reps = "Only reps"
        case halfway = "Halfway through"
        case finished = "Everything done"
    }

    let id = UUID()
    let flow: SessionFlow
    private let plans: PlanStore
    private let today: TodayStore

    var screen: some View {
        SessionView(flow: flow)
            .environment(plans)
            .environment(today)
    }

    init(_ moment: Moment) async throws {
        let database = try AppDatabase.inMemory()
        guard let url = Bundle.main.url(forResource: "sample-plan", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        _ = try await database.importPlan(PlanCheck.check(Data(contentsOf: url)), at: .now)
        plans = PlanStore(database: database)
        today = TodayStore(database: database)
        await plans.load()
        await today.refresh()
        guard let program = plans.program, let version = plans.stored?.id else { throw CocoaError(.fileReadCorruptFile) }
        try await Self.logEveryWorkout(of: program, version: version, in: database, today: today)
        await today.refresh()
        guard let store = await today.openSession(for: today.card(for: program), program: program, planVersionID: version)
        else { throw CocoaError(.fileReadUnknown) }
        let flow = SessionFlow(store: store)

        switch moment {
        case .start:
            break
        case .move:
            await flow.carryOn()
            await flow.pass(done: true)
            await flow.pass(done: false)
        case .lighterSet:
            await flow.carryOn()
            while flow.run.movesLeft > 0 { await flow.pass(done: true) }
        case .lift, .typing:
            await flow.carryOn()
            await flow.skipWarmup()
            if moment == .typing { store.startTyping(.weight) }
        case .logged, .changing:
            await flow.carryOn()
            await flow.skipWarmup()
            store.count += 1
            await flow.log()
            await flow.log()
            if moment == .changing, let last = store.lastLogged { flow.change(last) }
        case .drop, .pin, .reps:
            await flow.carryOn()
            await flow.skipWarmup()
            let lift = store.slots.first { slot in
                switch moment {
                case .drop: slot.exercise.allowsDropSets
                case .pin: WeightDrawing(slot) == .pin
                default: slot.exercise.load == .bodyweight
                }
            }
            if let lift { await flow.hop(to: lift) }
            if moment == .drop { store.addDrop() }
        case .swapped:
            await flow.carryOn()
            await flow.skipWarmup()
            if let lift = store.openSlot, let choice = store.swaps(for: lift).first {
                await flow.swap(lift, for: choice, keeping: false)
            }
        case .halfway:
            await flow.carryOn()
            await flow.skipWarmup()
            await Self.logSets(3, in: store)
            if let last = store.slots.last { await store.skip(last) }
            if store.slots.count > 3 {
                _ = try await database.setPutOff(true, inSlot: store.slots[store.slots.count - 2].live.id)
            }
        case .finished:
            await flow.carryOn()
            await flow.skipWarmup()
            await Self.logSets(.max, in: store)
        }
        guard moment == .halfway || moment == .finished else {
            self.flow = flow
            return
        }
        // Read back, as after a relaunch, so the put-off lift shows too.
        guard let saved = try await SessionStore.load(database: database, program: program) else {
            throw CocoaError(.fileReadUnknown)
        }
        self.flow = SessionFlow(store: saved)
        self.flow.showList()
    }

    /// Logs up to `count` sets, without waiting for the cat to cheer each one.
    private static func logSets(_ count: Int, in store: SessionStore) async {
        var logged = 0
        while logged < count, await store.logOpenSet() { logged += 1 }
        store.endRest()
    }

    /// Every workout of the rotation once, two days apart, so weights are known.
    private static func logEveryWorkout(
        of program: Program, version: Int64, in database: AppDatabase, today: TodayStore
    ) async throws {
        let phase = today.phase(in: program)
        let gym = today.gym(in: program)
        let engine = RulesEngine(program: program)
        for (index, entry) in phase.rotation.enumerated() {
            let daysAgo = 2 * (phase.rotation.count - index)
            guard let workout = program.workout(gym.workout(for: entry)),
                  let type = program.weekType(program.weeks.defaultType)
            else { continue }
            let day = today.today.adding(days: -daysAgo)
            let week = PlanWeek(number: engine.weekNumber(on: day, history: []), type: type, isPicked: false)
            let started = Date.now.addingTimeInterval(-86_400 * Double(daysAgo))
            let session = try await database.startSession(SessionStart(
                planVersionID: version, day: day, phase: phase.id, rotationWorkout: entry, workout: workout.id,
                gym: gym.id, weekType: type.id, pickedWeek: false,
                slots: TodayStore.slots(of: workout, in: program, week: week, loads: [:]), startedAt: started
            ))
            for slot in session.slots {
                let weight: Double = switch (program.exercise(slot.exercise)?.load, slot.loadedWith) {
                case (.bodyweight, _): 0
                case (.perHand, _): 30
                case (.assistance, _): 40
                case (_, .plates): 90
                default: 120
                }
                for number in 0..<slot.plannedSets.high {
                    _ = try await database.logSet(
                        inSlot: slot.id, weight: weight, count: slot.target.range.low, drops: [],
                        at: started.addingTimeInterval(120 * Double(number))
                    )
                }
            }
            try await database.finishSession(session.id, at: started.addingTimeInterval(3000))
        }
    }
}
#endif
