#if canImport(UIKit)
import CoreHaptics
import DesignTokens
import UIKit

/// The one place haptics play from. Screens name the moment; this decides the
/// feel, following the Haptics table in docs/design-tokens.md.
@MainActor
public enum Haptics {
    public static func play(_ moment: HapticMoment) {
        switch moment {
        case .setLogged:
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.7)
        case .rulerStep, .stepChanged:
            UISelectionFeedbackGenerator().selectionChanged()
        case .supersetDone:
            TapPattern.shared.play(taps: 2, gap: 0.1, intensity: 0.5)
        case .restOver:
            TapPattern.shared.play(taps: 2, gap: 0.12, intensity: 1)
        case .workoutSaved, .milestone:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}

/// Plays a few quick taps with Core Haptics, which the simple generators
/// can't space out.
@MainActor
private final class TapPattern {
    static let shared = TapPattern()

    private var engine: CHHapticEngine?

    func play(taps: Int, gap: TimeInterval, intensity: Float) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try self.engine ?? makeEngine()
            try engine.start()
            let events = (0..<taps).map { index in
                CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6),
                    ],
                    relativeTime: Double(index) * gap
                )
            }
            let pattern = try CHHapticPattern(events: events, parameters: [])
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        } catch {
            // A haptic that can't play is skipped; the screen still shows
            // what happened. Start fresh next time.
            self.engine = nil
        }
    }

    private func makeEngine() throws -> CHHapticEngine {
        let engine = try CHHapticEngine()
        engine.isAutoShutdownEnabled = true
        self.engine = engine
        return engine
    }
}
#endif
