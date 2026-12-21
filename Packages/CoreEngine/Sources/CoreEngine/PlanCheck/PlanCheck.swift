import Foundation

/// Checks a plan file with the same rules as `tools/validate_plan.py`, so a
/// file that passes on the PC passes on the phone, and the reverse.
///
/// In order: the size limit, UTF-8 text, strict JSON (no key twice, no
/// `NaN`), the format's version, the JSON Schema, then the checks across the
/// whole file. A file that fails any of them is refused with every problem
/// found, in plain words.
public enum PlanCheck {
    /// A real plan is a few dozen kilobytes. Anything far bigger is a mistake
    /// or an attack.
    public static let maxBytes = 1_000_000

    /// The major version of the format this app reads: files say "1.0" or "1.1".
    public static let formatMajorVersion = 1

    public static func check(_ data: Data) throws(PlanRejection) -> CheckedPlan {
        if let refusal = refusal(forSize: data.count) {
            throw refusal
        }
        guard var document = String(validating: data, as: UTF8.self) else {
            throw PlanRejection(problem: PlanProblem(
                place: "The file", message: "isn't UTF-8 text; save it as UTF-8 and try again", jsonPath: "$"
            ))
        }
        // Some Windows editors start a file with a byte-order mark.
        if document.hasPrefix("\u{FEFF}") {
            document.removeFirst()
        }

        let root: JSONValue
        do {
            root = try JSONParser.parse(document)
        } catch {
            throw PlanRejection(problem: PlanProblem(
                place: "Line \(error.line), column \(error.column)", message: error.message, jsonPath: "$"
            ))
        }
        guard case .object = root else {
            throw PlanRejection(problem: PlanProblem(
                place: "The file", message: "must hold one JSON object, in { }", jsonPath: "$"
            ))
        }

        // A newer format would fail the schema in many places, so say the one
        // thing that matters instead.
        if let version = root["spec_version"]?.string,
           let major = version.split(separator: ".").first.flatMap({ Int($0) }),
           major > formatMajorVersion {
            throw PlanRejection(reason: .needsNewerApp, problems: [PlanProblem(
                place: "spec_version",
                message: "this plan is written in version \(version) of the plan format",
                jsonPath: "$.spec_version"
            )])
        }

        let schemaFindings = SchemaCheck.check(root)
        guard schemaFindings.isEmpty else {
            throw PlanRejection(reason: .problems, problems: schemaFindings.map { problem($0, in: root) })
        }
        // The cross-checks assume the shape is right, so they wait for a
        // clean schema pass.
        let references = ReferenceCheck.run(root)
        guard references.errors.isEmpty else {
            throw PlanRejection(reason: .problems, problems: references.errors.map { problem($0, in: root) })
        }

        let program: Program
        do {
            program = try Program.decode(from: Data(document.utf8))
        } catch {
            // Every check passed, so this is a bug here rather than in the file.
            throw PlanRejection(problem: PlanProblem(
                place: "The plan", message: "passed every check but couldn't be read: \(error)", jsonPath: "$"
            ))
        }
        return CheckedPlan(
            document: document,
            program: program,
            warnings: references.warnings.map { problem($0, in: root) }
        )
    }

    /// The refusal for a file of `byteCount` bytes if it's over the limit, so
    /// a file can be turned away before it's read.
    public static func refusal(forSize byteCount: Int) -> PlanRejection? {
        guard byteCount > maxBytes else { return nil }
        return PlanRejection(problem: PlanProblem(
            place: "The file",
            message: "is \(grouped(byteCount)) bytes; a plan can be at most \(grouped(maxBytes))",
            jsonPath: "$"
        ))
    }

    private static func problem(_ finding: Finding, in root: JSONValue) -> PlanProblem {
        PlanProblem(
            place: Place.describe(finding.placePath, in: root),
            message: finding.message,
            jsonPath: Place.jsonPath(finding.path)
        )
    }

    /// 1234567 → "1,234,567".
    static func grouped(_ number: Int) -> String {
        var digits = String(number)
        var groups: [String] = []
        while digits.count > 3 {
            groups.insert(String(digits.suffix(3)), at: 0)
            digits.removeLast(3)
        }
        groups.insert(digits, at: 0)
        return groups.joined(separator: ",")
    }
}

/// One problem in a plan file: where it is, in the names the file gives
/// things, and what's wrong there.
public struct PlanProblem: Sendable, Hashable, CustomStringConvertible {
    /// "Workout B, A2"
    public let place: String
    /// "no exercise called “lat-pulldwn”"
    public let message: String
    /// "$.workouts[1].blocks[0].slots[1].exercise", for finding it in an
    /// editor.
    public let jsonPath: String

    public init(place: String, message: String, jsonPath: String) {
        self.place = place
        self.message = message
        self.jsonPath = jsonPath
    }

    public var description: String {
        "\(place): \(message)"
    }
}

/// Why a plan file can't be used. Nothing is saved.
public struct PlanRejection: Error, Sendable {
    public enum Reason: Sendable, Equatable {
        /// The file is written in a later version of the format.
        case needsNewerApp
        /// The file has the problems listed, in the order they appear.
        case problems
    }

    public let reason: Reason
    public let problems: [PlanProblem]

    public init(reason: Reason, problems: [PlanProblem]) {
        self.reason = reason
        self.problems = problems
    }

    init(problem: PlanProblem) {
        self.init(reason: .problems, problems: [problem])
    }
}

/// A plan file that passed every check, ready to save.
public struct CheckedPlan: Sendable {
    /// The file's text as imported, without a byte-order mark. It's saved as
    /// the plan version's document.
    public let document: String
    public let program: Program
    /// Worth a look but not in the way, such as an exercise nothing uses.
    public let warnings: [PlanProblem]
}
