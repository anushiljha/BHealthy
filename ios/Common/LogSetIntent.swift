import AppIntents
import Foundation

/// The button on the Lock Screen and in the Dynamic Island. iOS runs it in the app's
/// own process without opening it, starting the app first if it was closed.
nonisolated struct LogSetIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log a set"
    static let isDiscoverable = false

    /// What the app does with the set. The extension only draws the button, so it's
    /// empty there.
    @MainActor static var log: ((SetToLog) async -> Void)?

    /// A `SetToLog` as JSON, since an intent can only carry simple values.
    @Parameter(title: "Set") var set: String

    init() {}

    init(_ set: SetToLog) {
        self.set = (try? JSONEncoder().encode(set)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        await Self.log?(try JSONDecoder().decode(SetToLog.self, from: Data(set.utf8)))
        return .result()
    }
}
