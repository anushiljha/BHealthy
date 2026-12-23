import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

extension View {
    /// The line about a new plan, over the tab bar. On every tab, since a
    /// plan can arrive on any of them.
    func planNotice() -> some View {
        modifier(PlanNotice())
    }
}

private struct PlanNotice: ViewModifier {
    @Environment(PlanUpdateStore.self) private var updates
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let line = updates.noticeLine {
                    strip(line)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? Motion.crossfade : Motion.gentle, value: updates.noticeLine)
    }

    private func strip(_ line: String) -> some View {
        HStack(spacing: Space.xs) {
            Button {
                updates.openNotice()
            } label: {
                Text(line)
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.ink)
                    .multilineTextAlignment(.leading)
                    .padding(.vertical, Space.s)
                    .frame(maxWidth: .infinity, minHeight: Sizes.touch, alignment: .leading)
                    .contentShape(.rect)
            }
            .accessibilityHint("Shows what changed")
            Button {
                updates.closeNotice()
            } label: {
                Icon.close.image()
                    .resizable()
                    .frame(width: Sizes.icon, height: Sizes.icon)
                    .foregroundStyle(.inkSoft)
                    .frame(width: Sizes.touch, height: Sizes.touch)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Close")
        }
        .buttonStyle(.plain)
        .padding(.leading, Space.l)
        .background(.surface, in: .rect(cornerRadius: Radius.button, style: .continuous))
        .lift()
        .padding(.horizontal, Space.inset)
        .padding(.vertical, Space.s)
    }
}

/// Where the plan comes from: one address on your computer, and what it last
/// said. Before a first plan it's also where a file can be picked instead.
struct PlanUpdatesSheet: View {
    @Environment(PlanUpdateStore.self) private var updates
    @Environment(PlanStore.self) private var plans
    @Environment(AutomaticBackupStore.self) private var copies
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(isFirstPlan ? "Import your plan" : "Automatic updates")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    Text(isFirstPlan
                         ? "Straight from your computer. Change it there later, and it's here the next time you open BHealthy."
                         : "Change the plan on your computer, and it's here the next time you open BHealthy.")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let source = updates.source {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text(source.address)
                            .typeStyle(TypeScale.body)
                            .textSelection(.enabled)
                        Text(source.checkedLine)
                            .typeStyle(TypeScale.callout)
                            .foregroundStyle(.inkSoft)
                    }
                    .card()
                } else {
                    AddressField(address: $address, submit: turnOn)
                }
                if let problem = updates.problem {
                    message(problem, color: .warn)
                } else if let outcome = updates.outcome {
                    message(outcome, color: .ink)
                }
                VStack(spacing: Space.m) {
                    if updates.source == nil {
                        Button(updates.isChecking ? "Looking…" : isFirstPlan ? "Get my plan" : "Turn on", action: turnOn)
                            .medallion(.main, .icon(.logSet))
                            .disabled(updates.isChecking || address.isBlank)
                        if isFirstPlan {
                            Button("Choose a file instead") { updates.chooseFile() }
                                .medallion(.secondary, .icon(.importPlan))
                                .disabled(updates.isChecking)
                        }
                    } else {
                        Button(updates.isChecking ? "Looking…" : "Check now") {
                            Task { await updates.check(byHand: true) }
                        }
                        .medallion(.main, .icon(.importPlan))
                        .disabled(updates.isChecking)
                        Button("Turn off") {
                            Task { await updates.turnOff() }
                        }
                        .medallion(.secondary, .icon(.remove))
                    }
                    Button("Close") { dismiss() }
                        .medallion(.secondary, .icon(.close))
                }
            }
            .pageInsets()
        }
        .background(.page)
        .presentationDetents([.medium, .large])
        .onAppear {
            updates.startOver()
            if address.isEmpty { address = suggestedAddress }
        }
        // The review is a sheet of its own, so this one makes way for it.
        .onChange(of: updates.pending != nil) { _, isPending in
            if isPending { dismiss() }
        }
    }

    /// Nothing is in use yet, so this is about getting a plan, not updating one.
    private var isFirstPlan: Bool {
        updates.source == nil && !plans.hasPlan
    }

    /// The one typed last, or the computer the backups go to.
    private var suggestedAddress: String {
        guard updates.lastTyped.isBlank else { return updates.lastTyped }
        guard let backups = copies.setup?.address else { return "" }
        return PrivateAddress.suggestion(from: backups, path: "/plan/plan.json") ?? ""
    }

    private func turnOn() {
        Task { await updates.turnOn(address) }
    }

    private func message(_ text: String, color: Color) -> some View {
        Text(text)
            .typeStyle(TypeScale.callout)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A plan that arrived by itself, and what it changed.
struct PlanUpdatedSheet: View {
    @Environment(\.dismiss) private var dismiss
    let changes: PlanChanges?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Plan updated")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    Text("It came from your computer and is already in use.")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                }
                if let changes {
                    ChangesCard(changes: changes)
                }
                Button("Close") { dismiss() }
                    .medallion(.secondary, .icon(.close))
            }
            .pageInsets()
        }
        .background(.page)
        .presentationDetents([.medium, .large])
    }
}

/// Why a new plan waits for you, in the review.
struct QuestionsCard: View {
    let questions: [PlanUpdate.Question]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            CardTag("Before you use it")
            ForEach(Array(questions.enumerated()), id: \.offset) { _, question in
                VStack(alignment: .leading, spacing: Space.xxs) {
                    switch question {
                    case .changedIDs(let changed):
                        ForEach(changed, id: \.to) { exercise in
                            Text("\(exercise.name): \(exercise.from) → \(exercise.to)")
                                .typeStyle(TypeScale.body)
                        }
                        Text("A new id starts a new history. If this is the same exercise, put the old id back on the computer.")
                            .typeStyle(TypeScale.footnote)
                            .foregroundStyle(.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    case .phaseGone(let from, let to):
                        Text("Your phase, \(from), isn't in this plan. You'd move to \(to).")
                            .typeStyle(TypeScale.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .card()
    }
}

extension PlanSource {
    /// "Checked today at 9:14 AM".
    var checkedLine: String {
        let day = Day.on(checkedAt).spoken(from: .on(.now))
        return "Checked \(day) at \(checkedAt.formatted(date: .omitted, time: .shortened))"
    }
}
