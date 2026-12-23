import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// One exercise's history (docs/specs/today-and-history.md), opened from its
/// name on Today. It shows one the plan has dropped too.
struct HistoryView: View {
    @Environment(PlanStore.self) private var plans
    @Environment(TodayStore.self) private var store
    @State private var target: Target

    private let link: HistoryLink

    init(_ link: HistoryLink) {
        self.link = link
        _target = State(initialValue: link.target)
    }

    var body: some View {
        if let program = plans.program {
            HistoryPage(
                model: HistoryModel(
                    program: program,
                    // The plan's own words for it first, since a new version may
                    // have changed them.
                    exercise: program.exercise(link.exercise.id) ?? link.exercise,
                    target: target,
                    step: store.snapshot?.weightSteps[store.gym(in: program).id]?[link.exercise.id],
                    sessions: store.snapshot?.finished.map(\.logged) ?? [],
                    today: store.today
                ),
                pick: { target = $0 }
            )
        } else {
            Color.page.ignoresSafeArea()
        }
    }
}

/// The page itself, from plain values, so the gallery can draw every state.
struct HistoryPage: View {
    let model: HistoryModel
    var pick: (Target) -> Void = { _ in }

    /// Recent shows this many sessions; the rest are a tap away.
    private static let recentCount = 3

    private var words: HistoryWords { HistoryWords(model: model) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                header
                if model.entries.isEmpty {
                    empty
                } else {
                    message
                    VStack(spacing: Space.s) {
                        ClimbChartView(model: model)
                            // Another target is another climb: start it over.
                            .id(model.target)
                        key
                    }
                    .card()
                    recent
                }
            }
            .foregroundStyle(.ink)
            .padding(.horizontal, Space.inset)
            .padding(.bottom, Space.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(.page)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: The top

    private var header: some View {
        HStack(alignment: .top, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(model.exercise.name)
                    .typeStyle(TypeScale.title)
                    .accessibilityAddTraits(.isHeader)
                Text(words.loadLine)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            targetChip
        }
    }

    /// The target, which switches to the next one the exercise is used at.
    @ViewBuilder
    private var targetChip: some View {
        let name = words.target(model.target)
        if let next = model.nextTarget {
            Button { pick(next) } label: {
                HStack(spacing: Space.xs) {
                    Text(name)
                    Icon.switchTarget.image()
                        .resizable()
                        .frame(width: Space.l, height: Space.l)
                        .foregroundStyle(.inkSoft)
                }
                .modifier(TargetChip())
            }
            .buttonStyle(JellyButtonStyle())
            .accessibilityLabel("Target \(name)")
            .accessibilityHint("Switches to \(words.target(next))")
        } else {
            Text(name)
                .modifier(TargetChip())
                .accessibilityLabel("Target \(name)")
        }
    }

    private struct TargetChip: ViewModifier {
        func body(content: Content) -> some View {
            content
                .typeStyle(TypeScale.callout.weighted(.heavy))
                .foregroundStyle(.ink)
                .lineLimit(1)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Sizes.touch)
                .background(.control, in: Capsule())
                .fixedSize()
        }
    }

    /// "+10 lb since Sep 22", then "4 steps up · next time 227.5 lb".
    private var message: some View {
        let headline = words.headline
        let next = words.nextLine
        let value = Text(next.value).foregroundStyle(.ink)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(headline.number)
                    .typeStyle(TypeScale.number)
                    .foregroundStyle(.accentText)
                Text(headline.unit)
                    .typeStyle(TypeScale.title)
                    .foregroundStyle(.accentText)
                Text(headline.note)
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.inkSoft)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Text("\(words.stepsLine) · \(next.lead) \(value)")
                .typeStyle(TypeScale.callout.weighted(.bold))
                .foregroundStyle(.inkSoft)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Under the chart

    /// Three small beads in place of a paragraph.
    private var key: some View {
        HStack(spacing: Space.s) {
            HStack(spacing: Space.xs) {
                HStack(spacing: Space.xxs) {
                    ForEach([1.0 / 3, 2.0 / 3, 1], id: \.self) { share in
                        HistoryBead(look: .filled(share), size: Space.m)
                    }
                }
                Text(words.fillKey)
            }
            Spacer(minLength: 0)
            keyItem(.failed, "failed")
            Spacer(minLength: 0)
            keyItem(.aside, "lighter week")
        }
        .typeStyle(TypeScale.caption)
        .foregroundStyle(.inkSoft)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        // Each bead says these words itself.
        .accessibilityHidden(true)
    }

    private func keyItem(_ look: HistoryBead.Look, _ text: String) -> some View {
        HStack(spacing: Space.xs) {
            HistoryBead(look: look, size: Space.m)
            Text(text)
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack {
                CardTag("Recent")
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Space.s)
                if model.entries.count > Self.recentCount {
                    NavigationLink {
                        AllSessionsPage(model: model)
                    } label: {
                        HStack(spacing: Space.xxs) {
                            Text("All \(model.entries.count)")
                                .typeStyle(TypeScale.footnote.weighted(.heavy))
                            Icon.more.image()
                                .resizable()
                                .frame(width: Space.l, height: Space.l)
                        }
                        .foregroundStyle(.accentText)
                        .frame(minHeight: Sizes.touch)
                    }
                    .buttonStyle(JellyButtonStyle())
                    .accessibilityLabel("All \(model.entries.count) sessions")
                }
            }
            HistoryRows(entries: model.entries.suffix(Self.recentCount).reversed(), words: words)
        }
    }

    // MARK: Nothing yet

    /// A target never used: dashed stairs to come, with the cat at their foot.
    private var empty: some View {
        VStack(spacing: Space.xl) {
            HStack(alignment: .bottom, spacing: Space.s) {
                Mascot(pose: .idle, width: Sizes.mascotSlot)
                StairsToCome()
                    .stroke(.track, style: StrokeStyle(
                        lineWidth: Sizes.ring, lineCap: .round, lineJoin: .round,
                        dash: ClimbChart.nextDash.map { CGFloat($0) }
                    ))
                    .frame(width: Sizes.mascotSlot, height: Sizes.mascotSlot)
            }
            .accessibilityHidden(true)
            VStack(spacing: Space.xs) {
                Text(words.emptyTitle)
                    .typeStyle(TypeScale.headline)
                Text(words.emptyLine)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Space.xl)
        // The mascot's place only shows on a card: it's the page's own gray.
        .card()
    }
}

/// Three empty steps, up from the mascot's feet.
nonisolated private struct StairsToCome: Shape {
    func path(in rect: CGRect) -> Path {
        let steps = 3
        let run = rect.width / CGFloat(steps), rise = rect.height / CGFloat(steps)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for step in 0..<steps {
            let x = rect.minX + CGFloat(step) * run, y = rect.maxY - CGFloat(step + 1) * rise
            path.addLine(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x + run, y: y))
        }
        return path
    }
}

/// Sessions as rows, newest first: the date, a bead per set, the weight, and
/// how the final set or the weight changed.
private struct HistoryRows: View {
    let entries: [ExerciseHistory.Entry]
    let words: HistoryWords

    var body: some View {
        VStack(spacing: 0) {
            ForEach(entries.indices, id: \.self) { index in
                if index > 0 {
                    Rectangle().fill(.field).frame(height: 1)
                }
                row(entries[index])
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.xs)
        .background(.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    private func row(_ entry: ExerciseHistory.Entry) -> some View {
        let chip = words.chip(entry)
        return HStack(spacing: Space.s) {
            Text(words.date(entry.day))
                .typeStyle(TypeScale.callout.weighted(.heavy))
                .frame(minWidth: Space.xxxl, alignment: .leading)
            HStack(spacing: Space.xs) {
                ForEach(entry.logged.sets.indices, id: \.self) { index in
                    let isFinal = index == entry.logged.sets.count - 1
                    HistoryBead(
                        look: HistoryBead.look(
                            of: entry.logged.sets[index].count, at: entry.logged.target,
                            isPickedWeek: entry.isPickedWeek
                        ),
                        size: isFinal ? Sizes.historyBeadFinal : Sizes.historyBead
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let weight = words.weight(entry.weight) {
                Text(weight)
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
            }
            Text(chip.text)
                .typeStyle(TypeScale.caption.weighted(.heavy))
                .foregroundStyle(chip.isGain ? Color.accentText : Color.inkSoft)
                .padding(.horizontal, Space.s)
                .frame(minWidth: Space.xxl, minHeight: Space.xl)
                .background(chip.isGain ? Color.accentSoft : Color.field, in: Capsule())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(minHeight: Space.xxxl)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words.spoken(entry))
    }
}

/// Every session at one target, newest first.
private struct AllSessionsPage: View {
    let model: HistoryModel

    private var words: HistoryWords { HistoryWords(model: model) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(model.exercise.name)
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(counted(model.entries.count, "session", "sessions")) at \(words.target(model.target))")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                }
                HistoryRows(entries: model.entries.reversed(), words: words)
            }
            .foregroundStyle(.ink)
            .padding(.horizontal, Space.inset)
            .padding(.bottom, Space.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(.page)
        .navigationBarTitleDisplayMode(.inline)
    }
}
