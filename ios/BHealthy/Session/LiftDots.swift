import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Every lift of the workout as a dot, the lifts of a pair closer together. Each
/// state has its own shape, and the lift you're on a ring. Tapping them opens the
/// list.
struct LiftDots: View {
    let slots: [SessionSlot]
    /// The lift you're on, by its number.
    let here: Int?
    let showList: () -> Void

    var body: some View {
        Button(action: showList) {
            HStack(spacing: 0) {
                ForEach(slots, id: \.number) { slot in
                    let isHere = slot.number == here
                    LiftDot(state: slot.state(isHere: isHere))
                        .frame(width: isHere ? Self.current : Sizes.dot, height: isHere ? Self.current : Sizes.dot)
                        .padding(isHere ? (Sizes.dotRing - Self.current) / 2 : 0)
                        .overlay {
                            if isHere { Circle().strokeBorder(.ink, lineWidth: 2) }
                        }
                        .padding(.leading, gap(before: slot))
                }
            }
            .frame(minWidth: Sizes.touch, minHeight: Sizes.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            "The whole workout, \(slots.filter(\.live.lift.isFinished).count) of \(counted(slots.count, "lift", "lifts")) finished"
        )
    }

    private static let current = 15.0

    private func gap(before slot: SessionSlot) -> Double {
        guard slot.number > 0 else { return 0 }
        return slot.live.slot == 0 ? Space.m : Space.xs + 1
    }
}

private struct LiftDot: View {
    let state: SessionLift.State

    var body: some View {
        switch state {
        case .toDo:
            Circle().strokeBorder(.ink.opacity(0.6), lineWidth: 1.5)
        case .halfDone:
            ZStack {
                Circle().strokeBorder(.ink, lineWidth: 1.5)
                Circle().trim(from: 0.25, to: 0.75).fill(.ink)
            }
        case .putOff:
            Circle().strokeBorder(.dotLater, lineWidth: 2.5)
        case .finished:
            Circle().fill(.ink)
        case .skipped:
            Capsule().fill(.ink.opacity(0.4)).frame(height: 2)
        }
    }
}
