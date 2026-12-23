import Testing
@testable import DesignTokens

struct WheelStopsTests {
    @Test("A stop every step, up to the top", arguments: [(5.0, 201), (2.5, 401), (1, 1001), (0.5, 2001), (7, 143)])
    func evenStops(step: Double, count: Int) {
        let stops = WheelStops(step: step, upTo: 1000, openingAt: 0)
        #expect(stops.count == count)
        #expect(stops.value(at: 0) == 0)
        #expect(stops.value(at: 3) == 3 * step)
        #expect(stops.value(at: count + 5) <= 1000)
    }

    @Test func aWeightBetweenTwoStopsKeepsItsPlace() {
        let stops = WheelStops(step: 5, upTo: 1000, openingAt: 65.5)
        #expect(stops.count == 202)
        #expect((12...15).map(stops.value(at:)) == [60, 65, 65.5, 70])
        #expect(stops.index(of: 65.5) == 14)
        #expect(stops.index(of: 70) == 15)
        #expect(stops.index(of: 65) == 13)
    }

    @Test("Every stop finds its own way back", arguments: [0, 0.25, 45, 65.5, 82.5, 999, 1000, 1200])
    func everyStopIsFoundAgain(opening: Double) {
        for step in [5, 2.5, 1, 0.5] {
            let stops = WheelStops(step: step, upTo: 1000, openingAt: opening)
            #expect(stops.value(at: stops.index(of: opening)) == opening)
            let values = (0..<stops.count).map(stops.value(at:))
            #expect(zip(values, values.dropFirst()).allSatisfy { $0 < $1 })
            #expect(values.indices.allSatisfy { stops.index(of: values[$0]) == $0 })
        }
    }
}

struct PawGridTests {
    @Test("Whole rows reach the count and the target's top, up to 20", arguments: [
        (6, 8, 10), (12, 10, 15), (0, 5, 5), (3, 12, 15), (18, 8, 20), (40, 8, 20), (8, 30, 20), (0, 0, 5),
    ])
    func rows(count: Int, top: Int, prints: Int) {
        #expect(PawGrid(reaching: count, top: top).prints == prints)
    }

    @Test func aTouchCountsUpToItsPrint() {
        let grid = PawGrid(reaching: 8, top: 12)
        func count(_ x: Double, _ y: Double) -> Int { grid.count(atX: x, y: y, width: 100, height: 60) }
        #expect(count(5, 5) == 1)
        #expect(count(95, 5) == 5)
        #expect(count(45, 30) == 8)
        #expect(count(95, 59) == 15)
        // A drag that runs off the edge stays on the nearest print.
        #expect(count(-40, 30) == 6)
        #expect(count(300, 30) == 10)
        #expect(count(50, -20) == 3)
        #expect(count(50, 200) == 13)
    }
}

struct LiftStageTests {
    /// The scene on the iPhone 17 Pro, without and with the last set's strip.
    static let heights = [408.0, 352.0]

    @Test("The small islands and their names clear the cat", arguments: heights)
    func theSkyIsClear(height: Double) {
        let stage = LiftStage(width: 402, height: height)
        #expect(stage.scale == 1)
        for place in [LiftStage.Place.next, .waiting] {
            #expect(stage.hasRoom(for: place))
            let button = stage.button(place)
            #expect(button.x >= 0 && button.x + button.width <= 402)
            #expect(button.y >= 0)
            #expect(button.width >= Sizes.touch && button.height >= Sizes.touch)
        }
        let waiting = stage.button(.waiting)
        #expect(waiting.y + waiting.height <= stage.catTop + Space.s)
    }

    @Test("Every place stays on the screen, whatever the room", arguments: [60.0, 104, 160, 200, 240, 300, 380, 460])
    func staysOnScreen(height: Double) {
        let stage = LiftStage(width: 375, height: height)
        for place in LiftStage.Place.allCases where stage.hasRoom(for: place) {
            let origin = stage.isleOrigin(place)
            #expect(origin.x >= 0 && origin.x + stage.isleWidth(place) <= 375)
            #expect(place == .middle || origin.y >= 0)
        }
        #expect(stage.feet.y < height)
    }

    @Test func aSmallIslandsNameStaysOnTheScreen() {
        let stage = LiftStage(width: 402, height: 420)
        for place in [LiftStage.Place.next, .waiting] {
            let button = stage.button(place)
            #expect(button.x >= Space.s)
            #expect(button.x + button.width <= stage.width - Space.s)
        }
    }

    @Test func theSmallIslandsGoFirstWhenRoomIsShort() {
        #expect(!LiftStage(width: 402, height: 260).hasRoom(for: .next))
        #expect(!LiftStage(width: 402, height: 290).hasRoom(for: .waiting))
        #expect(LiftStage(width: 402, height: 290).hasRoom(for: .next))
    }

    @Test("The sun is over the island at its full size, clear of the small islands", arguments: heights)
    func theSunIsLarge(height: Double) {
        let stage = LiftStage(width: 402, height: height)
        #expect(stage.sunWidth == Sizes.sun)
        #expect(stage.sun.x == 201)
        let next = stage.button(.next)
        let waiting = stage.button(.waiting)
        // Its halo too, which reaches 24 pt further.
        #expect(stage.sun.x + stage.sunWidth / 2 + Space.xl <= next.x)
        #expect(stage.sun.x - stage.sunWidth / 2 - Space.xl >= waiting.x + waiting.width)
    }

    @Test("The sun stays on screen and off the plants, whatever the room", arguments: [
        104.0, 140, 200, 240, 273, 277, 280, 289, 290, 300, 352, 460,
    ])
    func theSunFindsRoom(height: Double) {
        let stage = LiftStage(width: 402, height: height)
        let (x, y) = stage.sun
        let half = stage.sunWidth / 2
        #expect(stage.sunWidth >= Sizes.touch)
        #expect(x - half >= 0 && x + half <= 402)
        // Over the card's rounded top, and with its halo clear of the dots.
        #expect(y - half >= 0 && y + half <= height - Radius.sheet)
        let isle = stage.isleOrigin(.middle)
        let unit = stage.isleWidth(.middle) / FloatingIsle.width
        let isOverIsland = x == 201
        #expect(isOverIsland == stage.hasRoom(for: .next))
        if isOverIsland {
            #expect(y + half <= isle.y - LiftStage.plantsRise * unit)
        } else {
            // Beside the plants: the one furthest right, half a narrow plant wide.
            #expect(x - half >= isle.x + 227 * unit)
        }
    }
}

struct LiftCardColorTests {
    /// The card's text and drawings, on what's behind them.
    static let text: [(ColorToken, ColorToken)] = [
        (.ink, .strip), (.inkSoft, .strip), (.accentText, .strip), (.warn, .strip),
        (.ink, .sheet), (.inkSoft, .sheet), (.accentText, .sheet), (.warn, .sheet),
        (.onIron, .iron), (.onIronSoft, .ironSoft), (.ink, .fieldTyping),
    ]

    @Test("The rest reads on the sun", arguments: Appearance.allCases)
    func theRestReads(appearance: Appearance) {
        let sun = SkyToken.sunset.colors(in: appearance).sun
        #expect(RGBA.contrast(of: ColorToken.onSun.value(in: appearance), on: sun) >= 4.5)
        // The ring falls short of 3 : 1, which the time inside it makes up for.
        #expect(RGBA.contrast(of: ColorToken.sunRing.value(in: appearance), on: sun) >= 2.4)
    }

    @Test("Every text on the card and the strip reads", arguments: Appearance.allCases)
    func textReads(appearance: Appearance) {
        for (front, back) in Self.text {
            let ratio = RGBA.contrast(of: front.value(in: appearance), on: back.value(in: appearance))
            #expect(ratio >= 4.5, "\(front) on \(back), \(appearance): \(ratio)")
        }
    }

    @Test("A paw print done stands out from one to go", arguments: Appearance.allCases)
    func pawsTellApart(appearance: Appearance) {
        let done = ColorToken.paw.value(in: appearance)
        #expect(RGBA.contrast(of: done, on: ColorToken.sheet.value(in: appearance)) >= 3)
        #expect(RGBA.contrast(of: done, on: ColorToken.pawEmpty.value(in: appearance)) >= 2)
    }
}
