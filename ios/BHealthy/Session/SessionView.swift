import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI
import UIKit

/// The live session (docs/specs/live-session.md), over the tabs from Start or
/// Resume until Finish or Back. It shows the whole workout, the warm-up or a
/// lift, and looks after what they share: the screen that stays awake, the rest
/// alert, and closing.
struct SessionView: View {
    @State private var flow: SessionFlow

    @Environment(PlanStore.self) private var plans
    @Environment(TodayStore.self) private var today
    @Environment(AutomaticBackupStore.self) private var copies
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(store: SessionStore) {
        self.init(flow: SessionFlow(store: store))
    }

    init(flow: SessionFlow) {
        _flow = State(initialValue: flow)
    }

    private var words: SessionWords {
        SessionWords(program: flow.store.program)
    }

    var body: some View {
        ZStack {
            SkyView(sky: .sunset, parts: [.gradient])
                .ignoresSafeArea()
            switch flow.screen {
            case .list:
                WorkoutListView(flow: flow, words: words, switchGym: hasOtherGym ? { switchGym() } : nil)
                    .transition(.opacity)
            case .warmup:
                WarmupView(flow: flow, words: words)
                    .transition(.opacity)
            case .lift:
                LiftView(flow: flow, words: words)
                    .transition(.opacity)
            }
        }
        .animation(Motion.crossfade, value: flow.screen)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            RestAlert.cancel()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: flow.store.scheduleRestAlert(words: words)
            case .active: RestAlert.cancel()
            default: break
            }
        }
        .onChange(of: flow.store.isClosed) { _, closed in
            guard closed else { return }
            dismiss()
            // Now rather than back on Today, in case the phone is locked at once.
            Task { await copies.sendIfDue() }
        }
        .onChange(of: plans.stored?.id) {
            Task { await layOutAgain() }
        }
        .onChange(of: today.today) {
            // Left on the list past midnight.
            Task { await layOutAgain() }
        }
    }

    // MARK: Before it starts

    private var hasOtherGym: Bool {
        (plans.program?.gyms.count ?? 0) > 1
    }

    /// The plan's next gym, for the day, as Today's switch picks it. The list is
    /// laid out again, since each gym has its own workouts, weights and swaps.
    private func switchGym() {
        guard let gyms = plans.program?.gyms,
              let now = gyms.firstIndex(where: { $0.id == flow.store.live.gym })
        else { return }
        Task {
            await today.pickGym(gyms[(now + 1) % gyms.count])
            await layOutAgain()
        }
    }

    /// Lays the session out again while it isn't started, for a new gym,
    /// plan or day.
    private func layOutAgain() async {
        guard !flow.store.isStarted else { return }
        guard let program = plans.program,
              let store = await today.openSession(
                for: today.card(for: program), program: program, planVersionID: plans.stored?.id
              )
        else {
            dismiss()
            return
        }
        flow.replace(with: store)
    }
}
