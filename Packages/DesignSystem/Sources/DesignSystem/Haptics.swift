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
        case .rulerStep:
            UISelectionFeedbackGenerator().selectionChanged()
        case .supersetDone:
            HapticPattern.shared.play([.tap(0.5), .tap(0.5, at: 0.1)])
        case .restOver:
            HapticPattern.shared.play([.tap(1), .tap(1, at: 0.12)])
        case .plateLanded:
            HapticPattern.shared.play([.tap(1, sharpness: 0.1), .rumble(0.4, sharpness: 0.1, lasting: 0.08)])
        case .dumbbellLanded:
            HapticPattern.shared.play([.tap(0.8, sharpness: 0.4), .tap(0.45, sharpness: 0.4, at: 0.09)])
        case .pinLanded:
            HapticPattern.shared.play([.tap(0.8, sharpness: 1)])
        case .jogStarts:
            HapticPattern.shared.play([.tap(0.4), .tap(0.7, at: 0.12), .tap(1, at: 0.24)])
        case .walkStarts:
            HapticPattern.shared.play([.tap(1), .tap(0.7, at: 0.12), .tap(0.4, at: 0.24)])
        case .workoutSaved, .milestone:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    /// The cat purring under your finger, until it's called with false. The one
    /// haptic that isn't about training, which is why it isn't a moment.
    public static func purr(_ isPurring: Bool) {
        isPurring ? Purr.shared.start() : Purr.shared.stop()
    }
}

/// A purr is a flutter about 25 times a second that swells on the breath in and
/// is softer on the breath out, over and over.
@MainActor
private final class Purr {
    static let shared = Purr()

    private var engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?

    func start() {
        guard player == nil, CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            // Leaving the app stops the engine, and the next petting starts afresh.
            try engine.start()
            let pattern = try CHHapticPattern(events: Self.breath.map(\.event), parameters: [])
            let player = try engine.makeAdvancedPlayer(with: pattern)
            player.loopEnabled = true
            player.loopEnd = Self.breathLasts
            try player.start(atTime: CHHapticTimeImmediate)
            self.engine = engine
            self.player = player
        } catch {
            // Her eyes still close.
            stop()
        }
    }

    func stop() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        engine?.stop()
        player = nil
        engine = nil
    }

    private static let breathLasts = 2.4
    private static let flutter = 0.04

    /// One breath in and one out, with a short rest after each.
    private static let breath: [Beat] = [(0.0, 1.15, Float(0.5)), (1.3, 0.95, 0.34)].flatMap { start, lasts, peak in
        stride(from: 0.0, to: lasts, by: flutter).map { time in
            Beat.tap(peak * Float(sin(time / lasts * .pi)), sharpness: 0.12, at: start + time)
        }
    }
}

/// One beat of a haptic: a tap, or a rumble that lasts.
private struct Beat {
    let intensity: Float
    let sharpness: Float
    let start: TimeInterval
    /// Nil for a tap.
    let duration: TimeInterval?

    static func tap(_ intensity: Float, sharpness: Float = 0.6, at start: TimeInterval = 0) -> Beat {
        Beat(intensity: intensity, sharpness: sharpness, start: start, duration: nil)
    }

    static func rumble(_ intensity: Float, sharpness: Float, lasting duration: TimeInterval) -> Beat {
        Beat(intensity: intensity, sharpness: sharpness, start: 0, duration: duration)
    }

    var event: CHHapticEvent {
        let parameters = [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
        ]
        guard let duration else {
            return CHHapticEvent(eventType: .hapticTransient, parameters: parameters, relativeTime: start)
        }
        return CHHapticEvent(
            eventType: .hapticContinuous, parameters: parameters, relativeTime: start, duration: duration
        )
    }
}

/// Plays a few beats with Core Haptics, for what the simple generators can't
/// space out or shape.
@MainActor
private final class HapticPattern {
    static let shared = HapticPattern()

    private var engine: CHHapticEngine?

    func play(_ beats: [Beat]) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try self.engine ?? makeEngine()
            try engine.start()
            let pattern = try CHHapticPattern(events: beats.map(\.event), parameters: [])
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
