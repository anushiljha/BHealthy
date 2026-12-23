import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The first tab, where the app opens: how the week is going, one button, and
/// how the training is going. Today keeps the workout itself.
struct HomeView: View {
    let openToday: () -> Void

    @Environment(PlanStore.self) private var plans
    @Environment(PlanUpdateStore.self) private var updates
    @Environment(TodayStore.self) private var store
    @Environment(AutomaticBackupStore.self) private var copies
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var session: SessionStore?
    @State private var history: HistoryLink?
    @State private var isLoggingWeight = false
    @State private var isVisible = false
    /// What the scene shows, which stays a moment behind a new lift so the cat
    /// can be seen hopping up to it. Nil until the first look.
    @State private var shown: Shown?
    @State private var isHopping = false
    @State private var hops = 0

    /// What the hop animates between.
    private struct Shown: Equatable {
        var lifts: Int
        var flowers: Int
    }

    /// Everything that can make the scene due a change.
    private struct Cue: Equatable {
        let actual: Shown
        let isInView: Bool
    }

    var body: some View {
        NavigationStack {
            home
                .toolbarVisibility(.hidden, for: .navigationBar)
                .navigationDestination(item: $history) { link in
                    HistoryView(link)
                }
        }
    }

    @ViewBuilder
    private var home: some View {
        // Nothing is drawn before the first read, so the week never flashes empty.
        if store.snapshot == nil, store.problem == nil {
            Color.sheet.ignoresSafeArea()
                .onAppear { isVisible = true }
        } else {
            page(model)
        }
    }

    private var weightUnit: BodyWeightUnit { store.snapshot?.settings.bodyWeightUnit ?? .pounds }

    private var model: HomeModel {
        guard let program = plans.program else {
            return HomeModel(today: store.today, name: store.snapshot?.settings.yourName)
        }
        return HomeModel(
            program: store.planAsDone(program),
            input: store.input(for: program),
            weighIns: store.snapshot?.weighIns ?? [],
            goal: store.snapshot?.settings.goalWeight,
            weightUnit: weightUnit,
            name: store.snapshot?.settings.yourName,
            minutesToday: store.minutesToday
        )
    }

    private func page(_ model: HomeModel) -> some View {
        let actual = Shown(lifts: model.lifts, flowers: model.garden.earned.count)
        let shown = self.shown ?? actual
        // The greeting and the sky follow the clock.
        return ScenePage(sky: model.sky(hour:)) { place in
            HomeScene(
                model: model, hour: place.hour, width: place.width, topInset: place.topInset,
                lifts: shown.lifts, flowersOpen: shown.flowers, hops: hops
            )
        } sheet: {
            sheet(model)
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .onChange(of: Cue(actual: actual, isInView: isVisible && session == nil), initial: true) { _, cue in
            settle(cue, model: model)
        }
        .sheet(isPresented: $isLoggingWeight) {
            BodyWeightSheet(
                entries: store.snapshot?.bodyWeights ?? [], today: store.today, in: weightUnit,
                save: { pounds, day in Task { await store.logBodyWeight(pounds, on: day) } },
                remove: { id in Task { await store.removeBodyWeight(id) } }
            )
        }
        .fullScreenCover(item: $session, onDismiss: {
            Task {
                await store.refresh()
                // A plan published during the workout was waiting for this.
                await updates.check()
            }
        }) { session in
            SessionView(store: session)
        }
    }

    @ViewBuilder
    private func sheet(_ model: HomeModel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HomeSheet(
                model: model,
                start: { start(model) },
                openToday: openToday,
                importPlan: { plans.isPickingFile = true },
                trySample: { Task { await plans.checkSample() } },
                restoreBackup: { copies.isSettingUp = true },
                setLighter: { pick in Task { await store.setPickedWeek(pick) } },
                logWeight: { isLoggingWeight = true },
                openHistory: { history = $0 }
            )
            if let problem = store.problem {
                Text(problem)
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.warn)
                    .padding([.horizontal, .bottom], Space.inset)
            }
        }
    }

    private func start(_ model: HomeModel) {
        guard let program = plans.program, let card = model.card else { return }
        Task {
            session = await store.openSession(for: card, program: program, planVersionID: plans.stored?.id)
        }
    }

    /// Catches the scene up with the log. A lift finished since the last look
    /// makes the cat hop to its step, once, when Home is in view to show it.
    private func settle(_ cue: Cue, model: HomeModel) {
        guard cue.isInView, !isHopping else { return }
        guard let before = shown, cue.actual.lifts > before.lifts, model.moment.isDoneToday else {
            shown = cue.actual
            return
        }
        isHopping = true
        Task {
            // The session's cover is still sliding away.
            try? await Task.sleep(for: .seconds(0.35))
            if !reduceMotion { hops += 1 }
            shown?.lifts = cue.actual.lifts
            try? await Task.sleep(for: .seconds(reduceMotion ? 0 : Motion.hopDuration))
            withAnimation(Motion.allowed(Motion.bloom, reduceMotion: reduceMotion)) {
                shown?.flowers = cue.actual.flowers
            }
            if model.isMilestone { Haptics.play(.milestone) }
            isHopping = false
        }
    }
}
