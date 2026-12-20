/// A JSON value as the file wrote it. Object keys keep their order, and a
/// number keeps its text, so `3` can be told from `3.0`.
///
/// The plan check reads files through this type rather than Foundation's
/// parser, which quietly keeps the last of two keys with the same name.
enum JSONValue: Sendable, Equatable {
    case object([Member])
    case array([JSONValue])
    case string(String)
    case number(JSONNumber)
    case bool(Bool)
    case null

    struct Member: Sendable, Equatable {
        let key: String
        let value: JSONValue
    }

    subscript(key: String) -> JSONValue? {
        guard case .object(let members) = self else { return nil }
        return members.first { $0.key == key }?.value
    }

    var members: [Member]? {
        if case .object(let members) = self { members } else { nil }
    }

    var array: [JSONValue]? {
        if case .array(let items) = self { items } else { nil }
    }

    var string: String? {
        if case .string(let text) = self { text } else { nil }
    }

    var bool: Bool? {
        if case .bool(let value) = self { value } else { nil }
    }

    /// A whole number written without a fraction or exponent, if it fits.
    var int: Int? {
        if case .number(let number) = self { number.int } else { nil }
    }
}

struct JSONNumber: Sendable, Equatable {
    /// The number as written, such as `2.5` or `-10`.
    let text: String

    var value: Double {
        Double(text) ?? .nan
    }

    /// True when written as a whole number: no `.`, `e` or `E`.
    var isInteger: Bool {
        !text.contains { $0 == "." || $0 == "e" || $0 == "E" }
    }

    var int: Int? {
        isInteger ? Int(text) : nil
    }

    /// JSON compares numbers by value: `1` equals `1.0`.
    static func == (lhs: JSONNumber, rhs: JSONNumber) -> Bool {
        lhs.value == rhs.value
    }
}

/// Reads JSON strictly, as RFC 8259 writes it: no `NaN` or `Infinity`, no
/// comments or trailing commas, and no key twice in one object.
struct JSONParser {
    struct Failure: Error, Equatable {
        let message: String
        let line: Int
        let column: Int
    }

    /// Plans nest about eight deep. The cap keeps a hostile file from running
    /// the parser's recursion out of stack.
    static let maxDepth = 32

    private let bytes: [UInt8]
    private var index = 0

    private init(_ text: String) {
        bytes = Array(text.utf8)
    }

    static func parse(_ text: String) throws(Failure) -> JSONValue {
        var parser = JSONParser(text)
        parser.skipWhitespace()
        let value = try parser.parseValue(depth: 0)
        parser.skipWhitespace()
        guard parser.index == parser.bytes.count else {
            throw parser.failure("there's more after the end of the JSON")
        }
        return value
    }

    // MARK: Values

    private mutating func parseValue(depth: Int) throws(Failure) -> JSONValue {
        guard depth <= Self.maxDepth else {
            throw failure("it nests more than \(Self.maxDepth) levels deep")
        }
        guard let byte = peek() else {
            throw failure("the file ends too soon")
        }
        switch byte {
        case ascii("{"):
            return try parseObject(depth: depth)
        case ascii("["):
            return try parseArray(depth: depth)
        case ascii("\""):
            return .string(try parseString())
        case ascii("t"):
            try expectWord("true")
            return .bool(true)
        case ascii("f"):
            try expectWord("false")
            return .bool(false)
        case ascii("n"):
            try expectWord("null")
            return .null
        case ascii("-"), ascii("0")...ascii("9"):
            return .number(try parseNumber())
        case ascii("N"), ascii("I"):
            throw failure("NaN and Infinity aren't numbers JSON allows")
        default:
            throw failure("unexpected \(describe(byte))")
        }
    }

    private mutating func parseObject(depth: Int) throws(Failure) -> JSONValue {
        index += 1
        var members: [JSONValue.Member] = []
        var keys: Set<String> = []
        skipWhitespace()
        if peek() == ascii("}") {
            index += 1
            return .object(members)
        }
        while true {
            skipWhitespace()
            guard peek() == ascii("\"") else {
                throw failure("expected a key in double quotes")
            }
            let keyStart = index
            let key = try parseString()
            guard keys.insert(key).inserted else {
                throw failure("the key “\(key)” appears twice in one object", at: keyStart)
            }
            skipWhitespace()
            guard peek() == ascii(":") else {
                throw failure("expected : after “\(key)”")
            }
            index += 1
            skipWhitespace()
            members.append(.init(key: key, value: try parseValue(depth: depth + 1)))
            skipWhitespace()
            switch peek() {
            case ascii(","):
                index += 1
            case ascii("}"):
                index += 1
                return .object(members)
            default:
                throw failure("expected , or } after “\(key)”")
            }
        }
    }

    private mutating func parseArray(depth: Int) throws(Failure) -> JSONValue {
        index += 1
        var items: [JSONValue] = []
        skipWhitespace()
        if peek() == ascii("]") {
            index += 1
            return .array(items)
        }
        while true {
            skipWhitespace()
            items.append(try parseValue(depth: depth + 1))
            skipWhitespace()
            switch peek() {
            case ascii(","):
                index += 1
            case ascii("]"):
                index += 1
                return .array(items)
            default:
                throw failure("expected , or ] in a list")
            }
        }
    }

    // MARK: Strings

    private mutating func parseString() throws(Failure) -> String {
        let start = index
        index += 1
        var buffer: [UInt8] = []
        while true {
            guard let byte = peek() else {
                throw failure("a string never closes", at: start)
            }
            switch byte {
            case ascii("\""):
                index += 1
                // The bytes came from a String and escapes add whole scalars,
                // so they are valid UTF-8.
                return String(decoding: buffer, as: UTF8.self)
            case ascii("\\"):
                index += 1
                try parseEscape(into: &buffer)
            case 0..<0x20:
                throw failure("a string holds a raw control character; write it as an escape")
            default:
                buffer.append(byte)
                index += 1
            }
        }
    }

    private mutating func parseEscape(into buffer: inout [UInt8]) throws(Failure) {
        guard let byte = peek() else {
            throw failure("the file ends inside an escape")
        }
        index += 1
        switch byte {
        case ascii("\""): buffer.append(ascii("\""))
        case ascii("\\"): buffer.append(ascii("\\"))
        case ascii("/"): buffer.append(ascii("/"))
        case ascii("b"): buffer.append(0x08)
        case ascii("f"): buffer.append(0x0C)
        case ascii("n"): buffer.append(0x0A)
        case ascii("r"): buffer.append(0x0D)
        case ascii("t"): buffer.append(0x09)
        case ascii("u"):
            var code = try parseHex4()
            if (0xD800...0xDBFF).contains(code) {
                // A pair of escapes for one character beyond the first 65,536.
                guard peek() == ascii("\\"), peek(1) == ascii("u") else {
                    throw failure("a \\u escape is half of a pair")
                }
                index += 2
                let low = try parseHex4()
                guard (0xDC00...0xDFFF).contains(low) else {
                    throw failure("a \\u escape is half of a pair")
                }
                code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
            }
            guard let scalar = Unicode.Scalar(code) else {
                throw failure("a \\u escape is half of a pair")
            }
            buffer.append(contentsOf: Array(String(Character(scalar)).utf8))
        default:
            index -= 1
            throw failure("\\\(describe(byte)) isn't an escape JSON knows")
        }
    }

    private mutating func parseHex4() throws(Failure) -> UInt32 {
        var value: UInt32 = 0
        for _ in 0..<4 {
            guard let byte = peek(), let digit = hexValue(byte) else {
                throw failure("a \\u escape needs four hex digits")
            }
            value = value << 4 | digit
            index += 1
        }
        return value
    }

    // MARK: Numbers and words

    private mutating func parseNumber() throws(Failure) -> JSONNumber {
        let start = index
        if peek() == ascii("-") {
            index += 1
            if peek() == ascii("I") {
                throw failure("NaN and Infinity aren't numbers JSON allows")
            }
        }
        if peek() == ascii("0") {
            index += 1
            if let next = peek(), isDigit(next) {
                throw failure("a number can't start with 0")
            }
        } else {
            try digits()
        }
        if peek() == ascii(".") {
            index += 1
            try digits()
        }
        if peek() == ascii("e") || peek() == ascii("E") {
            index += 1
            if peek() == ascii("+") || peek() == ascii("-") {
                index += 1
            }
            try digits()
        }
        return JSONNumber(text: String(decoding: bytes[start..<index], as: UTF8.self))
    }

    private mutating func digits() throws(Failure) {
        guard let first = peek(), isDigit(first) else {
            throw failure("a number is missing its digits")
        }
        while let byte = peek(), isDigit(byte) {
            index += 1
        }
    }

    private mutating func expectWord(_ word: String) throws(Failure) {
        for expected in word.utf8 {
            guard peek() == expected else {
                throw failure("unexpected \(describe(peek()))")
            }
            index += 1
        }
    }

    private mutating func skipWhitespace() {
        while let byte = peek(), byte == 0x20 || byte == 0x0A || byte == 0x0D || byte == 0x09 {
            index += 1
        }
    }

    // MARK: Helpers

    private func peek(_ offset: Int = 0) -> UInt8? {
        let position = index + offset
        return position < bytes.count ? bytes[position] : nil
    }

    private func failure(_ message: String, at position: Int? = nil) -> Failure {
        let position = position ?? index
        var line = 1
        var lineStart = 0
        for (offset, byte) in bytes[..<min(position, bytes.count)].enumerated() where byte == 0x0A {
            line += 1
            lineStart = offset + 1
        }
        let before = bytes[lineStart..<min(position, bytes.count)]
        let column = String(decoding: before, as: UTF8.self).unicodeScalars.count + 1
        return Failure(message: message, line: line, column: column)
    }

    private func describe(_ byte: UInt8?) -> String {
        guard let byte else { return "end of file" }
        if byte >= 0x21 && byte < 0x7F {
            return "“\(Character(Unicode.Scalar(byte)))”"
        }
        return "character"
    }
}

private func ascii(_ character: Unicode.Scalar) -> UInt8 {
    UInt8(character.value)
}

private func isDigit(_ byte: UInt8) -> Bool {
    byte >= ascii("0") && byte <= ascii("9")
}

private func hexValue(_ byte: UInt8) -> UInt32? {
    switch byte {
    case ascii("0")...ascii("9"): UInt32(byte - ascii("0"))
    case ascii("a")...ascii("f"): UInt32(byte - ascii("a") + 10)
    case ascii("A")...ascii("F"): UInt32(byte - ascii("A") + 10)
    default: nil
    }
}
