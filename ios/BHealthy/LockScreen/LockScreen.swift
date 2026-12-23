import ActivityKit
import CoreEngine
import Foundation
import Observation
import Persistence

/// The live session outside the app: on the Lock Screen and in the Dynamic Island
/// (docs/specs/live-session.md). Keeps the Live Activity in step with the session and
/// logs the set its button names.
@Observable
final class LockScreen {
    /// Set by a tap on the activity, until Today has opened the session.
    var isOpeningSession = false

    @ObservationIgnored private let database: AppDatabase?
    /// The session on the app's screen, if one is.
    @ObservationIgnored private weak var flow: SessionFlow?
    /// Started once each time the session's screen opens, so one you swiped away
    /// doesn't come back with the next set.
    @ObservationIgnored private var hasStarted = false

    init(database: AppDatabase?) {
        self.database = database
        LogSetIntent.log = { set in await self.log(set) }
    }

    // MARK: Following the session

    /// The session's screen opened.
    func follow(_ flow: SessionFlow) {
        self.flow = flow
        hasStarted = false
    }

    /// Shows the session as it stands. The activity starts with the first lift's card.
    func show(_ flow: SessionFlow) async {
        guard flow.store.isStarted, !flow.store.isClosed else { return }
        await show(flow.store, starts: flow.screen == .lift)
    }

    /// The session's screen closed. A session left open stays on the Lock Screen.
    func leave(_ flow: SessionFlow) async {
        self.flow = nil
        if flow.store.isLeftOpen {
            await show(flow.store, starts: false)
        } else {
            await end()
        }
    }

    /// Ends every activity but `session`'s, once the log says which session is open.
    /// `Activity` can't cross actors, so this and `update` find theirs off the main one.
    nonisolated func end(besides session: Int64? = nil) async {
        for activity in Activity<SessionActivity>.activities where activity.attributes.session != session {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private func show(_ store: SessionStore, starts: Bool) async {
        // One from an earlier day is typed in with the app open.
        guard !store.isAddedLater else { return }
        let state = SessionActivity.ContentState(store)
        // Going stale turns 0:00 to Go, since a sleeping app can't. iOS marks nothing
        // stale within two minutes of a change, so after a short rest Go comes late.
        let content = ActivityContent(state: state, staleDate: state.rest?.upperBound)
        let session = store.live.id
        if await update(session, to: content) {
            hasStarted = true
        } else if starts, !hasStarted {
            hasStarted = true
            await end()
            // It fails when Live Activities are turned off in Settings, or in the moment
            // you leave the app. The session goes on without one, and its next change
            // tries again.
            hasStarted = (try? Activity.request(attributes: SessionActivity(session: session), content: content)) != nil
        }
    }

    /// Returns false when `session` has no activity on show.
    private nonisolated func update(
        _ session: Int64, to content: ActivityContent<SessionActivity.ContentState>
    ) async -> Bool {
        for activity in Activity<SessionActivity>.activities
        where activity.attributes.session == session
            && (activity.activityState == .active || activity.activityState == .stale) {
            if activity.content.state != content.state { await activity.update(content) }
            return true
        }
        return false
    }

    // MARK: From the Lock Screen

    /// Goes to the set to do next on the session's screen. Returns false when that isn't
    /// open.
    func showNextSet() -> Bool {
        guard let flow, !flow.store.isClosed else { return false }
        Task { await flow.showNextSet() }
        return true
    }

    /// Logs the set the button names: through the session's screen if it's open, else
    /// through the log, as after iOS has closed the app.
    private func log(_ set: SetToLog) async {
        let store: SessionStore
        if let flow, !flow.store.isClosed {
            await flow.log(set)
            store = flow.store
        } else {
            do {
                guard let open = try await openSession() else { return await end() }
                await open.log(set)
                store = open
            } catch {
                // The card stays as it was, so the set can be tried again.
                return
            }
        }
        await show(store, starts: false)
        store.scheduleRestAlert(words: SessionWords(program: store.program))
    }

    private func openSession() async throws -> SessionStore? {
        guard let database, let plan = try await database.currentPlan() else { return nil }
        let program = try Program.decode(from: Data(plan.document.utf8))
        return try await SessionStore.load(database: database, program: program)
    }
}

extension SessionActivity.ContentState {
    /// The session as it stands: the set to log next, at the numbers its card has.
    init(_ store: SessionStore) {
        let words = SessionWords(program: store.program)
        next = store.toLog.map { slot, draft in
            let knowsWeight = slot.exercise.load == .bodyweight || draft.weight > 0
                || slot.suggestion.startingWeight(after: slot.live.loggedSets) != nil
            return SessionActivity.NextSet(
                lift: slot.exercise.name,
                line: words.setLine(slot) + (knowsWeight ? "" : ", find a weight"),
                numbers: knowsWeight ? words.numbers(draft, slot: slot) : nil,
                set: SetToLog(
                    lift: slot.live.id, number: store.nextSet(of: slot).set,
                    weight: draft.weight, count: draft.count,
                    drops: draft.drops.map { SetToLog.Drop(weight: $0.weight, count: $0.count) }
                )
            )
        }
        rest = store.rest.map { $0.started...$0.goDate }
    }
}
