import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// What opens a past session: its number in the database.
nonisolated struct PastSessionLink: Hashable {
    let id: Int64
}

/// A finished session, opened from the Train tab or from Today once it's done: the
/// whole-workout list with its plants grown. A set opens on its card, so a mistyped
/// weight can be fixed, and a fix saves at once.
struct PastSessionView: View {
    let link: PastSessionLink

    @Environment(TodayStore.self) private var today
    @Environment(TrainStore.self) private var train
    @Environment(\.dismiss) private var dismiss
    @State private var flow: SessionFlow?
    /// The lift whose sets show, by its number in the workout. Kept here, so it's
    /// still open when you're back from fixing one of them.
    @State private var opened: Int?

    init(_ link: PastSessionLink) {
        self.link = link
    }

    var body: some View {
        ZStack {
            SkyView(sky: .sunset, parts: [.gradient])
                .ignoresSafeArea()
            if let flow {
                let words = SessionWords(program: flow.store.program)
                if flow.screen == .lift {
                    LiftView(flow: flow, words: words)
                        .transition(.opacity)
                } else {
                    PastSessionList(flow: flow, words: words, opened: $opened, back: { dismiss() }, delete: delete)
                        .transition(.opacity)
                }
            } else if let problem = train.problem {
                VStack(alignment: .leading, spacing: Space.l) {
                    SkyButton(.back, "Back") { dismiss() }
                    Text(problem)
                        .typeStyle(TypeScale.body)
                        .padding(.horizontal, Space.inset)
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .swipesBack { dismiss() }
            }
        }
        .foregroundStyle(.ink)
        .animation(Motion.crossfade, value: flow?.screen)
        .toolbarVisibility(.hidden, for: .navigationBar, .tabBar)
        .task {
            guard flow == nil, let store = await train.open(link.id) else { return }
            flow = SessionFlow(store: store)
        }
        .onChange(of: flow?.store.live) { before, _ in
            // Every later suggestion follows from the corrected history.
            if before != nil { Task { await today.refresh() } }
        }
        .onChange(of: flow?.store.steps) { before, _ in
            if before != nil { Task { await today.refresh() } }
        }
    }

    private func delete() {
        Task {
            if await train.delete(link.id) { dismiss() }
        }
    }
}

/// The whole workout as it was done: the live session's islands and rows, finished.
private struct PastSessionList: View {
    let flow: SessionFlow
    let words: SessionWords
    @Binding var opened: Int?
    let back: () -> Void
    let delete: () -> Void

    @Environment(TrainStore.self) private var train
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var store: SessionStore { flow.store }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let blocks = store.blocks
                    ForEach(blocks, id: \.first?.live.block) { slots in
                        IsleRow(
                            patches: slots.blockPatches, isFirst: slots.first?.number == blocks.first?.first?.number,
                            isLast: slots.last?.number == blocks.last?.last?.number
                        ) {
                            ForEach(slots, id: \.number) { slot in
                                if slot.number != slots.first?.number {
                                    Rectangle().fill(.trail).frame(height: 1)
                                }
                                LiftRow(
                                    slot: slot, words: words, state: slot.live.lift.state, isPast: true,
                                    isOpen: opened == slot.number,
                                    toggle: { toggle(slot) }, act: { act($0, on: slot) }
                                )
                            }
                        }
                    }
                    foot
                }
                .padding(.horizontal, Space.inset)
                .padding(.vertical, Space.l)
            }
            .scrollIndicators(.hidden)
            .fadedEdges(overButton: false)
        }
        .swipesBack(back)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: Space.xs) {
            SkyButton(.back, "Back", action: back)
            VStack(alignment: .leading, spacing: 0) {
                Text(words.workoutName(store.live.workout))
                    .typeStyle(TypeScale.display)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                Text(words.pastLine(store.live))
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.skySoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, Space.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, Space.s)
        .padding(.trailing, Space.inset)
        .padding(.top, Space.s)
    }

    private var foot: some View {
        VStack(spacing: Space.s) {
            if let problem = train.problem ?? store.problem {
                Text(problem)
                    .typeStyle(TypeScale.footnote)
            }
            HoldButton("Delete session", kind: .compact, action: delete)
            Text("Hold it down. It can be put back for 30 days.")
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.skySoft)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, Space.xxl)
        .padding(.bottom, Space.l)
    }

    private func toggle(_ slot: SessionSlot) {
        withAnimation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion)) {
            opened = opened == slot.number ? nil : slot.number
        }
    }

    private func act(_ choice: LiftRow.Choice, on slot: SessionSlot) {
        guard case .change(let set) = choice else { return }
        flow.change(SetPosition(block: slot.live.block, slot: slot.live.slot, set: set))
    }
}
