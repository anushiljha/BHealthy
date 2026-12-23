import DesignSystem
import DesignTokens
import SwiftUI

/// Light, dark, or as the iPhone is. It's about this phone and not about training,
/// so it's kept outside the database and stays out of backups.
enum Look: String, CaseIterable {
    case system, light, dark

    /// Where the pick is kept.
    static let key = "look"

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// Nil follows the iPhone.
    fileprivate var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension View {
    /// Draws the whole app, its sheets included, in the look you picked.
    func pickedLook() -> some View {
        modifier(PickedLook())
    }
}

private struct PickedLook: ViewModifier {
    @AppStorage(Look.key) private var look = Look.system

    func body(content: Content) -> some View {
        content.preferredColorScheme(look.colorScheme)
    }
}

/// Where you pick the look. It changes at once.
struct AppearanceCard: View {
    @AppStorage(Look.key) private var look = Look.system

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            CardTag("Appearance")
            SegmentedSwitch(
                "Appearance", selection: look, options: Look.allCases, title: \.title, onSelect: { look = $0 }
            )
            Text("System follows your iPhone.")
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
        }
        .card()
    }
}
