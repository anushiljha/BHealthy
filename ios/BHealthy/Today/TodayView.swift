import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The second tab: the date and one card saying what's next. Before a plan, it
/// says how to get one in.
struct TodayView: View {
    @Environment(PlanStore.self) private var plans
    @Environment(PlanUpdateStore.self) private var updates
    @Environment(TodayStore.self) private var store
    @Environment(BackupStore.self) private var backup
    @Environment(AutomaticBackupStore.self) private var copies
    @Environment(LockScreen.self) private var lockScreen
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var session: SessionStore?
    @State private var history: HistoryLink?
    /// Today's finished session, opened to look over or fix.
    @State private var pastSession: PastSessionLink?

    var body: some View {
        NavigationStack {
            page
                .toolbarVisibility(.hidden, for: .navigationBar)
                .navigationDestination(item: $history) { link in
                    HistoryView(link)
                }
                .navigationDestination(item: $pastSession) { link in
                    PastSessionView(link)
                }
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
        .onChange(of: lockScreen.isOpeningSession, initial: true) { _, isOpening in
            guard isOpening, let program = plans.program else { return }
            lockScreen.isOpeningSession = false
            Task { session = await store.resumeSession(program: program) }
        }
    }

    private var page: some View {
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
    }

    @ViewBuilder
    private func planned(_ program: Program) -> some View {
        let plan = store.planAsDone(program)
        let words = TodayWords(program: plan, today: store.today)
        let card = store.card(for: plan)
        WorkoutCard(
            card: card,
            words: words,
            gym: store.gym(in: program),
            minutesToday: store.minutesToday,
            pickGym: { gym in Task { await store.pickGym(gym) } },
            start: {
                Task {
                    session = await store.openSession(for: card, program: program, planVersionID: plans.stored?.id)
                }
            },
            answer: { answer in
                withAnimation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion)) { store.answerRestart(answer) }
            },
            startPickedWeek: { type in
                let phase = store.phase(in: program)
                Task { await store.startPickedWeek(type, in: phase) }
            },
            endPickedWeek: { Task { await store.endPickedWeek() } },
            openHistory: { history = $0 },
            seeSession: store.finishedToday == nil ? nil : {
                pastSession = store.finishedToday.map { PastSessionLink(id: $0.id) }
            },
            backupReminder: BackupReminder.due(
                lastBackup: backup.lastBackupAt.map { Day.on($0) },
                firstSession: store.snapshot?.finished.first?.logged.day,
                today: store.today
            ),
            backUp: { Task { await backup.exportBackup() } },
            isOnlyOnPhone: copies.isWaiting(for: store.snapshot?.finished ?? []),
            isSendingCopy: copies.isSending,
            sendCopy: { Task { await copies.sendIfDue() } }
        )
        if let problem = store.problem {
            Text(problem)
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.warn)
        }
    }
}
