import CoreEngine
import DesignTokens
import Foundation

/// Everything Home shows, worked out by the rules engine from one snapshot of
/// the database. The scene, the sections and the debug page all read this.
struct HomeModel {
    /// Nil before a plan is imported.
    let program: Program?
    let today: Day
    let moment: HomeMoment
    let card: TodayCard?
    let gym: Gym?
    let target: WeeklyTarget
    let week: WeekSoFar?
    let lastLift: Day?
    let steady: SteadyWeeks
    let garden: Garden
    /// A real first from this week, which the cat wears until Sunday.
    let laurel: Laurel?
    let rise: NextRise?
    let lighter: LighterOne?
    let climbs: [Climb]
    let stall: Stall?
    let weight: BodyWeightTrend?
    let goal: Double?
    /// What body weight and its goal are shown in.
    let weightUnit: BodyWeightUnit
    let name: String?
    /// How long today's finished session ran.
    let minutesToday: Int?

    /// Home before a plan.
    init(today: Day, name: String? = nil) {
        program = nil
        self.today = today
        moment = .noPlan
        card = nil
        gym = nil
        target = WeeklyTarget(floor: 2, full: 3)
        week = nil
        lastLift = nil
        steady = SteadyWeeks(count: 0, repairs: nil)
        garden = Garden(earned: [])
        laurel = nil
        rise = nil
        lighter = nil
        climbs = []
        stall = nil
        weight = nil
        goal = nil
        weightUnit = .pounds
        self.name = name
        minutesToday = nil
    }

    init(
        program: Program, input: TodayInput, weighIns: [WeighIn] = [],
        goal: Double? = nil, weightUnit: BodyWeightUnit = .pounds, name: String? = nil, minutesToday: Int? = nil
    ) {
        let engine = RulesEngine(program: program)
        let history = input.history
        let target = program.target(in: input.phase)
        let card = engine.today(input)
        let moment = engine.homeMoment(input)

        self.program = program
        today = input.today
        self.moment = moment
        self.card = card
        gym = input.gym
        self.target = target
        week = engine.weekSoFar(history: history, today: input.today, target: target)
        lastLift = history.last(where: \.counts)?.day
        steady = engine.steadyWeeks(history: history, today: input.today, target: target)
        garden = engine.garden(history: history, target: target)
        laurel = engine.laurel(history: history, today: input.today)
        if case .ready(let next) = card, let workout = program.workout(next.workout) {
            rise = engine.nextRise(in: workout, week: next.week, history: history, steps: input.steps)
        } else {
            rise = nil
        }
        lighter = engine.lighterOne(for: moment, pick: input.pick, history: history)
        climbs = engine.climbs(history: history, today: input.today, steps: input.steps)
        stall = engine.stall(history: history, today: input.today, steps: input.steps)
        weight = RulesEngine.bodyWeight(weighIns, today: input.today)
        self.goal = goal
        self.weightUnit = weightUnit
        self.name = name
        self.minutesToday = minutesToday
    }

    /// Lifts this week, which can pass the last step.
    var lifts: Int { week?.lifts.count ?? 0 }

    /// Rain and the sunburst belong to their moments; otherwise the clock.
    func sky(hour: Int) -> SkyToken {
        switch moment {
        case .afterHardSession: .rain
        case .weekMade: .sunburst
        default: .at(hour: hour)
        }
    }

    var pose: Mascot.Pose {
        switch moment {
        case .noPlan, .backAfterBreak: .waving
        case .firstOneBack, .weekMade, .fullWeekMade: .cheering
        case .restDay: .asleep
        case .afterHardSession: .umbrella
        default: .idle
        }
    }

    /// The first that today's workout was, which the scene's line gives to it.
    var laurelToday: Laurel? {
        moment.isDoneToday && laurel?.day == today ? laurel : nil
    }

    /// The moments the milestone haptic marks.
    var isMilestone: Bool {
        switch moment {
        case .firstOneBack, .weekMade, .fullWeekMade: true
        default: laurelToday != nil
        }
    }
}
