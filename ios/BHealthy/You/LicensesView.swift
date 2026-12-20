import DesignSystem
import DesignTokens
import SwiftUI

/// The licenses of what ships inside the app: the database library, the
/// fonts and the icons.
struct LicensesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                Text("Licenses")
                    .typeStyle(TypeScale.title)
                    .accessibilityAddTraits(.isHeader)
                license("GRDB", for: "The database", text: Self.bundled("GRDB-LICENSE"))
                license("Funnel Display and Funnel Sans", for: "The type", text: FontRegistry.license)
                license("Phosphor", for: "The icons", text: Self.bundled("Phosphor-LICENSE"))
            }
            .pageInsets()
        }
        .background(.page)
    }

    private func license(_ name: String, for use: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            CardTag(use)
            Text(name)
                .typeStyle(TypeScale.headline)
            Text(text)
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    /// A license file from the app's Licenses folder.
    private static func bundled(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return "" }
        return text
    }
}
