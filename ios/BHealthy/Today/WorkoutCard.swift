import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Today's one card, in whichever state the engine says: ready, a lighter
/// week, after a break, done today, or a session still open. It takes plain
/// values and reports taps, so the design gallery can draw every state.
struct WorkoutCard: View {
    let card: TodayCard
    let words: TodayWords
    let gym: Gym
    /// How long today's finished session ran.
    var minutesToday: Int?
    var pickGym: (Gym) -> Void = { _ in }
    var start: () -> Void = {}
    var answer: (RestartAnswer) -> Void = { _ in }
    var startPickedWeek: (WeekType) -> Void = { _ in }
    var endPickedWeek: () -> Void = {}
    /// An exercise's name was tapped.
    var openHistory: (HistoryLink) -> Void = { _ in }
    /// Opens today's finished session. Nil leaves its button out.
    var seeSession: (() -> Void)?
    /// Shown on the done card when a backup is overdue.
    var backupReminder: BackupReminder?
    var backUp: () -> Void = {}
    /// The last automatic copy couldn't go, and a finished workout isn't in one
    /// yet. The reminder above takes this line's place.
    var isOnlyOnPhone = false
    var isSendingCopy = false
    var sendCopy: () -> Void = {}

    private var program: Program { words.program }

    private var isPickedWeek: Bool {
        if case .ready(let next) = card { return next.pick != nil }
        return false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(words.tag(for: card).uppercased())
                    .typeStyle(TypeScale.tag)
                    .foregroundStyle(.accentText)
                Spacer(minLength: Space.s)
                Text(words.weekLabel(for: card).uppercased())
                    .typeStyle(TypeScale.tag)
                    .foregroundStyle(.inkSoft)
                    .lineLimit(1)
            }
            switch card {
            case .ready(let next): ready(next)
            case .restart(let question, let carryOn): restart(question, carryOn: carryOn)
            case .doneToday(let done): doneToday(done)
            case .sessionOpen(let session, _): sessionOpen(session)
            }
        }
        .padding(Space.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            isPickedWeek ? Color.accentSoft : Color.surface,
            in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
        )
        .accessibilityElement(children: .contain)
    }

    // MARK: States

    @ViewBuilder
    private func ready(_ next: UpNext) -> some View {
        title(words.workoutName(next.workout), line: words.upNextLine(next))
        if program.gyms.count > 1 {
            SegmentedSwitch(
                "Gym today",
                selection: gym.id,
                options: program.gyms.map(\.id),
                title: { program.gym($0)?.name ?? $0 },
                onSelect: { id in
                    if let picked = program.gym(id) { pickGym(picked) }
                }
            )
            .padding(.top, Space.l)
        }
        if let workout = program.workout(next.workout) {
            PreviewBraid(workout: workout, words: words, openHistory: openHistory)
                .padding(.top, Space.m)
        }
        Button("Start \(words.workoutName(next.workout))", action: start)
            .medallion(.main, .letter(words.letter(next.rotationWorkout)))
            .padding(.top, Space.m)
        pickedWeekToggle(next)
    }

    /// Starts the plan's pickable week, or ends the one running. Plans so far
    /// have one pickable type, the lighter week, so the toggle offers the first.
    @ViewBuilder
    private func pickedWeekToggle(_ next: UpNext) -> some View {
        let engine = RulesEngine(program: program)
        if next.pick != nil {
            Button(words.pickToggle(next.week.type, isOn: true), action: endPickedWeek)
                .medallion(.toggle(isOn: true), .icon(.lighterWeek))
                .padding(.top, Space.xs)
        } else if let type = engine.pickableWeekTypes.first {
            Button(words.pickToggle(type, isOn: false)) { startPickedWeek(type) }
                .medallion(.toggle(isOn: false), .icon(.lighterWeek))
                .padding(.top, Space.xs)
        }
    }

    @ViewBuilder
    private func restart(_ question: RestartQuestion, carryOn: UpNext) -> some View {
        title("Restart the rotation?", line: nil)
        Text(words.restartText(question, carryOn: carryOn))
            .typeStyle(TypeScale.body)
            .foregroundStyle(.ink)
            .padding(.top, Space.s)
            .fixedSize(horizontal: false, vertical: true)
        Button("Start over at \(words.workoutName(question.workout))") { answer(.startOver) }
            .medallion(.main, .letter(words.letter(question.rotationWorkout)))
            .padding(.top, Space.inset)
        Button("Carry on with \(words.workoutName(carryOn.workout))") { answer(.carryOn) }
            .medallion(.secondary, .letter(words.letter(carryOn.rotationWorkout)))
            .padding(.top, Space.s)
        Text("Your weights pick up from last time either way.")
            .typeStyle(TypeScale.footnote)
            .foregroundStyle(.inkSoft)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.top, Space.m)
    }

    @ViewBuilder
    private func doneToday(_ done: DoneToday) -> some View {
        title(words.workoutName(done.session.workout), line: words.doneLine(done, minutes: minutesToday))
        if let workout = program.workout(done.session.workout) {
            PreviewBraid(workout: workout, words: words, isDone: true, openHistory: openHistory)
                .padding(.top, Space.m)
        }
        if !done.goingUp.isEmpty {
            Text("GOING UP NEXT TIME")
                .typeStyle(TypeScale.tag)
                .foregroundStyle(.inkSoft)
                .padding(.top, Space.l)
            VStack(spacing: 0) {
                ForEach(done.goingUp, id: \.exercise) { step in
                    Button {
                        guard let logged = done.session.exercises.first(where: { $0.exercise == step.exercise }),
                              let exercise = program.exercise(step.exercise)
                        else { return }
                        openHistory(HistoryLink(exercise: exercise, target: logged.target))
                    } label: {
                        HStack {
                            Text(words.exerciseName(step.exercise))
                                .typeStyle(TypeScale.body)
                                .foregroundStyle(.ink)
                            Spacer(minLength: Space.s)
                            Text(words.change(step))
                                .typeStyle(TypeScale.body)
                                .foregroundStyle(.accentText)
                        }
                        .frame(minHeight: Sizes.touch)
                    }
                    .buttonStyle(JellyButtonStyle())
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Opens its history")
                }
            }
        }
        if let seeSession {
            Button("See today's session", action: seeSession)
                .medallion(.secondary, .letter(words.letter(done.session.rotationWorkout)), trailing: .next)
                .padding(.top, Space.m)
        }
        if let backupReminder {
            backupLine(words.backupLine(backupReminder), action: "Back up now", perform: backUp)
        } else if isOnlyOnPhone {
            backupLine(
                "This workout is only on your phone", action: isSendingCopy ? "Sending…" : "Try again", perform: sendCopy
            )
            .disabled(isSendingCopy)
        }
    }

    /// "Last backup 9 days ago · Back up now", the whole line one button.
    private func backupLine(_ lead: String, action: String, perform: @escaping () -> Void) -> some View {
        let quiet = Text("\(lead) · ").foregroundStyle(.inkSoft)
        let accented = Text(action).foregroundStyle(.accentText)
        return Button(action: perform) {
            Text("\(quiet)\(accented)")
                .typeStyle(TypeScale.callout)
                .frame(maxWidth: .infinity, minHeight: Sizes.touch, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, Space.m)
    }

    @ViewBuilder
    private func sessionOpen(_ session: LoggedSession) -> some View {
        title(words.workoutName(session.workout), line: words.openLine(session))
        if let workout = program.workout(session.workout) {
            PreviewBraid(workout: workout, words: words, openHistory: openHistory)
                .padding(.top, Space.m)
        }
        Button("Resume \(words.workoutName(session.workout))", action: start)
            .medallion(.main, .letter(words.letter(session.rotationWorkout)))
            .padding(.top, Space.m)
    }

    // MARK: Pieces

    @ViewBuilder
    private func title(_ text: String, line: String?) -> some View {
        Text(text)
            .typeStyle(TypeScale.title)
            .foregroundStyle(.ink)
            .padding(.top, Space.xs)
            .accessibilityAddTraits(.isHeader)
        if let line, !line.isEmpty {
            Text(line)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .padding(.top, Space.xxs)
        }
    }
}
