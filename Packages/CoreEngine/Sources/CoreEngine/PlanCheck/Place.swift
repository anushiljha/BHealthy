/// Puts a spot in a plan file into plain words, by the names the file gives
/// things: `workouts[1].blocks[0].slots[1]` becomes "Workout B, A2".
enum Place {
    /// Lists whose items are named by the label of the item, so the list's own
    /// key adds nothing.
    private static let namedLists: Set<String> = [
        "phases", "types", "calendar", "gyms", "warmups", "items", "ramp_up",
        "workouts", "blocks", "slots", "swaps", "rotation", "exercises", "stages", "moves",
    ]

    static func describe(_ path: [PathKey], in plan: JSONValue) -> String {
        guard !path.isEmpty else { return "The plan" }
        var parts: [String] = []
        var node: JSONValue? = plan
        var listKey: String?
        var block: (letter: String, slots: Int)?
        // A key from the file keeps its case, so it can be searched for.
        var startsWithKey = false

        for (position, step) in path.enumerated() {
            switch step {
            case .key(let key):
                node = node?[key]
                var nextIsIndex = false
                if position + 1 < path.count, case .index = path[position + 1] {
                    nextIsIndex = true
                }
                if listKey == "substitutes" {
                    parts.append("substitute for “\(key)”")
                } else if key == "substitutes" && position + 1 < path.count {
                    // The substitute's own label says it.
                } else if key == "walk_run" {
                    parts.append("walk-run")
                } else if key == "routine" {
                    parts.append(key)
                } else if !(nextIsIndex && namedLists.contains(key)) {
                    startsWithKey = startsWithKey || parts.isEmpty
                    parts.append(key)
                }
                listKey = key
            case .index(let index):
                let item = node?.array.flatMap { index < $0.count ? $0[index] : nil }
                node = item
                let name = item?["name"]?.string
                switch listKey {
                case "phases": parts.append(named("phase", name, index))
                case "types": parts.append(named("week type", name, index))
                case "calendar": parts.append("calendar entry \(index + 1)")
                case "gyms": parts.append(named("gym", name, index))
                case "warmups": parts.append(named("warm-up", name, index))
                case "items": parts.append(name.map { "item “\($0)”" } ?? "item \(index + 1)")
                case "ramp_up": parts.append("ramp-up set \(index + 1)")
                case "workouts": parts.append(named("workout", name, index))
                case "blocks":
                    let letter = blockLetter(index)
                    block = (letter, item?["slots"]?.array?.count ?? 0)
                    parts.append("block \(letter)")
                case "slots":
                    // A superset numbers its exercises, A1 and A2; straight
                    // sets keep the block's name.
                    if let block, block.slots > 1 {
                        parts[parts.count - 1] = "\(block.letter)\(index + 1)"
                    }
                case "swaps": parts.append("swap \(index + 1)")
                case "rotation": parts.append("rotation item \(index + 1)")
                case "exercises": parts.append(named("exercise", name, index))
                case "stages": parts.append("stage \(index + 1)")
                case "moves": parts.append(named("move", name, index))
                default: parts.append("item \(index + 1)")
                }
                listKey = nil
            }
        }
        let text = parts.joined(separator: ", ")
        return startsWithKey ? text : text.prefix(1).uppercased() + text.dropFirst()
    }

    /// "Workout B" stays as it is; "Upper A" becomes "workout “Upper A”".
    private static func named(_ kind: String, _ name: String?, _ index: Int) -> String {
        guard let name, !name.isEmpty else { return "\(kind) \(index + 1)" }
        if name.lowercased().hasPrefix(kind + " ") {
            return name
        }
        return "\(kind) “\(name)”"
    }

    /// Blocks are lettered A, B, C… by position.
    static func blockLetter(_ index: Int) -> String {
        guard (0..<26).contains(index) else { return "\(index + 1)" }
        return String(Character(Unicode.Scalar(UInt8(65 + index))))
    }

    /// The same spot as a JSON path, such as `$.workouts[1].blocks[0]`, for
    /// finding it in a text editor.
    static func jsonPath(_ path: [PathKey]) -> String {
        path.reduce("$") { text, step in
            switch step {
            case .key(let key): text + "." + key
            case .index(let index): text + "[\(index)]"
            }
        }
    }
}
