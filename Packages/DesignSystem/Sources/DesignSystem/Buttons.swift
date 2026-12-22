#if canImport(UIKit)
import DesignTokens
import SwiftUI

/// The four kinds of labelled button, from Buttons in docs/design-tokens.md.
public enum ButtonKind: Sendable, Equatable {
    /// `ink` fill, 60 high: start a workout, log a set, move on.
    case main
    /// `field` fill, 52 high: carry on, see a finished session.
    case secondary
    /// No fill, 52 high; its medallion fills with `accent` while on.
    case toggle(isOn: Bool)
    /// `field` fill, 44 high, label in `accentText`: log body weight.
    case small
}

/// What sits in a button's medallion.
public enum MedallionContent: Sendable, Equatable {
    /// A workout's or exercise's letter, such as "A" or "A1".
    case letter(String)
    case icon(Icon)
}

/// A labelled button: a rounded rectangle with a medallion at its leading edge.
/// It squashes while held and wobbles back on release while its ring sweeps;
/// the main button's arrow nudges forward. The motion is visual only.
public struct MedallionButtonStyle: ButtonStyle {
    let kind: ButtonKind
    let medallion: MedallionContent
    let trailing: Icon?
    let detail: String?

    /// - Parameters:
    ///   - detail: a second line under the label, such as the gym and the
    ///     minutes; the button grows to fit it.
    ///   - trailing: the icon that ends the button; a main button
    ///     ends in an arrow unless it names another, such as a check to log a set.
    public init(_ kind: ButtonKind, medallion: MedallionContent, trailing: Icon? = nil, detail: String? = nil) {
        self.kind = kind
        self.medallion = medallion
        self.trailing = trailing ?? (kind == .main ? .next : nil)
        self.detail = detail
    }

    public func makeBody(configuration: Configuration) -> some View {
        MedallionButtonBody(
            kind: kind, medallion: medallion, trailing: trailing, detail: detail,
            label: configuration.label, isPressed: configuration.isPressed
        )
    }
}

extension Button {
    /// A medallion button of the given kind.
    @MainActor
    public func medallion(
        _ kind: ButtonKind, _ content: MedallionContent, trailing: Icon? = nil, detail: String? = nil
    ) -> some View {
        buttonStyle(MedallionButtonStyle(kind, medallion: content, trailing: trailing, detail: detail))
    }
}

private struct MedallionButtonBody<Label: View>: View {
    let kind: ButtonKind
    let medallion: MedallionContent
    let trailing: Icon?
    let detail: String?
    let label: Label
    let isPressed: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var taps = 0

    var body: some View {
        HStack(spacing: Space.m) {
            MedallionView(content: medallion, colors: colors, size: medallionSize, sweepTrigger: taps)
            VStack(alignment: .leading, spacing: 0) {
                label
                    .typeStyle(kind == .main || detail != nil ? TypeScale.headline : TypeScale.body)
                    .foregroundStyle(colors.label)
                if let detail {
                    Text(detail)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(kind == .main ? colors.label : .inkSoft)
                }
            }
            // At the accessibility text sizes the button grows instead of cutting off.
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .truncationMode(.tail)
            .padding(.vertical, Space.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let trailing {
                trailing.image()
                    .resizable()
                    .frame(width: Sizes.icon, height: Sizes.icon)
                    .foregroundStyle(colors.label)
                    .keyframeAnimator(initialValue: CGFloat.zero, trigger: trailing == .next ? taps : 0) { arrow, x in
                        arrow.offset(x: x)
                    } keyframes: { _ in
                        // 7 pt forward and back over 0.45 s, with a little overshoot.
                        KeyframeTrack {
                            SpringKeyframe(7, duration: 0.18, spring: .snappy)
                            SpringKeyframe(0, duration: 0.27, spring: .bouncy)
                        }
                    }
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, (height - medallionSize) / 2)
        .padding(.trailing, Space.l)
        .frame(minHeight: height)
        .frame(maxWidth: kind == .small ? nil : .infinity)
        .background(colors.fill, in: shape)
        .contentShape(shape)
        .modifier(JellyEffect(isPressed: isPressed))
        .onChange(of: isPressed) { _, pressedNow in
            if !pressedNow && !reduceMotion { taps += 1 }
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
    }

    private var height: CGFloat {
        if detail != nil { return Sizes.detailButton }
        return switch kind {
        case .main: Sizes.mainButton
        case .secondary, .toggle: Sizes.secondaryButton
        case .small: Sizes.smallButton
        }
    }

    private var medallionSize: CGFloat {
        kind == .small ? Sizes.smallButtonMedallion : Sizes.buttonMedallion
    }

    private var colors: ButtonColors {
        switch kind {
        case .main:
            ButtonColors(fill: .ink, label: .inkOnFill, medallionFill: .overlayOnInk,
                         medallionContent: .inkOnFill, ringTrack: .ringOnInk, ringSweep: .inkOnFill)
        case .secondary:
            ButtonColors(fill: .field, label: .ink, medallionFill: .surface,
                         medallionContent: .ink, ringTrack: .track, ringSweep: .accent)
        case .toggle(let isOn):
            ButtonColors(fill: .clear, label: isOn ? .accentText : .ink,
                         medallionFill: isOn ? .accent : .surface,
                         medallionContent: isOn ? .inkOnFill : .ink,
                         ringTrack: isOn ? .accent : .track, ringSweep: .accent)
        case .small:
            ButtonColors(fill: .field, label: .accentText, medallionFill: .surface,
                         medallionContent: .accentText, ringTrack: .track, ringSweep: .accent)
        }
    }
}

/// The jelly press on its own, for a chip or a name that draws its own shape.
public struct JellyButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .modifier(JellyEffect(isPressed: configuration.isPressed))
    }
}

/// A bead on the history chart. The whole column it stands in takes the tap,
/// so a crowded chart stays easy to hit; only the bead squashes.
public struct BeadColumnButtonStyle: ButtonStyle {
    let y: Double

    /// - Parameter y: the bead's middle, from the column's top.
    public init(y: Double) {
        self.y = y
    }

    public func makeBody(configuration: Configuration) -> some View {
        GeometryReader { proxy in
            configuration.label
                .modifier(JellyEffect(isPressed: configuration.isPressed, pressedScale: Motion.jellyPressScaleBead))
                .position(x: proxy.size.width / 2, y: y)
        }
        .contentShape(Rectangle())
    }
}

struct ButtonColors {
    let fill: Color
    let label: Color
    let medallionFill: Color
    let medallionContent: Color
    let ringTrack: Color
    let ringSweep: Color
}

/// The small medallion at a button's leading edge: a filled circle with a ring
/// track, and a ring that sweeps once after a tap (`ringSweep`).
struct MedallionView: View {
    let content: MedallionContent
    let colors: ButtonColors
    let size: CGFloat
    let sweepTrigger: Int

    var body: some View {
        ZStack {
            Circle().fill(colors.medallionFill)
            Circle().strokeBorder(colors.ringTrack, lineWidth: Sizes.buttonRing)
            Color.clear
                .keyframeAnimator(initialValue: CGFloat.zero, trigger: sweepTrigger) { _, progress in
                    Circle()
                        .inset(by: Sizes.buttonRing / 2)
                        .trim(from: 0, to: progress)
                        .stroke(colors.ringSweep, style: StrokeStyle(lineWidth: Sizes.buttonRing, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                } keyframes: { _ in
                    // Draws a full circle in 0.4 s, holds, and clears at 0.55 s.
                    KeyframeTrack {
                        CubicKeyframe(1, duration: 0.4)
                        LinearKeyframe(1, duration: 0.15)
                        MoveKeyframe(0)
                    }
                }
            contentView
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var contentView: some View {
        switch content {
        case .letter(let letter):
            Text(letter)
                .typeStyle(TypeScale.body)
                .foregroundStyle(colors.medallionContent)
                .minimumScaleFactor(0.7)
        case .icon(let icon):
            icon.image()
                .resizable()
                .frame(width: Sizes.icon, height: Sizes.icon)
                .foregroundStyle(colors.medallionContent)
        }
    }
}
#endif
