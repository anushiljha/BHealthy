/// What to do with the file at the plan's address (docs/specs/plan-updates.md).
public enum PlanUpdate: Sendable {
    /// It's the file used last, or the plan already in use.
    case nothing
    /// A session is open, so the plan can't change yet. Look again after it.
    case wait
    /// A new plan with nothing to ask. The changes are nil for a first plan.
    case use(CheckedPlan, PlanChanges?)
    /// A new plan that stays out of use until you say so.
    case ask(CheckedPlan, PlanChanges, [Question])
    /// Mistakes, or a later format. The plan in use stays.
    case refuse(PlanRejection)

    /// Why a plan needs a decision.
    public enum Question: Sendable, Equatable {
        /// These would lose their history to a new id.
        case changedIDs([PlanChanges.ChangedID])
        /// The phase you're in is gone, so you'd move to the plan's first.
        case phaseGone(from: String, to: String)
    }
}

/// The plan in use, as an update is weighed against it.
public struct PlanInUse: Sendable {
    public let document: String
    public let program: Program
    /// The phase you're in.
    public let phase: Phase

    public init(document: String, program: Program, phase: Phase) {
        self.document = document
        self.program = program
        self.phase = phase
    }
}

extension PlanUpdate {
    /// Weighs the file found at the address.
    ///
    /// - Parameters:
    ///   - file: The file, checked.
    ///   - isLastUsed: It's the published file that was put to use last. That
    ///     one never returns by itself, so a plan imported by hand since stays
    ///     until something new is published.
    ///   - inUse: Nil before a first plan.
    ///   - isSessionOpen: The plan can't change under a workout.
    public static func weigh(
        _ file: Result<CheckedPlan, PlanRejection>, isLastUsed: Bool, inUse: PlanInUse?, isSessionOpen: Bool
    ) -> PlanUpdate {
        guard !isLastUsed else { return .nothing }
        if case .success(let plan) = file, plan.document == inUse?.document { return .nothing }
        guard !isSessionOpen else { return .wait }

        switch file {
        case .failure(let rejection):
            return .refuse(rejection)
        case .success(let plan):
            guard let inUse else { return .use(plan, nil) }
            let changes = PlanChanges(from: inUse.program, to: plan.program)
            var questions: [Question] = []
            if !changes.changedIDs.isEmpty {
                questions.append(.changedIDs(changes.changedIDs))
            }
            if plan.program.phase(inUse.phase.id) == nil {
                questions.append(.phaseGone(from: inUse.phase.name, to: plan.program.phases[0].name))
            }
            return questions.isEmpty ? .use(plan, changes) : .ask(plan, changes, questions)
        }
    }
}
