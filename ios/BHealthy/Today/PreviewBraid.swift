import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The workout at a glance: its superset medallions on a ribbon, with each
/// exercise's name either side. Once the session is done, the ribbon and rings
/// are drawn in `accent`. A name opens that exercise's history.
struct PreviewBraid: View {
    let workout: Workout
    let words: TodayWords
    var isDone = false
    var openHistory: (HistoryLink) -> Void = { _ in }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    private struct Row: Identifiable {
        let id: Int
        let letter: String
        /// The block read aloud: "Superset A".
        let block: String
        /// False on a row that carries a block's third or later exercise.
        let showsLetter: Bool
        let left: Slot
        let right: Slot?
    }

    /// One row per block; a block of three or more spills its extra names
    /// onto rows of its own, still alternating sides.
    private var rows: [Row] {
        var rows: [Row] = []
        for (index, block) in workout.blocks.enumerated() {
            let letter = Workout.blockLetter(index)
            let slots = block.slots
            let spoken = slots.count > 1 ? "Superset \(letter)" : letter
            var start = 0
            while start < slots.count {
                rows.append(Row(
                    id: rows.count,
                    letter: letter,
                    block: spoken,
                    showsLetter: start == 0,
                    left: slots[start],
                    right: start + 1 < slots.count ? slots[start + 1] : nil
                ))
                start += 2
            }
        }
        return rows
    }

    var body: some View {
        let allRows = rows
        VStack(spacing: 0) {
            ForEach(allRows) { row in
                HStack(spacing: Space.m) {
                    name(row.left, in: row, alignment: .trailing)
                        .multilineTextAlignment(.trailing)
                    medallion(row.showsLetter ? row.letter : nil)
                    if let right = row.right {
                        name(right, in: row, alignment: .leading)
                    } else {
                        Color.clear.frame(maxWidth: .infinity)
                    }
                }
                .frame(height: Sizes.previewRow)
            }
        }
        .background {
            Capsule()
                .fill(isDone ? Color.accent : Color.track)
                .frame(width: Sizes.previewRibbon)
                .padding(.vertical, Sizes.previewRow / 2)
                .scaleEffect(x: 1, y: !isDone || drawn ? 1 : 0, anchor: .top)
        }
        .onAppear {
            guard isDone else { return }
            withAnimation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion)) { drawn = true }
        }
    }

    private func name(_ slot: Slot, in row: Row, alignment: Alignment) -> some View {
        Button {
            guard let exercise = words.program.exercise(slot.exercise) else { return }
            openHistory(HistoryLink(exercise: exercise, target: slot.target))
        } label: {
            Text(words.exerciseName(slot.exercise))
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
        }
        .buttonStyle(JellyButtonStyle())
        .accessibilityLabel("\(row.block), \(words.exerciseName(slot.exercise))\(isDone ? ", done" : "")")
        .accessibilityHint("Opens its history")
    }

    @ViewBuilder
    private func medallion(_ letter: String?) -> some View {
        if let letter {
            Text(letter)
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(isDone ? Color.ink : Color.inkSoft)
                .frame(width: Sizes.previewMedallion, height: Sizes.previewMedallion)
                .background(.control, in: Circle())
                .overlay {
                    Circle().strokeBorder(isDone ? Color.accent : Color.track, lineWidth: Sizes.buttonRing)
                }
                .accessibilityHidden(true)
        } else {
            Color.clear
                .frame(width: Sizes.previewMedallion, height: Sizes.previewMedallion)
                .accessibilityHidden(true)
        }
    }
}
