import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI
import UIKit

/// The live session (docs/specs/live-session.md): the header, the braid with
/// the open set's band, and the bottom bar with the rest bar and the main
/// button. It covers the tabs from Start or Resume until Finish or Back.
struct SessionView: View {
    let store: SessionStore

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("restAlertAsked") private var restAlertAsked = false
    @State private var isShowingWarmup = false
    @State private var isAskingForAlerts = false

    private var words: SessionWords {
        SessionWords(program: store.program)
    }

    var body: some View {
        VStack(spacing: 0) {
            SessionHeader(store: store, words: words, openWarmup: { isShowingWarmup = true })
            BraidView(store: store, words: words)
                .overlay(alignment: .bottom) {
                    // The braid fades out under the bottom bar.
                    LinearGradient(colors: [Color.page.opacity(0), .page], startPoint: .top, endPoint: .bottom)
                        .frame(height: Sizes.bottomFade)
                        .allowsHitTesting(false)
                }
            if let field = store.typing {
                TypingBar(store: store, field: field)
            } else {
                SessionBottomBar(store: store, words: words)
            }
        }
        .background(.page)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            RestAlert.cancel()
        }
        .task {
            guard !restAlertAsked else { return }
            if await RestAlert.shouldAsk() {
                isAskingForAlerts = true
            } else {
                restAlertAsked = true
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: store.scheduleRestAlert(words: words)
            case .active: RestAlert.cancel()
            default: break
            }
        }
        .onChange(of: store.isClosed) { _, closed in
            if closed { dismiss() }
        }
        .sheet(isPresented: $isShowingWarmup) {
            WarmupSheet(store: store, words: words)
        }
        .sheet(isPresented: $isAskingForAlerts) {
            RestAlertQuestion {
                restAlertAsked = true
                isAskingForAlerts = false
            }
        }
    }
}

/// The back button, the workout's name with its week and gym, the warm-up
/// ring, and Finish, which saves after a 1.2 s hold.
private struct SessionHeader: View {
    let store: SessionStore
    let words: SessionWords
    let openWarmup: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            Button {
                Task { await store.leave() }
            } label: {
                Icon.back.image()
                    .resizable()
                    .frame(width: Sizes.icon, height: Sizes.icon)
                    .foregroundStyle(.ink)
                    .frame(width: Sizes.touch, height: Sizes.touch)
                    .background(.control, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to Today")
            .accessibilityHint("The session stays open")

            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(words.workoutName(store.live.workout))
                    .typeStyle(TypeScale.headline)
                    .foregroundStyle(.ink)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Text(words.subtitle(week: store.week, gym: store.live.gym))
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if store.warmupTotal > 0 {
                WarmupRing(done: store.warmupDone.count, total: store.warmupTotal, open: openWarmup)
            }

            HoldButton("Finish", kind: .compact, haptic: .workoutSaved) {
                Task { await store.finish() }
            }
        }
        .padding(.horizontal, Space.inset)
        .padding(.vertical, Space.s)
    }
}

/// Warm-up items ticked, such as 5/7, as a ring that fills.
private struct WarmupRing: View {
    let done: Int
    let total: Int
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            ZStack {
                Circle().stroke(.track, lineWidth: Sizes.ring)
                Circle()
                    .trim(from: 0, to: total > 0 ? Double(min(done, total)) / Double(total) : 0)
                    .stroke(.accent, style: StrokeStyle(lineWidth: Sizes.ring, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(done)/\(total)")
                    .typeStyle(TypeScale.micro)
                    .foregroundStyle(.ink)
            }
            .frame(width: Sizes.warmupRing, height: Sizes.warmupRing)
            .frame(width: Sizes.touch, height: Sizes.touch)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Warm-up, \(done) of \(total) done")
    }
}

/// The fixed bottom bar: the mascot and the rest bar while resting, then the
/// main button.
private struct SessionBottomBar: View {
    let store: SessionStore
    let words: SessionWords

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Sizes.restBarGap) {
            if let problem = store.problem {
                Text(problem)
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.warn)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let rest = store.rest {
                RestBar(store: store, rest: rest, words: words)
                    .id(rest.id)
                    .transition(restTransition)
            }
            mainButton
        }
        .padding(.horizontal, Space.inset)
        .padding(.bottom, Space.s)
        .background(.page)
        .animation(reduceMotion ? Motion.crossfade : (store.rest == nil ? Motion.sink : Motion.emerge), value: store.rest?.id)
    }

    /// `emerge` out of the main button, `sink` back into it; a crossfade with
    /// Reduce Motion on.
    private var restTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .offset(y: Motion.emergeOffset)
            .combined(with: .scale(scale: Motion.emergeScale, anchor: .bottom))
            .combined(with: .opacity)
    }

    @ViewBuilder
    private var mainButton: some View {
        switch store.mainAction {
        case .log(let position):
            if let slot = store.slot(position) {
                Button(words.logLabel(position, slot: slot)) { Task { await store.performMain() } }
                    .medallion(.main, .letter(slot.tag), trailing: .logSet)
            }
        case .save(let position):
            if let slot = store.slot(position) {
                Button(words.saveLabel(position, slot: slot)) { Task { await store.performMain() } }
                    .medallion(.main, .letter(slot.tag), trailing: .logSet)
            }
        case .next(let next):
            if let slot = store.slot(next) {
                let blockSize = store.slots.filter { $0.live.block == next.block }.count
                let letter = next.block == store.selected.block ? slot.tag : Workout.blockLetter(next.block)
                Button(words.nextLabel(to: next, from: store.selected, slot: slot, blockSize: blockSize)) {
                    Task { await store.performMain() }
                }
                .medallion(.main, .letter(letter))
            }
        case .finish:
            HoldButton("Hold to finish", kind: .main(.icon(.logSet)), haptic: .workoutSaved) {
                Task { await store.finish() }
            }
        }
    }
}

/// Sits on the keyboard in place of the bottom bar while a number is typed:
/// the number pad has no return key, and the band needs the room.
private struct TypingBar: View {
    let store: SessionStore
    let field: SessionStore.Field

    private var hint: String {
        switch field {
        case .weight, .dropWeight: "Weight in lb"
        case .count, .dropCount: "How many"
        }
    }

    var body: some View {
        HStack(spacing: Space.m) {
            Text(hint)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
            Spacer(minLength: Space.s)
            Button {
                store.commitTyping()
            } label: {
                Text("Done")
                    .typeStyle(TypeScale.callout.weighted(.bold))
                    .foregroundStyle(.inkOnFill)
                    .padding(.horizontal, Space.xl)
                    .frame(minHeight: Sizes.touch)
                    .background(.accent, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Space.inset)
        .padding(.vertical, Space.s)
        .background(.page)
    }
}

/// Asked once, as the first session starts: one line on why, then the
/// system's question.
private struct RestAlertQuestion: View {
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack(alignment: .bottom, spacing: Space.m) {
                MascotSlot(size: Sizes.mascotNote)
                Icon.rest.image()
                    .resizable()
                    .frame(width: Sizes.icon, height: Sizes.icon)
                    .foregroundStyle(.accentText)
                    .accessibilityHidden(true)
            }
            Text("A nudge when rest is up?")
                .typeStyle(TypeScale.title)
                .foregroundStyle(.ink)
            Text("With your phone in a pocket, BHealthy can tell you when it's time for the next set.")
                .typeStyle(TypeScale.body)
                .foregroundStyle(.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Button("Sounds good") {
                Task {
                    await RestAlert.requestPermission()
                    done()
                }
            }
            .medallion(.main, .icon(.rest))
            Button("Not now", action: done)
                .medallion(.secondary, .icon(.close))
        }
        .padding(Space.inset)
        .presentationDetents([.medium])
        .presentationBackground(.surface)
        .interactiveDismissDisabled()
    }
}
