import DesignSystem
import DesignTokens
import SwiftUI

/// The live session's card, under the scene: as tall as what's on it, and
/// scrolling only where large text doesn't fit.
struct SheetCard<Content: View>: View {
    @ViewBuilder let content: Content

    @State private var height: CGFloat?

    var body: some View {
        ScrollView {
            content
                .foregroundStyle(.ink)
                .padding(.horizontal, Space.inset)
                .padding(.vertical, Space.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    self.height = height
                }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: height)
        .background {
            SheetTop()
                .fill(.sheet)
                .ignoresSafeArea(edges: .bottom)
        }
        .layoutPriority(1)
    }
}

/// The rounded top of the card, and of the strip behind it.
nonisolated struct SheetTop: Shape {
    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(
            topLeadingRadius: Radius.sheet, topTrailingRadius: Radius.sheet, style: .continuous
        )
        .path(in: rect)
    }
}

/// An icon button on the sky, with nothing behind it.
struct SkyButton: View {
    private let icon: Icon
    private let label: String
    private let action: () -> Void

    init(_ icon: Icon, _ label: String, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            icon.image()
                .resizable()
                .frame(width: Sizes.icon, height: Sizes.icon)
                .foregroundStyle(.ink)
                .frame(width: Sizes.touch, height: Sizes.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A quiet button of words alone, such as Skip or Cancel.
struct WordButton: View {
    private let title: String
    private let color: Color
    private let alignment: Alignment
    private let action: () -> Void

    init(_ title: String, color: Color = .ink, alignment: Alignment = .center, action: @escaping () -> Void) {
        self.title = title
        self.color = color
        self.alignment = alignment
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .typeStyle(TypeScale.body)
                .foregroundStyle(color)
                .frame(minWidth: Sizes.touch, minHeight: Sizes.touch, alignment: alignment)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The hills and the small sun at rest, behind the islands.
struct StageBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let colors = SkyToken.sunset.colors(in: colorScheme == .dark ? .dark : .light)
        SkyView(sky: .sunset, parts: [.hills])
            .overlay(alignment: .top) {
                Circle()
                    .fill(Color(colors.sun))
                    .frame(width: Sizes.sunResting, height: Sizes.sunResting)
                    .background { halo(colors.halo, by: Space.m) }
                    .background { halo(colors.halo, by: Space.xl) }
                    // Its halo stays clear of the dots along the top.
                    .padding(.top, Space.l)
            }
            .accessibilityHidden(true)
    }

    private func halo(_ color: RGBA, by points: Double) -> some View {
        Circle().fill(Color(color)).padding(-points)
    }
}
