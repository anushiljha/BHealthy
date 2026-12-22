import Testing
@testable import CoreEngine

struct NumberEntryTests {
    /// Types on the pad: digits, "." and "<" for delete.
    private func type(_ keys: String, into entry: NumberEntry) -> NumberEntry {
        var entry = entry
        for key in keys {
            switch key {
            case ".": entry.press(.point)
            case "<": entry.press(.delete)
            default: entry.press(.digit(Int(String(key)) ?? 0))
            }
        }
        return entry
    }

    @Test("It opens on the number that was there", arguments: [
        (45.0, "45"), (82.5, "82.5"), (7.25, "7.25"), (0, "0"), (100.05, "100.05"), (2.499999999, "2.5"),
    ])
    func opensOnTheOldNumber(weight: Double, text: String) {
        let entry = NumberEntry(weight: weight)
        #expect(entry.text == text)
        #expect(entry.value == nil)
    }

    @Test("The first key starts over, and the rest add to it", arguments: [
        ("6", "6", 6.0), ("65.5", "65.5", 65.5), (".5", "0.5", 0.5), ("05", "5", 5), ("0.25", "0.25", 0.25),
        ("90<5", "95", 95), ("12.", "12.", 12),
    ])
    func typesAWeight(keys: String, text: String, value: Double) {
        let entry = type(keys, into: NumberEntry(weight: 45))
        #expect(entry.text == text)
        #expect(entry.value == value)
    }

    @Test("Keys that don't fit change nothing", arguments: [("1234", "123"), ("1.2.5", "1.25"), ("1.234", "1.23")])
    func keepsToItsLimits(keys: String, text: String) {
        #expect(type(keys, into: NumberEntry(weight: 45)).text == text)
    }

    @Test func nothingLeftKeepsTheOldNumber() {
        #expect(type("<", into: NumberEntry(weight: 45)).text.isEmpty)
        #expect(type("<", into: NumberEntry(weight: 45)).value == nil)
        #expect(type("8<", into: NumberEntry(count: 12, kind: .reps)).value == nil)
    }

    @Test func aCountTakesNoPoint() {
        #expect(type("1.2", into: NumberEntry(count: 8, kind: .reps)).text == "12")
        #expect(type("1234", into: NumberEntry(count: 8, kind: .reps)).text == "123")
        #expect(type("1234", into: NumberEntry(count: 800, kind: .steps)).value == 1234)
    }
}
