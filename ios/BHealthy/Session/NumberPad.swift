import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The app's own keys for a number, inside the card. The iPhone's number keyboard
/// has no Done of its own and covers half the screen.
struct NumberPad: View {
    let takesPoint: Bool
    let press: (NumberEntry.Key) -> Void

    private var keys: [NumberEntry.Key?] {
        let digits: [NumberEntry.Key?] = (1...9).map { NumberEntry.Key.digit($0) }
        return digits + [takesPoint ? .point : nil, .digit(0), .delete]
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3), spacing: 0) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                if let key {
                    Button { press(key) } label: { label(key) }
                        .buttonStyle(PadKeyStyle())
                        .accessibilityLabel(name(key))
                } else {
                    Color.clear
                }
            }
        }
        .foregroundStyle(.ink)
    }

    @ViewBuilder
    private func label(_ key: NumberEntry.Key) -> some View {
        switch key {
        case .digit, .point:
            Text(name(key) == "Point" ? "." : name(key))
                .typeStyle(TypeScale.title)
                .lineLimit(1)
        case .delete:
            Icon.deleteDigit.image()
                .resizable()
                .frame(width: Space.xl, height: Space.xl)
        }
    }

    private func name(_ key: NumberEntry.Key) -> String {
        switch key {
        case .digit(let digit): "\(digit)"
        case .point: "Point"
        case .delete: "Delete"
        }
    }
}

/// A key lights up while it's held, and stays silent.
private struct PadKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, minHeight: Sizes.padKey)
            .background(
                configuration.isPressed ? Color.field : Color.clear,
                in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
            )
            .contentShape(Rectangle())
    }
}

/// A number while it's typed: marked as a whole until the first key replaces it,
/// then with a cursor at its end.
struct TypedNumber: View {
    let entry: NumberEntry
    let style: TypeToken
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Space.xxs) {
            Text(entry.text.isEmpty ? "0" : entry.text)
                .typeStyle(style)
                .foregroundStyle(entry.isUntouched ? .ink : color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if !entry.isUntouched { cursor }
        }
        .padding(.horizontal, entry.isUntouched ? Space.s : 0)
        .background {
            if entry.isUntouched {
                RoundedRectangle(cornerRadius: Radius.field, style: .continuous).fill(.fieldTyping)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Typing")
        .accessibilityValue(entry.text.isEmpty ? "Nothing yet" : entry.text)
    }

    private var cursor: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { time in
            let isOn = reduceMotion || Int(time.date.timeIntervalSinceReferenceDate * 2).isMultiple(of: 2)
            Capsule()
                .fill(.accent)
                .frame(width: Sizes.rulerMarkerWidth, height: style.size * 0.8)
                .opacity(isOn ? 1 : 0)
        }
    }
}
