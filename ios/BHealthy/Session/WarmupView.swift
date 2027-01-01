import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The warm-up, one move at a time on its own island, then the lighter sets of
/// the lift it leads to on that lift's island. Nothing here is logged.
struct WarmupView: View {
    let flow: SessionFlow
    let words: SessionWords

    /// The move just done, whose sprout grows while the cat cheers.
    @State private var fresh: Int?
    @State private var cheers = 0
    @State private var isCheering = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                SkyButton(.back, "The whole workout", action: flow.showList)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.s)
            .padding(.top, Space.s)
            VStack(spacing: -Radius.sheet) {
                SessionStage(patches: patches, fresh: isLighterSet ? nil : fresh, pose: isCheering ? .cheering : .idle)
                    .frame(minHeight: Sizes.stageShortest, maxHeight: .infinity)
                SheetCard { cardContent }
            }
        }
        .swipesBack(flow.showList)
        .task(id: cheers) {
            guard cheers > 0 else { return }
            isCheering = true
            try? await Task.sleep(for: .seconds(Motion.growDuration))
            if !Task.isCancelled { isCheering = false }
        }
    }

    // MARK: The island

    private var isLighterSet: Bool {
        if case .lighterSet = flow.warmupStep { return true }
        return false
    }

    private var patches: [IsleView.Patch] {
        guard isLighterSet, let lead = flow.lead else { return flow.run.patches }
        return lead.patches
    }

    // MARK: The card

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            switch flow.warmupStep {
            case .move(let index):
                if let item = store.warmup?.items[index] { move(item, index: index) }
            case .lighterSet(let index):
                if let lead = flow.lead { lighterSet(flow.lighterSets[index], index: index, lead: lead) }
            case nil:
                EmptyView()
            }
        }
    }

    private var store: SessionStore { flow.store }

    @ViewBuilder
    private func move(_ item: WarmupItem, index: Int) -> some View {
        head("Warm-up, \(index + 1) of \(flow.run.moves)", skipLabel: "Skip this move")
        Text(item.name)
            .typeStyle(TypeScale.title)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        if let dose = item.dose {
            Text(dose)
                .typeStyle(TypeScale.numberTyping)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
        }
        // Two lines' room even when the cue is short, so the card holds still.
        Text(item.cue ?? "")
            .typeStyle(TypeScale.callout)
            .foregroundStyle(.inkSoft)
            .lineLimit(2, reservesSpace: true)
        Button("Done") {
            fresh = index
            cheers += 1
            Task { await flow.pass(done: true) }
        }
        .medallion(.main, .letter("\(index + 1)"), trailing: .logSet)
        Button {
            Task { await flow.skipWarmup() }
        } label: {
            Text("Skip the whole warm-up")
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .frame(maxWidth: .infinity, minHeight: Sizes.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func lighterSet(_ set: RampSet, index: Int, lead: SessionSlot) -> some View {
        head("Warm-up set \(index + 1) of \(flow.lighterSets.count)", skipLabel: "Skip this warm-up set")
        Text(lead.exercise.name)
            .typeStyle(TypeScale.title)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        // The lift's own drawings, to load by rather than to change.
        HStack(alignment: .top, spacing: Space.s) {
            WeightControl(
                weight: .constant(set.weight), step: store.step(for: lead), drawing: WeightDrawing(lead),
                caption: { words.weightCaption($0, slot: lead) }, opening: index, edit: {}
            )
            .frame(maxWidth: .infinity)
            RepsControl(
                count: .constant(set.reps), target: Target(.reps, IntRange(set.reps)), caption: "reps",
                isAlone: false, edit: {}
            )
            .id(index)
            .frame(maxWidth: .infinity)
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(pounds(set.weight)) \(words.weightCaption(set.weight, slot: lead)), \(counted(set.reps, "rep", "reps"))"
        )
        Button("Warm-up set done") {
            cheers += 1
            Task { await flow.pass(done: true) }
        }
        .medallion(.main, .letter(lead.tag), trailing: .logSet)
        .padding(.top, Space.s)
        .padding(.bottom, Space.l)
    }

    private func head(_ line: String, skipLabel: String) -> some View {
        HStack {
            Text(line)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
            Spacer(minLength: Space.s)
            Button {
                Task { await flow.pass(done: false) }
            } label: {
                Text("Skip")
                    .typeStyle(TypeScale.body)
                    .frame(minWidth: Sizes.touch, minHeight: Sizes.touch, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(skipLabel)
        }
    }
}

/// The scene over the card: the hills, a small sun and the island you're on,
/// which gives up size where there's little room.
struct SessionStage: View {
    let patches: [IsleView.Patch]
    var fresh: Int?
    let pose: Mascot.Pose

    var body: some View {
        GeometryReader { proxy in
            let stage = LiftStage(width: proxy.size.width, height: proxy.size.height)
            ZStack(alignment: .bottom) {
                SkyView(sky: .sunset, parts: [.hills])
                SunView(width: stage.sunWidth)
                    .position(x: stage.sun.x, y: stage.sun.y)
                IsleView(
                    patches: patches, width: stage.isleWidth(.middle), fresh: fresh,
                    cat: pose, catWidth: Sizes.stageCat * stage.scale
                )
                // The tip sits behind the card.
                .offset(y: Space.s)
            }
        }
        .accessibilityHidden(true)
    }
}
