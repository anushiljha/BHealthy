/// A session as the app logged it. The engine reads a list of these, oldest
/// first, in the order they were logged.
public struct LoggedSession: Sendable, Equatable {
    public var day: Day
    /// The phase it belonged to.
    public var phase: String
    /// The rotation entry it counts as, such as "a", even when a gym ran a
    /// substitute.
    public var rotationWorkout: String
    /// The workout actually done.
    public var workout: String
    /// The week type in force that day.
    public var weekType: String
    /// Whether that week type was picked by hand, such as a lighter week.
    public var pickedWeek: Bool
    public var exercises: [LoggedExercise]

    public init(
        day: Day,
        phase: String,
        rotationWorkout: String,
        workout: String? = nil,
        weekType: String,
        pickedWeek: Bool = false,
        exercises: [LoggedExercise] = []
    ) {
        self.day = day
        self.phase = phase
        self.rotationWorkout = rotationWorkout
        self.workout = workout ?? rotationWorkout
        self.weekType = weekType
        self.pickedWeek = pickedWeek
        self.exercises = exercises
    }

    /// A session counts once it has at least one logged set.
    public var counts: Bool {
        exercises.contains { !$0.sets.isEmpty }
    }
}

/// One exercise in a logged session. The slot's target and planned sets are
/// copied in when it's logged, so a later edit to the plan never rewrites what
/// happened.
public struct LoggedExercise: Sendable, Equatable {
    public var exercise: String
    public var target: Target
    /// The slot's sets that day, after the week's cap.
    public var plannedSets: IntRange
    /// What it loaded with that day, which says what its weights count. Nil in
    /// sessions from before the app kept it.
    public var loadedWith: Exercise.LoadedWith?
    /// The sets passed over. They weren't done, so progression sees too few.
    public var skippedSets: Int
    /// The block of the workout it was in, counted from 0.
    public var block: Int
    public var sets: [LoggedSet]

    public init(
        exercise: String, target: Target, plannedSets: IntRange,
        loadedWith: Exercise.LoadedWith? = nil, skippedSets: Int = 0, block: Int = 0, sets: [LoggedSet]
    ) {
        self.exercise = exercise
        self.target = target
        self.plannedSets = plannedSets
        self.loadedWith = loadedWith
        self.skippedSets = skippedSets
        self.block = block
        self.sets = sets
    }
}

public struct LoggedSet: Sendable, Hashable {
    /// Pounds, in the exercise's load: one dumbbell, the total, the
    /// assistance, or added weight.
    public var weight: Double
    /// Reps, or seconds, meters or steps if that's the target. Drops don't add
    /// to it.
    public var count: Int
    public var rir: Int?
    public var drops: [Drop]

    public init(weight: Double, count: Int, rir: Int? = nil, drops: [Drop] = []) {
        self.weight = weight
        self.count = count
        self.rir = rir
        self.drops = drops
    }
}

/// A lower weight done straight after a set, as part of the same set.
public struct Drop: Sendable, Hashable {
    public var weight: Double
    public var count: Int

    public init(weight: Double, count: Int) {
        self.weight = weight
        self.count = count
    }
}
