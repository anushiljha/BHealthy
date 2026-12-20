import Foundation
@testable import CoreEngine

/// Files in this repository, found from this file's place in it.
enum RepoFile {
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // CoreEngineTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // CoreEngine
        .deletingLastPathComponent() // Packages
        .deletingLastPathComponent()

    static func data(_ path: String) throws -> Data {
        try Data(contentsOf: root.appendingPathComponent(path))
    }

    static func text(_ path: String) throws -> String {
        String(decoding: try data(path), as: UTF8.self)
    }
}

/// The public sample plan, which every check must pass cleanly.
enum Sample {
    static func json() throws -> JSONValue {
        try JSONParser.parse(try RepoFile.text("samples/sample-plan.json"))
    }

    /// The sample after `edit`, checked.
    static func check(_ edit: (inout JSONValue) throws -> Void) throws -> Result<CheckedPlan, PlanRejection> {
        var plan = try json()
        try edit(&plan)
        do {
            return .success(try PlanCheck.check(Data(plan.serialized().utf8)))
        } catch {
            return .failure(error)
        }
    }

    /// The problems the edited sample is refused for, or none if it passes.
    static func problems(_ edit: (inout JSONValue) throws -> Void) throws -> [String] {
        switch try check(edit) {
        case .success: []
        case .failure(let rejection): rejection.problems.map(\.description)
        }
    }

    static let firstSlot: [PathKey] = [.key("workouts"), .index(0), .key("blocks"), .index(0), .key("slots"), .index(0)]
}

/// Reads a snippet of JSON written in a test.
func json(_ text: String) throws -> JSONValue {
    try JSONParser.parse(text)
}

extension JSONValue {
    /// Writes the value back out as JSON.
    func serialized() -> String {
        switch self {
        case .object(let members):
            "{" + members.map { Self.quoted($0.key) + ": " + $0.value.serialized() }.joined(separator: ", ") + "}"
        case .array(let items):
            "[" + items.map { $0.serialized() }.joined(separator: ", ") + "]"
        case .string(let text):
            Self.quoted(text)
        case .number(let number):
            number.text
        case .bool(let flag):
            flag ? "true" : "false"
        case .null:
            "null"
        }
    }

    private static func quoted(_ text: String) -> String {
        var result = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": result += "\\\""
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            case "\t": result += "\\t"
            case _ where scalar.value < 0x20:
                let hex = String(scalar.value, radix: 16)
                result += "\\u" + String(repeating: "0", count: 4 - hex.count) + hex
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result + "\""
    }

    /// Sets the value at `path`; `nil` removes it. An index one past the end
    /// of a list appends, and a missing last key is added.
    mutating func set(_ path: [PathKey], to value: JSONValue?) {
        self = setting(path[...], to: value)
    }

    private func setting(_ path: ArraySlice<PathKey>, to value: JSONValue?) -> JSONValue {
        guard let step = path.first else { return value ?? .null }
        let isLast = path.count == 1
        switch (self, step) {
        case (.object(var members), .key(let key)):
            if let index = members.firstIndex(where: { $0.key == key }) {
                if isLast, value == nil {
                    members.remove(at: index)
                } else {
                    members[index] = Member(key: key, value: members[index].value.setting(path.dropFirst(), to: value))
                }
            } else if isLast, let value {
                members.append(Member(key: key, value: value))
            }
            return .object(members)
        case (.array(var items), .index(let index)):
            if isLast, value == nil {
                items.remove(at: index)
            } else if isLast, index == items.count, let value {
                items.append(value)
            } else {
                items[index] = items[index].setting(path.dropFirst(), to: value)
            }
            return .array(items)
        default:
            return self
        }
    }

    /// The value at `path`.
    func value(at path: [PathKey]) -> JSONValue? {
        path.reduce(Optional(self)) { node, step in
            switch step {
            case .key(let key): node?[key]
            case .index(let index): node?.array.flatMap { index < $0.count ? $0[index] : nil }
            }
        }
    }
}
