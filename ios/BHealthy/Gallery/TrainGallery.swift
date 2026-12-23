#if DEBUG
import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The Train tab before any training, after one workout and after a year of it, each
/// in a database of its own on the sample plan, so nothing here reaches your log and
/// anything can be opened, fixed or deleted. Debug builds only.
struct TrainGallery: View {
    @State private var opened: TrainExample?
    @State private var isBuilding = false
    @State private var problem: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Train tab")
                    .typeStyle(TypeScale.title)
                ForEach(TrainExample.Moment.allCases, id: \.self) { moment in
                    Button(moment.rawValue) {
                        isBuilding = true
                        Task {
                            do {
                                opened = try await TrainExample(moment)
                            } catch {
                                problem = "\(error)"
                            }
                            isBuilding = false
                        }
                    }
                    .medallion(.secondary, .icon(.next))
                    .disabled(isBuilding)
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
        .fullScreenCover(item: $opened) { example in
            VStack(spacing: 0) {
                WordButton("Close example") { opened = nil }
                example.screen
            }
            .background(.page)
        }
    }
}

/// A plan with some training behind it.
struct TrainExample: Identifiable {
    enum Moment: String, CaseIterable {
        case new = "Before the first workout"
        case one = "After one workout"
        case year = "A year of training"

        var sessions: Int {
            switch self {
            case .new: 0
            case .one: 1
            case .year: 150
            }
        }
    }

    let id = UUID()
    private let plans: PlanStore
    private let today: TodayStore
    private let train: TrainStore

    var screen: some View {
        TrainView()
            .environment(plans)
            .environment(today)
            .environment(train)
    }

    init(_ moment: Moment) async throws {
        let database = try AppDatabase.inMemory()
        guard let url = Bundle.main.url(forResource: "sample-plan", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        _ = try await database.importPlan(PlanCheck.check(Data(contentsOf: url)), at: .now)
        plans = PlanStore(database: database)
        today = TodayStore(database: database)
        train = TrainStore(database: database, today: today)
        await plans.load()
        await today.refresh()
        guard let program = plans.program, let version = plans.stored?.id else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let phase = today.phase(in: program)
        for index in 0..<moment.sessions {
            // The last one was yesterday, and they come 2 or 3 days apart.
            let back = moment.sessions - 1 - index
            let session = try await Self.log(
                index, on: today.today.adding(days: -(1 + back * 7 / 3)),
                daysAgo: 1 + back * 7 / 3, entry: phase.rotation[index % phase.rotation.count],
                // Now and then at the other gym.
                gym: index % 11 == 7 ? program.gyms.last : program.defaultGym,
                of: program, version: version, in: database
            )
            // Two mistakes, thrown away.
            if moment == .year, [140, 147].contains(index) {
                try await database.deleteSession(session, at: .now.addingTimeInterval(-86_400 * Double(back * 2)))
            }
        }
        await today.refresh()
    }

    /// Logs one workout. Weights climb a step every few weeks, some sets fall short
    /// and some lifts are skipped.
    private static func log(
        _ index: Int, on day: Day, daysAgo: Int, entry: String, gym: Gym?, of program: Program, version: Int64,
        in database: AppDatabase
    ) async throws -> Int64 {
        guard let gym, let workout = program.workout(gym.workout(for: entry)),
              let type = program.weekType(program.weeks.defaultType)
        else { throw CocoaError(.fileReadCorruptFile) }
        let week = PlanWeek(number: 1, type: type, isPicked: false)
        let started = Date.now.addingTimeInterval(-86_400 * Double(daysAgo))
        let session = try await database.startSession(SessionStart(
            planVersionID: version, day: day, phase: program.phases[0].id, rotationWorkout: entry, workout: workout.id,
            gym: gym.id, weekType: type.id, pickedWeek: false,
            slots: TodayStore.slots(of: workout, in: program, week: week, loads: [:]), startedAt: started
        ))
        for (place, slot) in session.slots.enumerated() {
            if (index + place) % 17 == 5 {
                _ = try await database.skipSets(slot.plannedSets.high, inSlot: slot.id)
                continue
            }
            let exercise = program.exercise(slot.exercise)
            let first: Double = switch (exercise?.load, slot.loadedWith) {
            case (.bodyweight, _): 0
            case (.perHand, _): 20
            case (.assistance, _): 90
            case (_, .plates): 45
            default: 60
            }
            let climbed = Double(index / (12 + 5 * place)) * (exercise?.defaultStep ?? 5)
            let weight: Double = switch exercise?.load {
            case .bodyweight: 0
            case .assistance: max(0, first - climbed)
            default: first + climbed
            }
            let range = slot.target.range
            for number in 0..<slot.plannedSets.high {
                let falls = (index + place) % 13 == 3 && number == slot.plannedSets.high - 1
                let count = falls ? max(1, range.low - 2) : min(range.high, range.low + index / 30)
                _ = try await database.logSet(
                    inSlot: slot.id, weight: weight, count: count,
                    drops: [], at: started.addingTimeInterval(120 * Double(number + 3 * place))
                )
            }
        }
        _ = try await database.finishSession(session.id, at: started.addingTimeInterval(60 * Double(46 + index % 14)))
        return session.id
    }
}
#endif
