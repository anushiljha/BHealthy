import CoreGraphics
import Observation

/// The launch, from the first frame until the cat is back on Home's step.
@Observable
final class LaunchState {
    /// Where Home has put its cat, in the window.
    struct Spot {
        let pose: Mascot.Pose
        let frame: CGRect
        var isCrowned = false
    }

    private(set) var isPlaying = true
    /// Nil until Home has loaded and laid itself out.
    private(set) var spot: Spot?

    /// Home says where its cat goes, again whenever the page moves it.
    func place(_ pose: Mascot.Pose, isCrowned: Bool, in frame: CGRect) {
        guard isPlaying, !frame.isEmpty else { return }
        spot = Spot(pose: pose, frame: frame, isCrowned: isCrowned)
    }

    func finish() {
        isPlaying = false
    }
}
