import Testing
@testable import CoreEngine

struct BodyWeightUnitTests {
    /// Every tenth of `unit` that can be entered.
    func tenths(_ unit: BodyWeightUnit) -> [Double] {
        let low = Int(unit.range.lowerBound * 10), high = Int(unit.range.upperBound * 10)
        return (low...high).map { Double($0) / 10 }
    }

    @Test(arguments: [(180.5, 81.9), (150, 68), (220.5, 100), (175, 79.4)])
    func poundsReadInKilograms(pounds: Double, kilograms: Double) {
        #expect(BodyWeightUnit.kilograms.shown(pounds) == kilograms)
        #expect(BodyWeightUnit.pounds.shown(pounds) == pounds)
    }

    @Test func kilogramsAreStoredAsPounds() {
        #expect(abs(BodyWeightUnit.kilograms.pounds(100) - 220.462_262) < 0.000_001)
        #expect(BodyWeightUnit.pounds.pounds(170.6) == 170.6)
    }

    @Test(arguments: BodyWeightUnit.allCases)
    func whatYouEnterReadsBackTheSame(unit: BodyWeightUnit) {
        #expect(tenths(unit).allSatisfy { unit.shown(unit.pounds($0)) == $0 })
    }

    /// The ruler adds steps of 0.1 up, which leaves 81.9 as 81.90000000000001.
    @Test func aRulersRoundingIsDropped() {
        #expect(BodyWeightUnit.pounds.pounds(819 * 0.1) == 81.9)
        #expect(BodyWeightUnit.kilograms.pounds(819 * 0.1, keeping: 180.5) == 180.5)
    }

    /// Opening a weight in either unit and saving it as it reads, over and
    /// over, leaves the exact pounds it started from.
    @Test func savingWithoutAChangeKeepsTheExactPounds() {
        let entered = tenths(.pounds) + tenths(.kilograms).map { BodyWeightUnit.kilograms.pounds($0) }
        for start in entered {
            var stored = start
            for unit in [BodyWeightUnit.kilograms, .pounds, .kilograms, .pounds] {
                stored = unit.pounds(unit.shown(stored), keeping: stored)
            }
            #expect(stored == start)
        }
    }

    @Test(arguments: BodyWeightUnit.allCases)
    func aStepAwayIsAChange(unit: BodyWeightUnit) {
        let moved = unit.shown(180.5) + BodyWeightUnit.step
        let stored = unit.pounds(moved, keeping: 180.5)
        #expect(stored > 180.5)
        #expect(abs(unit.shown(stored) - moved) < 0.000_001)
    }

    @Test func anythingEnteredInKilogramsFitsThePoundsRange() {
        let kilograms = BodyWeightUnit.kilograms
        #expect(BodyWeightUnit.pounds.range.contains(kilograms.pounds(kilograms.range.lowerBound)))
        #expect(BodyWeightUnit.pounds.range.contains(kilograms.pounds(kilograms.range.upperBound)))
    }

    /// The database's check and every backup hold these two words.
    @Test func theStoredWordsStayTheSame() {
        #expect(BodyWeightUnit.allCases.map(\.symbol) == ["lb", "kg"])
        #expect(BodyWeightUnit(rawValue: "kg") == .kilograms)
    }
}
