import DesignSystem
import DesignTokens
import SwiftUI

/// The cat on her step. A cold start's launch brings a cat of its own, which
/// lands exactly here; this one takes over then, so its wave and its blinks
/// start on the step. She can be petted (docs/specs/easter-eggs.md).
struct SceneCat: View {
    let pose: Mascot.Pose
    var isCrowned = false

    @Environment(LaunchState.self) private var launch: LaunchState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var petting = Petting()
    @State private var isUnderFinger = false
    @State private var taps = 0

    var body: some View {
        let scale = Sizes.sceneCat / Mascot.catUnits
        ZStack {
            if reduceMotion || launch?.isPlaying != true {
                // In a stack of its own, so only a roll plays the roll.
                ZStack {
                    if petting.mood == .onHerBack {
                        Mascot(pose: .belly, width: Sizes.sceneCat)
                            .transition(roll(from: Motion.rollDegrees))
                    } else {
                        cat.transition(roll(from: -Motion.rollDegrees))
                    }
                }
                .animation(reduceMotion ? Motion.crossfade : Motion.roll, value: petting.mood)
            }
        }
        .frame(width: pose.canvas.width * scale, height: pose.canvas.height * scale)
        .modifier(Curious(
            attention: taps, isAwake: pose.hasOpenEyes && !isUnderFinger && petting.mood == .still, feet: Rolled.feet
        ))
        .contentShape(CatOutline(isLying: pose == .asleep || petting.mood == .onHerBack))
        .onTapGesture { taps += 1 }
        .gesture(StrokeGesture { distance in
            isUnderFinger = true
            petting.stroke(distance, canRoll: pose != .umbrella)
        } ended: {
            isUnderFinger = false
        })
        .task(id: isUnderFinger) {
            guard !isUnderFinger, (try? await Task.sleep(for: .seconds(Petting.linger))) != nil else { return }
            petting.rest()
        }
        .onChange(of: petting.mood) { _, mood in Haptics.purr(mood != .still) }
        // A finished workout gives her something else to do.
        .onChange(of: pose) { petting.rest() }
        .onDisappear { petting.rest(); Haptics.purr(false) }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            launch?.place(pose, isCrowned: isCrowned, in: frame)
        }
    }

    private var cat: some View {
        Mascot(
            pose: pose, width: Sizes.sceneCat, isCrowned: isCrowned, isPetted: petting.mood == .purring, slowBlinks: taps
        )
        // With her eyes already shut there's no blink to give, so she leans in.
        .keyframeAnimator(initialValue: 0.0, trigger: pose.hasOpenEyes || reduceMotion ? 0 : taps) { cat, lean in
            cat.scaleEffect(x: 1 + lean, y: 1 - lean, anchor: .bottom)
        } keyframes: { _ in
            KeyframeTrack {
                CubicKeyframe(0.05, duration: 0.2)
                CubicKeyframe(-0.02, duration: 0.25)
                CubicKeyframe(0, duration: 0.25)
            }
        }
    }

    /// Over onto her back or up again, about the ground under her.
    private func roll(from degrees: Double) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .modifier(active: Rolled(degrees: degrees, opacity: 0), identity: Rolled(degrees: 0, opacity: 1))
    }
}

private struct Rolled: ViewModifier {
    let degrees: Double
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(degrees), anchor: Self.feet)
            .opacity(opacity)
    }

    /// The ground under her middle, on her canvas.
    static let feet = UnitPoint(x: Mascot.catUnits / 2 / Mascot.Pose.idle.canvas.width, y: 1)
}

/// Where a touch is on the cat, so the flowers beside her can still be asked: her
/// head and body, or all of her when she lies down.
nonisolated private struct CatOutline: Shape {
    let isLying: Bool

    func path(in rect: CGRect) -> Path {
        // In the units of the poses' canvas, 176 by 184.
        var path = Path()
        if isLying {
            path.addRoundedRect(in: CGRect(x: 0, y: 84, width: 156, height: 100), cornerSize: CGSize(width: 40, height: 40))
        } else {
            path.addEllipse(in: CGRect(x: 12, y: 47, width: 116, height: 88))
            path.addRect(CGRect(x: 36, y: 120, width: 68, height: 64))
        }
        return path.applying(CGAffineTransform(scaleX: rect.width / 176, y: rect.height / 184))
    }
}
