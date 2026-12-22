import Testing
@testable import DesignTokens

struct ClimbChartTests {
    private func chart(
        _ weights: [Double], next: Double, step: Double = 2.5, lowerIsBetter: Bool = false
    ) -> ClimbChart {
        ClimbChart(
            sessions: weights.map { ClimbChart.Session(weight: $0) }, next: next, step: step,
            width: 330, lowerIsBetter: lowerIsBetter
        )
    }

    /// The mockup's 13 leg press sessions, with a lighter one in November.
    private var mockup: ClimbChart {
        let weights = [215, 215, 215, 217.5, 217.5, 220, 220, 197.5, 220, 222.5, 222.5, 225, 225]
        return ClimbChart(
            sessions: weights.enumerated().map { ClimbChart.Session(weight: $1, isAside: $0 == 7) },
            next: 227.5, step: 2.5, width: 330
        )
    }

    private func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-6 }

    // MARK: Stairs

    @Test func theMockupsClimbLandsWhereItWasDrawn() {
        let chart = mockup
        #expect(chart.beads[0] == IslandPoint(20, 216))
        #expect(isClose(chart.beads[3].y, 182))
        #expect(isClose(chart.beads[12].y, 80))
        #expect(isClose(chart.nextBead.x, 310))
        #expect(isClose(chart.nextBead.y, 46))
        #expect(chart.beadSize == 18)
    }

    @Test func aLighterSessionHangsBelowItsTread() {
        let chart = mockup
        #expect(isClose(chart.beads[7].y, chart.beads[6].y + 30))
        #expect(chart.stems.count == 1)
        // The line passes over it: no piece ends at its bead.
        #expect(!chart.line.contains(.line(chart.beads[7])))
    }

    @Test func aLighterSessionOnTheLowestTreadStaysOnTheChart() {
        let sessions = [ClimbChart.Session(weight: 100), ClimbChart.Session(weight: 90, isAside: true)]
        let chart = ClimbChart(sessions: sessions, next: 100, step: 5, width: 330)
        #expect(chart.beads[1].y + chart.beadSize / 2 <= ClimbChart.base)
    }

    @Test func aTallClimbShrinksItsStepsToFit() {
        let chart = chart((0..<30).map { 100 + Double($0) * 5 }, next: 250, step: 5)
        #expect(isClose(chart.beads[0].y, 216))
        #expect(isClose(chart.nextBead.y, 46))
    }

    @Test func aWeightThatNeverMovesIsOneFlatTread() {
        let chart = chart([100, 100, 100], next: 100)
        // In the middle of the room there is, not along the bottom.
        #expect(chart.beads.allSatisfy { $0.y == 131 })
        #expect(chart.startLabel == nil)
    }

    @Test func lessHelpClimbs() {
        let chart = chart([60, 55, 50], next: 45, step: 5, lowerIsBetter: true)
        #expect(chart.beads[0].y > chart.beads[1].y)
        #expect(chart.beads[2].y > chart.nextBead.y)
    }

    @Test func aRiserSitsHalfwayIntoTheLastGap() {
        let chart = chart([100, 102.5], next: 102.5)
        let riser = chart.beads[1].x - chart.spacing / 2
        let tread = chart.beads[0].y
        #expect(chart.line.contains(.curve(to: IslandPoint(riser, tread - 8), control: IslandPoint(riser, tread))))
    }

    @Test func everyLineStartsWithAMoveAndTheFillReachesTheBase() {
        for chart in [mockup, chart([100], next: 102.5), chart([110, 100], next: 100)] {
            guard case .move = chart.line.first, case .move = chart.nextStep.first else {
                Issue.record("A line has no start.")
                continue
            }
            #expect(chart.fill.suffix(2).allSatisfy {
                if case .line(let point) = $0 { return point.y == ClimbChart.base }
                return false
            })
        }
    }

    @Test func onlyLighterSessionsDrawNoStairs() {
        let chart = ClimbChart(
            sessions: [ClimbChart.Session(weight: 90, isAside: true)], next: 100, step: 5, width: 330
        )
        #expect(chart.line.isEmpty && chart.fill.isEmpty && chart.nextStep.isEmpty)
        #expect(chart.nowLabel == nil && chart.startLabel == nil)
        #expect(chart.stems.count == 1)
    }

    // MARK: Crowding

    @Test func aYearOfSessionsStillFits() {
        let chart = chart(Array(repeating: 100, count: 52), next: 100)
        #expect(chart.beadSize == 6)
        #expect(chart.lineWidth < chart.beadSize / 2)
        #expect(mockup.lineWidth == 5)
        #expect(chart.beads.allSatisfy { $0.x >= 20 && $0.x <= 310 })
    }

    @Test func beadsNeverTouchUntilTheyAreAsSmallAsTheyGet() {
        for count in 1...36 {
            let chart = chart(Array(repeating: 100, count: count), next: 100)
            #expect(chart.beadSize <= chart.spacing)
        }
    }

    // MARK: Labels

    /// Climbs of every shape: short, long, flat, falling and crowded.
    private var shapes: [ClimbChart] {
        [
            mockup, chart([100], next: 102.5), chart([100], next: 100), chart([100, 102.5], next: 105),
            chart([100, 102.5], next: 102.5), chart([100, 100, 100], next: 100),
            chart(Array(repeating: 100, count: 13), next: 100),
            chart([110, 107.5, 100], next: 100), chart([110, 110, 100], next: 90),
            chart([215, 220, 220, 220, 220], next: 197.5, step: 5),
            chart([215, 220, 220, 220, 197.5], next: 197.5, step: 5),
            chart(Array(repeating: 110, count: 12) + [100], next: 100),
            chart(Array(repeating: 110, count: 12) + [100], next: 102.5),
            chart((0..<48).map { 100 + Double($0 / 4) * 5 }, next: 160, step: 5),
            chart((0..<40).map { 100 + Double($0) }, next: 141, step: 1),
            chart([80, 75, 75, 70, 65], next: 60, step: 5, lowerIsBetter: true),
            chart([100] + Array(repeating: 102.5, count: 12), next: 105),
        ]
    }

    private func labels(_ chart: ClimbChart) -> [ClimbChart.Label] {
        [chart.startLabel, chart.nowLabel, chart.nextLabel].compactMap { $0 }
    }

    @Test func labelsStayInsideTheChart() {
        for (index, chart) in shapes.enumerated() {
            for label in labels(chart) {
                #expect(label.top >= 0 && label.top + ClimbChart.labelHeight <= ClimbChart.base, "shape \(index)")
                #expect(label.left >= 0 && label.left + label.width <= 330, "shape \(index)")
            }
        }
    }

    @Test func labelsNeverRunIntoEachOther() {
        for (index, chart) in shapes.enumerated() {
            let all = labels(chart)
            for (place, label) in all.enumerated() {
                for other in all.dropFirst(place + 1) {
                    #expect(!label.meets(
                        left: other.left, top: other.top, width: other.width, height: ClimbChart.labelHeight
                    ), "shape \(index)")
                }
            }
        }
    }

    @Test func oneLabelSaysBothWhenNextTimeIsTheSame() {
        let level = chart([100, 102.5, 102.5], next: 102.5)
        #expect(level.isLevel && level.nowLabel == nil && level.startLabel != nil)
        #expect(!mockup.isLevel && mockup.nowLabel != nil)
    }

    @Test func theFirstLabelMovesUnderATreadThatRisesAtOnce() {
        let early = chart([100] + Array(repeating: 102.5, count: 12), next: 105)
        #expect(early.startLabel.map { $0.top > early.beads[0].y } == true)
        #expect(mockup.startLabel.map { $0.top < mockup.beads[0].y } == true)
    }

    // MARK: Callout

    @Test func theCalloutGoesUnderAHighBeadAndOverALowOne() {
        let chart = mockup
        #expect(chart.calloutOrigin(for: 12, width: 134, height: 48).y == chart.beads[12].y + 14)
        #expect(chart.calloutOrigin(for: 1, width: 134, height: 48).y < chart.beads[1].y - 48)
    }

    @Test func theCalloutStaysBetweenTheSides() {
        let chart = mockup
        #expect(chart.calloutOrigin(for: 0, width: 130, height: 48).x == 0)
        #expect(chart.calloutOrigin(for: 12, width: 130, height: 48).x == 200)
        #expect(chart.calloutOrigin(for: 5, width: 400, height: 48).x == 0)
    }

    /// The latest session's callout is open when the screen appears, so it's
    /// the one that must never hide a number.
    @Test func theOpeningCalloutNeverCoversALabel() {
        for (index, chart) in shapes.enumerated() {
            let origin = chart.calloutOrigin(for: chart.beads.count - 1, width: 134, height: 48)
            #expect(origin.y >= 0 && origin.y + 48 <= ClimbChart.base, "shape \(index)")
            for label in labels(chart) {
                #expect(!label.meets(left: origin.x, top: origin.y, width: 134, height: 48), "shape \(index)")
            }
        }
    }

    @Test func everyCalloutFitsAndLeavesItsBeadInView() {
        for (index, chart) in shapes.enumerated() {
            for (session, bead) in chart.beads.enumerated() {
                let top = chart.calloutOrigin(for: session, width: 134, height: 48).y
                #expect(top >= 0 && top + 48 <= ClimbChart.base, "shape \(index), session \(session)")
                #expect(top > bead.y || top + 48 < bead.y, "shape \(index), session \(session)")
            }
        }
    }

    // MARK: Months

    @Test func eachMonthIsMarkedOnce() {
        let marks = mockup.monthMarks([9, 9, 10, 10, 10, 10, 11, 11, 11, 11, 12, 12, 12])
        #expect(marks.map(\.session) == [0, 2, 6, 10])
    }

    @Test func crowdedMonthsAreSkipped() {
        let chart = chart(Array(repeating: 100, count: 48), next: 100)
        let marks = chart.monthMarks((0..<48).map { $0 / 4 })
        #expect(marks.count > 1)
        for (one, next) in zip(marks, marks.dropFirst()) {
            #expect(next.x - one.x >= 26)
        }
    }
}
