import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The sun over the islands, which is also the rest timer. It's small while no rest
/// runs. As one starts it grows and counts down, with a ring that drains around the
/// time, then says Go. Tapping it ends the rest.
struct SunView: View {
    /// Its width with a rest running.
    let width: Double
    var rest: SessionStore.Rest?
    var skip: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var pops = 0

    var body: some View {
        let colors = SkyToken.sunset.colors(in: colorScheme == .dark ? .dark : .light)
        Button(action: skip) {
            ZStack {
                halo(colors.halo, by: Space.xl)
                halo(colors.halo, by: Space.m)
                Circle().fill(Color(colors.sun))
                if let rest {
                    RestFace(rest: rest, isSmall: width < Sizes.sun)
                        .id(rest.id)
                        .transition(.opacity)
                }
            }
            .frame(width: width, height: width)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(rest != nil)
        .accessibilityHidden(rest == nil)
        .scaleEffect(rest == nil ? Sizes.sunResting / width : 1)
        .animation(Motion.allowed(Motion.sunrise, reduceMotion: reduceMotion), value: rest?.id)
        // `celebrate`, as it turns Go.
        .keyframeAnimator(initialValue: 1.0, trigger: pops) { sun, scale in
            sun.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(Motion.celebrateScale, duration: 0.36 * Motion.celebrateDuration, spring: .bouncy)
                SpringKeyframe(1, duration: 0.64 * Motion.celebrateDuration, spring: .bouncy)
            }
        }
        .onChange(of: rest?.phase) { _, phase in
            if phase == .go, !reduceMotion { pops += 1 }
        }
    }

    private func halo(_ color: RGBA, by points: Double) -> some View {
        Circle().fill(Color(color)).padding(-points)
    }
}

/// What the sun says during a rest. Only this redraws each second.
private struct RestFace: View {
    let rest: SessionStore.Rest
    let isSmall: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Between the sun's edge and its ring, and between the ring and the time.
    private static let gap = Space.xs

    var body: some View {
        ZStack {
            if rest.phase == .go {
                Text("Go")
                    .typeStyle(TypeScale.title)
            } else {
                TimelineView(.periodic(from: rest.started, by: 1)) { context in
                    countdown(after: rest.elapsed(at: context.date))
                }
            }
        }
        .foregroundStyle(.onSun)
        // Larger text wouldn't fit inside the ring.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func countdown(after elapsed: Double) -> some View {
        // The last second stays up until Go takes its place.
        let secondsLeft = max(1, rest.clock.secondsLeft(after: elapsed))
        return ZStack {
            Circle()
                // Toward the next second, so it's empty at Go and not a second late.
                .trim(from: 0, to: rest.clock.remainingFraction(after: elapsed + 1))
                .stroke(.sunRing, style: StrokeStyle(lineWidth: Sizes.ring, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(Self.gap + Sizes.ring / 2)
                // Kept with Reduce Motion, since it's information.
                .animation(Motion.drain, value: elapsed)
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                Text(SessionWords.clock(secondsLeft))
                    .typeStyle(isSmall ? TypeScale.timer : TypeScale.title)
                    .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                    .animation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion), value: secondsLeft)
                    .accessibilityLabel(SessionWords.spokenRest(secondsLeft))
                Text("skip")
                    .typeStyle(TypeScale.caption)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 2 * Self.gap + Sizes.ring)
        }
        .accessibilityAddTraits(.updatesFrequently)
    }
}
