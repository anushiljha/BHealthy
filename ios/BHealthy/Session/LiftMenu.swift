import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The lift's name with its cue and notes, then what you can change about it.
/// Only the rows that apply are there. Swapping and the history open from it.
struct LiftMenu: View {
    let flow: SessionFlow
    let slot: SessionSlot
    let words: SessionWords
    /// Closes the menu, then does what was picked, if anything.
    let close: ((() async -> Void)?) -> Void

    private enum Page: Hashable {
        case swap, history
    }

    @State private var pages: [Page] = []
    @State private var height = PresentationDetent.medium
    @State private var isAskingToFinish = false

    private var store: SessionStore { flow.store }

    var body: some View {
        NavigationStack(path: $pages) {
            Group {
                if isAskingToFinish {
                    FinishQuestion(
                        lifts: store.slots.filter { !$0.live.lift.isFinished }, words: words,
                        finish: { close { await flow.finish() } },
                        keepGoing: { close(nil) }
                    )
                } else {
                    menu
                }
            }
            .background(.surface)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .swap:
                    SwapPicker(flow: flow, slot: slot, words: words) { choice, keeping in
                        close { await flow.swap(slot, for: choice, keeping: keeping) }
                    }
                    .background(.surface)
                    .navigationBarTitleDisplayMode(.inline)
                case .history:
                    HistoryView(HistoryLink(exercise: slot.exercise, target: slot.live.target))
                }
            }
        }
        .presentationDetents([.medium, .large], selection: $height)
        .presentationBackground(.surface)
        .onChange(of: pages) { _, pages in
            // The climb needs the room.
            if pages.last == .history { height = .large }
        }
    }

    private var menu: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(slot.exercise.name)
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    ForEach([slot.cue, slot.exercise.notes].compactMap { $0 }, id: \.self) { line in
                        Text(line)
                            .typeStyle(TypeScale.callout)
                            .foregroundStyle(.inkSoft)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                // Switching is kept for the gym from now on, so it isn't offered on a past session.
                if let loadedWith = slot.live.loadedWith, slot.exercise.load == .total, loadedWith != .dumbbell,
                   !store.isPast {
                    control("Loads with") {
                        SegmentedSwitch(
                            "Loads with", selection: loadedWith, options: [.plates, .pin],
                            title: { $0 == .plates ? "Plates" : "A pin" },
                            onSelect: { load in Task { await store.switchLoad(load) } }
                        )
                    }
                }
                if store.showsWeight {
                    control("Weight step, lb") {
                        SegmentedSwitch(
                            "Weight step", selection: store.step(for: slot), options: SessionStore.stepChoices,
                            title: { pounds($0) },
                            onSelect: { step in Task { await store.setStep(step) } }
                        )
                    }
                }
                rows
            }
            .foregroundStyle(.ink)
            .padding(Space.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func control(_ name: String, @ViewBuilder _ control: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(name)
                .typeStyle(TypeScale.body)
                .accessibilityHidden(true)
            control()
        }
    }

    /// The lift can only make way while the card is for its next set, not while one
    /// is being changed.
    private var rows: some View {
        VStack(spacing: 0) {
            if slot.exercise.allowsDropSets, store.mode != .changing {
                MenuRow("Add a drop") {
                    store.addDrop()
                    close(nil)
                }
            }
            if !store.showsWeight {
                MenuRow("Add weight") {
                    store.addWeight()
                    close(nil)
                }
            }
            if store.mode == .logging {
                if store.canSwap(slot) {
                    MenuRow("Swap for another lift", opensMore: true) { pages = [.swap] }
                }
                if store.canPutOff {
                    MenuRow("Do it later", detail: "Comes back at the end") {
                        close { await flow.putOffLift() }
                    }
                }
                MenuRow(slot.live.sets.isEmpty ? "Skip today" : "Skip the rest") {
                    close { await flow.skipLift() }
                }
            }
            MenuRow("History", opensMore: true) { pages = [.history] }
            if store.live.loggedSetCount > 0, !store.isPast {
                MenuRow("Finish workout") { isAskingToFinish = true }
            }
        }
    }
}

/// One thing the menu does, under a hairline: words, and an arrow when it opens
/// something first.
private struct MenuRow: View {
    let title: String
    let detail: String?
    let opensMore: Bool
    let action: () -> Void

    init(_ title: String, detail: String? = nil, opensMore: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.opensMore = opensMore
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(title)
                        .typeStyle(TypeScale.body)
                    if let detail {
                        Text(detail)
                            .typeStyle(TypeScale.footnote)
                            .foregroundStyle(.inkSoft)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if opensMore {
                    Icon.more.image()
                        .resizable()
                        .frame(width: Space.l, height: Space.l)
                        .foregroundStyle(.inkSoft)
                        .accessibilityHidden(true)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.vertical, Space.s)
            .frame(minHeight: Sizes.secondaryButton)
            .hairlineAbove()
        }
        .buttonStyle(JellyButtonStyle())
    }
}

extension View {
    /// A hairline along the top, between the rows of a sheet.
    func hairlineAbove() -> some View {
        overlay(alignment: .top) {
            Rectangle().fill(.field).frame(height: 1)
        }
    }
}
