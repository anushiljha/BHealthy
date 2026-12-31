import DesignSystem
import DesignTokens
import SwiftUI

// Two small surprises that docs/specs/easter-eggs.md leaves out on purpose. If you'd
// rather come across them yourself, stop reading here. Neither reads or writes the log.

extension View {
    /// Home's scene, with one of them in its sky.
    func unsaid(sky: SkyToken) -> some View {
        modifier(WishingSky(sky: sky))
    }
}

/// Touch the moon and a star falls.
private struct WishingSky: ViewModifier {
    let sky: SkyToken

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var wishes = 0

    private var isNight: Bool {
        sky.colors(in: colorScheme == .dark ? .dark : .light) == SkyToken.night.colors(in: .light)
    }

    func body(content: Content) -> some View {
        content.overlay {
            GeometryReader { proxy in
                if isNight {
                    // Where SkyView hangs it, on its 402 by 472 drawing.
                    let moon = CGPoint(x: proxy.size.width * 343 / 402, y: proxy.size.height - 472 + 105)
                    star
                        .position(x: proxy.size.width * 0.78, y: moon.y - 30)
                        .allowsHitTesting(false)
                    Color.clear
                        .contentShape(Circle())
                        .frame(width: Sizes.sun, height: Sizes.sun)
                        .onTapGesture { wishes += 1 }
                        .position(moon)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private var star: some View {
        let isStill = reduceMotion
        return Capsule()
            .fill(LinearGradient(
                colors: [Color(FlowerColors.star), Color(FlowerColors.star).opacity(0)],
                startPoint: .leading, endPoint: .trailing
            ))
            .frame(width: 74, height: 2.5)
            .keyframeAnimator(initialValue: Fall(), trigger: wishes) { star, fall in
                star
                    .offset(x: isStill ? -90 : fall.along)
                    .rotationEffect(.degrees(-24))
                    .opacity(fall.light)
            } keyframes: { _ in
                KeyframeTrack(\.along) {
                    MoveKeyframe(0)
                    CubicKeyframe(-250, duration: 0.9)
                }
                KeyframeTrack(\.light) {
                    MoveKeyframe(0)
                    LinearKeyframe(1, duration: 0.15)
                    LinearKeyframe(1, duration: 0.35)
                    LinearKeyframe(0, duration: 0.4)
                }
            }
    }

    nonisolated private struct Fall {
        var along = 0.0
        var light = 0.0
    }
}

/// Left alone with a page nobody touches, she looks about, then comes closer to see
/// who is there.
struct Curious: ViewModifier {
    /// Changes whenever somebody does something.
    let attention: Int
    let isAwake: Bool
    /// Where on the cat she grows from: her feet.
    let feet: UnitPoint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var visits = 0

    static let after = 45.0

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: Closer(), trigger: visits) { cat, closer in
                cat
                    .rotationEffect(.degrees(closer.tilt), anchor: feet)
                    .scaleEffect(closer.size, anchor: feet)
            } keyframes: { _ in
                KeyframeTrack(\.size) {
                    CubicKeyframe(1.55, duration: 0.7)
                    LinearKeyframe(1.55, duration: 2.1)
                    CubicKeyframe(1, duration: 0.6)
                }
                KeyframeTrack(\.tilt) {
                    LinearKeyframe(0, duration: 0.7)
                    CubicKeyframe(-6, duration: 0.35)
                    CubicKeyframe(5, duration: 0.5)
                    CubicKeyframe(-4, duration: 0.45)
                    CubicKeyframe(0, duration: 0.35)
                }
            }
            .task(id: Cue(attention: attention, isWaiting: isAwake && !reduceMotion && scenePhase == .active)) {
                guard isAwake, !reduceMotion, scenePhase == .active else { return }
                // Once, until somebody does something again.
                guard (try? await Task.sleep(for: .seconds(Self.after))) != nil else { return }
                visits += 1
            }
    }

    nonisolated private struct Closer {
        var size = 1.0
        var tilt = 0.0
    }

    nonisolated private struct Cue: Equatable {
        let attention: Int
        let isWaiting: Bool
    }
}
