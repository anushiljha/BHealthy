import DesignSystem
import DesignTokens
import SwiftUI

/// What a scene is drawn for: the hour, which its sky follows, and its room.
struct ScenePlace {
    let hour: Int
    let width: Double
    /// The status bar's height, which the sky runs behind.
    let topInset: Double
}

/// A tab that is a scene under a sheet, as Home and Today are. The scene runs edge
/// to edge behind the clock, and the sheet rounds up over its foot as both scroll.
struct ScenePage<Illustration: View, Sheet: View>: View {
    /// The sky at an hour. Its top color goes on when the page is pulled down.
    let sky: (Int) -> SkyToken
    @ViewBuilder let scene: (ScenePlace) -> Illustration
    @ViewBuilder let sheet: () -> Sheet

    @Environment(\.colorScheme) private var colorScheme
    /// The sheet has scrolled up to the clock, which then needs a plain ground.
    @State private var isUnderClock = false

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.everyMinute) { context in
                let hour = Calendar.current.component(.hour, from: context.date)
                ScrollView {
                    VStack(spacing: -StepLayout.underSheet) {
                        scene(ScenePlace(hour: hour, width: proxy.size.width, topInset: proxy.safeAreaInsets.top))
                        sheet()
                            .coversClock(topInset: proxy.safeAreaInsets.top, $isUnderClock)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .clockShade(isShown: isUnderClock, height: proxy.safeAreaInsets.top)
                .background { backdrop(sky(hour)) }
            }
        }
    }

    /// The sky's top color over the sheet's, for when the page is pulled past
    /// either end.
    private func backdrop(_ sky: SkyToken) -> some View {
        VStack(spacing: 0) {
            Color(sky.colors(in: colorScheme == .dark ? .dark : .light).top)
            Color.sheet
        }
        .ignoresSafeArea()
    }
}

/// The scene's big words. Funnel's natural line is looser than the token's, and text
/// can't be set tighter than natural, so each line is its own text, pulled together.
struct SceneHeadline: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        let token = TypeScale.display
        VStack(alignment: .leading, spacing: token.lineHeight - token.size * TypeToken.naturalLineRatio) {
            ForEach(text.split(separator: "\n"), id: \.self) { line in
                Text(line)
                    .typeStyle(token)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.replacing("\n", with: " "))
        .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// The sheet under a scene: its insets, and the rounded top that laps over the
    /// scene's foot.
    func sceneSheet() -> some View {
        padding(Space.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(.ink)
            .background(
                .sheet,
                in: UnevenRoundedRectangle(
                    topLeadingRadius: Radius.sheet, topTrailingRadius: Radius.sheet, style: .continuous
                )
            )
    }

    /// Says when this view, scrolling up, reaches the clock.
    func coversClock(topInset: CGFloat, _ covers: Binding<Bool>) -> some View {
        onGeometryChange(for: Bool.self) { proxy in
            proxy.frame(in: .global).minY < topInset / 2
        } action: { isCovering in
            covers.wrappedValue = isCovering
        }
    }

    /// A strip of the sheet's color behind the clock, so what scrolls under it
    /// never runs into the time.
    func clockShade(isShown: Bool, height: CGFloat) -> some View {
        overlay(alignment: .top) {
            Color.sheet
                .frame(height: height)
                .ignoresSafeArea(edges: .top)
                .opacity(isShown ? 1 : 0)
                .animation(Motion.crossfade, value: isShown)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
