/// The checks a schema can't express, the same as `check_references` in
/// `tools/validate_plan.py`: ids that must exist, ids used twice, `[min, max]`
/// pairs in the wrong order, a week's floor above its full mark, exactly one default gym, and the warnings.
///
/// They run only on a plan the schema passed, so every required key is there
/// with the right type.
struct ReferenceCheck {
    /// Keys whose value may be a `[min, max]` pair.
    static let pairKeys: Set<String> = [
        "sets", "reps", "seconds", "meters", "steps",
        "rir", "last_set_rir", "within_round", "after_round", "weeks",
    ]

    private let plan: JSONValue
    private(set) var errors: [Finding] = []
    private(set) var warnings: [Finding] = []

    static func run(_ plan: JSONValue) -> (errors: [Finding], warnings: [Finding]) {
        var check = ReferenceCheck(plan: plan)
        check.run()
        return (check.errors, check.warnings)
    }

    private init(plan: JSONValue) {
        self.plan = plan
    }

    private mutating func run() {
        let exercises = list("exercises")
        let workouts = list("workouts")
        let exerciseIDs = ids(exercises, under: [.key("exercises")])
        let workoutIDs = ids(workouts, under: [.key("workouts")])
        let warmupIDs = ids(list("warmups"), under: [.key("warmups")])
        _ = ids(list("gyms"), under: [.key("gyms")])
        _ = ids(list("phases"), under: [.key("phases")])
        let weekTypes = plan["weeks"]?["types"]?.array ?? []
        let weekTypeIDs = ids(weekTypes, under: [.key("weeks"), .key("types")])

        checkPairs(plan, at: [])

        if let floor = plan["weekly_target"]?["floor"]?.int, let full = plan["weekly_target"]?["full"]?.int, floor > full {
            error([.key("weekly_target")], "floor \(floor) is above full \(full)")
        }

        let stagesPath: [PathKey] = [.key("walk_run"), .key("stages")]
        let stages = plan["walk_run"]?["stages"]?.array ?? []
        _ = ids(stages, under: stagesPath)
        for (s, stage) in stages.enumerated() where (stage["rounds"]?.int ?? 1) > 1 && stage["walk_seconds"] == nil {
            error(stagesPath + [.index(s)], "more than one round needs “walk_seconds” between them")
        }

        // Phases and the rotation.
        var inRotation: Set<String> = []
        for (p, phase) in list("phases").enumerated() {
            for (r, workout) in (phase["rotation"]?.array ?? []).enumerated() {
                let id = workout.string ?? ""
                if !workoutIDs.contains(id) {
                    error([.key("phases"), .index(p), .key("rotation"), .index(r)], "no workout called “\(id)”")
                }
                inRotation.insert(id)
            }
        }

        // Week types and the calendar. A week type the calendar doesn't use is
        // fine: it's kept for weeks picked by hand.
        let weeks = plan["weeks"]
        if let defaultType = weeks?["default_type"]?.string, !weekTypeIDs.contains(defaultType) {
            error([.key("weeks"), .key("default_type")], "no week type called “\(defaultType)”",
                  place: [.key("weeks"), .key("default_type")])
        }
        var covered: [Int: Int] = [:]
        for (c, entry) in (weeks?["calendar"]?.array ?? []).enumerated() {
            let path: [PathKey] = [.key("weeks"), .key("calendar"), .index(c)]
            if let type = entry["type"]?.string, !weekTypeIDs.contains(type) {
                error(path + [.key("type")], "no week type called “\(type)”", place: path)
            }
            for week in weekNumbers(entry["weeks"]) {
                if let earlier = covered[week] {
                    error(path + [.key("weeks")], "week \(week) is already in calendar entry \(earlier + 1)", place: path)
                } else {
                    covered[week] = c
                }
            }
        }

        // Gyms.
        let gyms = list("gyms")
        let defaults = gyms.filter { $0["default"]?.bool == true }.count
        if defaults != 1 {
            error([.key("gyms")], "exactly one gym needs \"default\": true; there are \(defaults)")
        }
        var substituted: Set<String> = []
        for (g, gym) in gyms.enumerated() {
            for member in gym["substitutes"]?.members ?? [] {
                let path: [PathKey] = [.key("gyms"), .index(g), .key("substitutes"), .key(member.key)]
                let replacement = member.value.string ?? ""
                if !inRotation.contains(member.key) {
                    error(path, "“\(member.key)” isn't a workout in any rotation")
                }
                if !workoutIDs.contains(replacement) {
                    error(path, "no workout called “\(replacement)”")
                }
                substituted.insert(replacement)
            }
        }

        // Exercises.
        var exercisesByID: [String: JSONValue] = [:]
        for (e, exercise) in exercises.enumerated() {
            let id = exercise["id"]?.string ?? ""
            exercisesByID[id] = exercisesByID[id] ?? exercise
            if exercise["drop_sets"]?.bool == true && exercise["load"]?.string == "bodyweight" {
                error([.key("exercises"), .index(e), .key("drop_sets")], "it's bodyweight, so it can't have drop sets",
                      place: [.key("exercises"), .index(e)])
            }
        }

        // Workouts, blocks and slots.
        var usedExercises: Set<String> = []
        var usedWarmups: Set<String> = []
        for (w, workout) in workouts.enumerated() {
            let workoutPath: [PathKey] = [.key("workouts"), .index(w)]
            let workoutID = workout["id"]?.string ?? ""
            if !inRotation.contains(workoutID) && !substituted.contains(workoutID) {
                warn(workoutPath, "isn't in any rotation, and no gym uses it instead")
            }
            if let warmup = workout["warmup"]?.string {
                usedWarmups.insert(warmup)
                if !warmupIDs.contains(warmup) {
                    error(workoutPath + [.key("warmup")], "no warm-up called “\(warmup)”", place: workoutPath)
                }
            }
            for (b, block) in (workout["blocks"]?.array ?? []).enumerated() {
                for (s, slot) in (block["slots"]?.array ?? []).enumerated() {
                    let slotPath = workoutPath + [.key("blocks"), .index(b), .key("slots"), .index(s)]
                    let exerciseID = slot["exercise"]?.string ?? ""
                    usedExercises.insert(exerciseID)
                    if let exercise = exercisesByID[exerciseID] {
                        if exercise["drop_sets"]?.bool == true && slot["reps"] == nil {
                            error(slotPath, "“\(exerciseID)” allows drop sets, so its slot must count reps")
                        }
                    } else {
                        error(slotPath + [.key("exercise")], "no exercise called “\(exerciseID)”", place: slotPath)
                    }
                    for (k, swap) in (slot["swaps"]?.array ?? []).enumerated() {
                        let swapPath = slotPath + [.key("swaps"), .index(k)]
                        let swapID = swap.string ?? ""
                        usedExercises.insert(swapID)
                        if !exerciseIDs.contains(swapID) {
                            error(swapPath, "no exercise called “\(swapID)”")
                        } else if swapID == exerciseID {
                            error(swapPath, "an exercise can't be its own swap")
                        }
                    }
                }
            }
        }

        for (e, exercise) in exercises.enumerated() where !usedExercises.contains(exercise["id"]?.string ?? "") {
            warn([.key("exercises"), .index(e)], "isn't used by any workout or swap")
        }
        for (u, warmup) in list("warmups").enumerated() where !usedWarmups.contains(warmup["id"]?.string ?? "") {
            warn([.key("warmups"), .index(u)], "isn't used by any workout")
        }
    }

    // MARK: Helpers

    private func list(_ key: String) -> [JSONValue] {
        plan[key]?.array ?? []
    }

    /// The ids in a list, with an error for each one used twice.
    private mutating func ids(_ items: [JSONValue], under path: [PathKey]) -> Set<String> {
        var seen: Set<String> = []
        for (index, item) in items.enumerated() {
            let id = item["id"]?.string ?? ""
            if !seen.insert(id).inserted {
                error(path + [.index(index), .key("id")], "the id “\(id)” is used twice", place: path + [.index(index)])
            }
        }
        return seen
    }

    private mutating func checkPairs(_ node: JSONValue, at path: [PathKey]) {
        switch node {
        case .object(let members):
            for member in members {
                let memberPath = path + [.key(member.key)]
                if Self.pairKeys.contains(member.key),
                   case .array(let pair) = member.value, pair.count == 2,
                   case .number(let low) = pair[0], case .number(let high) = pair[1],
                   low.value > high.value {
                    error(memberPath, "\(SchemaCheck.show(member.value)) has its min above its max")
                }
                checkPairs(member.value, at: memberPath)
            }
        case .array(let items):
            for (index, item) in items.enumerated() {
                checkPairs(item, at: path + [.index(index)])
            }
        default:
            break
        }
    }

    /// The plan weeks a calendar entry covers: one week, or a pair's range.
    private func weekNumbers(_ value: JSONValue?) -> [Int] {
        if let week = value?.int {
            return [week]
        }
        guard let pair = value?.array, pair.count == 2,
              let first = pair[0].int, let last = pair[1].int, first <= last else {
            return []
        }
        return Array(first...last)
    }

    private mutating func error(_ path: [PathKey], _ message: String, place: [PathKey]? = nil) {
        errors.append(Finding(path, message, placePath: place))
    }

    private mutating func warn(_ path: [PathKey], _ message: String) {
        warnings.append(Finding(path, message))
    }
}
