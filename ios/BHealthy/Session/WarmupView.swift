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
    /// As tall as the card's content, once it's known.
    @State private var cardHeight: CGFloat?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    flow.showList()
                } label: {
                    Icon.back.image()
                        .resizable()
                        .frame(width: Sizes.icon, height: Sizes.icon)
                        .foregroundStyle(.ink)
                        .frame(width: Sizes.touch, height: Sizes.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("The whole workout")
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.s)
            .padding(.top, Space.s)
            VStack(spacing: -Radius.sheet) {
                SessionStage(patches: patches, fresh: isLighterSet ? nil : fresh, pose: isCheering ? .cheering : .idle)
                    .frame(minHeight: Sizes.stageShortest, maxHeight: .infinity)
                card
            }
        }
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
        return FloatingIsle.spots(lead.live.plannedSets.high).enumerated().map { index, spot in
            IsleView.Patch(id: index, spot: spot, growth: .soil)
        }
    }

    // MARK: The card

    private var card: some View {
        // As tall as what's on it, and scrolls only where large text doesn't fit.
        ScrollView {
            cardContent
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    cardHeight = height
                }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: cardHeight)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: Radius.sheet, topTrailingRadius: Radius.sheet, style: .continuous)
                .fill(.sheet)
                .ignoresSafeArea(edges: .bottom)
        }
        .layoutPriority(1)
    }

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
        .foregroundStyle(.ink)
        .padding(.horizontal, Space.inset)
        .padding(.top, Space.s)
        .padding(.bottom, Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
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
        VStack(alignment: .leading, spacing: 0) {
            Text("\(pounds(set.weight)) × \(set.reps)")
                .typeStyle(TypeScale.number)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(words.weightCaption(set.weight, slot: lead))
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
        }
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

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let colors = SkyToken.sunset.colors(in: colorScheme == .dark ? .dark : .light)
        GeometryReader { proxy in
            let scale = min(1, proxy.size.height / Sizes.stage)
            ZStack(alignment: .bottom) {
                SkyView(sky: .sunset, parts: [.hills])
                IsleView(
                    patches: patches, width: Sizes.stageIsle * scale, fresh: fresh,
                    cat: pose, catWidth: Sizes.stageCat * scale
                )
                // The tip sits behind the card.
                .offset(y: Space.s)
            }
            .overlay(alignment: .top) {
                Circle()
                    .fill(Color(colors.sun))
                    .frame(width: Sizes.sunResting, height: Sizes.sunResting)
                    .background { halo(colors.halo, by: Space.m) }
                    .background { halo(colors.halo, by: Space.xl) }
            }
        }
        .accessibilityHidden(true)
    }

    private func halo(_ color: RGBA, by points: Double) -> some View {
        Circle().fill(Color(color)).padding(-points)
    }
}
