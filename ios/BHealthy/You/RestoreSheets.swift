import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// A backup that passed the checks: what it holds beside what the phone
/// holds now, then a hold to replace one with the other.
struct RestoreReviewSheet: View {
    @Environment(BackupStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let review: BackupStore.Review
    let restore: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    CardTag("Restore from backup")
                    Text("Replace what's on this phone?")
                        .typeStyle(TypeScale.title)
                    Text("Every session, weigh-in and setting here is replaced by the backup's. Export this phone first if you might want it back.")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ContentsCard(tag: "In the backup", contents: review.backup.contents, isBackup: true)
                ContentsCard(tag: "On this phone now", contents: review.phone, isBackup: false)

                if let problem = store.problem {
                    Text(problem)
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.warn)
                }

                VStack(spacing: Space.m) {
                    HoldButton("Hold to restore", kind: .main(.icon(.restoreBackup)), action: restore)
                    Button("Not now") {
                        dismiss()
                    }
                    .medallion(.secondary, .icon(.close))
                }
            }
            .pageInsets()
        }
        .background(.page)
        .presentationDetents([.large])
        // Restored or not, the working copy isn't needed once the sheet goes.
        .onDisappear { review.backup.discard() }
    }
}

/// A database's few numbers: sessions, the last one's day, weigh-ins, the plan.
private struct ContentsCard: View {
    let tag: String
    let contents: BackupContents
    let isBackup: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            CardTag(tag)
            Text(counted(contents.sessions, "session", "sessions"))
                .typeStyle(TypeScale.headline)
            Text(details)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    /// "The last on Monday, January 5 · 30 weigh-ins · Sample plan · Made January 15"
    private var details: String {
        var parts: [String] = []
        if let last = contents.lastSessionDay {
            parts.append("The last on \(last.date.formatted(.dateTime.weekday(.wide).month(.wide).day()))")
        }
        parts.append(counted(contents.bodyWeights, "weigh-in", "weigh-ins"))
        if contents.runs > 0 { parts.append(counted(contents.runs, "run", "runs")) }
        if contents.routines > 0 { parts.append(counted(contents.routines, "routine", "routines")) }
        parts.append(contents.planName ?? "No plan")
        if let made = contents.lastBackupAt {
            let day = made.formatted(.dateTime.month(.wide).day().year())
            parts.append(isBackup ? "Made \(day)" : "Last backup \(day)")
        } else if !isBackup {
            parts.append("Never backed up")
        }
        return parts.joined(separator: " · ")
    }
}

/// A file that can't be restored, and why. Nothing changed.
struct RestoreRefusalSheet: View {
    @Environment(\.dismiss) private var dismiss
    let refusal: BackupStore.Refusal

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(refusal.title)
                    .typeStyle(TypeScale.title)
                Text(refusal.message)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Close") {
                dismiss()
            }
            .medallion(.secondary, .icon(.close))
        }
        .pageInsets()
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.page)
        .presentationDetents([.medium])
    }
}
