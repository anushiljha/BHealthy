/// A step into a JSON value: an object's key or a list's index.
enum PathKey: Hashable, Sendable {
    case key(String)
    case index(Int)
}

/// One thing wrong with a plan file, before it's put into words for a person.
struct Finding: Sendable, Equatable {
    /// Where the problem is, down to the field.
    var path: [PathKey]
    /// What the message names as the place. Usually `path`; shorter when the
    /// message already says what the field holds, as "no exercise called …" does.
    var placePath: [PathKey]
    var message: String

    init(_ path: [PathKey], _ message: String, placePath: [PathKey]? = nil) {
        self.path = path
        self.placePath = placePath ?? path
        self.message = message
    }
}

/// Checks a value against the program spec's JSON Schema, reading the schema
/// itself rather than a hand-written copy of its rules.
///
/// It knows the keywords that schema uses: `$ref`, `type`, `enum`,
/// `minLength`, `maxLength`, `pattern`, `minimum`, `maximum`, `minItems`,
/// `maxItems`, `uniqueItems`, `items`, `required`, `properties`,
/// `additionalProperties`, `propertyNames`, `maxProperties` and `oneOf`. A
/// test fails if the schema starts using one it doesn't.
enum SchemaCheck {
    static let knownKeywords: Set<String> = [
        "$ref", "type", "enum", "minLength", "maxLength", "pattern", "minimum", "maximum",
        "minItems", "maxItems", "uniqueItems", "items", "required", "properties",
        "additionalProperties", "propertyNames", "maxProperties", "oneOf",
        // Notes for people and editors, which change nothing.
        "$schema", "$id", "$defs", "title", "description", "default",
    ]

    /// The one pattern the schema uses, for ids, checked by hand so the check
    /// is the same on every platform.
    static let idPattern = "^[a-z0-9]+(-[a-z0-9]+)*$"

    static let root: JSONValue = {
        do {
            return try JSONParser.parse(ProgramSchema.json)
        } catch {
            preconditionFailure("The embedded program schema isn't valid JSON: \(error)")
        }
    }()

    static func check(_ plan: JSONValue) -> [Finding] {
        var findings: [Finding] = []
        check(plan, against: root, at: [], into: &findings)
        return findings
    }

    static func check(_ value: JSONValue, against schema: JSONValue, at path: [PathKey], into findings: inout [Finding]) {
        if let reference = schema["$ref"]?.string, let target = resolve(reference) {
            check(value, against: target, at: path, into: &findings)
        }
        if let type = schema["type"]?.string, !value.matches(type) {
            findings.append(Finding(path, "should be \(describe(type))"))
        }
        if let options = schema["enum"]?.array, !options.contains(value) {
            findings.append(Finding(path, enumMessage(options)))
        }

        switch value {
        case .string(let text):
            checkString(text, schema, path, &findings)
        case .number(let number):
            if case .number(let minimum)? = schema["minimum"], number.value < minimum.value {
                findings.append(Finding(path, "\(number.text) is below the lowest allowed, \(minimum.text)"))
            }
            if case .number(let maximum)? = schema["maximum"], number.value > maximum.value {
                findings.append(Finding(path, "\(number.text) is above the highest allowed, \(maximum.text)"))
            }
        case .array(let items):
            checkArray(items, schema, path, &findings)
        case .object(let members):
            checkObject(members, schema, path, &findings)
        case .bool, .null:
            break
        }

        if let branches = schema["oneOf"]?.array {
            let passing = branches.filter { branch in
                var scratch: [Finding] = []
                check(value, against: branch, at: path, into: &scratch)
                return scratch.isEmpty
            }
            if passing.count != 1 {
                findings.append(Finding(path, oneOfMessage(value, branches)))
            }
        }
    }

    private static func checkString(_ text: String, _ schema: JSONValue, _ path: [PathKey], _ findings: inout [Finding]) {
        // JSON Schema counts characters as Unicode code points.
        let length = text.unicodeScalars.count
        if let minimum = schema["minLength"]?.int, length < minimum {
            findings.append(Finding(path, minimum == 1 ? "is empty" : "is shorter than \(minimum) characters"))
        }
        if let maximum = schema["maxLength"]?.int, length > maximum {
            findings.append(Finding(path, "is longer than \(maximum) characters"))
        }
        if let pattern = schema["pattern"]?.string, !matches(text, pattern: pattern) {
            findings.append(Finding(path, "“\(text)” isn't an id: use lowercase letters, digits and single hyphens"))
        }
    }

    private static func checkArray(_ items: [JSONValue], _ schema: JSONValue, _ path: [PathKey], _ findings: inout [Finding]) {
        if let minimum = schema["minItems"]?.int, items.count < minimum {
            findings.append(Finding(path, minimum == 1 ? "needs at least one item" : "needs at least \(minimum) items"))
        }
        if let maximum = schema["maxItems"]?.int, items.count > maximum {
            findings.append(Finding(path, "has \(items.count) items; the most allowed is \(maximum)"))
        }
        if schema["uniqueItems"]?.bool == true,
           let repeated = items.indices.first(where: { items[..<$0].contains(items[$0]) }) {
            findings.append(Finding(path, "lists \(show(items[repeated])) twice"))
        }
        if let itemSchema = schema["items"] {
            for (index, item) in items.enumerated() {
                check(item, against: itemSchema, at: path + [.index(index)], into: &findings)
            }
        }
    }

    private static func checkObject(_ members: [JSONValue.Member], _ schema: JSONValue, _ path: [PathKey], _ findings: inout [Finding]) {
        for required in schema["required"]?.array ?? [] {
            if let key = required.string, !members.contains(where: { $0.key == key }) {
                findings.append(Finding(path, "needs “\(key)”"))
            }
        }
        if let maximum = schema["maxProperties"]?.int, members.count > maximum {
            findings.append(Finding(path, "has \(members.count) entries; the most allowed is \(maximum)"))
        }
        let properties = schema["properties"]
        for member in members {
            let memberPath = path + [.key(member.key)]
            if let nameSchema = schema["propertyNames"] {
                var nameFindings: [Finding] = []
                check(.string(member.key), against: nameSchema, at: path, into: &nameFindings)
                findings += nameFindings
            }
            if let propertySchema = properties?[member.key] {
                check(member.value, against: propertySchema, at: memberPath, into: &findings)
            } else if let extra = schema["additionalProperties"] {
                if extra == .bool(false) {
                    findings.append(Finding(path, "“\(member.key)” isn't a key the plan format knows"))
                } else {
                    check(member.value, against: extra, at: memberPath, into: &findings)
                }
            }
        }
    }

    /// The schema part a `$ref` such as `#/$defs/id` points at.
    static func resolve(_ reference: String) -> JSONValue? {
        guard reference.hasPrefix("#/") else { return nil }
        var node: JSONValue? = root
        for key in reference.dropFirst(2).split(separator: "/") {
            node = node?[String(key)]
        }
        return node
    }

    static func matches(_ text: String, pattern: String) -> Bool {
        guard pattern == idPattern else { return false }
        // Lowercase letters and digits in runs, joined by single hyphens.
        let runs = text.split(separator: "-", omittingEmptySubsequences: false)
        return runs.allSatisfy { run in
            !run.isEmpty && run.unicodeScalars.allSatisfy { (0x61...0x7A).contains($0.value) || (0x30...0x39).contains($0.value) }
        }
    }

    // MARK: Wording

    private static func describe(_ type: String) -> String {
        switch type {
        case "object": "a group of keys in { }"
        case "array": "a list in [ ]"
        case "string": "text in quotes"
        case "integer": "a whole number, such as 3, not 3.0"
        case "number": "a number"
        case "boolean": "true or false"
        default: type
        }
    }

    private static func enumMessage(_ options: [JSONValue]) -> String {
        let shown = options.map(show).joined(separator: ", ")
        return options.count == 1 ? "should be \(shown)" : "should be one of \(shown)"
    }

    /// `oneOf` reads badly in a message, so its two uses get their own words,
    /// as the Python validator words them.
    private static func oneOfMessage(_ value: JSONValue, _ branches: [JSONValue]) -> String {
        if case .object = value {
            return "needs exactly one target: reps, seconds, meters or steps"
        }
        guard let number = branches.first, let low = number["minimum"], let high = number["maximum"] else {
            return "\(show(value)) doesn't fit any of the shapes allowed here"
        }
        return "\(show(value)) should be a whole number from \(show(low)) to \(show(high)), or a [min, max] pair of them"
    }

    /// A short JSON rendering of a value for a message.
    static func show(_ value: JSONValue) -> String {
        switch value {
        case .string(let text): "“\(text)”"
        case .number(let number): number.text
        case .bool(let flag): flag ? "true" : "false"
        case .null: "null"
        case .array(let items): "[" + items.map(show).joined(separator: ", ") + "]"
        case .object: "{ … }"
        }
    }
}

extension JSONValue {
    /// Whether this value is of a JSON Schema type. A whole number must be
    /// written as one: `3` is an integer here, `3.0` isn't.
    func matches(_ type: String) -> Bool {
        switch (type, self) {
        case ("object", .object), ("array", .array), ("string", .string),
             ("boolean", .bool), ("null", .null), ("number", .number):
            true
        case ("integer", .number(let number)):
            number.isInteger
        default:
            false
        }
    }
}
