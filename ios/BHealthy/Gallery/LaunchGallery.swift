#if DEBUG
import DesignSystem
import DesignTokens
import SwiftUI

/// The launch for the cat's poses, to play or to scrub through. Debug builds
/// only: the app itself plays it on a cold start, for the day's own moment.
struct LaunchGallery: View {
    @State private var pose = Mascot.Pose.idle
    @State private var time = 0.0
    @State private var start: Date?

    var body: some View {
        VStack(spacing: Space.l) {
            GeometryReader { proxy in
                let cat = CGSize(width: pose.canvas.width, height: pose.canvas.height).scaled(by: Sizes.sceneCat / Mascot.catUnits)
                let spot = CGRect(origin: CGPoint(x: proxy.size.width * 0.4, y: proxy.size.height * 0.2), size: cat)
                TimelineView(.animation(paused: start == nil)) { context in
                    let now = start.map { min(context.date.timeIntervalSince($0), LaunchSequence.duration) } ?? time
                    LaunchScene(spot: LaunchState.Spot(pose: pose, frame: spot), size: proxy.size, time: now)
                }
                .background(Color(SkyToken.morning.colors(in: .light).middle))
            }
            .clipShape(.rect(cornerRadius: Radius.sheet))
            SegmentedSwitch(
                "Pose", selection: pose, options: [.idle, .asleep, .cheering, .umbrella],
                title: { [.idle: "Idle", .asleep: "Asleep", .cheering: "Win", .umbrella: "Rain"][$0] ?? "" },
                onSelect: { pose = $0; start = .now }
            )
            Slider(value: Binding { time } set: { time = $0; start = nil }, in: 0...LaunchSequence.duration)
                .tint(.accent)
        }
        .padding(Space.inset)
        .background(.page)
    }
}

private extension CGSize {
    func scaled(by scale: Double) -> CGSize { CGSize(width: width * scale, height: height * scale) }
}
#endif
