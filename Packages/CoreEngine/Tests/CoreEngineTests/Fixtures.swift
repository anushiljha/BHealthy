import Foundation
import Testing
@testable import CoreEngine

/// A small invented plan, written out here so each test's inputs are visible.
/// It passes tools/validate_plan.py.
enum TestPlan {
    static let json = """
    {
      "spec_version": "1.0",
      "name": "Test plan",
      "units": "lb",
      "phases": [
        { "id": "three-day", "name": "Three-day", "rotation": ["a", "b", "c"] },
        { "id": "two-day", "name": "Two-day", "rotation": ["upper", "lower"] }
      ],
      "weeks": {
        "length": 8,
        "types": [
          { "id": "ease-in", "name": "Easing in", "rir": 3, "rir_overrides_slots": true, "max_sets": 2 },
          { "id": "normal", "name": "Normal week", "rir": [1, 2] },
          { "id": "lighter", "name": "Lighter week", "rir": [3, 4], "rir_overrides_slots": true, "max_sets": 2 }
        ],
        "default_type": "normal",
        "calendar": [{ "weeks": [1, 2], "type": "ease-in" }]
      },
      "progression": { "method": "double_progression", "deload": { "after_failed_sessions": 2, "percent": 10 } },
      "rest": { "within_round": [30, 45], "after_round": [60, 90] },
      "gyms": [
        { "id": "main", "name": "Main gym", "default": true },
        { "id": "home", "name": "Home", "substitutes": { "a": "home-a" } }
      ],
      "warmups": [
        { "id": "standard", "name": "Warm-up", "items": [{ "name": "Rower", "dose": "5 min" }],
          "ramp_up": [{ "percent": 50, "reps": 8 }, { "percent": 75, "reps": 4 }] }
      ],
      "workouts": [
        { "id": "a", "name": "A", "warmup": "standard", "blocks": [
          { "slots": [
            { "exercise": "squat", "sets": 3, "reps": [6, 8] },
            { "exercise": "pulldown", "sets": 2, "reps": [10, 12], "last_set_rir": [0, 1] } ] },
          { "slots": [{ "exercise": "plank", "sets": [2, 3], "seconds": [30, 45] }],
            "rest": { "within_round": 20, "after_round": 40 } } ] },
        { "id": "b", "name": "B", "blocks": [
          { "slots": [{ "exercise": "db-press", "sets": 3, "reps": 15, "rir": 2 }] } ] },
        { "id": "c", "name": "C", "warmup": "standard", "blocks": [
          { "slots": [{ "exercise": "assisted-pull-up", "sets": 3, "reps": [6, 10] }] } ] },
        { "id": "home-a", "name": "Home A", "blocks": [
          { "slots": [{ "exercise": "db-press", "sets": 3, "reps": [8, 12] }] } ] },
        { "id": "upper", "name": "Upper", "blocks": [
          { "slots": [{ "exercise": "db-press", "sets": 3, "reps": [8, 12] }] } ] },
        { "id": "lower", "name": "Lower", "blocks": [
          { "slots": [{ "exercise": "squat", "sets": 3, "reps": [6, 8] }] } ] }
      ],
      "exercises": [
        { "id": "squat", "name": "Squat", "load": "total" },
        { "id": "pulldown", "name": "Lat pulldown", "load": "total", "drop_sets": true },
        { "id": "plank", "name": "Plank", "load": "bodyweight" },
        { "id": "db-press", "name": "Dumbbell press", "load": "per_hand", "drop_sets": true },
        { "id": "assisted-pull-up", "name": "Assisted pull-up", "load": "assistance", "drop_sets": true }
      ]
    }
    """

    /// The plan, after `edit` changes its JSON text.
    static func program(_ edit: (String) -> String = { $0 }) throws -> Program {
        try Program.decode(from: Data(edit(json).utf8))
    }

    static func engine(_ edit: (String) -> String = { $0 }) throws -> RulesEngine {
        RulesEngine(program: try program(edit))
    }
}

func day(_ year: Int, _ month: Int, _ day: Int) -> Day {
    guard let result = Day(year: year, month: month, day: day) else {
        preconditionFailure("\(year)-\(month)-\(day) isn't a date.")
    }
    return result
}

let squatTarget = Target(.reps, IntRange(6, 8))

/// Squats at 6–8, each set written as (weight, count).
func logged(
    planned: IntRange = IntRange(3), with loadedWith: Exercise.LoadedWith? = nil, _ sets: [(Double, Int)]
) -> LoggedExercise {
    logged("squat", squatTarget, planned: planned, with: loadedWith, sets)
}

/// One exercise's logged sets, each written as (weight, count).
func logged(
    _ exercise: String,
    _ target: Target,
    planned: IntRange = IntRange(3),
    with loadedWith: Exercise.LoadedWith? = nil,
    block: Int = 0,
    _ sets: [(Double, Int)]
) -> LoggedExercise {
    LoggedExercise(
        exercise: exercise,
        target: target,
        plannedSets: planned,
        loadedWith: loadedWith,
        block: block,
        sets: sets.map { LoggedSet(weight: $0.0, count: $0.1) }
    )
}

/// A session that counts: it has at least one logged set.
func session(
    _ day: Day,
    _ rotationWorkout: String = "a",
    phase: String = "three-day",
    workout: String? = nil,
    weekType: String = "normal",
    picked: Bool = false,
    exercises: [LoggedExercise] = [logged([(100, 8)])]
) -> LoggedSession {
    LoggedSession(
        day: day,
        phase: phase,
        rotationWorkout: rotationWorkout,
        workout: workout,
        weekType: weekType,
        pickedWeek: picked,
        exercises: exercises
    )
}

extension RulesEngine {
    func week(_ typeID: String, picked: Bool = false) throws -> PlanWeek {
        let type = try #require(program.weekType(typeID))
        return PlanWeek(number: 3, type: type, isPicked: picked)
    }

    func exerciseNamed(_ id: String) throws -> Exercise {
        try #require(program.exercise(id))
    }
}
