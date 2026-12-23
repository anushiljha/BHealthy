import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// What a weight is drawn as, which also says what its number counts.
nonisolated enum WeightDrawing {
    case plate, dumbbell, pin

    @MainActor init(_ slot: SessionSlot) {
        self.init(slot.exercise, loadedWith: slot.live.loadedWith)
    }

    init(_ exercise: Exercise, loadedWith: Exercise.LoadedWith?) {
        self = switch (exercise.load, loadedWith ?? exercise.defaultLoadedWith) {
        case (.assistance, _): .pin
        case (.perHand, _), (.bodyweight, _): .dumbbell
        case (.total, .plates): .plate
        case (.total, .pin): .pin
        case (.total, .dumbbell): .dumbbell
        }
    }

    /// How it feels as the weight settles.
    var landing: HapticMoment {
        switch self {
        case .plate: .plateLanded
        case .dumbbell: .dumbbellLanded
        case .pin: .pinLanded
        }
    }
}

/// The weight as the thing you load, with its number on a wheel inside: swipe it
/// up for more, a step at a time, or tap it to type. A plate or a dumbbell shows
/// the numbers either side only while it turns, then settles. A pin stack always
/// does, and tapping one moves the pin there.
struct WeightControl: View {
    @Binding var weight: Double
    let step: Double
    let drawing: WeightDrawing
    /// What a weight counts, under the drawing.
    let caption: (Double) -> String
    /// Starts the wheel afresh when it changes: another set, or a typed number.
    let opening: Int
    /// The number being typed, while it is.
    var typing: NumberEntry?
    let edit: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isTurning = false
    @State private var landings = 0
    /// The weight before typing, to land only if it changed.
    @State private var typedOver: Double?

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if drawing != .pin {
                    WeightFace(isDumbbell: drawing == .dumbbell)
                        .scaleEffect(isTurning && !reduceMotion ? Motion.turningScale : 1)
                        .animation(isTurning ? Motion.reveal : Motion.settle, value: isTurning)
                }
                if let typing {
                    typed(typing)
                } else {
                    WeightWheel(
                        weight: $weight, step: step, isPin: drawing == .pin, isTurning: $isTurning,
                        land: land, edit: edit, caption: caption
                    )
                    .id(opening)
                }
                if drawing == .pin {
                    PinShape()
                        .fill(.pin)
                        .frame(width: Sizes.pinWidth, height: Sizes.pinWidth / 2)
                        .offset(x: Sizes.stackPinned / 2 + Space.xs)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: Sizes.wheel, height: Sizes.wheel)
            .modifier(Landing(landings: reduceMotion ? 0 : landings, isDumbbell: drawing == .dumbbell, isStill: drawing == .pin))
            Spacer(minLength: Space.xs)
            Text(caption(typing?.value ?? weight))
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
                .multilineTextAlignment(.center)
                .accessibilityHidden(true)
        }
        .frame(minHeight: Sizes.numbers)
        .onChange(of: typing == nil) { _, isDone in
            if !isDone {
                typedOver = weight
            } else if let before = typedOver {
                typedOver = nil
                if weight != before { land() }
            }
        }
    }

    private func typed(_ entry: NumberEntry) -> some View {
        TypedNumber(entry: entry, style: TypeScale.numberTyping, color: .onIron)
            .padding(.horizontal, Space.s)
            .frame(width: Sizes.stackPinned, height: Sizes.wheelRow)
            .background {
                if drawing == .pin {
                    RoundedRectangle(cornerRadius: Radius.field, style: .continuous).fill(.iron)
                }
            }
    }

    private func land() {
        landings += 1
        Haptics.play(drawing.landing)
    }
}

// MARK: - The wheel

private struct WeightWheel: View {
    @Binding var weight: Double
    let isPin: Bool
    @Binding var isTurning: Bool
    let land: () -> Void
    let edit: () -> Void
    let caption: (Double) -> String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stops: WheelStops
    @State private var centered: Int?
    /// Set while the wheel moves itself to the weight it opens at, so that
    /// doesn't tick.
    @State private var isOpening = false
    /// The weight before this turn, to land only if it changed.
    @State private var turnedFrom: Double?

    init(
        weight: Binding<Double>, step: Double, isPin: Bool, isTurning: Binding<Bool>,
        land: @escaping () -> Void, edit: @escaping () -> Void, caption: @escaping (Double) -> String
    ) {
        _weight = weight
        self.isPin = isPin
        _isTurning = isTurning
        self.land = land
        self.edit = edit
        self.caption = caption
        _stops = State(
            initialValue: WheelStops(step: step, upTo: SessionStore.maxWeight, openingAt: weight.wrappedValue)
        )
    }

    private static let space = "wheel"

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(0..<stops.count, id: \.self) { index in
                    row(index)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned(limitBehavior: .never))
        .scrollPosition(id: $centered, anchor: .center)
        .contentMargins(.vertical, (Sizes.wheel - Sizes.wheelRow) / 2, for: .scrollContent)
        .coordinateSpace(.named(Self.space))
        .mask { fade }
        .onScrollPhaseChange { _, phase in
            switch phase {
            case .interacting:
                turnedFrom = turnedFrom ?? weight
                isTurning = true
            case .idle:
                settle()
            default:
                break
            }
        }
        .onAppear {
            let target = stops.index(of: weight)
            guard target != centered else { return }
            isOpening = true
            centered = target
        }
        .onDisappear { isTurning = false }
        .onChange(of: centered) { _, index in
            guard let index else { return }
            if isOpening {
                isOpening = false
                return
            }
            let value = stops.value(at: index)
            guard value != weight else { return }
            weight = value
            Haptics.play(.rulerStep)
        }
        .contentShape(Rectangle())
        .onTapGesture { location in
            let away = location.y - Sizes.wheel / 2
            if isPin, abs(away) > Sizes.wheelRow / 2 {
                move(by: away > 0 ? 1 : -1)
            } else {
                edit()
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Weight")
        .accessibilityValue(spoken)
        .accessibilityHint("Double tap to type it")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { edit() }
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(by: 1)
            case .decrement: move(by: -1)
            @unknown default: break
            }
        }
    }

    /// "90 pounds one side, 180 both".
    private var spoken: String {
        "\(pounds(weight)) \(caption(weight))"
            .replacingOccurrences(of: "lb", with: "pounds")
            .replacingOccurrences(of: " ·", with: ",")
    }

    private func row(_ index: Int) -> some View {
        let here = centered ?? 0
        let isCentered = index == here
        // Under the pin, a weight stays on the stack.
        let isLeft = isPin && index > here
        // Plain values, since the effect runs off the main actor.
        let space = Self.space
        let rowHeight = Sizes.wheelRow
        let middle = Sizes.wheel / 2
        return Text(pounds(stops.value(at: index)))
            .typeStyle(TypeScale.numberTyping)
            .foregroundStyle(isLeft ? Color.onIronSoft : Color.onIron)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .scaleEffect(isTurning && isCentered && !isPin && !reduceMotion ? 1.12 : 1)
            .animation(isTurning ? Motion.reveal : Motion.settle, value: isTurning)
            .padding(.horizontal, Space.s)
            .frame(width: Sizes.stackPlate, height: Sizes.wheelRow)
            .visualEffect { number, proxy in
                let y = Double(proxy.frame(in: .named(space)).midY)
                let away = min(1, abs(y - middle) / rowHeight)
                return number
                    .scaleEffect(1 - 0.48 * away)
                    .opacity(1 - 0.45 * away)
            }
            .background {
                if isPin {
                    RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                        .fill(isLeft ? Color.ironSoft : Color.iron)
                        .frame(
                            width: isCentered ? Sizes.stackPinned : Sizes.stackPlate,
                            height: Sizes.wheelRow - Space.xs
                        )
                }
            }
            .frame(maxWidth: .infinity)
            .id(index)
    }

    /// The numbers either side fade toward the drawing's edge. On a plate or a
    /// dumbbell they only come in while it turns.
    private var fade: some View {
        ZStack {
            Rectangle()
                .frame(height: Sizes.wheelRow)
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.04), .init(color: .black, location: 0.34),
                    .init(color: .black, location: 0.66), .init(color: .clear, location: 0.96),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .opacity(isPin || isTurning ? 1 : 0)
            .animation(
                Motion.allowed(isTurning ? Motion.reveal : Motion.settle, reduceMotion: reduceMotion), value: isTurning
            )
        }
    }

    /// One stop at a time, for a tap on the stack and for VoiceOver.
    private func move(by offset: Int) {
        let target = min(max((centered ?? 0) + offset, 0), stops.count - 1)
        guard target != centered else { return }
        turnedFrom = turnedFrom ?? weight
        withAnimation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion)) { centered = target }
        Task {
            // The scroll view may not report a move it made itself.
            try? await Task.sleep(for: .seconds(0.3))
            settle()
        }
    }

    /// The weight has stopped and the finger is off.
    private func settle() {
        isTurning = false
        guard let before = turnedFrom else { return }
        turnedFrom = nil
        if weight != before { land() }
    }
}

// MARK: - The drawings

/// What you'd load for a lift, small, beside its name: a plate, a dumbbell or a pin
/// in its stack, or a paw print for one with no weight. The proportions are the
/// card's.
struct LoadDrawing: View {
    let exercise: Exercise
    let loadedWith: Exercise.LoadedWith?
    let size: Double

    var body: some View {
        drawing
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var drawing: some View {
        if exercise.load == .bodyweight {
            Canvas { context, size in
                let paw = PawPrint.path(
                    side: 0.8 * min(size.width, size.height), around: CGPoint(x: size.width / 2, y: size.height / 2)
                )
                context.fill(paw, with: .color(.paw))
            }
        } else {
            WeightPicture(drawing: WeightDrawing(exercise, loadedWith: loadedWith), size: size)
        }
    }
}

/// A plate, a dumbbell or a pin in its stack, `size` across and without its number.
struct WeightPicture: View {
    let drawing: WeightDrawing
    let size: Double

    var body: some View {
        Group {
            switch drawing {
            case .plate: WeightFace(isDumbbell: false)
            case .dumbbell: WeightFace(isDumbbell: true)
            case .pin: stack
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// The plate the pin is in, wider than its neighbors, with what it leaves on the
    /// stack under it.
    private var stack: some View {
        let unit = size / Sizes.wheel
        return VStack(spacing: Space.xs * unit) {
            ForEach(0..<3, id: \.self) { row in
                RoundedRectangle(cornerRadius: Radius.field * unit, style: .continuous)
                    .fill(row == 2 ? Color.ironSoft : Color.iron)
                    .frame(
                        width: (row == 1 ? Sizes.stackPinned : Sizes.stackPlate) * unit,
                        height: (Sizes.wheelRow - Space.xs) * unit
                    )
            }
        }
        .overlay {
            PinShape()
                .fill(.pin)
                .frame(width: Sizes.pinWidth * unit, height: Sizes.pinWidth * unit / 2)
                .offset(x: (Sizes.stackPinned / 2 + Space.xs) * unit)
        }
    }
}

/// A plate seen from the side, or the end of a dumbbell.
private struct WeightFace: View {
    let isDumbbell: Bool

    /// The drawing's own size.
    private static let canvas = 120.0

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / Self.canvas, y: size.height / Self.canvas)
            if isDumbbell { Self.dumbbell(context) } else { Self.plate(context) }
        }
        .accessibilityHidden(true)
    }

    private static func plate(_ context: GraphicsContext) {
        context.fill(Path(ellipseIn: CGRect(x: 0, y: 0, width: canvas, height: canvas)), with: .color(.iron))
        context.stroke(
            Path(ellipseIn: CGRect(x: 9, y: 9, width: 102, height: 102)), with: .color(.onIron.opacity(0.2)), lineWidth: 1.5
        )
        // The grips either side.
        for x in [13.0, 101] {
            let grip = Path(roundedRect: CGRect(x: x, y: 45, width: 6, height: 30), cornerRadius: 3)
            context.fill(grip, with: .color(.black.opacity(0.34)))
        }
    }

    private static func dumbbell(_ context: GraphicsContext) {
        let outer = Path(corners: WeightOutline.dumbbell)
        context.fill(outer, with: .color(.iron))
        context.stroke(outer, with: .color(.iron), style: StrokeStyle(lineWidth: 12, lineJoin: .round))
        let inner = Path(corners: [(37, 15), (83, 15), (106, 60), (83, 105), (37, 105), (14, 60)])
        context.stroke(inner, with: .color(.onIron.opacity(0.2)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
    }
}

nonisolated private extension Path {
    /// A closed shape with straight sides.
    init(corners: [(Double, Double)]) {
        self.init()
        addLines(corners.map { CGPoint(x: $0.0, y: $0.1) })
        closeSubpath()
    }
}

/// The edge of a plate, a dumbbell or the pinned weight, for a lift not done yet.
nonisolated struct WeightOutline: Shape {
    let drawing: WeightDrawing

    /// The end of a dumbbell, on a canvas 120 across.
    static let dumbbell: [(Double, Double)] = [(34, 9), (86, 9), (113, 60), (86, 111), (34, 111), (7, 60)]

    func path(in rect: CGRect) -> Path {
        switch drawing {
        case .plate:
            return Path(ellipseIn: rect)
        case .dumbbell:
            return Path(corners: Self.dumbbell)
                .applying(CGAffineTransform(scaleX: rect.width / 120, y: rect.height / 120))
        case .pin:
            let unit = rect.width / Sizes.wheel
            let size = CGSize(width: Sizes.stackPinned * unit, height: (Sizes.wheelRow - Space.xs) * unit)
            return Path(
                roundedRect: CGRect(
                    x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height
                ),
                cornerRadius: Radius.field * unit
            )
        }
    }
}

/// The pin in the stack: a rod with a round grip, twice as wide as it's high.
nonisolated private struct PinShape: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 30
        var path = Path(ellipseIn: CGRect(
            x: rect.minX + 16 * unit, y: rect.midY - 7 * unit, width: 14 * unit, height: 14 * unit
        ))
        path.addPath(Path(
            roundedRect: CGRect(x: rect.minX, y: rect.midY - 2.5 * unit, width: 20 * unit, height: 5 * unit),
            cornerRadius: 2.5 * unit
        ))
        return path
    }
}

/// How a weight settles: a plate thuds, 4 pt down and back, and a dumbbell rocks
/// one way and the other. A pin stack holds still.
private struct Landing: ViewModifier {
    let landings: Int
    let isDumbbell: Bool
    let isStill: Bool

    nonisolated struct Pose {
        var drop = 0.0
        var squash = 1.0
        var degrees = 0.0
    }

    func body(content: Content) -> some View {
        let depth = isStill ? 0.0 : isDumbbell ? 3 : 4
        let tilt = isStill || !isDumbbell ? 0.0 : 1
        let squash = isStill || isDumbbell ? 0.0 : 0.035
        let time = isDumbbell ? 0.46 : 0.38
        content
            .keyframeAnimator(initialValue: Pose(), trigger: landings) { view, pose in
                view
                    .scaleEffect(x: 1, y: pose.squash, anchor: .bottom)
                    .rotationEffect(.degrees(pose.degrees))
                    .offset(y: pose.drop)
            } keyframes: { _ in
                KeyframeTrack(\.drop) {
                    CubicKeyframe(depth, duration: 0.3 * time)
                    CubicKeyframe(-0.25 * depth, duration: 0.35 * time)
                    CubicKeyframe(0, duration: 0.35 * time)
                }
                KeyframeTrack(\.squash) {
                    CubicKeyframe(1 - squash, duration: 0.3 * time)
                    CubicKeyframe(1, duration: 0.7 * time)
                }
                KeyframeTrack(\.degrees) {
                    CubicKeyframe(-3.5 * tilt, duration: 0.22 * time)
                    CubicKeyframe(2 * tilt, duration: 0.26 * time)
                    CubicKeyframe(-0.8 * tilt, duration: 0.26 * time)
                    CubicKeyframe(0, duration: 0.26 * time)
                }
            }
    }
}
