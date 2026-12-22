#if canImport(UIKit)
import DesignTokens
import SwiftUI

/// A button that acts only once it has been held for 1.2 s, for what can't
/// be taken back with a tap: Finish, and later Delete session. A fill sweeps
/// across it while it's held (`hold`) and eases back if it's let go early.
/// VoiceOver acts on a double tap, since holding is hard to do there.
public struct HoldButton: View {
    public enum Kind: Sendable {
        /// A capsule in the header: `control`, as the back button is, filling with `accentSoft`.
        case compact
        /// The main button's size: `ink`, filling with `accent`.
        case main(MedallionContent)
    }

    private let title: String
    private let kind: Kind
    private let haptic: HapticMoment?
    private let action: () -> Void

    @State private var progress = 0.0
    /// Set once the hold completes, so letting go doesn't ease the fill back.
    @State private var completed = false

    public init(_ title: String, kind: Kind, haptic: HapticMoment? = nil, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.haptic = haptic
        self.action = action
    }

    public var body: some View {
        content
            .background {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(colors.fill)
                        Rectangle()
                            .fill(colors.progress)
                            .frame(width: geometry.size.width * progress)
                    }
                }
                .clipShape(shape)
            }
            .contentShape(shape)
            .onLongPressGesture(minimumDuration: Motion.holdDuration, maximumDistance: Sizes.touch) {
                complete()
            } onPressingChanged: { pressing in
                if pressing {
                    completed = false
                    withAnimation(Motion.hold) { progress = 1 }
                } else if !completed {
                    withAnimation(Motion.holdRelease) { progress = 0 }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(title)
            .accessibilityHint("Hold to confirm")
            .accessibilityAction { complete() }
    }

    private func complete() {
        completed = true
        if let haptic { Haptics.play(haptic) }
        action()
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { progress = 0 }
    }

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .compact:
            Text(title)
                .typeStyle(TypeScale.body)
                .foregroundStyle(.ink)
                .lineLimit(1)
                .padding(.horizontal, Space.l)
                .frame(minWidth: Sizes.touch, minHeight: Sizes.touch)
        case .main(let medallion):
            HStack(spacing: Space.m) {
                MedallionView(content: medallion, colors: mainColors, size: Sizes.buttonMedallion, sweepTrigger: 0)
                Text(title)
                    .typeStyle(TypeScale.headline)
                    .foregroundStyle(.inkOnFill)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, (Sizes.mainButton - Sizes.buttonMedallion) / 2)
            .padding(.trailing, Space.l)
            .frame(height: Sizes.mainButton)
            .frame(maxWidth: .infinity)
        }
    }

    private var shape: AnyShape {
        switch kind {
        case .compact: AnyShape(Capsule())
        case .main: AnyShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
        }
    }

    private var colors: (fill: Color, progress: Color) {
        switch kind {
        case .compact: (Color.control, Color.accentSoft)
        case .main: (Color.ink, Color.accent)
        }
    }

    private var mainColors: ButtonColors {
        ButtonColors(fill: .ink, label: .inkOnFill, medallionFill: .overlayOnInk,
                     medallionContent: .inkOnFill, ringTrack: .ringOnInk, ringSweep: .inkOnFill)
    }
}
#endif
