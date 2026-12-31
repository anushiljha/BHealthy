import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The second tab: today's workout as one island, and what to load for each lift.
/// Before a plan, it says how to get one in.
struct TodayView: View {
    @Environment(PlanStore.self) private var plans
    @Environment(PlanUpdateStore.self) private var updates
    @Environment(TodayStore.self) private var store
    @Environment(BackupStore.self) private var backup
    @Environment(AutomaticBackupStore.self) private var copies
    @Environment(LockScreen.self) private var lockScreen
    @Environment(RunStore.self) private var runs
    @Environment(RoutineStore.self) private var routines
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var session: SessionFlow?
    @State private var history: HistoryLink?
    /// Today's finished session, opened to look over or fix.
    @State private var pastSession: PastSessionLink?
    @State private var isPicking = false
    /// What was picked on that sheet, opened once it's out of the way.
    @State private var picked: PickedWorkout?
    /// A session is opening, so a second tap on the button does nothing.
    @State private var isOpening = false
    @State private var isVisible = false
    /// What the island shows, which stays a moment behind a finished workout so its
    /// plants can be seen growing. Nil until the first look.
    @State private var shown: Shown?
    @State private var isGrowing = false

    private struct Shown: Equatable {
        var island: TodayIsland
        var grows: [Int: IsleView.Grows] = [:]
    }

    /// Everything that can make the island due a change.
    private struct Cue: Equatable {
        let island: TodayIsland
        let isInView: Bool
        let isGrowing: Bool
    }

    var body: some View {
        NavigationStack {
            today
                .toolbarVisibility(.hidden, for: .navigationBar)
                .navigationDestination(item: $history) { link in
                    HistoryView(link)
                }
                .navigationDestination(item: $pastSession) { link in
                    PastSessionView(link)
                }
        }
        .sheet(isPresented: $isPicking, onDismiss: startPicked) {
            if let program = plans.program {
                PickWorkoutSheet(
                    words: TodayWords(program: program, today: store.today),
                    trained: Set(store.snapshot?.finished.map(\.logged.day) ?? []),
                    choices: { store.choices(on: $0, program: program) },
                    pick: {
                        picked = $0
                        isPicking = false
                    }
                )
            }
        }
        .fullScreenCover(item: $session, onDismiss: {
            Task {
                await store.refresh()
                // A plan published during the workout was waiting for this.
                await updates.check()
            }
        }) { flow in
            SessionView(flow: flow)
        }
        .onChange(of: lockScreen.isOpeningSession, initial: true) { _, isOpening in
            guard isOpening, let program = plans.program else { return }
            lockScreen.isOpeningSession = false
            Task { session = await store.resumeSession(program: program).map { SessionFlow(store: $0) } }
        }
    }

    @ViewBuilder
    private var today: some View {
        // Nothing is drawn before the first read, so a workout under way never
        // flashes as one to start.
        if store.snapshot == nil, store.problem == nil {
            Color.sheet.ignoresSafeArea()
                .onAppear { isVisible = true }
        } else {
            page(model)
        }
    }

    private var model: TodayModel {
        guard let program = plans.program else { return TodayModel(today: store.today) }
        return TodayModel(
            program: store.planAsDone(program),
            input: store.input(for: program),
            loads: store.snapshot?.machineLoads[store.gym(in: program).id] ?? [:],
            order: store.snapshot?.live.map { TodayModel.Order($0) },
            minutesToday: store.minutesToday
        )
    }

    private func page(_ model: TodayModel) -> some View {
        let shown = self.shown ?? Shown(island: model.island)
        return ScenePage(sky: SkyToken.at(hour:)) { place in
            TodayScene(
                model: model, hour: place.hour, width: place.width, topInset: place.topInset,
                island: shown.island, grows: shown.grows, switchGym: hasOtherGym ? { switchGym() } : nil
            )
        } sheet: {
            TodaySheet(
                model: model,
                start: { start(model) },
                answer: { answer in
                    withAnimation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion)) {
                        store.answerRestart(answer)
                    }
                },
                setPickedWeek: setPickedWeek,
                openHistory: { history = $0 },
                seeSession: { pastSession = store.finishedToday.map { PastSessionLink(id: $0.id) } },
                pickAnother: { isPicking = true },
                run: runGlance,
                openRun: { runs.open() },
                routine: routineGlance,
                openRoutine: { routines.open() },
                backupReminder: BackupReminder.due(
                    lastBackup: backup.lastBackupAt.map { Day.on($0) },
                    firstSession: store.snapshot?.finished.first?.logged.day,
                    today: store.today
                ),
                backUp: { Task { await backup.exportBackup() } },
                isOnlyOnPhone: copies.isWaiting(for: store.snapshot?.finished ?? []),
                isSendingCopy: copies.isSending,
                sendCopy: { Task { await copies.sendIfDue() } },
                problem: store.problem
            )
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .onChange(
            of: Cue(island: model.island, isInView: isVisible && session == nil, isGrowing: isGrowing), initial: true
        ) { _, cue in
            settle(cue)
        }
    }

    /// Nil for a plan without a running half.
    private var runGlance: IsleGlance? {
        plans.program?.walkRun.map { plan in
            IsleGlance(
                plan: plan, runs: store.snapshot?.runs.map(\.logged) ?? [], underWay: runs.underWay,
                today: store.today, now: Date.now.seconds
            )
        }
    }

    /// Nil for a plan without a home routine.
    private var routineGlance: IsleGlance? {
        plans.program?.routine.map { routine in
            IsleGlance(
                routine: routine, underWay: routines.underWay?.run, last: store.snapshot?.lastRoutine,
                today: store.today
            )
        }
    }

    // MARK: Choices

    private var hasOtherGym: Bool { (plans.program?.gyms.count ?? 0) > 1 }

    /// The plan's next gym, for the day, as on the workout's list.
    private func switchGym() {
        guard let program = plans.program else { return }
        let here = store.gym(in: program).id
        guard let now = program.gyms.firstIndex(where: { $0.id == here }) else { return }
        let next = program.gyms[(now + 1) % program.gyms.count]
        Task { await store.pickGym(next) }
    }

    private func setPickedWeek(_ type: WeekType?) {
        guard let program = plans.program else { return }
        let phase = store.phase(in: program)
        Task {
            if let type {
                await store.startPickedWeek(type, in: phase)
            } else {
                await store.endPickedWeek()
            }
        }
    }

    /// Start goes straight to the warm-up, or to the first lift without one: the list
    /// it skips is what this screen shows, and it's one tap back. Resume goes to the
    /// lift you were on.
    private func start(_ model: TodayModel) {
        guard !isOpening, let program = plans.program, let card = model.card else { return }
        isOpening = true
        Task {
            defer { isOpening = false }
            guard let opened = await store.openSession(
                for: card, program: program, planVersionID: plans.stored?.id
            ) else { return }
            let flow = SessionFlow(store: opened)
            if case .ready = card { await flow.carryOn() }
            session = flow
        }
    }

    /// Opens the whole-workout list for what was picked, since Today doesn't show its
    /// lifts. Nothing is saved until it's started.
    private func startPicked() {
        guard let picked else { return }
        self.picked = nil
        guard !isOpening, let program = plans.program else { return }
        isOpening = true
        Task {
            defer { isOpening = false }
            session = await store.openSession(for: picked, program: program, planVersionID: plans.stored?.id)
                .map { SessionFlow(store: $0, picked: picked) }
        }
    }

    // MARK: The island

    /// Catches the island up with the log. A workout finished since the last look
    /// grows its new plants one after another, once, when Today is in view to show it,
    /// and then the cat lies down.
    private func settle(_ cue: Cue) {
        guard cue.isInView, !cue.isGrowing else { return }
        guard !reduceMotion, let before = shown?.island, cue.island.isDone, !before.isDone,
              before.key == cue.island.key
        else {
            shown = Shown(island: cue.island)
            return
        }
        isGrowing = true
        Task {
            // The session's cover may still be sliding away.
            try? await Task.sleep(for: .seconds(0.35))
            var awake = cue.island
            awake.pose = before.pose
            shown = Shown(island: awake, grows: cue.island.growth(since: before))
            try? await Task.sleep(for: .seconds(Motion.growAllDuration))
            // Settles on the cat asleep.
            isGrowing = false
        }
    }
}
