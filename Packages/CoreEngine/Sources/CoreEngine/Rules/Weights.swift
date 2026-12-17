/// Weight arithmetic shared by the progression and warm-up rules.
enum Weights {
    /// `weight` rounded to the nearest multiple of `step`. An exact tie goes
    /// to the easier side: down, or up when `tiesUp` is set, as on an assist
    /// machine where more weight means more help. Never below 0.
    static func round(_ weight: Double, toStep step: Double, tiesUp: Bool) -> Double {
        precondition(step > 0, "A weight step must be above 0.")
        let steps = weight / step
        let down = steps.rounded(.down)
        let up = steps.rounded(.up)
        let aboveDown = steps - down
        let belowUp = up - steps
        let chosen: Double
        if abs(aboveDown - belowUp) < 1e-9 {
            chosen = tiesUp ? up : down
        } else {
            chosen = aboveDown < belowUp ? down : up
        }
        return max(0, chosen * step)
    }

    /// `percent`% easier than `weight`, rounded to the step and at least one
    /// step easier. Easier means lighter, or more help on an assist machine.
    static func easier(
        _ weight: Double,
        byPercent percent: Int,
        step: Double,
        load: Exercise.Load
    ) -> Double {
        if load == .assistance {
            let target = round(weight * Double(100 + percent) / 100, toStep: step, tiesUp: true)
            return max(target, weight + step)
        }
        let target = round(weight * Double(100 - percent) / 100, toStep: step, tiesUp: false)
        return max(0, min(target, weight - step))
    }

    /// The weight most sets were done at, the heavier one on a tie; 0 with no
    /// sets.
    static func working(_ sets: [LoggedSet]) -> Double {
        var setsAt: [Double: Int] = [:]
        for set in sets {
            setsAt[set.weight, default: 0] += 1
        }
        let most = setsAt.max { lhs, rhs in
            lhs.value != rhs.value ? lhs.value < rhs.value : lhs.key < rhs.key
        }
        return most?.key ?? 0
    }
}
