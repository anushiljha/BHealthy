import ActivityKit
import Foundation

/// The live session on the Lock Screen and in the Dynamic Island. The app hands this
/// over, words included, and iOS draws it, so it stays right while the app is asleep
/// or closed.
nonisolated struct SessionActivity: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable {
        /// Nil once every lift is over.
        var next: NextSet?
        /// The rest from the set logged last until Go. Nil once it's skipped or left.
        var rest: ClosedRange<Date>?
    }

    /// The set to log next.
    nonisolated struct NextSet: Codable, Hashable {
        /// "Lat pulldown".
        let lift: String
        /// "Set 2 of 3".
        let line: String
        /// "120 × 10". Nil while there's no weight to suggest, so there's no button.
        let numbers: String?
        let set: SetToLog
    }

    /// The session's row in the log.
    let session: Int64

    /// Where a tap anywhere but the button leads.
    static let url = URL(string: "bhealthy://session")
}

/// A set at the numbers the button names, so what's logged is what it said.
nonisolated struct SetToLog: Codable, Hashable {
    nonisolated struct Drop: Codable, Hashable {
        let weight: Double
        let count: Int
    }

    /// The lift's row in the log, and the number the set gets there.
    let lift: Int64
    let number: Int
    let weight: Double
    let count: Int
    let drops: [Drop]
}
