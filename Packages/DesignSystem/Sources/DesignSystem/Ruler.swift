#if canImport(UIKit)
import DesignTokens
import SwiftUI

/// The ruler from the live-session mockups: a fixed `accent` marker with the
/// scale sliding under it, one step per `stepWidth` points. Each step that
/// passes the marker ticks like a dial's detent. Body weight uses it first;
/// weight and reps use it in the live session, where it also marks last
/// time's value with a notch and the target range with an `accentZone` line.
public struct Ruler: View {
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double
    private let labelEvery: Int
    private let label: (Double) -> String
    private let accessibilityName: String
    private let stepWidth: CGFloat
    private let notch: Double?
    private let zone: ClosedRange<Double>?

    /// - Parameters:
    ///   - labelEvery: how many steps lie between labelled ticks.
    ///   - label: the text under a labelled tick.
    ///   - stepWidth: points per step: 12 for weights, 24 for reps.
    ///   - notch: a value to mark, such as last time's.
    ///   - zone: a range to underline, such as the target reps.
    public init(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double,
        labelEvery: Int,
        accessibilityName: String,
        stepWidth: CGFloat = Sizes.rulerStep,
        notch: Double? = nil,
        zone: ClosedRange<Double>? = nil,
        label: @escaping (Double) -> String
    ) {
        precondition(step > 0 && labelEvery > 0, "A ruler needs a step and a label spacing above 0.")
        _value = value
        self.range = range
        self.step = step
        self.labelEvery = labelEvery
        self.label = label
        self.accessibilityName = accessibilityName
        self.stepWidth = stepWidth
        self.notch = notch
        self.zone = zone
    }

    @State private var position: Int?
    /// Set while the ruler moves itself to a typed value, so that move
    /// doesn't tick.
    @State private var isFollowingValue = false

    private var stepCount: Int {
        Int(((range.upperBound - range.lowerBound) / step).rounded())
    }

    private func index(of value: Double) -> Int {
        let raw = Int(((value - range.lowerBound) / step).rounded())
        return min(max(raw, 0), stepCount)
    }

    private func value(at index: Int) -> Double {
        // Rounded to the step so 0.1 steps don't drift into 170.60000000000002.
        let exact = range.lowerBound + Double(index) * step
        return (exact / step).rounded() * step
    }

    public var body: some View {
        GeometryReader { geometry in
            let sideMargin = max(0, (geometry.size.width - stepWidth) / 2)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(0...stepCount, id: \.self) { index in
                        tick(index)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position, anchor: .center)
            .contentMargins(.horizontal, sideMargin, for: .scrollContent)
            .mask(edgeFade)
            .overlay(alignment: .top) {
                Capsule()
                    .fill(.accent)
                    .frame(width: Sizes.rulerMarkerWidth, height: Sizes.rulerTickMajor)
                    .padding(.top, marksHeight)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: Sizes.ruler + marksHeight)
        .onAppear {
            // Coming back into view can find the position kept. Marking a move
            // that never comes would swallow the next real one.
            let target = index(of: value)
            guard target != position else { return }
            isFollowingValue = true
            position = target
        }
        .onChange(of: position) { _, newPosition in
            guard let newPosition else { return }
            if isFollowingValue {
                isFollowingValue = false
                return
            }
            let newValue = value(at: newPosition)
            if newValue != value {
                value = newValue
                Haptics.play(.rulerStep)
            }
        }
        .onChange(of: value) { _, newValue in
            let target = index(of: newValue)
            if target != position {
                isFollowingValue = true
                withAnimation(Motion.snappy) { position = target }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(label(value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = value(at: min(index(of: value) + 1, stepCount))
            case .decrement: value = value(at: max(index(of: value) - 1, 0))
            @unknown default: break
            }
        }
    }

    /// One step's slot: a tick in its middle, and a label under every
    /// `labelEvery`th tick. With marks, a strip above the tick carries a
    /// piece of the zone line and, on last time's value, the notch.
    private func tick(_ index: Int) -> some View {
        let isMajor = index % labelEvery == 0
        return VStack(spacing: 0) {
            if hasMarks {
                marks(index)
            }
            VStack(spacing: Space.xxs) {
                Capsule()
                    .fill(isMajor ? Color.tickMajor : Color.tickMinor)
                    .frame(width: Sizes.rulerTickWidth, height: isMajor ? Sizes.rulerTickMajor : Sizes.rulerTickMinor)
                    .frame(height: Sizes.rulerTickMajor, alignment: .top)
                if isMajor {
                    Text(label(value(at: index)))
                        .typeStyle(TypeScale.micro)
                        .foregroundStyle(.inkSoft)
                        .fixedSize()
                }
            }
            .frame(width: stepWidth, height: Sizes.ruler, alignment: .top)
        }
        .id(index)
    }

    private var hasMarks: Bool {
        zone != nil || notch != nil
    }

    /// The zone line runs from the first tick in the range to the last, so
    /// each slot draws its left half when the tick before is in the zone too,
    /// and its right half when the tick after is.
    private func marks(_ index: Int) -> some View {
        let inZone = { (i: Int) -> Bool in
            guard i >= 0, i <= stepCount, let zone else { return false }
            return zone.contains(value(at: i))
        }
        let here = inZone(index)
        let isNotch = notch.map { self.index(of: $0) == index } ?? false
        return ZStack(alignment: .bottom) {
            HStack(spacing: 0) {
                Rectangle().fill(here && inZone(index - 1) ? Color.accentZone : Color.clear)
                Rectangle().fill(here && inZone(index + 1) ? Color.accentZone : Color.clear)
            }
            .frame(height: Sizes.rulerZone)
            if isNotch {
                NotchShape()
                    .fill(.inkSoft)
                    .frame(width: Sizes.rulerNotch, height: Sizes.rulerNotch * 0.75)
                    .padding(.bottom, Sizes.rulerZone + Space.xxs)
            }
        }
        .frame(width: stepWidth, height: marksHeight, alignment: .bottom)
    }

    /// The strip above the ticks that holds the notch and the zone line.
    private var marksHeight: CGFloat {
        hasMarks ? Sizes.rulerNotch * 0.75 + Space.xxs + Sizes.rulerZone + Space.xs : 0
    }

    /// The ends fade out, so the scale reads as running on past the edges.
    private var edgeFade: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.18),
                .init(color: .black, location: 0.82),
                .init(color: .clear, location: 1),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}
/// The notch over last time's value: a small triangle pointing down at the tick.
private struct NotchShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
#endif
