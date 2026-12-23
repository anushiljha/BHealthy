import DesignSystem
import DesignTokens
import SwiftUI

/// Where an address on your computer is typed or pasted, on a card of its own.
struct AddressField: View {
    @Binding var address: String
    let submit: () -> Void
    @FocusState private var isFocused: Bool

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
                .focused($isFocused)
                .onSubmit(submit)
                .typeStyle(TypeScale.body)
                .foregroundStyle(.ink)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Sizes.touch)
                .background(.field, in: .rect(cornerRadius: Radius.field, style: .continuous))
                // The whole box takes a tap, not only the line of text in it.
                .contentShape(.rect)
                .onTapGesture { isFocused = true }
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
