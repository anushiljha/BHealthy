import Foundation

/// A training plan in the program spec format (docs/specs/program-spec.md).
///
/// These types only read a plan. Checking it is `PlanCheck`'s job, before a
/// plan is ever saved, so they trust what they are given.
public struct Program: Decodable, Sendable {
    public let specVersion: String
    public let name: String
    public let notes: String?
    public let units: String
    public let restartAfterDaysOff: Int?
    /// Lifts a week, from version 1.1 on. `target(in:)` fills it in.
    public let weeklyTarget: WeeklyTarget?
    public let phases: [Phase]
    public let weeks: Weeks
    public let progression: Progression
    public let rest: Rest
    public let gyms: [Gym]
    public let warmups: [Warmup]?
    /// The running plan, from version 1.3 on.
    public let walkRun: WalkRun?
    /// The home routine, from version 1.4 on.
    public let routine: Routine?
    public internal(set) var workouts: [Workout]
    public let exercises: [Exercise]

    /// Reads a plan file's JSON.
    ///
    /// The file's keys are in snake_case and these properties in camelCase;
    /// the decoder converts between them. It would convert dictionary keys
    /// too, but ids never contain underscores, so gym substitutes are safe.
    public static func decode(from data: Data) throws -> Program {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Program.self, from: data)
    }

    /// Days off after which the app asks before carrying on: 7 unless the
    /// plan says otherwise.
    public var restartDays: Int {
        restartAfterDaysOff ?? 7
    }

    public func phase(_ id: String) -> Phase? {
        phases.first { $0.id == id }
    }

    public func gym(_ id: String) -> Gym? {
        gyms.first { $0.id == id }
    }

    public var defaultGym: Gym? {
        gyms.first { $0.isDefault }
    }

    public func workout(_ id: String) -> Workout? {
        workouts.first { $0.id == id }
    }

    public func exercise(_ id: String) -> Exercise? {
        exercises.first { $0.id == id }
    }

    public func warmup(_ id: String) -> Warmup? {
        warmups?.first { $0.id == id }
    }

    public func weekType(_ id: String) -> WeekType? {
        weeks.types.first { $0.id == id }
    }
}

public struct Phase: Decodable, Sendable {
    public let id: String
    public let name: String
    /// Workout ids in the order they repeat, whatever the weekday.
    public let rotation: [String]
    public let notes: String?
}

public struct Weeks: Decodable, Sendable {
    public let length: Int?
    public let types: [WeekType]
    public let defaultType: String
    public let calendar: [CalendarEntry]?
}

public struct CalendarEntry: Decodable, Sendable {
    /// One plan week, or a `[first, last]` pair.
    public let weeks: IntRange
    public let type: String
}

public struct WeekType: Decodable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let rir: IntRange
    public let rirOverridesSlots: Bool?
    public let maxSets: Int?
    public let notes: String?

    /// Whether this week's RIR replaces the slots' own.
    public var overridesSlots: Bool {
        rirOverridesSlots ?? false
    }
}

public struct Progression: Decodable, Sendable {
    public enum Method: String, Decodable, Sendable {
        case doubleProgression = "double_progression"
    }

    public let method: Method
    public let deload: Deload?
    public let notes: String?
}

public struct Deload: Decodable, Sendable {
    public let afterFailedSessions: Int
    public let percent: Int
}

/// Rest in seconds. `withinRound` follows each exercise of a round but the
/// last; `afterRound` follows the last, and every set of a straight-set block.
public struct Rest: Decodable, Sendable, Equatable {
    public let withinRound: IntRange
    public let afterRound: IntRange

    public init(withinRound: IntRange, afterRound: IntRange) {
        self.withinRound = withinRound
        self.afterRound = afterRound
    }
}

public struct Gym: Decodable, Sendable {
    public let id: String
    public let name: String
    public let isDefault: Bool
    /// Rotation workout id → the workout to run at this gym instead.
    public let substitutes: [String: String]
    public let notes: String?

    // With the snake_case conversion on, these names are matched after the
    // conversion, which leaves "default" as it is.
    private enum CodingKeys: String, CodingKey {
        case id, name, substitutes, notes
        case isDefault = "default"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        isDefault = try container.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
        substitutes = try container.decodeIfPresent([String: String].self, forKey: .substitutes) ?? [:]
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
    }

    /// The workout to run here when `rotationWorkout` is up.
    public func workout(for rotationWorkout: String) -> String {
        substitutes[rotationWorkout] ?? rotationWorkout
    }
}

public struct Warmup: Decodable, Sendable {
    public let id: String
    public let name: String
    public let minutes: Int?
    public let items: [WarmupItem]
    public let rampUp: [RampStep]?
}

public struct WarmupItem: Decodable, Sendable {
    public let name: String
    public let dose: String?
    public let cue: String?
}

/// A lighter set on the workout's first exercise: `percent` of the working
/// weight for `reps`.
public struct RampStep: Decodable, Sendable {
    public let percent: Int
    public let reps: Int
}

public struct Workout: Decodable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let minutes: Int?
    public let warmup: String?
    public internal(set) var blocks: [Block]
    public let finisher: String?
    public let notes: String?
}

/// One exercise done as straight sets, or two or more done as a superset.
public struct Block: Decodable, Sendable, Equatable {
    public internal(set) var slots: [Slot]
    /// Replaces the plan's rest for this block.
    public let rest: Rest?
}

/// One exercise's place in a block.
public struct Slot: Decodable, Sendable, Equatable {
    public internal(set) var exercise: String
    public let sets: IntRange
    public let target: Target
    public let rir: IntRange?
    public let lastSetRIR: IntRange?
    public internal(set) var cue: String?
    public internal(set) var swaps: [String]

    // Matched after the snake_case conversion: "last_set_rir" arrives as
    // "lastSetRir".
    private enum CodingKeys: String, CodingKey {
        case exercise, sets, reps, seconds, meters, steps, rir, cue, swaps
        case lastSetRIR = "lastSetRir"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        exercise = try container.decode(String.self, forKey: .exercise)
        sets = try container.decode(IntRange.self, forKey: .sets)
        rir = try container.decodeIfPresent(IntRange.self, forKey: .rir)
        lastSetRIR = try container.decodeIfPresent(IntRange.self, forKey: .lastSetRIR)
        cue = try container.decodeIfPresent(String.self, forKey: .cue)
        swaps = try container.decodeIfPresent([String].self, forKey: .swaps) ?? []

        let written: [(TargetKind, CodingKeys)] = [
            (.reps, .reps), (.seconds, .seconds), (.meters, .meters), (.steps, .steps),
        ]
        var targets: [Target] = []
        for (kind, key) in written {
            if let range = try container.decodeIfPresent(IntRange.self, forKey: key) {
                targets.append(Target(kind, range))
            }
        }
        guard targets.count == 1, let target = targets.first else {
            throw DecodingError.dataCorruptedError(
                forKey: .reps,
                in: container,
                debugDescription: "A slot needs exactly one of reps, seconds, meters or steps."
            )
        }
        self.target = target
    }
}

public struct Exercise: Decodable, Sendable, Hashable {
    /// What a logged weight means for this exercise.
    public enum Load: String, Decodable, Sendable {
        /// One dumbbell's weight.
        case perHand = "per_hand"
        /// Everything on the stack, or the one weight you hold. Loaded with
        /// plates, one side without the bar.
        case total
        /// Help from an assist machine, so lower is stronger.
        case assistance
        /// Any added weight, usually 0.
        case bodyweight
    }

    /// What you load, which says how the weight is drawn and counted.
    public enum LoadedWith: String, Decodable, Sendable {
        case plates, pin, dumbbell
    }

    public let id: String
    public let name: String
    public let load: Load
    /// From version 1.2 on. `defaultLoadedWith` fills it in.
    public let loadedWith: LoadedWith?
    public let perSide: Bool?
    public let dropSets: Bool?
    public let weightStep: Double?
    public let notes: String?

    /// What it loads with until you switch it at a gym.
    public var defaultLoadedWith: LoadedWith {
        loadedWith ?? (load == .perHand ? .dumbbell : .pin)
    }

    /// What it loads with at a gym where you picked `picked`, or nothing. Only a
    /// `total` can move between plates and a pin, and a bodyweight lift loads
    /// with nothing.
    public func loadedWith(picked: LoadedWith?) -> LoadedWith? {
        switch load {
        case .bodyweight: nil
        case .total: picked ?? defaultLoadedWith
        case .perHand, .assistance: defaultLoadedWith
        }
    }

    /// Whether `entry`'s weights count the same thing as a weight loaded with
    /// `loadedWith`. With plates a `total` is one side, otherwise the full
    /// number, so the two never compare. A session from before the app kept this
    /// is read the way the exercise is counted now.
    func counts(_ entry: LoggedExercise, as loadedWith: LoadedWith) -> Bool {
        guard load == .total, let then = entry.loadedWith else { return true }
        return (then == .plates) == (loadedWith == .plates)
    }

    /// The step the weight control starts with, until you change it.
    public var defaultStep: Double {
        weightStep ?? 5
    }

    /// Whether this exercise may carry drop sets.
    public var allowsDropSets: Bool {
        dropSets ?? false
    }

    /// The name inside a sentence: "Back to lat pulldown". Names that start with
    /// a person, a place or an initial keep their capital.
    public var nameInSentence: String {
        let firstWord = name.prefix { !$0.isWhitespace }
        let isInitial = !(firstWord.dropFirst().first?.isLowercase ?? false)
        guard let first = name.first, !isInitial, !Self.properNames.contains(String(firstWord)) else { return name }
        return first.lowercased() + name.dropFirst()
    }

    private static let properNames: Set<String> = [
        "Arnold", "Bulgarian", "Copenhagen", "Jefferson", "Nordic", "Pallof", "Pendlay", "Romanian", "Smith",
        "Spanish", "Turkish", "Zercher", "Zottman",
    ]
}
