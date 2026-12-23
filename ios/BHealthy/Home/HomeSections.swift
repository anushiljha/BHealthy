import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// What sits on the sheet under the scene: the one button, then the sections
/// that have something to show.
struct HomeSheet: View {
    let model: HomeModel
    var start: () -> Void = {}
    var openToday: () -> Void = {}
    var importPlan: () -> Void = {}
    var trySample: () -> Void = {}
    var restoreBackup: () -> Void = {}
    var setLighter: (WeekPick?) -> Void = { _ in }
    var logWeight: () -> Void = {}
    /// A climbing lift was tapped.
    var openHistory: (HistoryLink) -> Void = { _ in }

    private var words: HomeWords { HomeWords(model: model) }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            VStack(spacing: Space.s) {
                mainButton
                lighterButton
            }
            if !model.climbs.isEmpty {
                section("Going up") {
                    HStack(spacing: Space.m) {
                        ForEach(model.climbs, id: \.exercise) { climb in
                            Button {
                                guard let exercise = model.program?.exercise(climb.exercise) else { return }
                                openHistory(HistoryLink(exercise: exercise, target: climb.target))
                            } label: {
                                ClimbTile(climb: climb, words: words, isAssisted: isAssisted(climb.exercise))
                            }
                            .buttonStyle(JellyButtonStyle())
                            .accessibilityHint("Opens its history")
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            if let stall = model.stall {
                section("Could use a nudge") { NudgeTile(stall: stall, words: words) }
            }
            if model.program != nil {
                section("Body weight") { WeightTile(model: model, words: words, log: logWeight) }
            }
        }
        .foregroundStyle(.ink)
        .padding(.horizontal, Space.inset)
        .padding(.vertical, Space.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            .sheet,
            in: UnevenRoundedRectangle(
                topLeadingRadius: Radius.sheet, topTrailingRadius: Radius.sheet, style: .continuous
            )
        )
    }

    private func isAssisted(_ exercise: String) -> Bool {
        model.program?.exercise(exercise)?.load == .assistance
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text(title)
                .typeStyle(TypeScale.headline)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    // MARK: The button

    @ViewBuilder
    private var mainButton: some View {
        switch model.card {
        case nil:
            Button("Import your plan", action: importPlan)
                .medallion(.main, .icon(.importPlan))
            Button("Try the sample plan", action: trySample)
                .medallion(.secondary, .icon(.train))
            Button("Restore a backup", action: restoreBackup)
                .medallion(.secondary, .icon(.restoreBackup))
        case .sessionOpen(let session, _):
            Button("Resume \(words.workoutName(session.workout))", action: start)
                .medallion(.main, .letter(words.letter(session.rotationWorkout)), detail: words.openDetail(session))
        case .restart(let question, let carryOn):
            Button("Ease back in", action: openToday)
                .medallion(
                    .main, .letter(words.letter(question.rotationWorkout)),
                    detail: words.restartDetail(question, carryOn: carryOn)
                )
        case .doneToday(let done):
            Button("\(words.workoutName(done.session.workout)), done", action: openToday)
                .medallion(.secondary, .icon(.logSet), trailing: .next, detail: words.doneDetail(done))
        case .ready(let next):
            let letter = MedallionContent.letter(words.letter(next.rotationWorkout))
            if model.moment == .restDay {
                Button("\(words.workoutName(next.workout)) is next", action: openToday)
                    .medallion(.secondary, letter, trailing: .next, detail: "Whenever you're ready")
            } else {
                Button("Start \(words.workoutName(next.workout))", action: start)
                    .medallion(.main, letter, detail: words.startDetail(next))
            }
        }
    }

    @ViewBuilder
    private var lighterButton: some View {
        switch model.lighter {
        case .offered(let pick):
            Button("Make it a lighter one") { setLighter(pick) }
                .medallion(.toggle(isOn: false), .icon(.lighterWeek))
        case .picked:
            Button("Make it a lighter one") { setLighter(nil) }
                .medallion(.toggle(isOn: true), .icon(.lighterWeek))
                .accessibilityAddTraits(.isSelected)
        case nil:
            EmptyView()
        }
    }
}

// MARK: - Tiles

/// A lift that has climbed: its name, its gain and its staircase, with a flag
/// on today's step.
private struct ClimbTile: View {
    let climb: Climb
    let words: HomeWords
    let isAssisted: Bool

    /// The staircase's own height, and where its highest and lowest steps sit.
    private static let chart = (height: 76.0, top: 36.0, bottom: 64.0)
    /// The last step's width past the staircase, which the flag stands on.
    private static let landing = 24.0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(words.exerciseName(climb.exercise))
                    .typeStyle(TypeScale.body)
                Text(words.gain(climb))
                    .typeStyle(TypeScale.title)
                    .foregroundStyle(.climbInk)
                Text(words.since(climb))
                    .typeStyle(TypeScale.footnote)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding([.horizontal, .top], Space.l)
            Spacer(minLength: 0)
            staircase
                .frame(height: Self.chart.height)
                // The low steps leave room for the words above them.
                .padding(.top, -Space.m)
        }
        .frame(maxWidth: .infinity, minHeight: Sizes.climbTile, alignment: .leading)
        .background(.climbTile)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var staircase: some View {
        let heights = Staircase.heights(
            climb.points.map(\.weight), top: Self.chart.top, bottom: Self.chart.bottom, lowerIsBetter: isAssisted
        )
        let line = StaircaseShape(heights: heights, landing: Self.landing, isFilled: false)
        return GeometryReader { proxy in
            let pole = CGPoint(x: proxy.size.width - Self.landing - 5, y: (heights.last ?? 0) - 3)
            StaircaseShape(heights: heights, landing: Self.landing, isFilled: true)
                .fill(.climbHill)
            line.stroke(.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            TileFlag(foot: pole, height: 22)
        }
        .accessibilityHidden(true)
    }
}

/// Flat steps joined by short risers with rounded corners.
nonisolated private struct StaircaseShape: Shape {
    let heights: [Double]
    let landing: Double
    let isFilled: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = heights.first, let last = heights.last else { return path }
        let step = (rect.width - landing) / Double(heights.count)
        path.move(to: CGPoint(x: -4, y: first))
        for index in heights.indices.dropFirst() {
            let from = heights[index - 1], to = heights[index]
            guard from != to else { continue }
            let x = Double(index) * step
            let radius = min(5, abs(from - to) / 2, step / 2)
            path.addArc(
                tangent1End: CGPoint(x: x, y: from), tangent2End: CGPoint(x: x, y: (from + to) / 2), radius: radius
            )
            path.addArc(
                tangent1End: CGPoint(x: x, y: to), tangent2End: CGPoint(x: x + step / 2, y: to), radius: radius
            )
        }
        path.addLine(to: CGPoint(x: rect.width + 4, y: last))
        if isFilled {
            path.addLine(to: CGPoint(x: rect.width + 4, y: rect.height + 4))
            path.addLine(to: CGPoint(x: -4, y: rect.height + 4))
            path.closeSubpath()
        }
        return path
    }
}

/// A small pennant on a pole.
private struct TileFlag: View {
    let foot: CGPoint
    let height: Double

    var body: some View {
        let top = foot.y - height
        Path { path in
            path.move(to: foot)
            path.addLine(to: CGPoint(x: foot.x, y: top))
        }
        .stroke(.pole, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        Path { path in
            path.move(to: CGPoint(x: foot.x, y: top - 1))
            path.addLine(to: CGPoint(x: foot.x + 17, y: top + 5))
            path.addLine(to: CGPoint(x: foot.x, y: top + 12))
            path.closeSubpath()
        }
        .fill(.flag)
    }
}

/// A lift that has stalled, what to try, and the cat over the tile's edge.
private struct NudgeTile: View {
    let stall: Stall
    let words: HomeWords

    var body: some View {
        HStack(alignment: .bottom, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(words.exerciseName(stall.exercise))
                    .typeStyle(TypeScale.body)
                Text(words.nudge(stall))
                    .typeStyle(TypeScale.callout)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Space.l)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            Mascot(pose: .peeking, width: Sizes.peekingCat)
        }
        .padding(.horizontal, Space.l)
        .frame(minHeight: Sizes.nudgeTile)
        .background(.nudgeTile)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// The 7-day average, its line over 8 weeks, the goal's flag if there is one,
/// and Log. It never says how far there is to go.
private struct WeightTile: View {
    let model: HomeModel
    let words: HomeWords
    let log: () -> Void

    private static let chartHeight = 76.0

    private var loggedToday: Bool { model.weight?.latest.day == model.today }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: Space.s) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(words.weightTitle)
                        .typeStyle(TypeScale.title)
                    Text(words.weightDetail)
                        .typeStyle(TypeScale.callout)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Button(loggedToday ? "Edit" : "Log", action: log)
                    .medallion(.small, .icon(.add))
                    .fixedSize()
                    .accessibilityLabel(loggedToday ? "Edit today's body weight" : "Log body weight")
            }
            .padding([.horizontal, .top], Space.l)
            Spacer(minLength: Space.xs)
            chart
                .frame(height: Self.chartHeight)
                .accessibilityElement()
                .accessibilityLabel(model.goal.map { "Goal \(model.weightUnit.number($0)) \(model.weightUnit.spoken)" } ?? "")
                .accessibilityHidden(model.goal == nil)
        }
        .frame(maxWidth: .infinity, minHeight: Sizes.weightTile, alignment: .leading)
        .background(.weightTile)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    private var chart: some View {
        GeometryReader { proxy in
            let plot = WeightPlot(
                line: model.weight?.line ?? [], goal: model.goal, today: model.today, size: proxy.size
            )
            plot.hill.fill(.weightHill)
            if let ahead = plot.ahead {
                ahead.stroke(.weightLine, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [0.5, 9]))
            }
            plot.walked.stroke(.weightLine, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            if let now = plot.now {
                Circle()
                    .fill(.surface)
                    .stroke(.weightLine, lineWidth: 4)
                    .frame(width: 14, height: 14)
                    .position(now)
            }
            if let goal = model.goal, let foot = plot.goalFoot {
                TileFlag(foot: foot, height: 24)
                Text(model.weightUnit.number(goal))
                    .typeStyle(TypeScale.caption.weighted(.heavy))
                    .fixedSize()
                    .dynamicTypeSize(...DynamicTypeSize.large)
                    .position(x: foot.x + 26 + 10, y: foot.y - 15)
            }
        }
    }
}

/// Body weight's line and hill, scaled into the tile. With a goal the line
/// takes the left part and a dotted path runs on to the flag.
private struct WeightPlot {
    var walked = Path()
    var hill = Path()
    var ahead: Path?
    var now: CGPoint?
    var goalFoot: CGPoint?

    init(line: [WeighIn], goal: Double?, today: Day, size: CGSize) {
        let end = goal == nil ? size.width - 28 : size.width * 0.45
        let goalX = size.width - 72
        // Under a flag there's 24 of pole and its number to fit in.
        let top = goal == nil ? 18.0 : 34.0, bottom = 62.0
        let values = line.map(\.pounds) + [goal].compactMap { $0 }
        let low = values.min() ?? 0, high = values.max() ?? 0
        // Less than 2 lb of change stays a gentle slope, not a cliff.
        let spread = max(high - low, 2)
        let middle = (high + low) / 2
        func y(_ pounds: Double) -> Double {
            (top + bottom) / 2 - (pounds - middle) / spread * (bottom - top)
        }
        let points = line.map { entry -> CGPoint in
            let back = Double(entry.day.days(until: today)) / Double(RulesEngine.liftWindowDays)
            return CGPoint(x: Double(end) * (1 - back), y: y(entry.pounds))
        }

        guard let first = points.first, let last = points.last else {
            // Nothing logged: a quiet hill, and the goal on it if there is one.
            hill = Self.hill(through: [CGPoint(x: 0, y: bottom)], size: size)
            goalFoot = goal.map { _ in CGPoint(x: goalX, y: bottom) }
            return
        }
        Self.curve(points, into: &walked)
        now = last
        var ground = [CGPoint(x: 0, y: first.y)] + points
        if let goal {
            let foot = CGPoint(x: goalX, y: y(goal))
            var path = Path()
            Self.curve([last, foot], into: &path)
            ahead = path
            goalFoot = foot
            ground.append(foot)
        }
        hill = Self.hill(through: ground, size: size)
    }

    /// A smooth line that is level at each point.
    private static func curve(_ points: [CGPoint], into path: inout Path) {
        guard let first = points.first else { return }
        if path.isEmpty { path.move(to: first) } else { path.addLine(to: first) }
        for (from, to) in zip(points, points.dropFirst()) {
            let middle = (from.x + to.x) / 2
            path.addCurve(
                to: to, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: to.y)
            )
        }
    }

    private static func hill(through points: [CGPoint], size: CGSize) -> Path {
        var path = Path()
        curve(points, into: &path)
        path.addLine(to: CGPoint(x: size.width, y: points.last?.y ?? size.height))
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.closeSubpath()
        return path
    }
}
