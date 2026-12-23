import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// Every past session, newest first: a trail of islands that winds down Home's
/// morning sky, with the month's name where each month starts. It's drawn as it
/// scrolls, since three sessions a week make about 150 islands a year.
struct SessionTrail: View {
    let train: TrainSnapshot
    let words: TrainWords
    let open: (Int64) -> Void
    let openDeleted: () -> Void

    private struct Month: Identifiable {
        let first: Day
        var sessions: [PastSession]
        var id: Int { first.year * 12 + first.month }
    }

    private var months: [Month] {
        train.sessions.reduce(into: []) { months, session in
            let day = session.summary.day
            if let last = months.last, last.first.year == day.year, last.first.month == day.month {
                months[months.count - 1].sessions.append(session)
            } else {
                months.append(Month(first: day, sessions: [session]))
            }
        }
    }

    var body: some View {
        let months = self.months
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if train.sessions.isEmpty { empty }
                ForEach(months) { month in
                    Text(words.month(month.first))
                        .typeStyle(TypeScale.headline)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, month.id == months.first?.id ? 0 : Space.l)
                        .padding(.bottom, Space.s)
                    ForEach(Array(month.sessions.enumerated()), id: \.element.id) { index, session in
                        TrailRow(
                            session: session.summary, words: words, index: index,
                            isFirst: index == 0, isLast: index == month.sessions.count - 1,
                            isNewest: session.id == train.sessions.first?.id,
                            open: { open(session.id) }
                        )
                    }
                }
                if !train.recentlyDeleted.isEmpty { bin }
            }
            .padding(.horizontal, Space.inset)
            .padding(.top, Space.s)
            .padding(.bottom, Space.xl)
        }
    }

    private var empty: some View {
        VStack(spacing: Space.l) {
            IsleView(patches: [], width: Sizes.stageIsle, cat: .asleep, catWidth: Sizes.stageCat)
                // Its Zs.
                .foregroundStyle(.skySoft)
            Text("Your first workout plants this one.")
                .typeStyle(TypeScale.headline)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2 * Space.xxxl)
        .padding(.bottom, Space.xxxl)
    }

    private var bin: some View {
        Button(action: openDeleted) {
            HStack(spacing: Space.s) {
                Icon.delete.image()
                    .resizable()
                    .frame(width: Sizes.icon, height: Sizes.icon)
                Text("Recently deleted")
                    .typeStyle(TypeScale.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(train.recentlyDeleted.count)")
                    .typeStyle(TypeScale.body)
                Icon.more.image()
                    .resizable()
                    .frame(width: Space.l, height: Space.l)
            }
            .foregroundStyle(.skySoft)
            .frame(minHeight: Sizes.secondaryButton)
            .contentShape(Rectangle())
        }
        .buttonStyle(JellyButtonStyle())
        .accessibilityLabel("Recently deleted, \(counted(train.recentlyDeleted.count, "session", "sessions"))")
        .padding(.top, Space.l)
    }
}

/// One session: its island, with a plant for each block trained and a stone for each
/// skipped, and its day beside it. At the accessibility text sizes the words go
/// under the island, and the trail runs straight down.
private struct TrailRow: View {
    let session: SessionSummary
    let words: TrainWords
    /// Its place in the month, which says which side it's on.
    let index: Int
    let isFirst: Bool
    let isLast: Bool
    let isNewest: Bool
    let open: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            Button(action: open) {
                VStack(alignment: .leading, spacing: Space.s) {
                    isle
                    lines
                }
                .padding(.top, isNewest ? Space.xl : 0)
                .padding(.bottom, Space.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(JellyButtonStyle())
            .accessibilityLabel(words.spoken(session))
        } else {
            Button(action: open) {
                HStack(spacing: Space.l) {
                    isle
                    lines
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.leading, Trail.inset(index))
                .frame(minHeight: Sizes.trailRow)
                .contentShape(Rectangle())
            }
            .buttonStyle(JellyButtonStyle())
            .accessibilityLabel(words.spoken(session))
            .background {
                TrailWay(index: index, hasAbove: !isFirst, hasBelow: !isLast)
                    .stroke(style: StrokeStyle(lineWidth: Sizes.trailDot, lineCap: .round, dash: [0, Sizes.trailGap]))
                    .foregroundStyle(.trail)
                    .accessibilityHidden(true)
            }
        }
    }

    private var isle: some View {
        IsleView(
            patches: patches, width: Sizes.trailIsle, cat: isNewest ? .idle : nil, catWidth: Sizes.trailCat
        )
    }

    private var patches: [IsleView.Patch] {
        let spots = Trail.spots(session.blocks.count, besideCat: isNewest)
        return zip(spots, session.blocks).enumerated().map { index, block in
            let growth: IsleView.Growth = switch block.1 {
            case .trained(let lift): .plant(.forLift(lift))
            case .skipped: .stone
            }
            return IsleView.Patch(id: index, spot: block.0, growth: growth)
        }
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: Space.xxs) {
            Text(words.date(session.day))
                .typeStyle(TypeScale.body)
                .foregroundStyle(.ink)
            Text(words.line(session))
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.skySoft)
            if let gym = session.gym {
                Text(gym)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.skySoft)
            }
            if let below = words.below(session) {
                Text(below)
                    .typeStyle(TypeScale.callout.weighted(.bold))
                    .foregroundStyle(.ink)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The dots from a row's island halfway to its neighbors', behind the island.
nonisolated private struct TrailWay: Shape {
    let index: Int
    let hasAbove: Bool
    let hasBelow: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for above in [true, false] where above ? hasAbove : hasBelow {
            let dots = Trail.dots(index, isle: Sizes.trailIsle, height: rect.height, above: above)
            path.move(to: CGPoint(x: dots.start.x, y: dots.start.y))
            path.addCurve(
                to: CGPoint(x: dots.end.x, y: dots.end.y),
                control1: CGPoint(x: dots.control1.x, y: dots.control1.y),
                control2: CGPoint(x: dots.control2.x, y: dots.control2.y)
            )
        }
        return path
    }
}
