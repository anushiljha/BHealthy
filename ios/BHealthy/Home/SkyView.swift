import DesignSystem
import DesignTokens
import SwiftUI

/// The sky, hills and weather behind Home's steps, and parts of them behind the
/// live session. It holds still, so it's drawn once per sky and size. Positions come from a 402 × 472 drawing whose
/// ground sits at the bottom, whatever the scene's height.
struct SkyView: View {
    enum Part: CaseIterable {
        case gradient, lights, hills
    }

    let sky: SkyToken
    /// Trees on the hills, one for every ten flowers.
    var trees = 0
    /// The lights are the sun or moon, stars, clouds and weather.
    var parts = Set(Part.allCases)

    @Environment(\.colorScheme) private var colorScheme

    private static let drawing = CGSize(width: 402, height: 472)
    /// Where trees stand on the far hill, in the order they grow.
    private static let treeSpots = [
        CGPoint(x: 150, y: 306), CGPoint(x: 24, y: 312), CGPoint(x: 186, y: 284), CGPoint(x: 64, y: 304),
        CGPoint(x: 222, y: 276), CGPoint(x: 112, y: 312), CGPoint(x: 252, y: 284), CGPoint(x: 44, y: 306),
        CGPoint(x: 168, y: 294), CGPoint(x: 88, y: 306), CGPoint(x: 204, y: 278), CGPoint(x: 132, y: 316),
    ]

    var body: some View {
        let colors = sky.colors(in: colorScheme == .dark ? .dark : .light)
        let isNight = colors == SkyToken.night.colors(in: .light)
        ZStack {
            if parts.contains(.gradient) {
                LinearGradient(
                    stops: [
                        .init(color: Color(colors.top), location: SkyColors.stops.top),
                        .init(color: Color(colors.middle), location: SkyColors.stops.middle),
                        .init(color: Color(colors.low), location: SkyColors.stops.low),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
            if parts != [.gradient] {
                Canvas { context, size in
                    let hasLights = parts.contains(.lights)
                    context.scaleBy(x: size.width / Self.drawing.width, y: 1)
                    if isNight && hasLights { stars(context) }
                    context.translateBy(x: 0, y: size.height - Self.drawing.height)
                    if hasLights {
                        if sky == .sunburst { rays(context, isDark: colors.isDark) }
                        sun(context, colors, isNight: isNight)
                        clouds(context, colors, isNight: isNight)
                    }
                    if parts.contains(.hills) { hills(context, colors) }
                    if sky == .rain && hasLights { rain(context) }
                    if sky == .sunburst && hasLights { confetti(context) }
                }
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Pieces

    private func sun(_ context: GraphicsContext, _ colors: SkyColors, isNight: Bool) {
        let (x, y, radius): (Double, Double, Double) = switch sky {
        case _ where isNight: (343, 105, 25)
        case .sunset: (78, 274, 38)
        case .sunburst: (249, 236, 62)
        case .rain: (343, 79, 27)
        default: (341, 93, 29)
        }
        for ring in [32.0, 14.0] {
            context.fill(circle(x, y, radius + ring), with: .color(Color(colors.halo)))
        }
        context.fill(circle(x, y, radius), with: .color(Color(colors.sun)))
    }

    private func clouds(_ context: GraphicsContext, _ colors: SkyColors, isNight: Bool) {
        let puffs: [(Double, Double, Double)] = switch sky {
        case _ where isNight: [(30, 236, 0.9)]
        case .sunset: [(262, 222, 0.7), (124, 212, 0.6)]
        case .rain: [(276, 126, 1.25), (24, 226, 1)]
        case .sunburst: []
        default: [(118, 244, 1)]
        }
        for (x, y, scale) in puffs {
            // One path, so see-through circles don't darken where they meet.
            var cloud = Path()
            for (dx, dy, radius) in [(7.0, -11.0, 13.0), (26.6, -20.3, 19.0), (54.5, -15.0, 17.0)] {
                cloud.addPath(circle(x + dx * scale, y + dy * scale, radius * scale))
            }
            cloud.addRect(CGRect(x: x + 7 * scale, y: y - 18 * scale, width: 48 * scale, height: 20 * scale))
            context.fill(cloud, with: .color(Color(colors.cloud)))
        }
    }

    private func hills(_ context: GraphicsContext, _ colors: SkyColors) {
        var far = Path()
        far.move(to: CGPoint(x: -10, y: 330))
        far.addCurve(to: CGPoint(x: 128, y: 316), control1: CGPoint(x: 40, y: 286), control2: CGPoint(x: 86, y: 292))
        far.addCurve(to: CGPoint(x: 282, y: 300), control1: CGPoint(x: 170, y: 270), control2: CGPoint(x: 232, y: 262))
        far.addCurve(to: CGPoint(x: 412, y: 286), control1: CGPoint(x: 326, y: 262), control2: CGPoint(x: 372, y: 262))
        close(&far)
        context.fill(far, with: .color(Color(colors.hillFar)))

        for spot in Self.treeSpots.prefix(trees) {
            let trunk = Path(roundedRect: CGRect(x: spot.x - 2, y: spot.y - 10, width: 4, height: 16), cornerRadius: 2)
            context.fill(trunk, with: .color(Color(colors.ground.pole)))
            var crown = circle(spot.x, spot.y - 20, 11)
            crown.addPath(circle(spot.x - 7, spot.y - 13, 7))
            crown.addPath(circle(spot.x + 7, spot.y - 13, 7))
            context.fill(crown, with: .color(Color(colors.ground.reached.fleck)))
        }

        var near = Path()
        near.move(to: CGPoint(x: -10, y: 372))
        near.addCurve(to: CGPoint(x: 150, y: 366), control1: CGPoint(x: 44, y: 332), control2: CGPoint(x: 104, y: 342))
        near.addCurve(to: CGPoint(x: 412, y: 372), control1: CGPoint(x: 214, y: 330), control2: CGPoint(x: 300, y: 336))
        close(&near)
        context.fill(near, with: .color(Color(colors.hillNear)))
    }

    private func close(_ hill: inout Path) {
        hill.addLine(to: CGPoint(x: 412, y: Self.drawing.height))
        hill.addLine(to: CGPoint(x: -10, y: Self.drawing.height))
        hill.closeSubpath()
    }

    private func stars(_ context: GraphicsContext) {
        let spots: [(Double, Double)] = [
            (30, 34), (96, 22), (176, 40), (236, 26), (282, 58), (372, 30), (384, 96),
            (262, 116), (362, 214), (26, 204), (74, 250), (142, 208), (190, 176), (246, 196),
        ]
        for (x, y) in spots {
            context.fill(circle(x, y, 1.5), with: .color(Color(FlowerColors.star)))
        }
    }

    private func rays(_ context: GraphicsContext, isDark: Bool) {
        let center = CGPoint(x: 249, y: 236)
        var rays = Path()
        for index in 0..<14 {
            let start = Double(index) / 14 * 2 * .pi
            rays.move(to: center)
            for angle in [start, start + 0.2] {
                rays.addLine(to: CGPoint(x: center.x + 520 * cos(angle), y: center.y + 520 * sin(angle)))
            }
            rays.closeSubpath()
        }
        context.fill(rays, with: .color(Color(isDark ? FlowerColors.rayOnDark : FlowerColors.ray)))
    }

    private func rain(_ context: GraphicsContext) {
        var drops = Path()
        for index in 0..<46 {
            let start = CGPoint(x: Double(index * 67 % 410), y: Double(index * 113 % 470))
            drops.move(to: start)
            drops.addLine(to: CGPoint(x: start.x - 3, y: start.y + 13))
        }
        context.stroke(drops, with: .color(Color(FlowerColors.rain)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }

    private func confetti(_ context: GraphicsContext) {
        let spots: [(Double, Double)] = [
            (177, 206), (184, 240), (153, 206), (327, 181), (306, 206), (287, 177), (357, 212),
            (338, 156), (373, 182), (150, 254), (163, 294), (136, 224),
        ]
        for (index, spot) in spots.enumerated() {
            var piece = context
            piece.translateBy(x: spot.0, y: spot.1)
            piece.rotate(by: .degrees(Double(index * 37)))
            let color = FlowerColors.confetti[index % FlowerColors.confetti.count]
            piece.fill(Path(CGRect(x: -4, y: -4, width: 8, height: 8)), with: .color(Color(color)))
        }
    }

    private func circle(_ x: Double, _ y: Double, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}
