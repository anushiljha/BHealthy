import DesignSystem
import DesignTokens
import SwiftUI

/// The launch, over a Home that's already there. It opens on exactly what the
/// launch screen shows, waits for Home, then plays once; a tap skips it.
struct LaunchView: View {
    @Environment(LaunchState.self) private var launch
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stopwatch = Stopwatch()

    /// The mark holds still while it waits for Home, and with Reduce Motion.
    private var isRunning: Bool { launch.spot != nil && !reduceMotion }

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: !isRunning)) { context in
                let time = isRunning ? stopwatch.time(at: context.date) : 0
                LaunchScene(spot: launch.spot, size: proxy.size, time: time)
                    // The last frame is Home's own cat, so nothing needs to fade.
                    .onChange(of: time >= LaunchSequence.duration) { _, isOver in
                        if isOver { launch.finish() }
                    }
            }
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture { fade() }
        // Home is already there for VoiceOver.
        .accessibilityHidden(true)
        .task(id: launch.spot != nil) {
            // The database may not open, and then there's no cat to wait for.
            if launch.spot == nil {
                await fade(after: LaunchSequence.patience)
            } else if reduceMotion {
                await fade(after: LaunchSequence.stillHold)
            }
        }
    }

    /// Unless the view has gone, or Home turned up meanwhile.
    private func fade(after seconds: Double) async {
        guard (try? await Task.sleep(for: .seconds(seconds))) != nil else { return }
        fade()
    }

    private func fade() {
        withAnimation(Motion.crossfade) { launch.finish() }
    }
}

/// Keeps the launch's clock between frames. Moving it on isn't news to any
/// view: the timeline already draws the next frame.
private final class Stopwatch {
    private var clock = LaunchClock()

    func time(at date: Date) -> Double {
        clock.advance(to: date)
        return clock.time
    }
}

/// One frame of the launch, `time` seconds in.
struct LaunchScene: View {
    let spot: LaunchState.Spot?
    let size: CGSize
    let time: Double

    var body: some View {
        // Before Home has a cat only the mark shows, so any place will do.
        let spot = self.spot ?? LaunchState.Spot(pose: .idle, frame: CGRect(origin: .zero, size: Mascot.Pose.idle.canvas))
        let eye = LaunchSequence.Point(x: spot.pose.leftEye.x, y: spot.pose.leftEye.y)
        let sequence = LaunchSequence(
            width: size.width, height: size.height,
            cat: LaunchSequence.Cat(
                origin: LaunchSequence.Point(x: spot.frame.minX, y: spot.frame.minY),
                scale: spot.frame.width / spot.pose.canvas.width,
                height: spot.pose.canvas.height, eye: eye
            )
        )
        let frame = sequence.frame(at: time)
        ZStack {
            // There from the start, behind the green: drawing it for the first
            // time takes a moment, which nobody sees while the mark is still.
            if self.spot != nil {
                LaunchCat(pose: spot.pose, isCrowned: spot.isCrowned, frame: frame, drawnScale: sequence.faceScale)
            }
            if frame.isWideAwake {
                Canvas { context, size in
                    let left = frame.place(eye)
                    if frame.isCatShown {
                        let right = CGPoint(x: left.x + LaunchSequence.eyeGap * frame.scale, y: left.y)
                        LaunchEye(frame: frame, turn: 1, light: 1).draw(in: context, at: right)
                    }
                    if let hole = frame.hole {
                        var green = Path(CGRect(origin: .zero, size: size))
                        green.addEllipse(in: CGRect(
                            x: size.width / 2 - hole, y: size.height / 2 - hole, width: hole * 2, height: hole * 2
                        ))
                        context.fill(green, with: .color(Color(LaunchColors.ground)), style: FillStyle(eoFill: true))
                    }
                    LaunchEye(frame: frame, turn: frame.squeeze, light: frame.light)
                        .draw(in: context, at: CGPoint(x: left.x, y: left.y))
                }
                Image("launch-letter")
                    .scaleEffect(x: frame.letterWidth)
                    .opacity(frame.letterOpacity)
                    .position(
                        x: size.width / 2 + LaunchSequence.letterOffset.x,
                        y: size.height / 2 + LaunchSequence.letterOffset.y
                    )
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

/// The cat on its way from the glass to its step. It's drawn at the size it
/// has while its whole face shows, and scaled from there, so it's sharp when
/// it holds still and costs one image to move.
private struct LaunchCat: View {
    let pose: Mascot.Pose
    let isCrowned: Bool
    let frame: LaunchFrame
    let drawnScale: Double

    var body: some View {
        let width = pose.canvas.width * drawnScale, height = pose.canvas.height * drawnScale
        let middle = Mascot.catUnits / 2
        let feet = frame.place(LaunchSequence.Point(x: middle, y: pose.canvas.height))
        let shrink = frame.scale / drawnScale
        ZStack {
            pose.layer()
            if pose == .waving { pose.layer("-arm") }
            // While it's wide awake the launch's own eyes cover these.
            if pose.hasOpenEyes {
                pose.layer("-eyes")
                    .scaleEffect(y: frame.lid, anchor: pose.eyeLine)
            }
            if isCrowned { pose.laurel(scale: drawnScale) }
        }
        .frame(width: width, height: height)
        .scaleEffect(
            x: shrink * frame.wide, y: shrink * frame.tall,
            anchor: UnitPoint(x: middle / pose.canvas.width, y: 1)
        )
        // Placed by its feet, which is also what it's scaled about.
        .position(x: feet.x + width / 2 - middle * drawnScale, y: feet.y - height / 2)
    }
}

/// The mark on its way to being an eye, or the eye beside it. The shapes are
/// the ones in the cat's eyes layer.
private struct LaunchEye {
    let frame: LaunchFrame
    /// From the mark (0) to an eye (1).
    let turn: Double
    let light: Double

    func draw(in context: GraphicsContext, at center: CGPoint) {
        let unit = frame.scale
        let radius = LaunchSequence.eyeRadius * unit
        let markRing = LaunchSequence.markRing * radius * 2 / LaunchSequence.mark
        let ring = markRing + (LaunchSequence.eyeRim * unit - markRing) * turn
        var context = context
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: 1, y: frame.lid)

        context.fill(oval(0, 0, radius - ring / 2), with: .color(Color(LaunchColors.disc.mixed(with: LaunchColors.iris, by: turn))))
        // Two thirds of the icon's ring are filled, clockwise from the top.
        for (start, sweep, color) in [(-90.0, 240.0, LaunchColors.ring), (150, 120, LaunchColors.ringWaiting)] {
            var arc = Path()
            arc.addRelativeArc(center: .zero, radius: radius - ring / 2, startAngle: .degrees(start), delta: .degrees(sweep))
            context.stroke(arc, with: .color(Color(color.mixed(with: LaunchColors.rim, by: turn))), lineWidth: ring)
        }

        var shine = Path()
        shine.move(to: CGPoint(x: -6 * unit, y: 2.6 * unit))
        shine.addQuadCurve(to: CGPoint(x: 6 * unit, y: 2.6 * unit), control: CGPoint(x: 0, y: 10.3 * unit))
        shine.addQuadCurve(to: CGPoint(x: -6 * unit, y: 2.6 * unit), control: CGPoint(x: 0, y: 7.5 * unit))
        context.fill(shine, with: .color(Color(LaunchColors.irisLight).opacity(light)))

        let pupil = CGRect(x: -frame.pupil * unit, y: -6.6 * unit, width: frame.pupil * 2 * unit, height: 13.2 * unit)
        context.fill(Path(ellipseIn: pupil), with: .color(Color(LaunchColors.rim).opacity(turn)))
        for (x, y, size) in [(2.5, -3.0, 2.7), (-2.3, 3, 1.3)] {
            context.fill(oval(x * unit, y * unit, size * light * unit), with: .color(Color(LaunchColors.glint)))
        }
    }

    private func oval(_ x: Double, _ y: Double, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}
