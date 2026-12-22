import Foundation

/// Counts the time the launch has been on screen. A phone that's busy starting
/// up can miss frames, and a plain clock would run on without it, over the
/// very part worth seeing. This one takes a long gap as a pause.
public struct LaunchClock: Sendable {
    /// The most one frame can add. A steady 20 frames a second still keeps time.
    public static let longestStep = 0.05

    public private(set) var time = 0.0
    private var last: Date?

    public init() {}

    /// Moves on to the frame shown at `date`. The first one starts the clock.
    public mutating func advance(to date: Date) {
        if let last {
            time += min(Self.longestStep, max(0, date.timeIntervalSince(last)))
        }
        last = date
    }
}
