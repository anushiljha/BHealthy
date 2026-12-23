import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

extension View {
    /// The sheet automatic backups are set up on. Attached once, at the root,
    /// since Home, Today and You all open it.
    func automaticBackupFlow() -> some View {
        modifier(AutomaticBackupFlow())
    }
}

private struct AutomaticBackupFlow: ViewModifier {
    @Environment(AutomaticBackupStore.self) private var copies

    func body(content: Content) -> some View {
        @Bindable var copies = copies
        content
            .sheet(isPresented: $copies.isSettingUp) {
                AutomaticBackupsSheet()
            }
    }
}

/// One address, what the last copy came to, and the log it can bring back.
struct AutomaticBackupsSheet: View {
    @Environment(AutomaticBackupStore.self) private var copies
    @Environment(PlanUpdateStore.self) private var updates
    @Environment(PlanStore.self) private var plans
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""

    var body: some View {
        @Bindable var copies = copies
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(isRestoring ? "Restore a backup" : "Automatic backups")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    Text(isRestoring
                         ? "Straight from your computer. New workouts are copied there from then on."
                         : "A copy on your computer after every workout.")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let setup = copies.setup {
                    inUse(setup)
                } else if let offer = copies.offer {
                    offered(offer)
                } else {
                    AddressField(address: $address, submit: turnOn)
                }
                if let problem {
                    Text(problem)
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.warn)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let note = copies.note {
                    Text(note)
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                buttons
            }
            .pageInsets()
        }
        .background(.page)
        .presentationDetents([.medium, .large])
        .onAppear {
            copies.clearMessages()
            if address.isEmpty { address = suggestedAddress }
        }
        .sheet(item: $copies.review) { review in
            RestoreReviewSheet(review: review) {
                Task { await copies.restore(review) }
            }
        }
    }

    // MARK: Cards

    private func inUse(_ setup: AutomaticBackupStore.Setup) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(setup.address.absoluteString)
                .typeStyle(TypeScale.body)
                .textSelection(.enabled)
            Text(setup.last.line)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
        }
        .card()
    }

    private func offered(_ offer: AutomaticBackupStore.Offer) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            CardTag("On your computer")
            Text("\(counted(offer.copy.sessions, "session", "sessions")), saved \(offer.copy.day.spoken(from: .on(.now)))")
                .typeStyle(TypeScale.headline)
            Text(offerDetail(offer))
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private func offerDetail(_ offer: AutomaticBackupStore.Offer) -> String {
        let phone = offer.phoneSessions == 0 ? "no sessions yet" : "only \(offer.phoneSessions)"
        return "This phone has \(phone). Not now starts sending from here, and that copy stays where it is."
    }

    // MARK: Buttons

    private var buttons: some View {
        VStack(spacing: Space.m) {
            if copies.setup != nil {
                Button(copies.isSending ? "Sending…" : "Back up now") {
                    Task { await copies.backUpNow() }
                }
                .medallion(.main, .icon(.exportBackup))
                .disabled(copies.isBusy)
                Button("Turn off") { copies.turnOff() }
                    .medallion(.secondary, .icon(.remove))
                close
            } else if copies.offer != nil {
                Button(copies.isBusy && !copies.isSending ? "Looking…" : "Bring it back") {
                    Task { await copies.reviewOffer() }
                }
                .medallion(.main, .icon(.restoreBackup))
                .disabled(copies.isBusy)
                Button(copies.isSending ? "Sending…" : "Not now") {
                    Task { await copies.declineOffer() }
                }
                .medallion(.secondary, .icon(.close))
                .disabled(copies.isBusy)
            } else {
                Button(copies.isSending ? "Sending…" : copies.isBusy ? "Looking…" : isRestoring ? "Look for it" : "Turn on", action: turnOn)
                    .medallion(.main, .icon(.logSet))
                    .disabled(copies.isBusy || address.isBlank)
                close
            }
        }
    }

    private var close: some View {
        Button("Close") { dismiss() }
            .medallion(.secondary, .icon(.close))
    }

    private func turnOn() {
        Task { await copies.turnOn(address) }
    }

    // MARK: Words

    /// Nothing is on the phone yet, so this is about getting the log back.
    private var isRestoring: Bool {
        copies.setup == nil && !plans.hasPlan
    }

    /// What a step on this sheet came to, or why the last copy didn't go.
    private var problem: String? {
        copies.problem ?? copies.setup?.problem.map(AutomaticBackupStore.explained)
    }

    /// The same computer the plan comes from, if updates are on.
    private var suggestedAddress: String {
        guard let source = updates.source, let plan = URL(string: source.address) else { return "" }
        return PrivateAddress.suggestion(from: plan, path: "/backups/") ?? ""
    }
}

extension AutomaticBackupStore.LastCopy {
    /// "Last copy today, 14 sessions".
    var line: String {
        "Last copy \(Day.on(at).spoken(from: .on(.now))), \(counted(sessions, "session", "sessions"))"
    }
}
