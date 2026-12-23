import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The sessions deleted in the last 30 days, latest first, each with a way back.
struct RecentlyDeletedView: View {
    @Environment(TodayStore.self) private var today
    @Environment(TrainStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    private var sessions: [PastSession] { store.sessions?.recentlyDeleted ?? [] }
    private var words: TrainWords { TrainWords(today: today.today) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text("Recently deleted")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    Text("These count for nothing. After 30 days they're gone for good.")
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let problem = store.problem {
                    Text(problem)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.warn)
                }
                VStack(spacing: 0) {
                    ForEach(sessions, id: \.id) { session in
                        if session.id != sessions.first?.id {
                            Rectangle().fill(.field).frame(height: 1)
                        }
                        row(session)
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.xs)
                .background(.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            }
            .foregroundStyle(.ink)
            .padding(.horizontal, Space.inset)
            .padding(.bottom, Space.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(.page)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sessions.isEmpty) { _, isEmpty in
            if isEmpty { dismiss() }
        }
    }

    private func row(_ session: PastSession) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(spacing: Space.m))
        return layout {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(words.date(session.summary.day))
                    .typeStyle(TypeScale.body)
                Text(words.line(session.summary))
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
                if let left = words.daysLeft(session) {
                    Text(left)
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button("Put back") {
                Task { await store.putBack(session.id) }
            }
            .medallion(.small, .icon(.restart))
            .accessibilityLabel("Put back \(words.spoken(session.summary))")
        }
        .padding(.vertical, Space.m)
    }
}
