import ActivityKit
import DesignSystem
import DesignTokens
import SwiftUI
import WidgetKit

/// The live session's card on the Lock Screen, and its place in the Dynamic Island
/// (docs/specs/live-session.md).
struct SessionOutside: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SessionActivity.self) { context in
            LockScreenCard(next: context.state.next, rest: RestNow(context))
                .widgetURL(SessionActivity.url)
        } dynamicIsland: { context in
            let next = context.state.next, rest = RestNow(context)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    RestSun(rest: rest, width: Sizes.islandSun)
                        .padding(.leading, Space.xs)
                }
                DynamicIslandExpandedRegion(.center) {
                    NextLift(next: next)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    StillCat(pose: rest.pose(before: next), width: Sizes.islandCat)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    LogButton(next: next)
                }
            } compactLeading: {
                Text(next.map { $0.numbers ?? "Find a weight" } ?? "Done")
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.leading, Space.xs)
                    .accessibilityLabel(next.map(\.spoken) ?? "Every set is over")
            } compactTrailing: {
                RestWords(rest: rest)
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.sunRing)
                    .frame(width: Sizes.islandTimer)
            } minimal: {
                RestWords(rest: rest)
                    .typeStyle(TypeScale.micro)
                    .foregroundStyle(.sunRing)
            }
            .widgetURL(SessionActivity.url)
        }
    }
}

/// Where the rest stands. iOS counts it down by itself and draws the activity once
/// more when it goes stale, which is set to be the moment the rest is up.
enum RestNow {
    case none
    case running(ClosedRange<Date>)
    case over

    init(_ context: ActivityViewContext<SessionActivity>) {
        self = switch context.state.rest {
        case nil: .none
        case let rest? where context.isStale || rest.upperBound <= .now: .over
        case let rest?: .running(rest)
        }
    }

    /// The cat naps while you rest, as it does in the app.
    func pose(before next: SessionActivity.NextSet?) -> Mascot.Pose {
        if next == nil { return .cheering }
        if case .running = self { return .asleep }
        return .idle
    }
}

/// The card on the Lock Screen: the sun, the set to do next, and the cat sitting on
/// the button that logs it.
private struct LockScreenCard: View {
    let next: SessionActivity.NextSet?
    let rest: RestNow

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    /// The always-on display dims a bright sky to mud, so it gets the night.
    private var isDark: Bool { colorScheme == .dark || isLuminanceReduced }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Space.l) {
                RestSun(rest: rest, width: Sizes.lockSun)
                NextLift(next: next)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.trailing, Sizes.lockCat)
            }
            .padding(.bottom, Space.m)
            .overlay(alignment: .bottomTrailing) {
                StillCat(pose: rest.pose(before: next), width: Sizes.lockCat)
            }
            LogButton(next: next)
        }
        .padding(.horizontal, Space.inset)
        .padding(.vertical, Space.l)
        .background { LinearGradient(SkyToken.sunset.colors(in: isDark ? .dark : .light)) }
        .environment(\.colorScheme, isDark ? .dark : .light)
        // Larger text wouldn't fit the height iOS gives it.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// The lift to do next and which of its sets, or that it's all over.
private struct NextLift: View {
    let next: SessionActivity.NextSet?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xxs) {
            Text(next?.lift ?? "That was the last set")
                .typeStyle(TypeScale.headline)
                .foregroundStyle(.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(next?.line ?? "Tap to finish the workout")
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.skySoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Logs the set at the numbers it names. There's none while a weight has to be found
/// first, or once nothing is left.
private struct LogButton: View {
    let next: SessionActivity.NextSet?

    var body: some View {
        if let next, let numbers = next.numbers {
            Button(intent: LogSetIntent(next.set)) {
                Text("Log \(numbers)")
                    .typeStyle(TypeScale.headline)
                    .foregroundStyle(.inkOnFill)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, Space.l)
                    .frame(maxWidth: .infinity, minHeight: Sizes.smallButton)
                    .background(.ink, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Log \(next.spoken)")
        }
    }
}

extension SessionActivity.NextSet {
    /// "Lat pulldown, set 2 of 3, 120 by 10".
    nonisolated var spoken: String {
        [lift, line.lowercased(), numbers?.replacingOccurrences(of: "×", with: "by")]
            .compactMap { $0 }
            .joined(separator: ", ")
    }
}

/// The sun, which is the rest timer here too: a ring that drains around the time left,
/// then Go. It's small while no rest runs.
private struct RestSun: View {
    let rest: RestNow
    let width: Double

    @Environment(\.colorScheme) private var colorScheme

    private var isResting: Bool {
        if case .none = rest { false } else { true }
    }

    var body: some View {
        let colors = SkyToken.sunset.colors(in: colorScheme == .dark ? .dark : .light)
        let scale = isResting ? 1 : Sizes.sunResting / Sizes.sun
        ZStack {
            Group {
                Circle().fill(Color(colors.halo)).padding(-Space.s)
                Circle().fill(Color(colors.sun))
            }
            .scaleEffect(scale)
            if case .running(let time) = rest {
                ProgressView(timerInterval: time, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(.sunRing)
                .padding(Space.xs)
                .accessibilityHidden(true)
            }
            RestWords(rest: rest)
                .typeStyle(TypeScale.headline)
                .foregroundStyle(.onSun)
                .padding(.horizontal, Space.m)
        }
        .frame(width: width, height: width)
    }
}

/// The time left, counted down by iOS, then Go.
private struct RestWords: View {
    let rest: RestNow

    var body: some View {
        switch rest {
        case .none:
            EmptyView()
        case .running(let time):
            Text(timerInterval: time, countsDown: true, showsHours: false)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        case .over:
            Text("Go")
        }
    }
}

/// The cat, holding still: nothing outside the app can blink.
private struct StillCat: View {
    let pose: Mascot.Pose
    let width: Double

    var body: some View {
        let scale = width / Mascot.catUnits
        ZStack {
            pose.layer()
            if pose == .asleep { pose.layer("-zs") }
            if pose.hasOpenEyes { pose.layer("-eyes") }
        }
        .foregroundStyle(.ink)
        .frame(width: pose.canvas.width * scale, height: pose.canvas.height * scale)
        // Its feet are a little above the art's lower edge.
        .offset(y: (pose.canvas.height - pose.feet.y) * scale)
        .accessibilityHidden(true)
    }
}
