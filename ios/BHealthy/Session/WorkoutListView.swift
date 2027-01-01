import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The whole workout: the warm-up's island, then one per block with its lifts
/// beside it. Start opens it every time, and it's one tap back from a lift.
struct WorkoutListView: View {
    let flow: SessionFlow
    let words: SessionWords
    /// Moves the session to the next gym. Nil when the plan has only one.
    var switchGym: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The lift whose choices show, by its number in the workout.
    @State private var opened: Int?
    @State private var isAskingToFinish = false
    @State private var swapping: Swapping?

    /// The lift the swap sheet is open for.
    private struct Swapping: Identifiable {
        let slot: SessionSlot
        var id: Int { slot.number }
    }

    private var store: SessionStore { flow.store }
    private var setsDone: Int { store.live.loggedSetCount }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                path
                    .padding(.horizontal, Space.inset)
                    .padding(.vertical, Space.l)
            }
            .scrollIndicators(.hidden)
            .fadedEdges()
            footer
        }
        .foregroundStyle(.ink)
        .swipesBack(leave)
        .sheet(isPresented: $isAskingToFinish) {
            FinishQuestion(
                lifts: store.slots.filter { !$0.live.lift.isFinished }, words: words,
                finish: {
                    isAskingToFinish = false
                    Task { await flow.finish() }
                },
                keepGoing: { isAskingToFinish = false }
            )
            .presentationDetents([.medium, .large])
            .presentationBackground(.surface)
        }
        .sheet(item: $swapping) { swapping in
            SwapPicker(flow: flow, slot: swapping.slot, words: words) { choice, keeping in
                self.swapping = nil
                Task { await flow.swap(swapping.slot, for: choice, keeping: keeping) }
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(.surface)
        }
    }

    private func leave() {
        Task { await store.leave() }
    }

    // MARK: The header

    private var header: some View {
        HStack(alignment: .top, spacing: Space.xs) {
            Button(action: leave) {
                Icon.back.image()
                    .resizable()
                    .frame(width: Sizes.icon, height: Sizes.icon)
                    .frame(width: Sizes.touch, height: Sizes.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            .accessibilityHint(setsDone > 0 ? "The session stays open" : "Nothing is saved")

            VStack(alignment: .leading, spacing: 0) {
                Text(flow.lead == nil && setsDone > 0 ? "That's the lot" : words.workoutName(store.live.workout))
                    .typeStyle(TypeScale.display)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                headerLine
            }
            .padding(.top, Space.xs)
            .frame(maxWidth: .infinity, alignment: .leading)

            if setsDone > 0 && flow.lead != nil {
                Button {
                    isAskingToFinish = true
                } label: {
                    Text("Finish")
                        .typeStyle(TypeScale.body)
                        .padding(.horizontal, Space.s)
                        .frame(minHeight: Sizes.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, Space.s)
        .padding(.trailing, Space.m)
        .padding(.top, Space.s)
    }

    @ViewBuilder
    private var headerLine: some View {
        if setsDone > 0 {
            Text("\(counted(setsDone, "set", "sets")) done\(earlierDay.map { ", \($0)" } ?? "")")
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.skySoft)
        } else {
            HStack(spacing: Space.m) {
                let gym = words.gymName(store.live.gym)
                if let switchGym, !store.isStarted {
                    Button(action: switchGym) {
                        HStack(spacing: Space.xs) {
                            Text(gym)
                                .typeStyle(TypeScale.body)
                            Icon.switchTarget.image()
                                .resizable()
                                .frame(width: Space.l, height: Space.l)
                        }
                        .frame(minHeight: Sizes.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("At \(gym)")
                    .accessibilityHint("Switches the gym for \(store.isAddedLater ? "this workout" : "today")")
                } else {
                    Text(gym)
                        .typeStyle(TypeScale.body)
                        .frame(minHeight: Sizes.touch)
                }
                if let earlierDay {
                    Text(earlierDay)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.skySoft)
                } else if let minutes = store.workout?.minutes {
                    Text("\(minutes) min")
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.skySoft)
                }
            }
        }
    }

    /// "Tue, Dec 22", on a workout being added for that day.
    private var earlierDay: String? {
        store.isAddedLater ? TodayWords.date(store.live.day) : nil
    }

    // MARK: The path

    /// Where the cat stands: the warm-up's island, or a block's.
    private enum Place: Equatable {
        case warmup
        case block(Int)
    }

    private var here: Place? {
        if store.warmup != nil && flow.warmupStep != nil { return .warmup }
        return (flow.lead ?? store.slots.last).map { Place.block($0.live.block) }
    }

    private var catPose: Mascot.Pose {
        flow.lead == nil && setsDone > 0 ? .cheering : .idle
    }

    private var path: some View {
        VStack(alignment: .leading, spacing: 0) {
            let blocks = store.blocks
            if let warmup = store.warmup {
                IsleRow(
                    patches: flow.run.patches, cat: here == .warmup ? catPose : nil,
                    isFirst: true, isLast: blocks.isEmpty
                ) {
                    warmupRow(warmup)
                }
            }
            ForEach(blocks, id: \.first?.live.block) { slots in
                IsleRow(
                    patches: slots.blockPatches,
                    cat: here == slots.first.map { Place.block($0.live.block) } ? catPose : nil,
                    isFirst: store.warmup == nil && slots.first?.number == 0,
                    isLast: slots.last?.number == store.slots.last?.number
                ) {
                    ForEach(slots, id: \.number) { slot in
                        if slot.number != slots.first?.number {
                            Rectangle().fill(.trail).frame(height: 1)
                        }
                        LiftRow(
                            slot: slot, words: words, state: slot.state(isHere: slot.number == flow.lead?.number),
                            canSwap: store.canSwap(slot), isStarted: store.isStarted, isOpen: opened == slot.number,
                            toggle: { toggle(slot) }, act: { act($0, on: slot) }
                        )
                    }
                }
            }
            if let finisher = store.workout?.finisher {
                Text("To finish: \(finisher)")
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.skySoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.l)
            }
        }
    }

    @ViewBuilder
    private func warmupRow(_ warmup: Warmup) -> some View {
        let step = flow.warmupStep
        let label = RowLabel(name: "Warm-up", isOpen: false, hasMore: step != nil) {
            Text(words.warmupLine(warmup, run: flow.run, step: step, lighterSets: flow.lighterSets.count))
                .typeStyle(TypeScale.footnote)
        }
        if step == nil {
            label.accessibilityElement(children: .combine)
        } else {
            Button {
                Task { await flow.openWarmup() }
            } label: {
                label
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: A lift's choices

    private func toggle(_ slot: SessionSlot) {
        withAnimation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion)) {
            opened = opened == slot.number ? nil : slot.number
        }
    }

    private func act(_ choice: LiftRow.Choice, on slot: SessionSlot) {
        toggle(slot)
        if choice == .swap {
            swapping = Swapping(slot: slot)
            return
        }
        Task {
            switch choice {
            case .swap: break
            case .go: await flow.go(to: slot)
            case .skip: await store.skip(slot)
            case .putBack: await store.putBack(slot)
            case .change(let set):
                flow.change(SetPosition(block: slot.live.block, slot: slot.live.slot, set: set))
            }
        }
    }

    // MARK: The footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            if let problem = store.problem {
                Text(problem)
                    .typeStyle(TypeScale.footnote)
            }
            mainButton
        }
        .padding(.horizontal, Space.inset)
        .padding(.bottom, Space.s)
    }

    @ViewBuilder
    private var mainButton: some View {
        if let lead = flow.lead {
            if store.warmup != nil && flow.warmupStep != nil {
                Button(flow.run.isStarted ? "Back to the warm-up" : "Start with the warm-up") {
                    Task { await flow.carryOn() }
                }
                .medallion(.main, .icon(.rest))
            } else {
                Button("\(store.isStarted ? "Back to" : "Start with") \(lead.exercise.nameInSentence)") {
                    Task { await flow.carryOn() }
                }
                .medallion(.main, .letter(lead.tag))
            }
        } else if setsDone > 0 {
            Button("Finish workout") {
                Task { await flow.finish() }
            }
            .medallion(.main, .icon(.logSet))
        } else {
            // Every lift is skipped, so there's nothing to save.
            Button("Leave it for today") {
                Task { await flow.finish() }
            }
            .medallion(.main, .icon(.close))
        }
    }
}

extension View {
    /// Rows fade out under a header, and over a button if there is one, instead of
    /// being cut. Without one they run on to the bottom of the screen.
    func fadedEdges(overButton: Bool = true) -> some View {
        mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: Space.s)
                Rectangle()
                    .ignoresSafeArea(edges: overButton ? [] : .bottom)
                if overButton {
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: Space.xl)
                }
            }
        }
    }
}

extension [SessionSlot] {
    /// The plants a block's lifts have grown, a row per lift.
    var blockPatches: [IsleView.Patch] {
        zip(self, FloatingIsle.rows(map(\.live.plannedSets.high))).flatMap { slot, spots in
            zip(spots, slot.live.sets).map { spot, set in
                IsleView.Patch(
                    id: slot.number * 100 + set.number, spot: spot, growth: .plant(.forLift(slot.number))
                )
            }
        }
    }
}

extension WarmupRun {
    /// The warm-up's island: a sprout for each move done, a stone for each passed
    /// over, and soil for the ones to go.
    var patches: [IsleView.Patch] {
        FloatingIsle.spots(moves).enumerated().map { index, spot in
            let isOver = index < passed.count || movesLeft == 0
            let isDone = index < passed.count && passed[index]
            return IsleView.Patch(id: index, spot: spot, growth: isDone ? .plant(.sprout) : isOver ? .stone : .soil)
        }
    }
}

// MARK: - Rows

/// An island on the trail with its lines beside it. At the accessibility text
/// sizes the lines go under the island, for their full width.
struct IsleRow<Lines: View>: View {
    let patches: [IsleView.Patch]
    var cat: Mascot.Pose?
    let isFirst: Bool
    let isLast: Bool
    @ViewBuilder let lines: Lines

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Space.s) {
                isle
                VStack(alignment: .leading, spacing: 0) { lines }
            }
            .padding(.top, cat == nil ? Space.l : Space.xxxl)
        } else {
            HStack(spacing: Space.m) {
                isle
                    .frame(maxHeight: .infinity)
                    .background { trail }
                VStack(alignment: .leading, spacing: 0) { lines }
                    .frame(maxWidth: .infinity, minHeight: Sizes.listRow, alignment: .leading)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var isle: some View {
        IsleView(patches: patches, width: Sizes.listIsle, cat: cat)
    }

    /// Dots from the row above and on to the row below, behind the island.
    private var trail: some View {
        VStack(spacing: 0) {
            TrailDots().opacity(isFirst ? 0 : 1)
            TrailDots().opacity(isLast ? 0 : 1)
        }
        .foregroundStyle(.trail)
        .accessibilityHidden(true)
    }
}

/// Round dots down the middle of the space it's given.
private struct TrailDots: View {
    var body: some View {
        TrailLine()
            .stroke(style: StrokeStyle(lineWidth: Sizes.trailDot, lineCap: .round, dash: [0, Sizes.trailGap]))
    }
}

nonisolated private struct TrailLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}

/// A row's name over its line, with an arrow that turns when its choices show.
private struct RowLabel<Line: View>: View {
    let name: String
    var isStruck = false
    let isOpen: Bool
    var hasMore = true
    @ViewBuilder let line: Line

    var body: some View {
        HStack(spacing: Space.s) {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(name)
                    .strikethrough(isStruck)
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(isStruck ? .skySoft : .ink)
                line
                    .foregroundStyle(.skySoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if hasMore {
                Icon.more.image()
                    .resizable()
                    .frame(width: Space.l, height: Space.l)
                    .foregroundStyle(.skySoft)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .accessibilityHidden(true)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(.vertical, Space.s)
        .frame(minHeight: Sizes.touch)
        .contentShape(Rectangle())
    }
}

/// One lift: its name and how far it is, and its choices once it's tapped.
struct LiftRow: View {
    enum Choice: Hashable {
        case go, swap, skip, putBack
        case change(set: Int)
    }

    let slot: SessionSlot
    let words: SessionWords
    let state: SessionLift.State
    var canSwap = false
    var isStarted = true
    /// In a finished session, where a lift can't be gone to any more.
    var isPast = false
    let isOpen: Bool
    let toggle: () -> Void
    let act: (Choice) -> Void

    private static let standsOut = TypeScale.footnote.weighted(.heavy)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if choices.isEmpty {
                label
                    .accessibilityElement(children: .combine)
            } else {
                Button(action: toggle) { label }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(isOpen ? "Hides its choices" : "Shows its choices")
            }
            if isOpen {
                choiceButtons
                    .transition(.opacity)
            }
        }
    }

    private var label: some View {
        RowLabel(name: slot.exercise.name, isStruck: state == .skipped, isOpen: isOpen, hasMore: !choices.isEmpty) {
            if isPast { pastLine } else { line }
        }
    }

    private var pastLine: some View {
        Text(!slot.live.sets.isEmpty ? words.logged(slot) : state == .skipped ? "Skipped" : "Not done")
            .typeStyle(TypeScale.footnote)
    }

    @ViewBuilder
    private var line: some View {
        switch state {
        case .toDo:
            Text(words.plan(slot)).typeStyle(TypeScale.footnote)
        case .halfDone(let setsLeft):
            Text(words.setsLeft(setsLeft)).typeStyle(Self.standsOut).foregroundStyle(.ink)
        case .putOff:
            HStack(spacing: Space.xs) {
                Text("Later").typeStyle(Self.standsOut).foregroundStyle(.ink)
                Text(words.plan(slot)).typeStyle(TypeScale.footnote)
            }
        case .finished:
            Text(words.logged(slot)).typeStyle(TypeScale.footnote)
        case .skipped:
            Text("Skipped today").typeStyle(TypeScale.footnote)
        }
    }

    private var choices: [Choice] {
        let changes = slot.live.sets.map { Choice.change(set: $0.number) }
        guard !isPast else { return changes }
        switch state {
        case .toDo, .halfDone, .putOff:
            return canSwap ? [.go, .swap, .skip] : [.go, .skip]
        case .skipped:
            return [.putBack]
        case .finished:
            return slot.live.skippedSets > 0 ? changes + [.putBack] : changes
        }
    }

    private func title(_ choice: Choice) -> String {
        let hasSets = !slot.live.sets.isEmpty
        return switch choice {
        case .go: isStarted ? "Go here" : "Start here"
        case .swap: "Swap"
        case .skip: hasSets ? "Skip the rest" : "Skip today"
        case .putBack: hasSets ? "Put the rest back" : "Put it back"
        case .change(let set): "Change set \(set)"
        }
    }

    /// On one line where they fit, or else in columns.
    private var choiceButtons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.l) { eachChoice }
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: Sizes.listChoice), alignment: .leading)],
                alignment: .leading, spacing: 0
            ) { eachChoice }
        }
    }

    private var eachChoice: some View {
        ForEach(choices, id: \.self) { choice in
            Button {
                act(choice)
            } label: {
                Text(title(choice))
                    .underline(choice == .go)
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(choice == .go ? .ink : .skySoft)
                    .frame(minHeight: Sizes.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title(choice)), \(slot.exercise.name)")
        }
    }
}

// MARK: - Finish

/// Asked when lifts are left: what isn't done, then the two ways on.
struct FinishQuestion: View {
    let lifts: [SessionSlot]
    let words: SessionWords
    let finish: () -> Void
    let keepGoing: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Finish here?")
                    .typeStyle(TypeScale.title)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Not done yet:")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                    ForEach(lifts, id: \.number) { slot in
                        Text("\(slot.exercise.name), \(words.setsLeft(slot.live.lift.setsLeft))")
                            .typeStyle(TypeScale.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button("Finish workout", action: finish)
                    .medallion(.main, .icon(.logSet))
                Button("Keep going", action: keepGoing)
                    .medallion(.secondary, .icon(.next))
            }
            .foregroundStyle(.ink)
            .padding(Space.inset)
        }
    }
}
