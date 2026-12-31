import DesignSystem
import DesignTokens
import SwiftUI

/// The cat, in a pose. Each pose is a body and, when its eyes are open, an
/// eyes layer over it that blinks. New drawings under the same names change
/// no screen.
struct Mascot: View {
    enum Pose: String {
        case idle, cheering, waving, umbrella, asleep, peeking
        /// On her back, after a good while of petting.
        case belly

        var hasOpenEyes: Bool { self != .cheering && self != .asleep && self != .belly }
        /// The canvas the art is drawn on, in the art's own units. The cat is
        /// 140 of them wide; most poses leave room over it for an umbrella.
        var canvas: CGSize { self == .peeking ? CGSize(width: 140, height: 110) : CGSize(width: 176, height: 184) }
        /// How far the cat sits below its canvas's top, to leave that room.
        private var spare: Double { self == .peeking ? 0 : 34 }
        /// The middle of the eye on the left of the drawing, on the canvas. A
        /// sleeping cat's head rests low, on its paws.
        var leftEye: CGPoint {
            self == .asleep ? CGPoint(x: 37, y: 103 + spare) : CGPoint(x: 49, y: 69 + spare)
        }

        /// One layer of the art, filling the space it's given.
        func layer(_ suffix: String = "") -> some View {
            Image("cat-\(rawValue)\(suffix)").resizable()
        }

        /// A point on the cat as a fraction of its canvas.
        func anchor(x: Double, y: Double) -> UnitPoint {
            UnitPoint(x: x / canvas.width, y: (y + spare) / canvas.height)
        }

        /// Where the cat touches the ground, on the canvas.
        var feet: CGPoint { CGPoint(x: Mascot.catUnits / 2, y: canvas.height - 4) }

        /// The laurel on this pose's head. It's drawn for a head held up, on the same
        /// canvas; a sleeping cat's rests on her paws.
        func laurel(scale: Double) -> some View {
            let isLow = self == .asleep
            return Image("cat-laurel").resizable()
                .offset(x: isLow ? -12 * scale : 0, y: isLow ? 34 * scale : 0)
        }

        /// What the eyes close toward.
        var eyeLine: UnitPoint { anchor(x: 70, y: 70) }
    }

    static let catUnits = 140.0

    let pose: Pose
    /// The cat's own width, without the canvas's spare room.
    let width: Double
    /// Wearing the laurel of a real first.
    var isCrowned = false
    /// Her eyes shut with pleasure, whatever they'd do otherwise.
    var isPetted = false
    /// Counts up for a slow blink.
    var slowBlinks = 0
    /// Where her eyes look, in the art's units away from straight ahead.
    var look = CGSize.zero

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blinks = 0
    @State private var waves = 0

    private var scale: Double { width / Self.catUnits }

    var body: some View {
        ZStack {
            pose.layer()
            // A template, so its Zs take the color of the text around them.
            if pose == .asleep { pose.layer("-zs") }
            if pose == .waving { arm }
            if pose.hasOpenEyes {
                if isPetted { Image("cat-petted-eyes").resizable() } else { eyes }
            }
            if isCrowned { pose.laurel(scale: scale) }
        }
        .frame(width: pose.canvas.width * scale, height: pose.canvas.height * scale)
        .accessibilityHidden(true)
        .task(id: pose) {
            guard !reduceMotion else { return }
            waves += 1
            while pose.hasOpenEyes, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Motion.blinkEvery))
                if !Task.isCancelled { blinks += 1 }
            }
        }
    }

    private var eyes: some View {
        let pivot = pose.eyeLine
        return pose.layer("-eyes")
            .keyframeAnimator(initialValue: CGFloat(1), trigger: blinks) { eyes, open in
                eyes.scaleEffect(y: open, anchor: pivot)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(0.08, duration: 0.09)
                    CubicKeyframe(1, duration: 0.11)
                }
            }
            .keyframeAnimator(initialValue: CGFloat(1), trigger: slowBlinks) { eyes, open in
                eyes.scaleEffect(y: open, anchor: pivot)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(0.08, duration: Motion.slowBlink.shut)
                    LinearKeyframe(0.08, duration: Motion.slowBlink.held)
                    CubicKeyframe(1, duration: Motion.slowBlink.open)
                }
            }
            .offset(x: look.width * scale, y: look.height * scale)
    }

    /// Waves twice when the pose appears.
    private var arm: some View {
        let pivot = pose.anchor(x: 95, y: 113)
        return pose.layer("-arm")
            .keyframeAnimator(initialValue: Double.zero, trigger: waves) { arm, degrees in
                arm.rotationEffect(.degrees(degrees), anchor: pivot)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(-8, duration: 0.25)
                    CubicKeyframe(9, duration: 0.5)
                    CubicKeyframe(-8, duration: 0.5)
                    CubicKeyframe(9, duration: 0.5)
                    CubicKeyframe(0, duration: 0.25)
                }
            }
    }
}
