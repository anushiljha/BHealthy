import DesignSystem
import DesignTokens
import SwiftUI

/// A floating island of the live session: a lift's, a block's or the warm-up's,
/// with what has grown on it and the cat when it's there. Everything on it is
/// told apart by shape: a plant for what's done, a stone for what was skipped and
/// bare soil for what's to go.
struct IsleView: View {
    enum Growth: Equatable {
        case plant(Plant), stone, soil
    }

    struct Patch: Identifiable {
        let id: Int
        let spot: IsleSpot
        let growth: Growth
        /// How tall a plant is, 1 being full grown.
        var height = 1.0
        /// A plant that grows as it appears, and how.
        var grows: Grows?
    }

    /// From what height a plant grows, and how many seconds after it appears.
    struct Grows: Equatable {
        var from = 0.0
        var after = 0.0
    }

    let patches: [Patch]
    let width: Double
    /// The patch whose plant grows as it appears: the one just done.
    var fresh: Int?
    var cat: Mascot.Pose?
    var catWidth = Sizes.listCat

    private var scale: Double { width / FloatingIsle.width }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, size in
                context.scaleBy(x: size.width / FloatingIsle.width, y: size.width / FloatingIsle.width)
                Self.ground(context)
            }
            if let cat {
                // Behind the plants, which stand further to the front.
                let unit = catWidth / Mascot.catUnits
                Mascot(pose: cat, width: catWidth)
                    .offset(
                        x: FloatingIsle.feet.x * scale - cat.feet.x * unit,
                        y: FloatingIsle.feet.y * scale - cat.feet.y * unit
                    )
            }
            ForEach(patches) { patch in
                growth(patch)
            }
        }
        .frame(width: width, height: FloatingIsle.height * scale, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func growth(_ patch: Patch) -> some View {
        let spot = patch.spot
        switch patch.growth {
        case .plant(let plant):
            let size = Plant.canvas * spot.scale * patch.height * scale
            GrowingPlant(plant: plant, height: patch.height, grows: patch.grows ?? (patch.id == fresh ? Grows() : nil))
                .frame(width: size, height: size)
                .offset(x: spot.x * scale - size / 2, y: spot.y * scale - size * Plant.root / Plant.canvas)
        case .soil:
            oval(.soil, at: spot, x: 0, y: 1, halfWidth: 12, halfHeight: 4)
        case .stone:
            oval(.stone, at: spot, x: 0, y: 1, halfWidth: 11, halfHeight: 6.5)
            oval(.stoneShine, at: spot, x: -1.5, y: -0.5, halfWidth: 7, halfHeight: 3.2)
        }
    }

    /// An ellipse beside a spot's middle, in the island's units.
    private func oval(
        _ color: Color, at spot: IsleSpot, x: Double, y: Double, halfWidth: Double, halfHeight: Double
    ) -> some View {
        let size = CGSize(width: 2 * halfWidth * spot.scale * scale, height: 2 * halfHeight * spot.scale * scale)
        return Ellipse()
            .fill(color)
            .frame(width: size.width, height: size.height)
            .offset(x: (spot.x + x) * scale - size.width / 2, y: (spot.y + y) * scale - size.height / 2)
    }

    // MARK: The ground

    private static func ground(_ context: GraphicsContext) {
        context.fill(earth, with: .color(.earth))
        context.fill(earthShade, with: .color(.earthShade))
        context.fill(lip, with: .color(.turfLip))
        let turf = FloatingIsle.turf
        context.fill(
            Path(ellipseIn: CGRect(
                x: turf.x - turf.halfWidth, y: turf.y - turf.halfHeight, width: 2 * turf.halfWidth, height: 2 * turf.halfHeight
            )),
            with: .color(.turf)
        )
        context.fill(Path(ellipseIn: CGRect(x: 26, y: 20, width: 164, height: 26)), with: .color(.turfShine))
    }

    private static let earth = outline(from: (26, 44), [
        (44, 70, 64, 82, 80, 106), (92, 126, 108, 130, 126, 146),
        (142, 132, 160, 128, 176, 104), (194, 80, 218, 70, 236, 44),
    ])
    private static let earthShade = outline(from: (236, 44), [
        (218, 70, 194, 80, 176, 104), (160, 128, 142, 132, 126, 146), (136, 116, 150, 92, 148, 60),
    ])
    private static let lip = outline(from: (10, 38), [
        (8, 62, 38, 68, 60, 60), (72, 78, 90, 64, 106, 68), (122, 82, 142, 66, 158, 68),
        (178, 76, 200, 60, 214, 62), (240, 62, 252, 54, 250, 38),
    ])

    /// A closed shape from curves written as in the drawing: two control points,
    /// then where the curve ends.
    private static func outline(
        from start: (Double, Double), _ curves: [(Double, Double, Double, Double, Double, Double)]
    ) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: start.0, y: start.1))
        for curve in curves {
            path.addCurve(
                to: CGPoint(x: curve.4, y: curve.5),
                control1: CGPoint(x: curve.0, y: curve.1), control2: CGPoint(x: curve.2, y: curve.3)
            )
        }
        path.closeSubpath()
        return path
    }
}

/// A plant that grows from its root when it's new, and just stands there when
/// it isn't.
private struct GrowingPlant: View {
    let plant: Plant
    let height: Double
    let grows: IsleView.Grows?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isGrown = false

    var body: some View {
        Image("plant-\(plant.rawValue)")
            .resizable()
            .scaleEffect(
                isGrown || reduceMotion ? 1 : grows.map { max(0.01, $0.from / height) } ?? 1,
                anchor: UnitPoint(x: 0.5, y: Plant.root / Plant.canvas)
            )
            .onAppear {
                let grow = Motion.grow.delay(grows?.after ?? 0)
                withAnimation(Motion.allowed(grow, reduceMotion: reduceMotion)) { isGrown = true }
            }
    }
}
