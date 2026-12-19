import Testing
@testable import CoreEngine

@Suite("JSON reader")
struct JSONParserTests {
    @Test func readsEveryKindOfValue() throws {
        let value = try JSONParser.parse(#" {"a": [1, -2.5, 3e2, true, false, null], "b": {"c": "d"}} "#)
        #expect(value["a"]?.array?.count == 6)
        #expect(value["a"]?.array?[0].int == 1)
        #expect(value["a"]?.array?[3] == .bool(true))
        #expect(value["a"]?.array?[5] == .null)
        #expect(value["b"]?["c"]?.string == "d")
    }

    @Test func keepsKeysInTheFilesOrder() throws {
        let value = try JSONParser.parse(#"{"z": 1, "a": 2, "m": 3}"#)
        #expect(value.members?.map(\.key) == ["z", "a", "m"])
    }

    @Test func tellsAWholeNumberFromOneWithAPoint() throws {
        let value = try JSONParser.parse("[3, 3.0, 3e0, -0]")
        let numbers = try #require(value.array)
        #expect(numbers.map(\.int) == [3, nil, nil, 0])
        // JSON compares numbers by value, as the schema's enums do.
        #expect(numbers[0] == numbers[1])
    }

    @Test func readsEscapes() throws {
        let value = try JSONParser.parse(#"["a\"b\\c\/d\n\t", "\u00e9", "\ud83c\udfcb"]"#)
        let items = try #require(value.array)
        let texts = items.compactMap(\.string)
        #expect(texts[0] == "a\"b\\c/d\n\t")
        #expect(texts[1].unicodeScalars.map(\.value) == [0xE9])
        #expect(texts[2].unicodeScalars.map(\.value) == [0x1F3CB])
    }

    @Test(arguments: [
        ("", "the file ends too soon"),
        ("[1, 2", "expected , or ] in a list"),
        ("[1 2]", "expected , or ] in a list"),
        (#"{"a" 1}"#, "expected : after “a”"),
        ("// note\n{}", "unexpected “/”"),
        ("[tru]", "unexpected “]”"),
        ("[1.]", "a number is missing its digits"),
        ("[-]", "a number is missing its digits"),
        (#"["\x"]"#, "\\“x” isn't an escape JSON knows"),
        (#"["\u12"]"#, "a \\u escape needs four hex digits"),
        (#"["\ud83c"]"#, "a \\u escape is half of a pair"),
        ("[\"a\tb\"]", "a string holds a raw control character; write it as an escape"),
        (#"["open"#, "a string never closes"),
    ])
    func refusesWhatJSONDoesNotAllow(text: String, message: String) {
        #expect(throws: JSONParser.Failure.self) { try JSONParser.parse(text) }
        do {
            _ = try JSONParser.parse(text)
        } catch {
            #expect(error.message == message)
        }
    }

    @Test func countsLinesAndColumnsInCharacters() {
        do {
            _ = try JSONParser.parse("{\n  \"é\": x\n}")
            Issue.record("Read a bare word")
        } catch {
            #expect(error.line == 2)
            #expect(error.column == 8)
        }
    }

    @Test func stopsAtTheNestingCap() throws {
        let deepest = String(repeating: "[", count: JSONParser.maxDepth + 1) + String(repeating: "]", count: JSONParser.maxDepth + 1)
        _ = try JSONParser.parse(deepest)
        let tooDeep = "[" + deepest + "]"
        #expect(throws: JSONParser.Failure.self) { try JSONParser.parse(tooDeep) }
    }
}
