import DesignSystem
import DesignTokens
import SwiftUI

/// Where an address on your computer is typed or pasted, on a card of its own.
struct AddressField: View {
    @Binding var address: String
    let submit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("Address")
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
                .accessibilityHidden(true)
            TextField("https://", text: $address)
                .textContentType(.URL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .onSubmit(submit)
                .typeStyle(TypeScale.body)
                .foregroundStyle(.ink)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Sizes.touch)
                .background(.field, in: .rect(cornerRadius: Radius.field, style: .continuous))
                .accessibilityLabel("Address")
        }
        .card()
    }
}

extension String {
    /// Nothing typed yet, or only spaces.
    var isBlank: Bool {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
