import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// What sits on the sheet under Today's scene: one button, then what to load for
/// each lift. It takes plain values and reports taps, so the debug page can draw
/// every state.
struct TodaySheet: View {
    let model: TodayModel
    var start: () -> Void = {}
    var answer: (RestartAnswer) -> Void = { _ in }
    /// Starts the plan's lighter week, or ends the one running when it's nil.
    var setPickedWeek: (WeekType?) -> Void = { _ in }
    /// A lift was tapped.
    var openHistory: (HistoryLink) -> Void = { _ in }
    /// Opens today's finished session.
    var seeSession: () -> Void = {}
    /// Opens the choice of any workout for any day.
    var pickAnother: () -> Void = {}
    /// The walk-run, for a plan that has one.
    var run: IsleGlance?
    var openRun: () -> Void = {}
    /// The home routine, for a plan that has one.
    var routine: IsleGlance?
    var openRoutine: () -> Void = {}
    /// Shown once the workout is done and a backup is overdue.
    var backupReminder: BackupReminder?
    var backUp: () -> Void = {}
    /// The last automatic copy couldn't go, and a finished workout isn't in one
    /// yet. The reminder above takes this line's place.
    var isOnlyOnPhone = false
    var isSendingCopy = false
    var sendCopy: () -> Void = {}
    /// Why the last read or save failed.
    var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            if let program = model.program, let card = model.card {
                let words = TodayWords(program: program, today: model.today)
                VStack(alignment: .leading, spacing: Space.s) {
                    button(card, words)
                    anotherLine(card)
                }
                if let run {
                    SideIsleRow(glance: run, open: openRun)
                }
                if let routine {
                    SideIsleRow(glance: routine, open: openRoutine)
                }
                ZStack(alignment: .top) {
                    under(card, words)
                        .id(model.listKey)
                        .transition(.opacity)
                }
                .animation(Motion.crossfade, value: model.listKey)
            } else {
                PlanChoices()
            }
            if let problem {
                Text(problem)
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.warn)
            }
        }
        .sceneSheet()
    }

    // MARK: The button

    @ViewBuilder
    private func button(_ card: TodayCard, _ words: TodayWords) -> some View {
        switch card {
        case .ready(let next):
            Button("Start \(words.shortName(next.workout))", action: start)
                .medallion(
                    .main, .letter(words.letter(next.rotationWorkout)),
                    detail: words.startDetail(next, first: model.lifts.first)
                )
        case .sessionOpen(let session, _):
            Button("Resume \(words.shortName(session.workout))", action: start)
                .medallion(
                    .main, .letter(words.letter(session.rotationWorkout)), detail: words.resumeDetail(model.next)
                )
        case .restart(let question, let carryOn):
            Button("Start over at \(words.shortName(question.workout))") { answer(.startOver) }
                .medallion(.main, .letter(words.letter(question.rotationWorkout)))
            Button("Carry on with \(words.shortName(carryOn.workout))") { answer(.carryOn) }
                .medallion(.secondary, .letter(words.letter(carryOn.rotationWorkout)))
        case .doneToday(let done):
            Button("See today's session", action: seeSession)
                .medallion(
                    .secondary, .letter(words.letter(done.session.rotationWorkout)), trailing: .next,
                    detail: "Look it over or fix a set"
                )
            if let backupReminder {
                backupLine(words.backupLine(backupReminder), action: "Back up now", perform: backUp)
            } else if isOnlyOnPhone {
                backupLine(
                    "This workout is only on your phone", action: isSendingCopy ? "Sending…" : "Try again",
                    perform: sendCopy
                )
                .disabled(isSendingCopy)
            }
        }
    }

    /// A quiet way to any other workout or day. An open session comes first, since only
    /// one can be open.
    @ViewBuilder
    private func anotherLine(_ card: TodayCard) -> some View {
        if case .sessionOpen = card {
            EmptyView()
        } else {
            Button(action: pickAnother) {
                Text("Another workout or day")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.accentText)
                    .frame(maxWidth: .infinity, minHeight: Sizes.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
    }

    // MARK: Under it

    @ViewBuilder
    private func under(_ card: TodayCard, _ words: TodayWords) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            switch card {
            case .ready(let next):
                lifts(words)
                pickedWeekToggle(next, words)
            case .sessionOpen:
                lifts(words)
            case .restart:
                Text("Your weights pick up from last time either way.")
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            case .doneToday:
                if !model.lifts.isEmpty {
                    Text("Going up next time")
                        .typeStyle(TypeScale.headline)
                        .accessibilityAddTraits(.isHeader)
                    lifts(words)
                }
            }
        }
    }

    /// The workout's lifts in its order, with a thin line between supersets.
    private func lifts(_ words: TodayWords) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.lifts) { lift in
                if let before = model.lifts.last(where: { $0.number < lift.number }), before.block != lift.block {
                    Rectangle().fill(.field).frame(height: 1)
                        .padding(.leading, Sizes.todayPlant + Space.m)
                        .padding(.vertical, Space.xs)
                }
                Button {
                    openHistory(HistoryLink(exercise: lift.exercise, target: lift.target))
                } label: {
                    LiftToLoad(lift: lift, words: words)
                }
                .buttonStyle(JellyButtonStyle())
                .accessibilityLabel(words.spoken(lift))
                .accessibilityHint("Opens its history")
            }
        }
    }

    /// Starts the plan's pickable week, or ends the one running. Plans so far
    /// have one pickable type, the lighter week, so the toggle offers the first.
    @ViewBuilder
    private func pickedWeekToggle(_ next: UpNext, _ words: TodayWords) -> some View {
        if next.pick != nil {
            Button(words.pickToggle(next.week.type, isOn: true)) { setPickedWeek(nil) }
                .medallion(.toggle(isOn: true), .icon(.lighterWeek))
        } else if let type = RulesEngine(program: words.program).pickableWeekTypes.first {
            Button(words.pickToggle(type, isOn: false)) { setPickedWeek(type) }
                .medallion(.toggle(isOn: false), .icon(.lighterWeek))
        }
    }
}

/// One lift: what you load drawn small, its name and sets, and today's weight. Once
/// it's finished its plant takes the drawing's place.
private struct LiftToLoad: View {
    let lift: TodayModel.Lift
    let words: TodayWords

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Under the name for the accessibility text sizes, beside it for the rest.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xxs))
            : AnyLayout(HStackLayout(spacing: Space.s))
        HStack(spacing: Space.m) {
            picture
                .frame(width: Sizes.todayPlant, height: Sizes.todayPlant)
            layout {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(lift.exercise.name)
                        .strikethrough(lift.state == .skipped)
                        .typeStyle(TypeScale.body)
                        .foregroundStyle(lift.state == .skipped ? .inkSoft : .ink)
                    line
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                if isToDo { weight }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        // A name on two lines keeps its distance from the next lift.
        .padding(.vertical, typeSize.isAccessibilitySize ? Space.s : Space.xs)
        .frame(minHeight: Sizes.todayRow)
    }

    private var isToDo: Bool { lift.state != .finished && lift.state != .skipped }

    @ViewBuilder
    private var picture: some View {
        if lift.state == .finished {
            Image("plant-\(Plant.forLift(lift.number).rawValue)")
                .resizable()
        } else {
            LoadDrawing(exercise: lift.exercise, loadedWith: lift.loadedWith, size: Sizes.todayLoad)
        }
    }

    @ViewBuilder
    private var line: some View {
        let quiet = TypeScale.footnote
        let bold = TypeScale.footnote.weighted(.heavy)
        switch lift.state {
        case .toDo:
            Text(words.plan(lift)).typeStyle(quiet).foregroundStyle(.inkSoft)
        case .halfDone(let setsLeft):
            Text(words.setsLeft(setsLeft)).typeStyle(bold)
        case .putOff:
            HStack(spacing: Space.xs) {
                Text("Later").typeStyle(bold)
                Text(words.plan(lift)).typeStyle(quiet).foregroundStyle(.inkSoft)
            }
        case .finished:
            Text(words.logged(lift)).typeStyle(quiet).foregroundStyle(.inkSoft)
        case .skipped:
            Text("Skipped today").typeStyle(quiet).foregroundStyle(.inkSoft)
        }
    }

    @ViewBuilder
    private var weight: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.s))
            : AnyLayout(VStackLayout(alignment: .trailing, spacing: Space.xxs))
        if let weight = words.weight(lift) {
            layout {
                if lift.load.weight == nil {
                    Text(weight)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.inkSoft)
                } else {
                    Text(weight)
                        .typeStyle(TypeScale.body)
                }
                if let change = words.change(lift) {
                    Text(change)
                        .typeStyle(TypeScale.footnote.weighted(.heavy))
                        .foregroundStyle(.accentText)
                }
            }
            .fixedSize()
        }
    }
}
