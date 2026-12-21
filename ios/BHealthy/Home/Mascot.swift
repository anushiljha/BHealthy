import DesignSystem
import DesignTokens
import SwiftUI

/// The cat, in a pose. The art is a stand-in: each pose is a body and, when
/// its eyes are open, an eyes layer over it that blinks. New drawings under
/// the same names change no screen.
struct Mascot: View {
    enum Pose: String {
        case idle, cheering, waving, umbrella, asleep, peeking

        var hasOpenEyes: Bool { self != .cheering && self != .asleep }
        /// The canvas the art is drawn on, in the art's own units. The cat is
        /// 140 of them wide; most poses leave room over it for an umbrella.
        var canvas: CGSize { self == .peeking ? CGSize(width: 140, height: 110) : CGSize(width: 176, height: 184) }
        var name: String { "cat-\(rawValue)" }
    }

    static let catUnits = 140.0

    let pose: Pose
    /// The cat's own width, without the canvas's spare room.
    let width: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blinks = 0
    @State private var waves = 0

    private var scale: Double { width / Self.catUnits }

    var body: some View {
        ZStack {
            layer("")
            // A template, so its Zs take the color of the text around them.
            if pose == .asleep { layer("-zs") }
            if pose == .waving { arm }
            if pose.hasOpenEyes { eyes }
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

    private func layer(_ suffix: String) -> some View {
        Image(pose.name + suffix).resizable()
    }

    private var eyes: some View {
        let pivot = anchor(x: 70, y: 70)
        return layer("-eyes")
            .keyframeAnimator(initialValue: CGFloat(1), trigger: blinks) { eyes, open in
                eyes.scaleEffect(y: open, anchor: pivot)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(0.08, duration: 0.09)
                    CubicKeyframe(1, duration: 0.11)
                }
            }
    }

    /// Waves twice when the pose appears.
    private var arm: some View {
        let pivot = anchor(x: 95, y: 113)
        return layer("-arm")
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

    /// A point on the cat as a fraction of its canvas.
    private func anchor(x: Double, y: Double) -> UnitPoint {
        let canvas = pose.canvas
        let spare = pose == .peeking ? 0 : 34.0
        return UnitPoint(x: x / canvas.width, y: (y + spare) / canvas.height)
    }
}
