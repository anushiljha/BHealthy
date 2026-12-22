import DesignSystem
import DesignTokens
import SwiftUI

/// The launch, over a Home that's already there. It opens on exactly what the
/// launch screen shows, waits for Home, then plays once; a tap skips it.
struct LaunchView: View {
    @Environment(LaunchState.self) private var launch
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nil while the mark waits for Home.
    @State private var start: Date?

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: start == nil)) { context in
                LaunchScene(
                    spot: launch.spot, size: proxy.size,
                    time: start.map { context.date.timeIntervalSince($0) } ?? 0
                )
            }
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture { fade() }
        // Home is already there for VoiceOver.
        .accessibilityHidden(true)
        .task(id: launch.spot != nil) { await play() }
    }

    private func play() async {
        guard launch.spot != nil else {
            // The database may not open, and then there's no cat to wait for.
            if await wait(LaunchSequence.patience) { fade() }
            return
        }
        guard !reduceMotion else {
            if await wait(LaunchSequence.stillHold) { fade() }
            return
        }
        start = .now
        // The last frame is Home's own cat, so nothing needs to fade.
        if await wait(LaunchSequence.duration) { launch.finish() }
    }

    /// False when the view has gone, or Home turned up meanwhile.
    private func wait(_ seconds: Double) async -> Bool {
        (try? await Task.sleep(for: .seconds(seconds))) != nil
    }

    private func fade() {
        withAnimation(Motion.crossfade) { launch.finish() }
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
            if frame.isCatShown {
                LaunchCat(pose: spot.pose, frame: frame, drawnScale: sequence.faceScale)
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
            if !frame.isWideAwake, pose.hasOpenEyes {
                pose.layer("-eyes")
                    .scaleEffect(y: frame.lid, anchor: pose.eyeLine)
            }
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
