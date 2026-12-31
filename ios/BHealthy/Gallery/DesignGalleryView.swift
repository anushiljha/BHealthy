import DesignSystem
import DesignTokens
import SwiftUI

/// Every token on one scrolling page: the app's placeholder screen until
/// Today exists, and a place to tune springs and haptics on the phone.
struct DesignGalleryView: View {
    @State private var lighterWeek = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text("Design system").typeStyle(TypeScale.title)
                    Text("Every token from docs/design-tokens.md, in this mode.")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                }
                GallerySection("Buttons") { buttons }
                GallerySection("Haptics") { haptics }
                GallerySection("Type") { typeScale }
                GallerySection("Colors") { colors }
                GallerySection("Icons") { icons }
            }
            .foregroundStyle(.ink)
            .padding(.horizontal, Space.inset)
            .padding(.vertical, Space.xl)
        }
        .background(.page)
    }

    private var buttons: some View {
        VStack(spacing: Space.m) {
            Button("Start Workout A") {}
                .medallion(.main, .letter("A"))
            Button("Carry on with Workout C") {}
                .medallion(.secondary, .letter("C"))
            Button(lighterWeek ? "End the lighter week" : "Start a lighter week") {
                lighterWeek.toggle()
            }
            .medallion(.toggle(isOn: lighterWeek), .icon(.lighterWeek))
            HStack {
                Button("Log body weight") {}
                    .medallion(.small, .icon(.add))
                Spacer(minLength: 0)
            }
        }
    }

    private var haptics: some View {
        VStack(spacing: Space.s) {
            ForEach(HapticMoment.allCases, id: \.self) { moment in
                Button(moment.label) { Haptics.play(moment) }
                    .medallion(.secondary, .icon(.next))
            }
        }
    }

    private var typeScale: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            ForEach(TypeScale.all, id: \.name) { entry in
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(entry.name.uppercased())
                        .typeStyle(TypeScale.tag)
                        .foregroundStyle(.inkSoft)
                    Text(entry.token.size >= TypeScale.headline.size ? "185 × 9" : "Barbell back squat · 3 sets of 8–10")
                        .typeStyle(entry.token)
                }
            }
        }
    }

    private var colors: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: Sizes.mainButton + Space.xl), spacing: Space.m)], spacing: Space.m) {
            ForEach(ColorToken.allCases, id: \.self) { token in
                VStack(spacing: Space.xs) {
                    RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                        .fill(Color(token: token))
                        .frame(height: Sizes.touch)
                        .lift()
                    Text(token.rawValue)
                        .typeStyle(TypeScale.micro)
                        .foregroundStyle(.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
    }

    private var icons: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: Sizes.touch), spacing: Space.m)], spacing: Space.m) {
            ForEach(Icon.allCases, id: \.self) { icon in
                ForEach(icon.weights, id: \.self) { weight in
                    icon.image(weight)
                        .resizable()
                        .frame(width: Sizes.icon, height: Sizes.icon)
                        .frame(width: Sizes.touch, height: Sizes.touch)
                        .foregroundStyle(weight == .regular ? Color.ink : Color.accentText)
                        .accessibilityLabel("\(icon.rawValue), \(weight.rawValue)")
                }
            }
        }
    }
}

/// A titled card on the gallery page.
private struct GallerySection<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text(title.uppercased())
                .typeStyle(TypeScale.tag)
                .foregroundStyle(.inkSoft)
            content
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

private extension HapticMoment {
    var label: String {
        switch self {
        case .setLogged: "Set logged"
        case .rulerStep: "A step of a weight"
        case .plateLanded: "Plate landed"
        case .dumbbellLanded: "Dumbbell landed"
        case .pinLanded: "Pin landed"
        case .supersetDone: "Superset done"
        case .restOver: "Rest over"
        case .jogStarts: "Jog starts"
        case .walkStarts: "Walk starts"
        case .workoutSaved: "Workout saved"
        case .milestone: "Milestone"
        }
    }
}

#Preview {
    DesignGalleryView()
}
