import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Today's illustration: what the workout is, and its island, which starts as bare
/// soil and grows a plant for each lift.
struct TodayScene: View {
    let model: TodayModel
    let hour: Int
    let width: Double
    /// The status bar's height, which the sky runs behind.
    var topInset = 0.0
    /// What the island shows, which stays a moment behind a finished workout.
    let island: TodayIsland
    /// The plants that grow as they appear, by lift.
    var grows: [Int: IsleView.Grows] = [:]
    /// Switches today's gym. Nil when the plan has only one.
    var switchGym: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Everything drawn halves for the accessibility text sizes, where the words need
    /// the room.
    private var share: Double { typeSize.isAccessibilitySize ? 0.5 : 1 }

    var body: some View {
        let sky = SkyToken.at(hour: hour)
        let ink = Color(sky.colors(in: colorScheme == .dark ? .dark : .light).ink)
        VStack(alignment: .leading, spacing: 0) {
            words
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, topInset)
                .padding(.leading, Space.inset)
                // A long name wraps before it reaches the sun or the moon.
                .padding(.trailing, Space.xxxl + Space.xxl)
            // The cat and the plants stand above the island's own frame.
            Spacer(minLength: Space.xxxl)
            isle
                .frame(maxWidth: .infinity)
                .padding(.bottom, StepLayout.underSheet + Space.inset)
        }
        // The sleeping cat's Zs take the color of the words.
        .foregroundStyle(ink)
        .frame(width: max(width, 1), alignment: .leading)
        .frame(minHeight: Sizes.todayScene * share + StepLayout.underSheet)
        .background { SkyView(sky: sky) }
    }

    private var isle: some View {
        ZStack {
            IsleView(
                patches: island.patches(growing: grows),
                width: min(Sizes.todayIsle, max(width - 2 * Space.inset, 1)) * share,
                cat: island.pose, catWidth: Sizes.stageCat * share
            )
            .id(island.key)
            .transition(.opacity)
        }
        .animation(Motion.crossfade, value: island.key)
    }

    // MARK: The words

    @ViewBuilder
    private var words: some View {
        if let program = model.program, let card = model.card {
            let words = TodayWords(program: program, today: model.today)
            VStack(alignment: .leading, spacing: Space.xxs) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(words.dateLine(for: card))
                        .typeStyle(TypeScale.footnote)
                    SceneHeadline(words.headline(for: card))
                    if let line = words.line(for: card, minutes: model.minutesToday) {
                        Text(line)
                            .typeStyle(TypeScale.body)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(words.sceneSentence(model))
                .accessibilityAddTraits(.isHeader)
                if case .ready(let next) = card {
                    gymLine(aside: words.aside(next))
                }
            }
        } else {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(TodayWords.date(model.today))
                    .typeStyle(TypeScale.footnote)
                SceneHeadline("Let's get\nyour plan in")
                Text("BHealthy trains from your own plan file.")
                    .typeStyle(TypeScale.body)
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// The gym, which switches when there's another, then the minutes or what's
    /// different about the workout.
    private func gymLine(aside: String?) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            if let gym = model.gym?.name {
                if let switchGym {
                    Button(action: switchGym) {
                        HStack(spacing: Space.xs) {
                            Text(gym)
                                .typeStyle(TypeScale.body)
                            Icon.switchTarget.image()
                                .resizable()
                                .frame(width: Space.l, height: Space.l)
                        }
                        .frame(minHeight: Sizes.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("At \(gym)")
                    .accessibilityHint("Switches the gym for today")
                } else {
                    Text(gym)
                        .typeStyle(TypeScale.body)
                        .frame(minHeight: Sizes.touch)
                        .accessibilityHidden(true)
                }
            }
            if let aside {
                Text(aside)
                    .typeStyle(TypeScale.footnote)
                    .accessibilityHidden(true)
            }
        }
    }
}
