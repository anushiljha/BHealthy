import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The reps: the number, and a paw print for each in rows of five. Tap the print
/// you got to, or drag along them. Seconds, meters and steps are only typed.
struct RepsControl: View {
    @Binding var count: Int
    let target: Target
    let caption: String
    /// Larger, with no weight beside it.
    let isAlone: Bool
    var typing: NumberEntry?
    let edit: () -> Void

    /// Set when the control appears, so the rows don't move under a finger.
    @State private var grid: PawGrid

    init(
        count: Binding<Int>, target: Target, caption: String, isAlone: Bool, typing: NumberEntry? = nil,
        edit: @escaping () -> Void
    ) {
        _count = count
        self.target = target
        self.caption = caption
        self.isAlone = isAlone
        self.typing = typing
        self.edit = edit
        _grid = State(initialValue: PawGrid(reaching: count.wrappedValue, top: target.range.high))
    }

    var body: some View {
        VStack(spacing: Space.xs) {
            if target.kind != .reps { Spacer(minLength: 0) }
            number
            if target.kind == .reps {
                Spacer(minLength: 0)
                paws
            }
            Spacer(minLength: 0)
            Text(caption)
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
                .multilineTextAlignment(.center)
                .accessibilityHidden(true)
        }
        .frame(minHeight: Sizes.numbers)
    }

    @ViewBuilder
    private var number: some View {
        if let typing {
            TypedNumber(entry: typing, style: TypeScale.number, color: .ink)
                .frame(minHeight: TypeScale.number.lineHeight)
        } else {
            Button(action: edit) {
                Text("\(count)")
                    .typeStyle(TypeScale.number)
                    .foregroundStyle(.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(minWidth: Sizes.mainButton, minHeight: TypeScale.number.lineHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(caption)
            .accessibilityValue("\(count)")
            .accessibilityHint("Double tap to type it")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: count += step
                case .decrement: count = max(0, count - step)
                @unknown default: break
                }
            }
        }
    }

    /// VoiceOver's swipe up and down.
    private var step: Int {
        switch target.kind {
        case .reps: 1
        case .seconds: 5
        case .meters, .steps: 10
        }
    }

    private var paws: some View {
        let row = isAlone ? Sizes.pawRowAlone : grid.rows > 3 ? Sizes.pawRowOfFour : Sizes.pawRow
        let size = CGSize(width: isAlone ? Sizes.pawsAlone : Sizes.paws, height: row * Double(grid.rows))
        return Canvas { context, size in
            let across = Double(size.width) / Double(PawGrid.perRow)
            let down = Double(size.height) / Double(grid.rows)
            let side = min(across, down) - Space.xs
            for index in 0..<grid.prints {
                let middle = CGPoint(
                    x: (Double(index % PawGrid.perRow) + 0.5) * across,
                    y: (Double(index / PawGrid.perRow) + 0.5) * down
                )
                let isDone = index < count
                // Past the top of the target they're fainter.
                let empty = Color.pawEmpty.opacity(index < target.range.high ? 1 : 0.4)
                context.fill(
                    PawPrint.path(side: side, around: middle), with: .color(isDone ? Color.paw : empty)
                )
            }
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { touch in
                    let new = grid.count(
                        atX: touch.location.x, y: touch.location.y, width: size.width, height: size.height
                    )
                    guard new != count else { return }
                    count = new
                    Haptics.play(.rulerStep)
                }
        )
        // The number above says it and changes it too.
        .accessibilityHidden(true)
    }
}

/// The cat's paw, from the live session's drawings: a pad and four toes.
nonisolated enum PawPrint {
    /// The drawing's own size.
    private static let canvas = 24.0

    static func path(side: Double, around middle: CGPoint) -> Path {
        let scale = side / canvas
        return drawing.applying(
            CGAffineTransform(translationX: middle.x - side / 2, y: middle.y - side / 2).scaledBy(x: scale, y: scale)
        )
    }

    private static let drawing: Path = {
        var paw = Path()
        paw.move(to: CGPoint(x: 12, y: 11.2))
        let curves: [(Double, Double, Double, Double, Double, Double)] = [
            (8.8, 11.2, 5.4, 14.7, 5.4, 17.8), (5.4, 19.8, 6.8, 20.8, 8.6, 20.8), (9.9, 20.8, 10.8, 20.1, 12, 20.1),
            (13.2, 20.1, 14.1, 20.8, 15.4, 20.8), (17.2, 20.8, 18.6, 19.8, 18.6, 17.8), (18.6, 14.7, 15.2, 11.2, 12, 11.2),
        ]
        for curve in curves {
            paw.addCurve(
                to: CGPoint(x: curve.4, y: curve.5),
                control1: CGPoint(x: curve.0, y: curve.1), control2: CGPoint(x: curve.2, y: curve.3)
            )
        }
        paw.closeSubpath()
        let toes: [(x: Double, y: Double, halfWidth: Double, halfHeight: Double, degrees: Double)] = [
            (8.7, 6.2, 2.2, 3, 0), (15.3, 6.2, 2.2, 3, 0), (4, 11.2, 1.9, 2.6, -20), (20, 11.2, 1.9, 2.6, 20),
        ]
        for (x, y, halfWidth, halfHeight, degrees) in toes {
            let toe = Path(ellipseIn: CGRect(x: -halfWidth, y: -halfHeight, width: 2 * halfWidth, height: 2 * halfHeight))
            paw.addPath(toe, transform: CGAffineTransform(translationX: x, y: y).rotated(by: degrees * .pi / 180))
        }
        return paw
    }()
}
