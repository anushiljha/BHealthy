import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// The computer's address or Files, then the review or the list of problems.
    /// Attached once, at the root, so every tab shares one set of sheets.
    func planImportFlow() -> some View {
        modifier(PlanImportFlow())
    }
}

private struct PlanImportFlow: ViewModifier {
    @Environment(PlanStore.self) private var store
    @Environment(PlanUpdateStore.self) private var updates

    func body(content: Content) -> some View {
        @Bindable var store = store
        @Bindable var updates = updates
        content
            .sheet(isPresented: $updates.isSettingUp, onDismiss: updates.presentPending) {
                PlanUpdatesSheet()
            }
            .fileImporter(isPresented: $store.isPickingFile, allowedContentTypes: [.json]) { result in
                if case .success(let url) = result {
                    Task { await store.check(fileAt: url) }
                }
            }
            .sheet(item: $store.review) { review in
                PlanReviewSheet(review: review)
            }
            .sheet(item: $store.refusal) { refusal in
                PlanRefusalSheet(rejection: refusal.rejection, isPublished: refusal.isPublished)
            }
            .sheet(item: $store.updated) { updated in
                PlanUpdatedSheet(changes: updated.changes)
            }
    }
}

/// A file that passed: what it holds, what it changes, and Use this plan.
private struct PlanReviewSheet: View {
    @Environment(PlanStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let review: PlanStore.Review

    private var program: Program { review.plan.program }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    CardTag(review.changes == nil ? "Your plan" : "A new version")
                    Text(program.name)
                        .typeStyle(TypeScale.title)
                    Text(holds)
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                }

                if !review.questions.isEmpty {
                    QuestionsCard(questions: review.questions)
                }

                if review.isUnchanged {
                    Text("This is the plan you already use, so there's nothing to change.")
                        .typeStyle(TypeScale.body)
                } else if let changes = review.changes {
                    ChangesCard(changes: changes)
                }

                if !review.plan.warnings.isEmpty {
                    VStack(alignment: .leading, spacing: Space.s) {
                        CardTag("Worth a look")
                        ProblemList(problems: review.plan.warnings)
                    }
                    .card()
                }

                if let error = store.saveError {
                    Text(error)
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.warn)
                }

                VStack(spacing: Space.m) {
                    if !review.isUnchanged {
                        Button("Use this plan") {
                            Task { await store.use(review) }
                        }
                        .medallion(.main, .icon(.logSet))
                    }
                    Button(review.isUnchanged ? "Close" : "Not now") {
                        dismiss()
                    }
                    .medallion(.secondary, .icon(.close))
                }
            }
            .pageInsets()
        }
        .background(.page)
        .presentationDetents([.medium, .large])
    }

    /// "1 phase · 4 workouts · 48 exercises · 2 gyms"
    private var holds: String {
        [
            counted(program.phases.count, "phase", "phases"),
            counted(program.workouts.count, "workout", "workouts"),
            counted(program.exercises.count, "exercise", "exercises"),
            counted(program.gyms.count, "gym", "gyms"),
        ].joined(separator: " · ")
    }
}

/// What a new version adds, drops and renames, by name, so an id changed by
/// mistake shows before it splits an exercise's history. Then the workouts it
/// writes differently.
struct ChangesCard: View {
    let changes: PlanChanges

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            CardTag("What changes")
            if changes.isEmpty {
                Text("Every exercise keeps its name and its history.")
                    .typeStyle(TypeScale.body)
            }
            if !changes.added.isEmpty {
                group("New", changes.added.map(\.name), color: .accentText)
            }
            if !changes.dropped.isEmpty {
                group("Dropped", changes.dropped.map(\.name), color: .ink)
                Text("What you logged for them stays, under No longer in the plan.")
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
            }
            if !changes.renamed.isEmpty {
                group("Renamed", changes.renamed.map { "\($0.from) → \($0.to)" }, color: .ink)
            }
            if !changes.changedWorkouts.isEmpty || !changes.droppedWorkouts.isEmpty {
                group("Workouts changed", changes.changedWorkouts + changes.droppedWorkouts.map { "\($0), dropped" }, color: .ink)
            }
            let others = (changes.changesWalkRun ? ["Walk-runs"] : []) + (changes.changesRoutine ? ["Home routine"] : [])
            if !others.isEmpty {
                group("Also changed", others, color: .ink)
            }
        }
        .card()
    }

    private func group(_ title: String, _ names: [String], color: Color) -> some View {
        VStack(alignment: .leading, spacing: Space.xxs) {
            Text(title)
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
            ForEach(Array(names.enumerated()), id: \.offset) { _, name in
                Text(name)
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(color)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A file that failed: every problem, where it is, and that nothing changed.
private struct PlanRefusalSheet: View {
    @Environment(\.dismiss) private var dismiss
    let rejection: PlanRejection
    let isPublished: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(needsNewerApp ? "This plan needs a newer BHealthy" : "This file can't be used yet")
                        .typeStyle(TypeScale.title)
                    Text(needsNewerApp
                         ? "It's written in a later version of the plan format. Nothing changed."
                         : "Nothing changed. Fix \(rejection.problems.count == 1 ? "this" : "these") in the file, then \(isPublished ? "publish" : "import") it again.")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                }
                if !needsNewerApp {
                    ProblemList(problems: rejection.problems)
                        .card()
                }
                Button("Close") {
                    dismiss()
                }
                .medallion(.secondary, .icon(.close))
            }
            .pageInsets()
        }
        .background(.page)
        .presentationDetents([.medium, .large])
    }

    private var needsNewerApp: Bool {
        rejection.reason == .needsNewerApp
    }
}

/// Problems in plain words: where, then what.
private struct ProblemList: View {
    let problems: [PlanProblem]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            ForEach(Array(problems.enumerated()), id: \.offset) { _, problem in
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(problem.place)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.inkSoft)
                    Text(problem.message.prefix(1).uppercased() + problem.message.dropFirst())
                        .typeStyle(TypeScale.body)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
