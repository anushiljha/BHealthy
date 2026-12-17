/// The rules in docs/specs/rules-engine.md, applied to one plan.
///
/// Every method is a pure function: it reads its arguments and the plan, and
/// returns a value. Nothing is stored and nothing reads the clock, so the same
/// inputs always give the same answer.
public struct RulesEngine: Sendable {
    public let program: Program

    public init(program: Program) {
        self.program = program
    }

    /// How much lighter a picked week's weights are, in percent.
    public static let lighterWeekPercent = 10
}
