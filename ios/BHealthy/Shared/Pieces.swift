import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI
import UIKit

extension View {
    /// A `surface` card with the card radius, the app's one container.
    func card() -> some View {
        padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    /// The page every tab sits on, with the side insets.
    func pageInsets() -> some View {
        padding(.horizontal, Space.inset)
            .padding(.vertical, Space.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Selects a text field's whole text as its keyboard opens, so the first
    /// digit typed replaces the old number. For a view with one text field.
    func selectsAllWhenFocused() -> some View {
        onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { note in
            guard let field = note.object as? UITextField else { return }
            // The system places the cursor just after this, so select next.
            Task { @MainActor in
                field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument)
            }
        }
    }
}

/// The pairing every empty state uses: the cat and a duotone icon.
struct EmptyStateArt: View {
    let icon: Icon

    var body: some View {
        HStack(alignment: .bottom, spacing: Space.m) {
            Mascot(pose: .waving, width: Sizes.mascotSlot)
            icon.image(.duotone)
                .resizable()
                .frame(width: Sizes.emptyStateIcon, height: Sizes.emptyStateIcon)
                .foregroundStyle(.accentText)
                .accessibilityHidden(true)
        }
    }
}

/// A small capitals label over a card's title, such as PLAN.
struct CardTag: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text.uppercased())
            .typeStyle(TypeScale.tag)
            .foregroundStyle(.inkSoft)
    }
}

/// Pounds as the app writes them: "170.6", "2.5", "100".
func pounds(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(0...2)))
}

/// What a lift's weight counts, for VoiceOver: "90 pounds one side".
func spokenPounds(_ weight: Double, load: Exercise.Load, loadedWith: Exercise.LoadedWith?) -> String {
    let lb = "\(pounds(weight)) pounds"
    return switch (load, loadedWith) {
    case (.assistance, _): "\(lb) of help"
    case (.bodyweight, _): "\(lb) added"
    case (.perHand, _): "\(lb) each hand"
    case (.total, .plates): "\(lb) one side"
    case (.total, _): lb
    }
}

extension BodyWeightUnit {
    /// A stored body weight as it's shown and typed: "175", "79.4".
    func number(_ pounds: Double) -> String {
        shown(pounds).formatted(.number.precision(.fractionLength(0...1)))
    }

    /// The unit in full, for VoiceOver.
    var spoken: String {
        switch self {
        case .pounds: "pounds"
        case .kilograms: "kilograms"
        }
    }
}

/// "1 phase", "4 workouts".
func counted(_ count: Int, _ singular: String, _ plural: String) -> String {
    "\(count) \(count == 1 ? singular : plural)"
}
