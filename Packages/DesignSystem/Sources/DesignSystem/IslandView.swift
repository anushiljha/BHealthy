#if canImport(UIKit)
import DesignTokens
import SwiftUI

/// What a set's island says, from "Set islands" in docs/specs/live-session.md.
public enum IslandState: Sendable, Equatable {
    /// Logged; `beat` adds the flag for beating last time.
    case logged(beat: Bool)
    /// Logged below the target's fail mark.
    case failed
    /// Not done yet: a dashed outline.
    case toCome
    /// Not done yet, and next once rest allows: an accent outline that breathes.
    case upNext

    var isLogged: Bool {
        switch self {
        case .logged, .failed: true
        case .toCome, .upNext: false
        }
    }
}

/// One drop's islet trailing after its set's island.
public struct Islet: Sendable, Equatable {
    public let width: Double
    public let seed: Int

    public init(width: Double, seed: Int) {
        self.width = width
        self.seed = seed
    }
}

/// A set's island: a top over a darker side with a small drip below, like a
/// floating island, drawn the same way every time from its seed. The view is
/// `Island.canvasWidth` wide and as tall as the row; the island's middle sits
/// at `Island.topY` from the top, centred across. Islets trail toward
/// `trailing` when that's true, else toward the leading side.
public struct IslandView: View {
    private let state: IslandState
    private let width: Double
    private let seed: Int
    private let islets: [Islet]
    private let trailsTrailing: Bool
    private let risesOnAppear: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rises = 0
    @State private var breathing = false

    /// - Parameter risesOnAppear: plays `islandRise` when the island comes
    ///   into view, for a set just logged in its band.
    public init(
        state: IslandState, width: Double, seed: Int, islets: [Islet] = [],
        trailsTrailing: Bool = true, risesOnAppear: Bool = false
    ) {
        self.state = state
        self.width = width
        self.seed = seed
        self.islets = islets
        self.trailsTrailing = trailsTrailing
        self.risesOnAppear = risesOnAppear
    }

    public var body: some View {
        Canvas { context, size in
            let center = IslandPoint(size.width / 2, Island.topY)
            switch state {
            case .logged, .failed:
                let failed = state == .failed
                let top = Color(token: failed ? .islandWarn : .island)
                let cliff = Color(token: failed ? .islandWarnCliff : .islandCliff)
                for (index, islet) in islets.enumerated() {
                    let direction = trailsTrailing ? 1.0 : -1.0
                    let isletCenter = IslandPoint(
                        center.x + direction * (Island.isletStart + Double(index) * Island.isletSpacing),
                        Island.isletY + Double(index) * Island.isletDrop
                    )
                    drawSolid(in: &context, center: isletCenter, width: islet.width, seed: islet.seed,
                              top: top, cliff: cliff, drip: false)
                }
                drawSolid(in: &context, center: center, width: width, seed: seed, top: top, cliff: cliff, drip: true)
                if case .logged(beat: true) = state {
                    drawFlag(in: &context, center: center)
                }
            case .toCome, .upNext:
                let outline = path(center: center, width: width, seed: seed)
                context.fill(outline, with: .color(.page))
                context.stroke(
                    outline,
                    with: .color(state == .upNext ? .accent : .tickMajor),
                    style: StrokeStyle(lineWidth: Island.outlineWidth, dash: [Island.dash, Island.dash])
                )
            }
        }
        .frame(width: Island.canvasWidth)
        .background(alignment: .top) {
            if state == .upNext {
                Ellipse()
                    .stroke(.accent, lineWidth: Sizes.buttonRing)
                    .frame(width: width, height: Island.halfHeight(width: width) * 2)
                    .scaleEffect(breathing && !reduceMotion ? Motion.breatheScale : 1)
                    .opacity(breathing && !reduceMotion ? 0 : Motion.breatheOpacity)
                    .offset(y: Island.topY - Island.halfHeight(width: width))
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(Motion.breathe) { breathing = true }
                    }
                    .onDisappear { breathing = false }
            }
        }
        // A set just logged rises 8 pt into place from 55% of its size.
        .keyframeAnimator(initialValue: RiseFrame.rest, trigger: rises) { view, frame in
            view.scaleEffect(frame.scale, anchor: .top).offset(y: frame.offset)
        } keyframes: { _ in
            KeyframeTrack(\.scale) {
                MoveKeyframe(Island.riseFromScale)
                SpringKeyframe(1, duration: 0.55, spring: .bouncy)
            }
            KeyframeTrack(\.offset) {
                MoveKeyframe(Island.riseFrom)
                SpringKeyframe(0, duration: 0.55, spring: .bouncy)
            }
        }
        .onChange(of: state.isLogged) { wasLogged, isLogged in
            if isLogged && !wasLogged && !reduceMotion { rises += 1 }
        }
        .onAppear {
            if risesOnAppear && state.isLogged && !reduceMotion { rises += 1 }
        }
        .accessibilityHidden(true)
    }

    private struct RiseFrame {
        var scale: Double
        var offset: Double
        static let rest = RiseFrame(scale: 1, offset: 0)
    }

    private func drawSolid(
        in context: inout GraphicsContext, center: IslandPoint, width: Double, seed: Int,
        top: Color, cliff: Color, drip: Bool
    ) {
        if drip {
            let half = width / 2
            var dripPath = Path()
            dripPath.move(to: CGPoint(x: center.x - half * Island.dripSpread, y: center.y + Island.dripStart))
            dripPath.addQuadCurve(
                to: CGPoint(x: center.x + half * Island.dripSpread, y: center.y + Island.dripStart),
                control: CGPoint(x: center.x, y: center.y + Island.halfHeight(width: width) + width * Island.dripLength)
            )
            dripPath.closeSubpath()
            context.fill(dripPath, with: .color(cliff))
        }
        let side = path(center: IslandPoint(center.x, center.y + Island.cliffDepth), width: width * 0.97, seed: seed)
        context.fill(side, with: .color(cliff))
        context.fill(path(center: center, width: width, seed: seed), with: .color(top))
    }

    private func drawFlag(in context: inout GraphicsContext, center: IslandPoint) {
        let poleX = center.x + width * Island.flagAlong
        let poleBottom = center.y - Island.halfHeight(width: width) * 0.4
        let poleTop = poleBottom - Island.flagPole
        var pole = Path()
        pole.move(to: CGPoint(x: poleX, y: poleBottom))
        pole.addLine(to: CGPoint(x: poleX, y: poleTop))
        context.stroke(pole, with: .color(.islandCliff), style: StrokeStyle(lineWidth: Island.flagPoleWidth, lineCap: .round))
        var flag = Path()
        flag.move(to: CGPoint(x: poleX, y: poleTop))
        flag.addLine(to: CGPoint(x: poleX + Island.flagWidth, y: poleTop + Island.flagHeight / 2))
        flag.addLine(to: CGPoint(x: poleX, y: poleTop + Island.flagHeight))
        flag.closeSubpath()
        context.fill(flag, with: .color(.accent))
    }

    private func path(center: IslandPoint, width: Double, seed: Int) -> Path {
        let outline = Island.outline(center: center, width: width, seed: seed)
        var path = Path()
        path.move(to: CGPoint(x: outline.start.x, y: outline.start.y))
        for piece in outline.pieces {
            path.addCurve(
                to: CGPoint(x: piece.end.x, y: piece.end.y),
                control1: CGPoint(x: piece.control1.x, y: piece.control1.y),
                control2: CGPoint(x: piece.control2.x, y: piece.control2.y)
            )
        }
        path.closeSubpath()
        return path
    }
}
#endif
