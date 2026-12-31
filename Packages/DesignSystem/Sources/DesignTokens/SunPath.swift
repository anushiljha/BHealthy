import Foundation

/// The sun's way across the sky during a run: up from the left, highest halfway, down
/// on the right. Points, from the scene's top left.
public enum SunPath {
    /// The sun's middle once `share` of the run is behind you, in a scene this wide and
    /// `height` high above the card.
    public static func sun(at share: Double, width: Double, height: Double) -> (x: Double, y: Double) {
        let share = min(1, max(0, share))
        let half = Sizes.sunResting / 2
        let left = Space.inset + half
        let top = Space.s + half
        // Both ends stand over the hills, clear of the card.
        let drop = max(0, min(height * 0.4, height - Radius.sheet - half - top))
        return (left + (width - 2 * left) * share, top + drop * (1 - sin(.pi * share)))
    }
}
