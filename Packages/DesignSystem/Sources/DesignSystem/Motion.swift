#if canImport(UIKit)
import SwiftUI

/// The named animations from the Motion table in docs/design-tokens.md. Each
/// screen asks `Motion.allowed(_:reduceMotion:)` so Reduce Motion falls back
/// as the table says.
public enum Motion {
    /// The ruler slides to a new value; the selection moves.
    public static var snappy: Animation { .snappy(duration: 0.24) }
    /// The strip and the number pad appear.
    public static var gentle: Animation { .smooth(duration: 0.3) }
    /// The sun grows as a rest starts, and shrinks as it ends.
    public static var sunrise: Animation { .bouncy(duration: 0.5) }
    /// The sun pops as it turns Go: up to this size and back, over this long.
    public static let celebrateScale = 1.045
    public static let celebrateDuration = 0.55
    /// The rest ring empties, one step a second.
    public static var drain: Animation { .linear(duration: 1) }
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
    /// A finished workout's plants grow one after another, all within this long.
    public static let growAllDuration = 1.0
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
    /// A slow blink, which is how a cat says she trusts you: shut, a moment, and
    /// open again.
    public static let slowBlink = (shut: 0.35, held: 0.4, open: 0.45)
    /// Petted for long enough, she rolls onto her back, and up again.
    public static var roll: Animation { .bouncy(duration: 0.55, extraBounce: 0.08) }
    public static let rollDegrees = 50.0
    /// A flower bends when it's asked, this far either way.
    public static let nodDegrees = 9.0
    /// Peeking over a page, she sniffs twice, about this often, in seconds.
    public static let sniffEvery = 1.7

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
