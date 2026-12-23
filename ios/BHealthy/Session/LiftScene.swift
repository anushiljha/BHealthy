import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

extension SessionSlot {
    /// The lift's own island: a plant per logged set from the left, a stone per
    /// skipped one from the right, and soil for the ones to go.
    var patches: [IsleView.Patch] {
        let planned = max(live.plannedSets.high, live.sets.count)
        return FloatingIsle.spots(planned).enumerated().map { index, spot in
            let growth: IsleView.Growth = index < live.sets.count ? .plant(.forLift(number))
                : index >= planned - live.skippedSets ? .stone : .soil
            return IsleView.Patch(id: index, spot: spot, growth: growth)
        }
    }
}

/// The scene over the lift's card: its island in the middle with the cat on it,
/// the next lift and one left waiting in the sky, and the sun, which times the rest.
/// Tapping a small island goes there, and tapping a plant or a stone opens that set.
struct LiftScene: View {
    let flow: SessionFlow
    let words: SessionWords

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The lift whose island the cat has landed on. It only naps once it's there.
    @State private var landed: Int?

    private struct Shown: Identifiable {
        let id: String
        let place: LiftStage.Place
        let slot: SessionSlot
    }

    /// Islands keep who they are as they move, so they glide. With Reduce Motion
    /// each place has its own, so they fade.
    private func shown(on stage: LiftStage) -> [Shown] {
        flow.sceneLifts
            .filter { $0.place == .middle || (stage.hasRoom(for: $0.place) && !typeSize.isAccessibilitySize) }
            .map { place, slot in
                Shown(id: reduceMotion ? "\(place) \(slot.number)" : "\(slot.number)", place: place, slot: slot)
            }
    }

    var body: some View {
        GeometryReader { proxy in
            let stage = LiftStage(width: proxy.size.width, height: proxy.size.height)
            let shown = shown(on: stage)
            ZStack(alignment: .topLeading) {
                SkyView(sky: .sunset, parts: [.hills])
                // While a number is typed the sun steps aside, as the small islands do.
                if flow.store.typing == nil {
                    SunView(width: stage.sunWidth, rest: flow.store.rest, skip: flow.store.endRest)
                        .position(x: stage.sun.x, y: stage.sun.y)
                        .transition(.opacity)
                }
                ForEach(shown) { item in
                    isle(item, on: stage)
                        .transition(.opacity)
                }
                cat(on: stage, lift: shown.first?.slot.number)
                if let middle = shown.first(where: { $0.place == .middle }) {
                    sets(of: middle.slot, next: shown.first { $0.place == .next }?.slot, on: stage)
                }
                ForEach(shown.filter { $0.place != .middle }) { item in
                    skyButton(item, on: stage)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? Motion.crossfade : Motion.glide, value: shown.map(\.id))
            .animation(reduceMotion ? Motion.crossfade : Motion.glide, value: shown.map(\.place))
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: The islands

    private func isle(_ item: Shown, on stage: LiftStage) -> some View {
        let origin = stage.isleOrigin(item.place)
        let isCheered = flow.cheeredLift == item.slot.number
        // Drawn at full size and scaled, so it moves and shrinks as one drawing.
        return IsleView(
            patches: item.slot.patches, width: Sizes.stageIsle, fresh: isCheered ? item.slot.live.sets.count - 1 : nil
        )
        .scaleEffect(stage.isleWidth(item.place) / Sizes.stageIsle, anchor: .topLeading)
        .offset(x: origin.x, y: origin.y)
    }

    private func cat(on stage: LiftStage, lift: Int?) -> some View {
        let pose = pose(on: lift)
        let width = Sizes.stageCat * stage.scale
        let unit = width / Mascot.catUnits
        return Mascot(pose: pose, width: width)
            .modifier(Leap(island: reduceMotion ? nil : lift, feet: pose.anchorAtFeet))
            .offset(x: stage.feet.x - pose.feet.x * unit, y: stage.feet.y - pose.feet.y * unit)
            // Its Zs.
            .foregroundStyle(.skySoft)
            .allowsHitTesting(false)
            .task(id: lift) {
                if landed != nil, !reduceMotion { try? await Task.sleep(for: .seconds(Motion.glideDuration)) }
                if !Task.isCancelled { landed = lift }
            }
    }

    /// The cat cheers a new plant, and naps until the rest is fine to end.
    private func pose(on lift: Int?) -> Mascot.Pose {
        if flow.cheeredLift != nil { return .cheering }
        return flow.store.rest?.phase == .resting && landed == lift ? .asleep : .idle
    }

    // MARK: What you can tap

    /// The plants and stones as one place to tap, which takes the nearest: they
    /// stand closer together than a finger is wide.
    private func sets(of slot: SessionSlot, next: SessionSlot?, on stage: LiftStage) -> some View {
        let origin = stage.isleOrigin(.middle)
        let unit = stage.isleWidth(.middle) / FloatingIsle.width
        let patches = slot.patches.filter { $0.growth != .soil }
        let left = 95.0
        let above = LiftStage.plantsRise
        return Color.clear
            .frame(width: (FloatingIsle.width - left) * unit, height: (above + 66) * unit)
            .contentShape(Rectangle())
            .onTapGesture { touch in
                let x = Double(touch.x) / unit + left
                let y = Double(touch.y) / unit - above
                let nearest = patches.min { away($0, x: x, y: y) < away($1, x: x, y: y) }
                if let nearest, away(nearest, x: x, y: y) < 44 { open(nearest, of: slot) }
            }
            .accessibilityLabel(words.scene(slot, next: next))
            .accessibilityChildren {
                HStack {
                    ForEach(patches) { patch in
                        Button(spoken(patch, of: slot)) { open(patch, of: slot) }
                    }
                }
            }
            .offset(x: origin.x + left * unit, y: origin.y - above * unit)
            // While a number is typed the card is the only thing to tap.
            .allowsHitTesting(flow.store.typing == nil)
    }

    /// From a touch to the middle of a plant, in the island's units.
    private func away(_ patch: IsleView.Patch, x: Double, y: Double) -> Double {
        let middle = patch.spot.y - (patch.growth == .stone ? 0 : 24 * patch.spot.scale)
        return ((patch.spot.x - x) * (patch.spot.x - x) + (middle - y) * (middle - y)).squareRoot()
    }

    private func open(_ patch: IsleView.Patch, of slot: SessionSlot) {
        if patch.growth == .stone {
            flow.takeBack(patch.id + 1, of: slot)
        } else {
            flow.change(SetPosition(block: slot.live.block, slot: slot.live.slot, set: patch.id + 1))
        }
    }

    private func spoken(_ patch: IsleView.Patch, of slot: SessionSlot) -> String {
        guard patch.id < slot.live.sets.count else { return "Set \(patch.id + 1), skipped, log it after all" }
        return words.spoken(slot.live.sets[patch.id], slot: slot)
    }

    private func skyButton(_ item: Shown, on stage: LiftStage) -> some View {
        let area = stage.button(item.place)
        return Button {
            Task { await flow.hop(to: item.slot) }
        } label: {
            VStack(spacing: 0) {
                Text(item.slot.exercise.name)
                    .typeStyle(TypeScale.footnote.weighted(.heavy))
                    .foregroundStyle(.ink)
                Text(words.skyLine(item.slot, isNext: item.place == .next))
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.skySoft)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(width: area.width, height: area.height, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: area.x, y: area.y)
        .accessibilityHint("Goes to this lift")
    }
}

private extension Mascot.Pose {
    /// Its feet as a fraction of its canvas, to squash toward.
    var anchorAtFeet: UnitPoint {
        UnitPoint(x: feet.x / canvas.width, y: feet.y / canvas.height)
    }
}

/// The cat's leap to the next island, while the islands glide under it. Nil keeps
/// it on the ground, for Reduce Motion.
private struct Leap: ViewModifier {
    let island: Int?
    let feet: UnitPoint

    nonisolated struct Pose {
        var height = 0.0
        var wide = 1.0
        var tall = 1.0
    }

    func body(content: Content) -> some View {
        let time = Motion.glideDuration
        let feet = feet
        content
            .keyframeAnimator(initialValue: Pose(), trigger: island) { cat, pose in
                cat
                    .scaleEffect(x: pose.wide, y: pose.tall, anchor: feet)
                    .offset(y: -pose.height)
            } keyframes: { _ in
                KeyframeTrack(\.height) {
                    CubicKeyframe(0, duration: 0.1 * time)
                    CubicKeyframe(Motion.leapHeight, duration: 0.35 * time)
                    CubicKeyframe(0, duration: 0.35 * time)
                    CubicKeyframe(0, duration: 0.2 * time)
                }
                KeyframeTrack(\.wide) {
                    CubicKeyframe(1.05, duration: 0.1 * time)
                    CubicKeyframe(0.97, duration: 0.35 * time)
                    CubicKeyframe(1.06, duration: 0.4 * time)
                    CubicKeyframe(1, duration: 0.15 * time)
                }
                KeyframeTrack(\.tall) {
                    CubicKeyframe(0.94, duration: 0.1 * time)
                    CubicKeyframe(1.04, duration: 0.35 * time)
                    CubicKeyframe(0.93, duration: 0.4 * time)
                    CubicKeyframe(1, duration: 0.15 * time)
                }
            }
    }
}
