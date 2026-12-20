import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The workout at a glance: its superset medallions on a ribbon, with each
/// exercise's name either side. Once the session is done, the ribbon and rings
/// are drawn in `accent`. Names open an exercise's history once that screen
/// exists (step 7).
struct PreviewBraid: View {
    let workout: Workout
    let words: TodayWords
    var isDone = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    private struct Row: Identifiable {
        let id: Int
        /// Nil on a row that carries a block's third or later exercise.
        let letter: String?
        let left: String
        let right: String?
        let spoken: String
    }

    /// One row per block; a block of three or more spills its extra names
    /// onto rows of its own, still alternating sides.
    private var rows: [Row] {
        var rows: [Row] = []
        for (index, block) in workout.blocks.enumerated() {
            let letter = Workout.blockLetter(index)
            let names = block.slots.map { words.exerciseName($0.exercise) }
            let spoken = "Superset \(letter): " + names.joined(separator: ", ")
            var start = 0
            while start < names.count {
                rows.append(Row(
                    id: rows.count,
                    letter: start == 0 ? letter : nil,
                    left: names[start],
                    right: start + 1 < names.count ? names[start + 1] : nil,
                    spoken: spoken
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
                    name(row.left)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .multilineTextAlignment(.trailing)
                    medallion(row.letter)
                    name(row.right ?? "")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: Sizes.previewRow)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.letter == nil ? "" : row.spoken + (isDone ? ", done" : ""))
                .accessibilityHidden(row.letter == nil)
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

    private func name(_ text: String) -> some View {
        Text(text)
            .typeStyle(TypeScale.callout)
            .foregroundStyle(.ink)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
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
        } else {
            Color.clear.frame(width: Sizes.previewMedallion, height: Sizes.previewMedallion)
        }
    }
}
