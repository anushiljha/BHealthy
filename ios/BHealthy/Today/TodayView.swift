import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The first tab: the date, the mascot's note, one card saying what's next,
/// and body weight. Before a plan, it says how to get one in.
struct TodayView: View {
    @Environment(PlanStore.self) private var plans
    @Environment(TodayStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isLoggingWeight = false
    @State private var isShowingSessionSoon = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(store.today.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.inkSoft)
                    Text("Today")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                }
                if let program = plans.program {
                    planned(program)
                } else {
                    EmptyStateArt(icon: .importPlan)
                    NoPlanCard()
                }
            }
            .pageInsets()
        }
        .background(.page)
        // Again whenever a new plan version arrives, since it can reset settings.
        .task(id: plans.stored?.id) { await store.refresh() }
        .onChange(of: scenePhase) { _, phase in
            // Back from the background: the day may have turned over.
            if phase == .active { Task { await store.refresh() } }
        }
        .sheet(isPresented: $isLoggingWeight) {
            BodyWeightSheet(startingAt: store.snapshot?.latestBodyWeight?.pounds) { pounds in
                Task { await store.logBodyWeight(pounds) }
            }
        }
        .sheet(isPresented: $isShowingSessionSoon) {
            SessionComingSoon()
        }
    }

    @ViewBuilder
    private func planned(_ program: Program) -> some View {
        let words = TodayWords(program: program, today: store.today)
        let card = store.card(for: program)
        let note = words.note(for: card, lastSession: store.lastSession?.logged)
        MascotNote(first: note.0, second: note.1)
        WorkoutCard(
            card: card,
            words: words,
            gym: store.gym(in: program),
            minutesToday: store.minutesToday,
            pickGym: { gym in Task { await store.pickGym(gym) } },
            start: { isShowingSessionSoon = true },
            answer: { answer in
                withAnimation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion)) { store.answerRestart(answer) }
            },
            startPickedWeek: { type in
                let phase = store.phase(in: program)
                Task { await store.startPickedWeek(type, in: phase) }
            },
            endPickedWeek: { Task { await store.endPickedWeek() } }
        )
        BodyWeightRow(latest: store.snapshot?.latestBodyWeight, today: store.today) {
            isLoggingWeight = true
        }
        if let problem = store.problem {
            Text(problem)
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.warn)
        }
    }
}

/// The mascot slot and its two lines: what happened last, and what's next.
struct MascotNote: View {
    let first: String
    let second: String

    var body: some View {
        HStack(spacing: Space.m) {
            MascotSlot(size: Sizes.mascotNote)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(first)
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.ink)
                Text(second)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// What Start and Resume open until the live session is built, the next step.
private struct SessionComingSoon: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            EmptyStateArt(icon: .train)
            Text("Logging sets comes next")
                .typeStyle(TypeScale.title)
                .foregroundStyle(.ink)
            Text("The live session is the next piece to land. Until then, Today keeps track of what's up.")
                .typeStyle(TypeScale.body)
                .foregroundStyle(.inkSoft)
            Button("Back to Today") { dismiss() }
                .medallion(.secondary, .icon(.back))
        }
        .padding(Space.inset)
        .presentationDetents([.medium])
        .presentationBackground(.surface)
    }
}
