import DesignTokens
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

extension View {
    /// Swiping in from the left edge does what the page's back button does. iOS has its
    /// own for pages it slides in, but not for one that covers the whole screen or hides
    /// the navigation bar.
    func swipesBack(_ back: @escaping () -> Void) -> some View {
        contentShape(Rectangle())
            .gesture(BackSwipe(back: back))
    }
}

/// A finger coming in from the left edge, far enough to mean it.
private struct BackSwipe: UIGestureRecognizerRepresentable {
    let back: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Edge { Edge() }

    func makeUIGestureRecognizer(context: Context) -> UIScreenEdgePanGestureRecognizer {
        let swipe = UIScreenEdgePanGestureRecognizer()
        swipe.edges = .left
        swipe.delegate = context.coordinator
        return swipe
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIScreenEdgePanGestureRecognizer, context: Context) {
        let edge = context.coordinator
        if recognizer.state == .began { edge.wentBack = false }
        // A quick flick can be over before it reports a change.
        guard [.began, .changed, .ended].contains(recognizer.state), !edge.wentBack,
              recognizer.translation(in: recognizer.view).x >= Sizes.backSwipe
        else { return }
        edge.wentBack = true
        back()
    }

    final class Edge: NSObject, UIGestureRecognizerDelegate {
        /// One swipe goes back once, however far it runs on.
        var wentBack = false

        /// The page, and anything on it that slides, waits to hear it isn't this.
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
