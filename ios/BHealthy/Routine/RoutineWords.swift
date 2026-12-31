import CoreEngine
import DesignTokens
import Foundation
import Persistence

/// The home routine as Today shows it.
extension IsleGlance {
    init(routine: Routine, underWay: RoutineRun?, last: StoredRoutine?, today: Day) {
        if let underWay, let move = underWay.move, underWay.moves == routine.moves.count {
            self.init(
                title: "Back to \(routine.name)", line: "Move \(move + 1) of \(underWay.moves)",
                patches: RoutineIsle.patches(underWay), pose: .idle
            )
        } else if let last, last.day == today {
            self.init(
                title: routine.name, line: "Done, \(RoutineWords.moves(last))", patches: RoutineIsle.patches(last),
                pose: .asleep
            )
        } else {
            let parts = [
                routine.minutes.map { "About \($0) min" } ?? counted(routine.moves.count, "move", "moves"),
                last.map { "last done \($0.day.spoken(from: today))" },
            ]
            self.init(
                title: routine.name, line: parts.compactMap { $0 }.joined(separator: ", "),
                patches: RoutineIsle.patches(RoutineRun(moves: routine.moves.count))
            )
        }
    }
}

enum RoutineWords {
    /// "5 of 5 moves".
    static func moves(_ done: StoredRoutine) -> String {
        "\(done.movesDone) of \(counted(done.moves, "move", "moves"))"
    }

    /// What a hold's timer says over its digits.
    static func hold(_ step: Hold.Step, of times: Int) -> String {
        switch step {
        case .settle(let hold, _): hold == 1 ? "Get ready" : "Change over"
        case .hold(let hold, _): times == 1 ? "Hold" : "Hold \(hold) of \(times)"
        case .over: "That's it"
        }
    }
}

/// What stands on the routine's island: a plant for a move done, a stone for one passed
/// over.
enum RoutineIsle {
    static func patches(_ run: RoutineRun) -> [IsleView.Patch] {
        patches(run.moves) { $0 < run.passed.count ? run.passed[$0] : nil }
    }

    /// A saved routine keeps only how many were done, so they stand first.
    static func patches(_ done: StoredRoutine) -> [IsleView.Patch] {
        patches(done.moves) { $0 < done.movesDone }
    }

    private static func patches(_ count: Int, isDone: (Int) -> Bool?) -> [IsleView.Patch] {
        FloatingIsle.workout(count).enumerated().map { move, spot in
            let growth: IsleView.Growth = switch isDone(move) {
            case true?: .plant(.forLift(move))
            case false?: .stone
            case nil: .soil
            }
            return IsleView.Patch(id: move, spot: spot, growth: growth)
        }
    }
}
