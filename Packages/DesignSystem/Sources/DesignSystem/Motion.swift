#if canImport(UIKit)
import SwiftUI

/// The named animations from the Motion table in docs/design-tokens.md. Each
/// screen asks `Motion.allowed(_:reduceMotion:)` so Reduce Motion falls back
/// as the table says.
public enum Motion {
    /// The ruler slides to a new value; the selection moves.
    public static var snappy: Animation { .snappy(duration: 0.24) }
    /// A band's content appears; the rest bar changes color.
    public static var gentle: Animation { .smooth(duration: 0.3) }
    /// The rest bar pops as it turns Go.
    public static var celebrate: Animation { .bouncy(duration: 0.55, extraBounce: 0.2) }
    /// The rest bar rises out of the main button.
    public static var emerge: Animation { .spring(duration: 0.44, bounce: 0.3) }
    /// The rest bar sinks back into the main button.
    public static var sink: Animation { .easeIn(duration: 0.38) }
    /// Where `emerge` starts and `sink` ends: 66 pt lower, at 60% of the size.
    public static let emergeOffset = 66.0
    public static let emergeScale = 0.6
    /// A button squashes while it's held.
    public static var jellyPress: Animation { .easeOut(duration: 0.1) }
    /// What most animations become with Reduce Motion on.
    public static var crossfade: Animation { .easeInOut(duration: 0.2) }
    /// Hold-to-finish fills over this long, and acts when it's full.
    public static let holdDuration = 1.2
    /// Hold-to-finish fills at a steady pace.
    public static var hold: Animation { .linear(duration: holdDuration) }
    /// Let go early, the fill eases back.
    public static var holdRelease: Animation { .easeOut(duration: 0.2) }

    /// A pulse: a ring growing to 2.2× while it fades from 55% to clear, every
    /// 2.4 s.
    public static var breathe: Animation { .easeOut(duration: 2.4).repeatForever(autoreverses: false) }
    public static let breatheScale = 2.2
    public static let breatheOpacity = 0.55

    /// The cat hops up to its new step, and the step brightens.
    public static var hop: Animation { .smooth(duration: hopDuration) }
    public static let hopDuration = 0.6
    /// A flower opens as the cat lands.
    public static var bloom: Animation { .bouncy(duration: 0.5, extraBounce: 0.1) }
    /// A plant grows on the live session's island.
    public static var grow: Animation { .bouncy(duration: growDuration, extraBounce: 0.15) }
    public static let growDuration = 0.65
    /// Islands move between the sky and the middle, while the cat leaps across.
    public static var glide: Animation { .spring(duration: glideDuration, bounce: 0.15) }
    public static let glideDuration = 0.65
    /// How high the cat leaps, in points.
    public static let leapHeight = 54.0
    /// The numbers either side of a turning plate or dumbbell come in, and go
    /// again as it settles.
    public static var reveal: Animation { .easeOut(duration: 0.16) }
    public static var settle: Animation { .bouncy(duration: 0.34) }
    /// A plate's or a dumbbell's size while its weight turns.
    public static let turningScale = 0.965
    /// The cat blinks about this often, in seconds.
    public static let blinkEvery = 7.0

    /// The history staircase draws itself in, its fill rising under it.
    public static var climbDraw: Animation { .easeOut(duration: 1.2) }
    public static var climbFill: Animation { .easeOut(duration: 0.8) }
    public static let climbFillRise = 20.0
    /// The history chart's callout pops up from a little smaller.
    public static let calloutPopDuration = 0.3
    public static let calloutPopScale = 0.85

    /// The animation to run, or nil to jump straight to the end, when Reduce
    /// Motion is on.
    public static func allowed(_ animation: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }

    /// How far a held button squashes: wider and shorter.
    public static let jellyPressScale = CGSize(width: 1.04, height: 0.92)
    /// History beads squash further.
    public static let jellyPressScaleBead = CGSize(width: 1.08, height: 0.88)
}

/// The jelly press: squash while held, wobble back on release
/// (`jellyPress`, then `jellyRelease`). Visual only; it plays no haptic.
struct JellyEffect: ViewModifier {
    let isPressed: Bool
    var pressedScale = Motion.jellyPressScale

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var releases = 0

    func body(content: Content) -> some View {
        let squash = isPressed && !reduceMotion
        content
            .scaleEffect(x: squash ? pressedScale.width : 1, y: squash ? pressedScale.height : 1)
            .animation(Motion.jellyPress, value: isPressed)
            .keyframeAnimator(initialValue: CGSize(width: 1, height: 1), trigger: releases) { view, scale in
                view.scaleEffect(x: scale.width, y: scale.height)
            } keyframes: { _ in
                // Over 0.6 s: 97% × 105% at 30%, 101.5% × 98.5% at 55%, then rest.
                KeyframeTrack(\.width) {
                    CubicKeyframe(0.97, duration: 0.18)
                    CubicKeyframe(1.015, duration: 0.15)
                    CubicKeyframe(1, duration: 0.27)
                }
                KeyframeTrack(\.height) {
                    CubicKeyframe(1.05, duration: 0.18)
                    CubicKeyframe(0.985, duration: 0.15)
                    CubicKeyframe(1, duration: 0.27)
                }
            }
            .onChange(of: isPressed) { _, pressedNow in
                if !pressedNow && !reduceMotion { releases += 1 }
            }
    }
}
#endif
