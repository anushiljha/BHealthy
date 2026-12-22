import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// A set as a bead that fills toward the top of its range. Its ring always
/// shows, so a partly filled bead never relies on color alone.
struct HistoryBead: View {
    enum Look: Equatable {
        /// From 0 to 1, across the target's range.
        case filled(Double)
        case failed
        /// Done in a lighter week.
        case aside
        /// Next time's, still empty.
        case next
    }

    let look: Look
    var size = Sizes.historyBead
    var isPicked = false

    /// One set's bead.
    static func look(of count: Int, at target: Target, isPickedWeek: Bool) -> Look {
        if isPickedWeek { return .aside }
        return target.isFailed(count) ? .failed : .filled(target.fill(count))
    }

    /// A session's bead: its final set, unless any set failed.
    static func look(of entry: ExerciseHistory.Entry) -> Look {
        if entry.hasFailedSet && !entry.isPickedWeek { return .failed }
        return look(of: entry.finalCount, at: entry.logged.target, isPickedWeek: entry.isPickedWeek)
    }

    private var ring: Color {
        switch look {
        case .filled, .next: .accent
        case .failed: .warn
        case .aside: .track
        }
    }

    private var ringWidth: Double {
        // Thinner on a crowded chart's small beads, or they'd be all ring.
        max(1, Sizes.historyBeadRing * min(1, size / Sizes.historyBead))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Circle().fill(.surface)
            if case .filled(let share) = look {
                Rectangle()
                    .fill(.accent)
                    .frame(height: size * share)
            }
        }
        .frame(width: size, height: size, alignment: .bottom)
        .clipShape(Circle())
        .overlay { Circle().strokeBorder(ring, lineWidth: ringWidth) }
        .overlay {
            if isPicked {
                Circle()
                    .stroke(.ink, lineWidth: ClimbChart.pickedRing)
                    .padding(-ClimbChart.pickedGap)
            }
        }
    }
}
