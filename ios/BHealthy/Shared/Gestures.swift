import SwiftUI
import UIKit

/// A finger stroking something sideways, there and back. An up or down drag that
/// starts on it still scrolls the page, which SwiftUI's own drag would take away.
struct StrokeGesture: UIGestureRecognizerRepresentable {
    /// How far the finger went since the last time.
    let moved: (Double) -> Void
    let ended: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Sideways { Sideways() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            let step = recognizer.translation(in: recognizer.view)
            recognizer.setTranslation(.zero, in: recognizer.view)
            moved(hypot(step.x, step.y))
        case .ended, .cancelled, .failed:
            ended()
        default:
            break
        }
    }

    final class Sideways: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
            let speed = pan.velocity(in: pan.view)
            return abs(speed.x) > abs(speed.y)
        }

        /// The page waits to hear which way the finger went.
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            otherGestureRecognizer is UIPanGestureRecognizer
        }
    }
}

/// Where the finger is while it drags, in the window, and nil once it's gone. It only
/// watches: whatever it's on scrolls and takes taps as before.
struct FingerGesture: UIGestureRecognizerRepresentable {
    let moved: (CGPoint?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Watcher { Watcher() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.cancelsTouchesInView = false
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: moved(context.converter.location(in: .global))
        case .ended, .cancelled, .failed: moved(nil)
        default: break
        }
    }

    final class Watcher: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}
