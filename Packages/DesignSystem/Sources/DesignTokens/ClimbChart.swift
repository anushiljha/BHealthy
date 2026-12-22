/// A point on a chart, from its top left.
public struct ChartPoint: Sendable, Equatable {
    public let x: Double
    public let y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

/// The staircase chart on an exercise's history: where every session, riser
/// and label goes, in points from the chart's top left. From the round 11
/// mockup (docs/specs/today-and-history.md).
public struct ClimbChart: Sendable, Equatable {
    /// One session, oldest first.
    public struct Session: Sendable, Equatable {
        public let weight: Double
        /// A lighter-week session: a bead below the line, not on it.
        public let isAside: Bool

        public init(weight: Double, isAside: Bool = false) {
            self.weight = weight
            self.isAside = isAside
        }
    }

    /// One piece of a line, from where the last one ended.
    public enum Piece: Sendable, Equatable {
        case move(ChartPoint)
        case line(ChartPoint)
        case curve(to: ChartPoint, control: ChartPoint)
    }

    /// A label's place: the edge it's set from, and its top.
    public struct Label: Sendable, Equatable {
        public enum Edge: Sendable { case leading, trailing }

        public let edge: Edge
        public let x: Double
        public let top: Double
        /// Room kept for its words.
        let width: Double

        var left: Double { edge == .leading ? x : x - width }

        /// Whether it would run into a box.
        func meets(left otherLeft: Double, top otherTop: Double, width otherWidth: Double, height: Double) -> Bool {
            left < otherLeft + otherWidth && otherLeft < left + width
                && top < otherTop + height && otherTop < top + ClimbChart.labelHeight
        }
    }

    public static let height = 270.0
    /// Where the fill under the stairs ends, and the month marks under it.
    public static let base = 248.0
    public static let monthsTop = 254.0
    /// The stairs and the dashed step to next time, at full size.
    static let widestLine = 5.0
    static let widestNext = 4.0
    static let thinnestLine = 2.0
    /// The dashes of the step to next time, and of the stem over a
    /// lighter-week bead.
    public static let nextDash = [0.5, 8.0]
    public static let stemDash = [0.5, 5.0]
    /// The ring round the bead you tapped: this far out, this wide.
    public static let pickedGap = 3.5
    public static let pickedRing = 2.0
    /// The lowest and highest a tread goes. A climb that needs less room sits
    /// in the middle of it.
    static let lowest = 216.0
    static let highest = 46.0
    /// One step up is this tall while there's room for it.
    static let stepHeight = 34.0
    static let sideInset = 20.0
    static let startX = 8.0
    static let cornerRadius = 8.0
    /// How far below its tread a lighter-week bead hangs, at most.
    static let dip = 30.0
    static let lowestDip = 238.0
    public static let labelHeight = 16.0
    /// Room kept for a label such as "227.5 now", and for the one that says
    /// "227.5 now and next".
    static let labelWidth = 62.0
    static let wideLabelWidth = 112.0
    static let monthWidth = 26.0
    static let smallestBead = 6.0

    public let width: Double
    /// The middle of each session's bead.
    public let beads: [ChartPoint]
    /// The middle of next time's bead.
    public let nextBead: ChartPoint
    /// How far apart sessions sit, which is also how wide each one's tap area is.
    public let spacing: Double
    /// Beads shrink as sessions crowd, so the whole climb always fits.
    public let beadSize: Double
    /// The lines thin out with the beads, or a crowded chart's beads would
    /// drown in them.
    public let lineWidth: Double
    public let nextWidth: Double
    /// The stairs, from the first session to the latest.
    public let line: [Piece]
    /// The dashed step from the latest session to next time.
    public let nextStep: [Piece]
    /// The stairs closed down to `base`.
    public let fill: [Piece]
    /// The dotted stem over each lighter-week bead, top then bottom.
    public let stems: [[ChartPoint]]
    /// Nil when the weight is back where it started, or never moved.
    public let startLabel: Label?
    /// Nil when `isLevel`, since `nextLabel` then says both.
    public let nowLabel: Label?
    public let nextLabel: Label
    /// Next time is the weight you're on.
    public let isLevel: Bool

    /// - Parameters:
    ///   - next: next time's weight.
    ///   - step: the exercise's step, which sets how tall a riser is.
    ///   - lowerIsBetter: turns an assist machine's climb the right way up.
    public init(sessions: [Session], next: Double, step: Double, width: Double, lowerIsBetter: Bool = false) {
        func level(_ weight: Double) -> Double { lowerIsBetter ? -weight : weight }
        let onLine = sessions.indices.filter { !sessions[$0].isAside }
        let levels = onLine.map { level(sessions[$0].weight) } + [level(next)]
        let low = levels.min() ?? 0, high = levels.max() ?? 0
        let room = Self.lowest - Self.highest
        let scale = high > low ? min(Self.stepHeight / max(step, 0.01), room / (high - low)) : 0
        let bottom = Self.lowest - (room - (high - low) * scale) / 2
        func y(_ weight: Double) -> Double { bottom - (level(weight) - low) * scale }

        let spacing = (width - 2 * Self.sideInset) / Double(max(sessions.count, 1))
        func x(_ index: Int) -> Double { Self.sideInset + Double(index) * spacing }

        // A lighter-week bead hangs from the tread it interrupts: the latest
        // one before it, or the first one after when there's none.
        var beads: [ChartPoint] = []
        var stems: [[ChartPoint]] = []
        var tread = onLine.first.map { y(sessions[$0].weight) } ?? y(next)
        let beadSize = min(Sizes.historyBead, max(Self.smallestBead, spacing - 2))
        for (index, session) in sessions.enumerated() {
            guard session.isAside else {
                tread = y(session.weight)
                beads.append(ChartPoint(x(index), tread))
                continue
            }
            let bead = ChartPoint(x(index), min(tread + Self.dip, Self.lowestDip))
            beads.append(bead)
            stems.append([ChartPoint(bead.x, tread + 4), ChartPoint(bead.x, bead.y - beadSize / 2 - 2)])
        }
        let nextBead = ChartPoint(x(sessions.count), y(next))

        let treads = onLine.map { beads[$0] }
        var line: [Piece] = []
        if let first = treads.first {
            line.append(.move(ChartPoint(Self.startX, first.y)))
            for (from, to) in zip(treads, treads.dropFirst()) {
                line += Self.step(from: from, to: to, spacing: spacing)
            }
            if treads.count == 1 { line.append(.line(first)) }
        }
        var fill = line
        if let last = treads.last {
            fill.append(.line(ChartPoint(last.x + 10, last.y)))
            fill.append(.line(ChartPoint(last.x + 10, Self.base)))
            fill.append(.line(ChartPoint(Self.startX, Self.base)))
        }

        self.width = width
        self.beads = beads
        self.nextBead = nextBead
        self.spacing = spacing
        self.beadSize = beadSize
        let share = beadSize / Sizes.historyBead
        lineWidth = max(Self.thinnestLine, Self.widestLine * share)
        nextWidth = max(Self.thinnestLine, Self.widestNext * share)
        self.line = line
        self.fill = fill
        self.stems = stems
        nextStep = treads.last.map { [.move($0)] + Self.step(from: $0, to: nextBead, spacing: spacing) } ?? []

        // Labels
        let above = -30.0, below = 12.0
        guard let first = treads.first, let last = treads.last else {
            startLabel = nil
            nowLabel = nil
            isLevel = false
            nextLabel = Label(edge: .trailing, x: width, top: nextBead.y + above, width: Self.labelWidth)
            return
        }
        if first.y == last.y {
            startLabel = nil
        } else {
            // An early riser would run through a label above the first tread.
            let riser = zip(treads, treads.dropFirst()).first { $0.y != $1.y }
            let isCramped = riser.map { $1.y < $0.y && $1.x - spacing / 2 < Self.startX + 40 } ?? false
            startLabel = Label(
                edge: .leading, x: Self.startX, top: first.y + (isCramped ? below : above), width: Self.labelWidth
            )
        }

        // A higher tread just before, as after a deload, comes down through
        // the space above the latest one.
        func dropsInto(_ left: Double) -> Bool {
            guard let index = treads.lastIndex(where: { $0.y != last.y }), treads[index].y < last.y else { return false }
            return treads[index + 1].x - spacing / 2 > left
        }
        isLevel = nextBead.y == last.y
        if isLevel {
            nowLabel = nil
            nextLabel = Label(
                edge: .trailing, x: width,
                top: last.y + (dropsInto(width - Self.wideLabelWidth) ? below : above), width: Self.wideLabelWidth
            )
            return
        }
        let next = Label(
            edge: .trailing, x: width, top: nextBead.y + (nextBead.y > last.y ? below : above), width: Self.labelWidth
        )
        // Kept off the riser to next time; early on there's no room before the
        // bead, so it starts where the stairs do.
        let nowEnd = min(last.x + spacing / 2 - 4, last.x + Self.cornerRadius)
        let startsLate = nowEnd >= Self.startX + Self.labelWidth
        var now = Label(
            edge: startsLate ? .trailing : .leading,
            x: startsLate ? nowEnd : Self.startX,
            top: last.y + (dropsInto(nowEnd - Self.labelWidth) ? below : above),
            width: Self.labelWidth
        )
        // Small steps put the two at nearly the same height: side by side then.
        if next.meets(left: now.left, top: now.top, width: now.width, height: Self.labelHeight) {
            now = Label(edge: .trailing, x: width - Self.labelWidth - 4, top: now.top, width: Self.labelWidth)
        }
        nowLabel = now
        nextLabel = next
    }

    /// Along the tread, then up or down a riser with rounded corners halfway
    /// into the last gap, then on to `to`.
    private static func step(from: ChartPoint, to: ChartPoint, spacing: Double) -> [Piece] {
        guard from.y != to.y else { return [.line(to)] }
        let x = to.x - spacing / 2
        let radius = min(cornerRadius, abs(from.y - to.y) / 2, spacing / 2)
        let toward = to.y < from.y ? -radius : radius
        return [
            .line(ChartPoint(x - radius, from.y)),
            .curve(to: ChartPoint(x, from.y + toward), control: ChartPoint(x, from.y)),
            .line(ChartPoint(x, to.y - toward)),
            .curve(to: ChartPoint(x + radius, to.y), control: ChartPoint(x, to.y)),
            .line(to),
        ]
    }

    /// The top left of a session's callout: under its bead or over it,
    /// wherever it fits inside the chart without covering a label.
    public func calloutOrigin(for index: Int, width calloutWidth: Double, height calloutHeight: Double) -> ChartPoint {
        let bead = beads[index]
        let left = min(max(0, bead.x - calloutWidth / 2), max(0, width - calloutWidth))
        let under = bead.y + 14, over = bead.y - 16 - calloutHeight
        let labels = [startLabel, nowLabel, nextLabel].compactMap { $0 }
        // With a label on both sides of the bead, just past the nearest one.
        var past: [Double] = []
        for label in labels {
            let lower = label.top + Self.labelHeight + 2
            let upper = label.top - calloutHeight - 2
            past += [lower, upper].filter { $0 >= under || $0 <= over }
        }
        func distance(_ top: Double) -> Double { abs(top + calloutHeight / 2 - bead.y) }
        past.sort { distance($0) < distance($1) }
        let fitting = ([under, over] + past).filter { $0 >= 0 && $0 + calloutHeight <= Self.base }
        let clear = fitting.first { top in
            !labels.contains { $0.meets(left: left, top: top, width: calloutWidth, height: calloutHeight) }
        }
        return ChartPoint(left, clear ?? fitting.first ?? max(0, over))
    }

    /// Which sessions get a month mark and where: the first of each month,
    /// unless it would run into the mark before. `months` holds one value per
    /// session that changes with the month.
    public func monthMarks(_ months: [Int]) -> [(session: Int, x: Double)] {
        var marks: [(session: Int, x: Double)] = []
        for index in months.indices where index == 0 || months[index] != months[index - 1] {
            let x = beads[index].x - 8
            if let last = marks.last, x - last.x < Self.monthWidth { continue }
            marks.append((index, x))
        }
        return marks
    }
}
