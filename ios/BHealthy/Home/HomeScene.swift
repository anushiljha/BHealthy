import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Home's illustration: the words, the sky, a grassy step per lift, the cat on
/// the step reached, and the garden.
struct HomeScene: View {
    let model: HomeModel
    let hour: Int
    let width: Double
    /// The status bar's height, which the sky runs behind.
    var topInset = 0.0
    /// The step to show the cat on, which waits a moment behind a new lift.
    let lifts: Int
    /// Flowers already open; later ones wait for the cat to land.
    let flowersOpen: Int
    /// Counts up to make the cat hop.
    var hops = 0

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let words = HomeWords(model: model)
        let sky = model.sky(hour: hour)
        let colors = sky.colors(in: colorScheme == .dark ? .dark : .light)
        let layout = StepLayout(
            steps: model.target.full, width: max(width, 1), isShort: typeSize.isAccessibilitySize
        )
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(words.greeting(hour: hour))
                    .typeStyle(TypeScale.footnote)
                SceneHeadline(words.headline)
                if let line = words.line {
                    Text(line)
                        .typeStyle(TypeScale.body)
                }
            }
            .foregroundStyle(Color(colors.ink))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, topInset)
            .padding(.horizontal, Space.inset)
            // Clear of the full week's flag, at the top right.
            .padding(.trailing, Space.xxxl)
            Spacer(minLength: 0)
            WeekSteps(
                model: model, words: words, ground: colors.ground, layout: layout,
                reached: min(lifts, model.target.full), flowersOpen: flowersOpen, hops: hops
            )
            .frame(width: layout.width, height: layout.height)
            // The sleeping cat's Zs, over whichever sky.
            .foregroundStyle(Color(colors.ink))
            // The top step's flag reaches up beside the words.
            .padding(.top, -Space.xs)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(words.sceneSentence)
        }
        .frame(width: layout.width, alignment: .leading)
        .frame(minHeight: Sizes.scene + StepLayout.underSheet)
        .background { SkyView(sky: sky, trees: model.garden.trees) }
        .unsaid(sky: sky)
    }
}

/// The ground and the steps, with their flags, labels, flowers and the cat.
private struct WeekSteps: View {
    let model: HomeModel
    let words: HomeWords
    let ground: GroundColors
    let layout: StepLayout
    let reached: Int
    let flowersOpen: Int
    let hops: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The flower that was asked last, while its note shows.
    @State private var asked: Int?
    /// Counts the questions, so asking the same flower again starts over.
    @State private var questions = 0
    /// How often each flower has nodded.
    @State private var nods: [Int: Int] = [:]
    @State private var noteSize = CGSize.zero

    /// Steps this wide hold their label beside the medallion.
    private var isRoomy: Bool { layout.steps <= 3 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // The highest first, so each step's grass laps over the one behind.
            ForEach((0...layout.steps).reversed(), id: \.self) { index in
                step(index)
            }
            flowers
            ForEach(1...layout.steps, id: \.self) { index in
                label(index)
            }
            if let note = words.groundNote {
                Text(note)
                    .typeStyle(TypeScale.micro.weighted(.heavy))
                    .foregroundStyle(Color(ground.reached.ink))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    // Kept on the ground: past it the steps are pale.
                    .frame(width: StepLayout.groundWidth - 12, alignment: .leading)
                    .offset(x: 9, y: layout.top(0) + 15)
            }
            cat
            note
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .onTapGesture { ask(at: $0) }
        .task(id: questions) {
            guard asked != nil, (try? await Task.sleep(for: .seconds(Self.noteLasts))) != nil else { return }
            withAnimation(Motion.crossfade) { asked = nil }
        }
        // The words above carry the meaning at any size; these are captions.
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    // MARK: Steps

    private func step(_ index: Int) -> some View {
        let isReached = index <= reached
        let colors = isReached ? ground.reached : ground.waiting
        return ZStack(alignment: .topLeading) {
            if let pole = poleHeight(index) {
                FlagPole(x: layout.left(index) + 12, foot: layout.top(index), height: pole)
                    .stroke(Color(ground.pole), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                SceneFlag(x: layout.left(index) + 12, top: layout.top(index) - pole)
                    .fill(Color(colors.flag))
            }
            StepFace(layout: layout, index: index)
                .fill(Color(colors.face))
            if index > 0 {
                StepFlecks(layout: layout, index: index)
                    .stroke(Color(colors.fleck), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
            StepGrass(layout: layout, index: index)
                .fill(Color(colors.grass))
        }
        .animation(reduceMotion ? Motion.crossfade : Motion.hop, value: isReached)
    }

    private func poleHeight(_ index: Int) -> Double? {
        if index == model.target.full { return StepLayout.fullPole }
        if index == model.target.floor {
            // Never above the top step's own flag.
            let room = layout.top(index)
            return min(StepLayout.goodPole, room)
        }
        return nil
    }

    // MARK: Labels

    @ViewBuilder
    private func label(_ index: Int) -> some View {
        let isReached = index <= reached
        let lift = isReached ? model.week.flatMap { $0.lifts.indices.contains(index - 1) ? $0.lifts[index - 1] : nil } : nil
        let goal = goalName(index, isReached: isReached)
        // On the ground the cat covers the first step's corner.
        let nudge = isRoomy && index == 1 && reached == 0 ? 38.0 : (isRoomy ? 13 : 8)
        VStack(alignment: .leading, spacing: Space.xs) {
            if let lift {
                let day = Text(lift.day.date.formatted(.dateTime.weekday(.abbreviated)))
                    .typeStyle(TypeScale.footnote.weighted(.heavy))
                let medallion = Text(words.letter(lift.rotationWorkout))
                    .typeStyle(TypeScale.callout.weighted(.heavy))
                    .foregroundStyle(Color(ground.medallionInk))
                    .frame(width: Sizes.stepMedallion, height: Sizes.stepMedallion)
                    .background(Color(ground.medallion), in: Circle())
                if isRoomy {
                    HStack(spacing: Space.s) { medallion; day }
                } else {
                    medallion
                    day
                }
            }
            if let goal {
                Text(goal)
                    .typeStyle(isRoomy ? TypeScale.footnote.weighted(.heavy) : TypeScale.caption)
                    .frame(maxWidth: layout.stepWidth - nudge, alignment: .leading)
            }
        }
        .foregroundStyle(Color(isReached ? ground.reached.ink : ground.waiting.ink))
        .offset(x: layout.left(index) + nudge, y: layout.top(index) + 24)
    }

    private func goalName(_ index: Int, isReached: Bool) -> String? {
        guard model.program != nil else { return nil }
        if index == model.target.full { return "Full week" }
        if index == model.target.floor { return "Good week" }
        return index == 1 && isRoomy && !isReached ? "First lift" : nil
    }

    // MARK: The garden

    /// The flowers already open.
    private var openFlowers: Int {
        model.garden.flowers.count - max(0, model.garden.earned.count - flowersOpen)
    }

    private var flowers: some View {
        let shown = model.garden.flowers
        let spots = layout.flowerSpots(shown.count)
        return ForEach(shown.indices, id: \.self) { index in
            FlowerView(flower: shown[index], index: index, stem: ground.stem)
                .keyframeAnimator(initialValue: Double.zero, trigger: nods[index, default: 0]) { flower, degrees in
                    flower.rotationEffect(.degrees(degrees), anchor: .bottom)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(Motion.nodDegrees, duration: 0.16)
                        CubicKeyframe(-Motion.nodDegrees * 0.6, duration: 0.2)
                        CubicKeyframe(0, duration: 0.24)
                    }
                }
                .scaleEffect(index < openFlowers ? 1 : 0.01, anchor: .bottom)
                .position(x: spots[index].x, y: spots[index].y + 2 - FlowerView.size.height / 2)
        }
    }

    // MARK: Asking a flower

    /// How long a flower's note stays, in seconds.
    private static let noteLasts = 3.0

    private func height(_ index: Int) -> Double {
        StepLayout.flowerHeight(index, isGold: model.garden.flowers[index].isGold)
    }

    /// Asks the flower under the finger, or puts the last one's note away.
    private func ask(at touch: CGPoint) {
        let heights = (0..<max(0, openFlowers)).map(height)
        let flower = layout.flower(at: StepLayout.Place(x: touch.x, y: touch.y), heights: heights)
        withAnimation(Motion.crossfade) { asked = flower }
        questions += 1
        if let flower, !reduceMotion { nods[flower, default: 0] += 1 }
    }

    /// Which week the flower grew in, over its head.
    @ViewBuilder
    private var note: some View {
        if let asked, model.garden.flowers.indices.contains(asked) {
            let root = layout.flowerSpots(asked + 1)[asked]
            let said = words.flowerNote(model.garden.flowers[asked])
            let origin = layout.note(
                over: StepLayout.Place(x: root.x, y: root.y - height(asked)),
                width: noteSize.width, height: noteSize.height
            )
            VStack(alignment: .leading, spacing: 0) {
                Text(said.when)
                    .typeStyle(TypeScale.caption.weighted(.heavy))
                Text(said.what)
                    .typeStyle(TypeScale.caption)
            }
            .foregroundStyle(.inkOnFill)
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.s)
            .background(.ink, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { noteSize = $0 }
            .lift()
            // Unplaced until it has been measured once.
            .opacity(noteSize == .zero ? 0 : 1)
            .offset(x: origin.x, y: origin.y)
            .allowsHitTesting(false)
            .transition(.opacity)
            .id(questions)
        }
    }

    // MARK: The cat

    private var cat: some View {
        let feet = layout.feet(on: reached)
        let scale = Sizes.sceneCat / Mascot.catUnits
        let canvas = model.pose.canvas
        return SceneCat(pose: model.pose, isCrowned: model.laurel != nil)
            .keyframeAnimator(initialValue: Hop(), trigger: hops) { cat, hop in
                cat
                    .scaleEffect(x: hop.wide, y: hop.tall, anchor: .bottom)
                    .offset(y: hop.lift)
            } keyframes: { _ in
                KeyframeTrack(\.lift) {
                    CubicKeyframe(0, duration: 0.08)
                    CubicKeyframe(-18, duration: 0.2)
                    CubicKeyframe(0, duration: 0.2)
                    LinearKeyframe(0, duration: 0.12)
                }
                KeyframeTrack(\.wide) {
                    CubicKeyframe(1.1, duration: 0.08)
                    CubicKeyframe(0.95, duration: 0.2)
                    CubicKeyframe(1.08, duration: 0.2)
                    CubicKeyframe(1, duration: 0.12)
                }
                KeyframeTrack(\.tall) {
                    CubicKeyframe(0.86, duration: 0.08)
                    CubicKeyframe(1.07, duration: 0.2)
                    CubicKeyframe(0.9, duration: 0.2)
                    CubicKeyframe(1, duration: 0.12)
                }
            }
            // The cat's middle is 70 units in; the canvas has room to its right.
            .position(
                x: feet.x + (canvas.width / 2 - Mascot.catUnits / 2) * scale,
                y: feet.y - canvas.height * scale / 2
            )
            .animation(reduceMotion ? nil : Motion.hop, value: reached)
    }

    private struct Hop {
        var lift = 0.0
        var wide = 1.0
        var tall = 1.0
    }
}

// MARK: - Shapes

/// A step's front, with a rounded near corner.
nonisolated private struct StepFace: Shape {
    let layout: StepLayout
    let index: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let edge = StepEdge(layout: layout, index: index)
        edge.addTop(to: &path)
        path.addLine(to: CGPoint(x: edge.right, y: rect.maxY))
        path.addLine(to: CGPoint(x: edge.left, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// The grass along a step's top, hanging over its face in soft scallops.
nonisolated private struct StepGrass: Shape {
    let layout: StepLayout
    let index: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let edge = StepEdge(layout: layout, index: index)
        edge.addTop(to: &path)
        let y = edge.top + 11
        path.addLine(to: CGPoint(x: edge.right, y: y))
        let count = max(1, Int(((edge.right - edge.left) / 18).rounded()))
        let size = (edge.right - edge.left) / Double(count)
        for scallop in 0..<count {
            let start = edge.right - Double(scallop) * size
            path.addQuadCurve(
                to: CGPoint(x: start - size, y: y),
                control: CGPoint(x: start - size / 2, y: y + (scallop.isMultiple(of: 2) ? 7 : 11))
            )
        }
        path.closeSubpath()
        return path
    }
}

/// The line both share: up the near edge, round the corner, and along the top.
nonisolated private struct StepEdge {
    let left: Double
    let right: Double
    let top: Double
    let corner: Double

    init(layout: StepLayout, index: Int) {
        left = index == 0 ? -6 : layout.left(index)
        // A hair past the next step, so no sky shows between them.
        right = layout.left(index + 1) + 2
        top = layout.top(index)
        corner = index == 0 ? 0 : min(16, layout.rise)
    }

    func addTop(to path: inout Path) {
        path.move(to: CGPoint(x: left, y: top + corner))
        path.addQuadCurve(to: CGPoint(x: left + corner, y: top), control: CGPoint(x: left, y: top))
        path.addLine(to: CGPoint(x: right, y: top))
    }
}

nonisolated private struct StepFlecks: Shape {
    let layout: StepLayout
    let index: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let left = layout.left(index), top = layout.top(index), width = layout.stepWidth
        for (across, down, length) in [(0.8, 44.0, 7.0), (0.62, 80, 9), (0.2, 100, 7), (0.8, 112, 6)] {
            let start = CGPoint(x: left + across * width, y: top + down)
            guard start.y < rect.maxY else { continue }
            path.move(to: start)
            path.addLine(to: CGPoint(x: start.x + length, y: start.y))
        }
        return path
    }
}

nonisolated private struct FlagPole: Shape {
    let x: Double
    let foot: Double
    let height: Double

    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: x, y: foot))
            path.addLine(to: CGPoint(x: x, y: foot - height))
        }
    }
}

/// A waving flag, 40 wide.
nonisolated private struct SceneFlag: Shape {
    let x: Double
    let top: Double

    func path(in rect: CGRect) -> Path {
        func point(_ dx: Double, _ dy: Double) -> CGPoint { CGPoint(x: x + dx, y: top + dy) }
        return Path { path in
            path.move(to: point(0, 0))
            path.addCurve(to: point(40, 3), control1: point(13, -9), control2: point(26, 12))
            path.addLine(to: point(40, 26))
            path.addCurve(to: point(0, 23), control1: point(26, 35), control2: point(13, 14))
            path.closeSubpath()
        }
    }
}

/// One flower on its stem, rooted at the bottom middle.
private struct FlowerView: View {
    let flower: Garden.Flower
    let index: Int
    let stem: RGBA

    static let size = CGSize(width: 32, height: 60)

    var body: some View {
        let isGold = flower.isGold
        let height = StepLayout.flowerHeight(index, isGold: isGold)
        let radius = isGold ? 7.0 : 4.4
        let petals = isGold ? FlowerColors.gold : (index.isMultiple(of: 2) ? FlowerColors.coral : FlowerColors.white)
        Canvas { context, size in
            let middle = size.width / 2
            let head = CGPoint(x: middle, y: size.height - height)
            var stalk = Path()
            stalk.move(to: CGPoint(x: middle, y: size.height))
            stalk.addLine(to: head)
            stalk.move(to: CGPoint(x: middle, y: size.height - 7))
            stalk.addQuadCurve(
                to: CGPoint(x: middle + 7, y: size.height - 13),
                control: CGPoint(x: middle + 6, y: size.height - 8)
            )
            context.stroke(stalk, with: .color(Color(stem)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            for petal in 0..<5 {
                let angle = Double(petal) / 5 * 2 * .pi - .pi / 2
                let center = CGPoint(x: head.x + radius * cos(angle), y: head.y + radius * sin(angle))
                context.fill(dot(center, radius * 0.8), with: .color(Color(petals)))
            }
            context.fill(dot(head, radius * 0.6), with: .color(Color(isGold ? FlowerColors.goldHeart : FlowerColors.heart)))
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private func dot(_ center: CGPoint, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}
