import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// One lift at a time (docs/specs/live-session.md): the top row, the scene with
/// its island, the set logged last, and the card you log on.
struct LiftView: View {
    let flow: SessionFlow
    let words: SessionWords

    @AppStorage("restAlertAsked") private var restAlertAsked = false
    @State private var isAskingForAlerts = false
    @State private var isMenuOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var store: SessionStore { flow.store }

    /// Where the strip's set is, while the strip shows: not while the card is
    /// changing a set or taking a number.
    private var lastSet: SetPosition? {
        store.mode == .logging && store.typing == nil ? store.lastLogged : nil
    }

    var body: some View {
        VStack(spacing: 0) {
            topRow
            VStack(spacing: -Radius.sheet) {
                LiftScene(flow: flow, words: words)
                    .frame(minHeight: Sizes.stageShortest, maxHeight: .infinity)
                    .overlay(alignment: .bottom) { restBar }
                if let lastSet, let set = store.loggedSet(lastSet), let slot = store.slot(lastSet) {
                    LastSetStrip(
                        set: set, slot: slot, result: store.result(of: set, at: lastSet), words: words,
                        open: { flow.change(lastSet) },
                        setRIR: { rir in Task { await store.setRIR(rir, at: lastSet) } }
                    )
                    .id(set.id)
                    .transition(.opacity)
                    .layoutPriority(2)
                }
                if let slot = store.openSlot {
                    SheetCard {
                        LiftCard(flow: flow, slot: slot, words: words, openMenu: { isMenuOpen = true })
                    }
                }
            }
            .animation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion), value: lastSet)
            .animation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion), value: store.typing)
        }
        .sheet(isPresented: $isMenuOpen) {
            if let slot = store.openSlot {
                LiftMenu(flow: flow, slot: slot, words: words, close: { isMenuOpen = false })
            }
        }
        .task {
            guard !restAlertAsked else { return }
            if await RestAlert.shouldAsk() {
                isAskingForAlerts = true
            } else {
                restAlertAsked = true
            }
        }
        .sheet(isPresented: $isAskingForAlerts) {
            RestAlertQuestion {
                restAlertAsked = true
                isAskingForAlerts = false
            }
        }
    }

    private var topRow: some View {
        HStack(spacing: 0) {
            SkyButton(.back, "The whole workout", action: flow.showList)
            LiftDots(slots: store.slots, here: store.openSlot?.number, showList: flow.showList)
                .frame(maxWidth: .infinity)
            SkyButton(.menu, "The lift's menu") { isMenuOpen = true }
                .disabled(store.typing != nil)
        }
        .padding(.horizontal, Space.s)
        .padding(.top, Space.s)
    }

    // MARK: Rest

    /// The rest bar over the foot of the scene, clear of the plants, until the sun
    /// takes the rest over.
    private var restBar: some View {
        ZStack {
            if let rest = store.rest, store.typing == nil {
                RestBar(store: store, rest: rest, words: words)
                    .id(rest.id)
                    .transition(restTransition)
            }
        }
        .padding(.horizontal, Space.inset)
        .padding(.bottom, Radius.sheet + Space.s)
        .animation(reduceMotion ? Motion.crossfade : (store.rest == nil ? Motion.sink : Motion.emerge), value: store.rest?.id)
    }

    /// `emerge` out of the card, `sink` back into it; a crossfade with Reduce
    /// Motion on.
    private var restTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .offset(y: Motion.emergeOffset)
            .combined(with: .scale(scale: Motion.emergeScale, anchor: .bottom))
            .combined(with: .opacity)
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
