import DesignSystem
import DesignTokens
import SwiftUI

extension View {
    /// The page's color, with the cat behind it (docs/specs/easter-eggs.md): pull the
    /// page down past its top and she looks over the edge. For a page she isn't
    /// already on, whose scrolling part this is.
    func catBehindPage(isThere: Bool = true) -> some View {
        modifier(CatBehindPage(isThere: isThere))
    }
}

private struct CatBehindPage: ViewModifier {
    let isThere: Bool

    /// How far the page is pulled past its top.
    @State private var pull = 0.0
    @State private var finger: CGPoint?

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Double.self) { place in
                Double(max(0, -(place.contentOffset.y + place.contentInsets.top)))
            } action: { _, pulled in
                pull = pulled
            }
            .gesture(FingerGesture { touch in
                // Nobody is there to notice it otherwise.
                if touch == nil || pull > 0 { finger = touch }
            })
            .background {
                Group {
                    if isThere && pull > 0 {
                        PulledPage(peek: Peek(pull: pull), finger: finger)
                    } else {
                        Color.page
                    }
                }
                .ignoresSafeArea()
            }
    }
}

/// The page come down a little way, the sky behind it, and the cat looking over.
private struct PulledPage: View {
    let peek: Peek
    let finger: CGPoint?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sniffs = 0

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let side = finger.map { Peek.side(of: $0.x, in: width) } ?? 0
            ZStack(alignment: .topLeading) {
                Color(sky.top)
                cat(side: side, lean: finger.map { Peek.lean(toward: $0.x, in: width) } ?? 0)
                    .position(x: Peek.middle(of: width), y: peek.pull - peek.rise + Peek.height / 2)
                UnevenRoundedRectangle(
                    topLeadingRadius: peek.corner, topTrailingRadius: peek.corner, style: .continuous
                )
                .fill(Color.page)
                .frame(height: proxy.size.height)
                .offset(y: peek.pull)
            }
            .clipped()
        }
        .accessibilityHidden(true)
        .task(id: peek.isOut) {
            guard peek.isOut, !reduceMotion else { return }
            while !Task.isCancelled {
                sniffs += 1
                try? await Task.sleep(for: .seconds(Motion.sniffEvery))
            }
        }
    }

    private var sky: SkyColors {
        let hour = Calendar.current.component(.hour, from: .now)
        return SkyToken.at(hour: hour).colors(in: colorScheme == .dark ? .dark : .light)
    }

    /// Her eyes and her nose go toward the finger, and she sniffs at it twice.
    private func cat(side: Double, lean: Double) -> some View {
        Mascot(pose: .peeking, width: Sizes.peekingCat, look: CGSize(width: side * 2, height: 1.5))
            .keyframeAnimator(initialValue: Double.zero, trigger: sniffs) { cat, down in
                cat.offset(y: down)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(-3, duration: 0.12)
                    CubicKeyframe(1, duration: 0.14)
                    CubicKeyframe(-3, duration: 0.12)
                    CubicKeyframe(0, duration: 0.2)
                }
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : lean), anchor: .bottom)
            .animation(Motion.snappy, value: lean)
            // Low enough that a paw she lifts by leaning stays behind the edge.
            .offset(y: Space.s)
    }
}
