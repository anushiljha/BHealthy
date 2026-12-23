import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// A workout picked by hand: which one, and for which day and gym.
nonisolated struct PickedWorkout: Equatable {
    /// The rotation entry it counts as, such as "c".
    let rotationWorkout: String
    /// The day it was done, when it wasn't today.
    var earlierDay: Day?
    /// Where it was done, when that's not today's gym. Only for an earlier day, so
    /// adding one never changes where you train today.
    var gym: String?
}

/// Any workout, for any day: one out of turn, a second one, or one the app wasn't
/// there for. It opens from "Another workout or day" on Today.
struct PickWorkoutSheet: View {
    let words: TodayWords
    /// The days with a workout already.
    let trained: Set<Day>
    let choices: (Day) -> [WorkoutChoice]
    let pick: (PickedWorkout) -> Void

    @State private var day: Day

    init(
        words: TodayWords, trained: Set<Day>, choices: @escaping (Day) -> [WorkoutChoice],
        pick: @escaping (PickedWorkout) -> Void
    ) {
        self.words = words
        self.trained = trained
        self.choices = choices
        self.pick = pick
        _day = State(initialValue: words.today)
    }

    private var isEarlier: Bool { day < words.today }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(isEarlier ? "Add a workout" : "Pick a workout")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    Text(isEarlier ? TodayWords.date(day) : "Any day, any order")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                }
                .foregroundStyle(.ink)
                .padding(.horizontal, Space.inset)

                DayStrip(day: $day, today: words.today, marked: trained, markName: "Has a workout")

                VStack(alignment: .leading, spacing: Space.s) {
                    ForEach(choices(day), id: \.upNext.rotationWorkout) { choice in
                        Button(words.shortName(choice.upNext.workout)) {
                            pick(PickedWorkout(
                                rotationWorkout: choice.upNext.rotationWorkout, earlierDay: isEarlier ? day : nil
                            ))
                        }
                        .medallion(
                            choice.isNext ? .main : .secondary, .letter(words.letter(choice.upNext.rotationWorkout)),
                            trailing: .next, detail: words.choiceDetail(choice, on: day)
                        )
                    }
                    if isEarlier {
                        Text("Only the sets to type in: no warm-up and no rests.")
                            .typeStyle(TypeScale.footnote)
                            .foregroundStyle(.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, Space.xs)
                    }
                }
                .padding(.horizontal, Space.inset)
            }
            .padding(.vertical, Space.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.medium, .large])
        .presentationBackground(.surface)
    }
}
