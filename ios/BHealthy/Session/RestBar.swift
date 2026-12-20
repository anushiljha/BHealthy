import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The rest bar and the mascot above it. It ticks once a second: the ring
/// drains, the countdown reaches zero at the top of the plan's window, and
/// the bar turns `accent` and pops when it's time to go.
struct RestBar: View {
    let store: SessionStore
    let rest: SessionStore.Rest
    let words: SessionWords

    var body: some View {
        TimelineView(.periodic(from: rest.started, by: 1)) { context in
            RestBarFace(
                store: store,
                rest: rest,
                words: words,
                elapsed: max(0, context.date.timeIntervalSince(rest.started))
            )
        }
    }
}

private struct RestBarFace: View {
    let store: SessionStore
    let rest: SessionStore.Rest
    let words: SessionWords
    let elapsed: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var phase: RestClock.Phase {
        rest.clock.phase(after: elapsed)
    }

    private var next: SessionSlot? {
        rest.next.flatMap { store.slot($0) }
    }

    var body: some View {
        let phase = self.phase
        let secondsLeft = rest.clock.secondsLeft(after: elapsed)
        VStack(alignment: .leading, spacing: Sizes.restBarGap) {
            bubble(phase)
            HStack(spacing: Space.m) {
                ring(phase)
                VStack(alignment: .leading, spacing: 0) {
                    Text(words.clock(secondsLeft))
                        .typeStyle(TypeScale.timer)
                        .foregroundStyle(text(phase))
                        .contentTransition(reduceMotion ? .identity : .numericText(countsDown: secondsLeft > 0))
                        .animation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion), value: secondsLeft)
                    Text(words.restCaption(phase, next: next))
                        .typeStyle(TypeScale.caption)
                        .foregroundStyle(phase == .go ? Color.inkOnFill : Color.inkSoft)
                        .lineLimit(1)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: Space.xs)
                Button("+15 s") { store.addRest() }
                    .buttonStyle(.plain)
                    .typeStyle(TypeScale.callout.weighted(.bold))
                    .foregroundStyle(text(phase))
                    .padding(.horizontal, Space.m)
                    .frame(height: Sizes.restRing)
                    .background(buttonFill(phase), in: Capsule())
                    .frame(minHeight: Sizes.touch)
                    .accessibilityLabel("Add 15 seconds")
                Button {
                    store.endRest()
                } label: {
                    Icon.skip.image()
                        .resizable()
                        .frame(width: Sizes.icon, height: Sizes.icon)
                        .foregroundStyle(text(phase))
                        .frame(width: Sizes.restRing, height: Sizes.restRing)
                        .background(buttonFill(phase), in: Circle())
                        .frame(width: Sizes.touch, height: Sizes.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Skip rest")
            }
            .padding(.leading, (Sizes.restBar - Sizes.restRing) / 2)
            .padding(.trailing, Space.xs)
            .frame(height: Sizes.restBar)
            .background(phase == .go ? Color.accent : Color.surface, in: Capsule())
            .lift()
            // `celebrate`: a pop to 104.5% as the rest turns Go.
            .keyframeAnimator(initialValue: 1.0, trigger: !reduceMotion && phase == .go) { bar, scale in
                bar.scaleEffect(scale)
            } keyframes: { _ in
                KeyframeTrack {
                    SpringKeyframe(1.045, duration: 0.2, spring: .bouncy)
                    SpringKeyframe(1, duration: 0.35, spring: .bouncy)
                }
            }
            .animation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion) ?? Motion.crossfade, value: phase)
        }
    }

    /// The mascot beside its speech bubble, coaching the next exercise. The
    /// mascot is an empty slot until it's drawn.
    private func bubble(_ phase: RestClock.Phase) -> some View {
        HStack(alignment: .bottom, spacing: Space.s) {
            MascotSlot(size: Sizes.mascotRest)
            Text(words.bubble(phase, next: next, lastTime: rest.next.flatMap { store.lastTime($0) }))
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Space.m)
                .background(.surface, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                .lift()
            Spacer(minLength: 0)
        }
    }

    /// A ring that drains to empty at the top of the window, with the next
    /// exercise's tag inside.
    private func ring(_ phase: RestClock.Phase) -> some View {
        ZStack {
            Circle().stroke(phase == .go ? Color.overlayOnAccent : Color.field, lineWidth: Sizes.ring)
            Circle()
                .trim(from: 0, to: rest.clock.remainingFraction(after: elapsed))
                .stroke(ringColor(phase), style: StrokeStyle(lineWidth: Sizes.ring, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // `drain`: one step a second, kept with Reduce Motion since it's information.
                .animation(.linear(duration: 1), value: elapsed)
            Text(next?.tag ?? "")
                .typeStyle(TypeScale.micro)
                .foregroundStyle(text(phase))
        }
        .frame(width: Sizes.restRing - Sizes.ring, height: Sizes.restRing - Sizes.ring)
        .accessibilityHidden(true)
    }

    private func ringColor(_ phase: RestClock.Phase) -> Color {
        switch phase {
        case .resting: .inkSoft
        case .okToGo: .accent
        case .go: .inkOnFill
        }
    }

    private func text(_ phase: RestClock.Phase) -> Color {
        phase == .go ? .inkOnFill : .ink
    }

    private func buttonFill(_ phase: RestClock.Phase) -> Color {
        phase == .go ? .overlayOnAccent : .field
    }
}
