import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The third tab (docs/specs/train.md): every exercise with how far it has climbed,
/// or every past session, picked by the switch at the top.
struct TrainView: View {
    nonisolated private enum Page: Hashable {
        case exercises, sessions
    }

    /// What a tap opens over the lists.
    nonisolated private enum Opened: Hashable {
        case history(HistoryLink), session(PastSessionLink), recentlyDeleted
    }

    /// Everything the lists are worked out from.
    private struct Cue: Equatable {
        let plan: Int64?
        let snapshot: TodaySnapshot?
    }

    @Environment(PlanStore.self) private var plans
    @Environment(TodayStore.self) private var today
    @Environment(TrainStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var page = Page.exercises
    @State private var opened: Opened?

    private var words: TrainWords { TrainWords(today: today.today) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                lists
            }
            .foregroundStyle(.ink)
            .background { background }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(item: $opened) { opened in
                switch opened {
                case .history(let link): HistoryView(link)
                case .session(let link): PastSessionView(link)
                case .recentlyDeleted: RecentlyDeletedView()
                }
            }
        }
        .task(id: Cue(plan: plans.stored?.id, snapshot: today.snapshot)) {
            guard let program = plans.program else { return }
            await store.refresh(program: program)
        }
    }

    // MARK: The top

    private var header: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s))
            : AnyLayout(HStackLayout(spacing: Space.m))
        return VStack(alignment: .leading, spacing: Space.s) {
            layout {
                Text("Train")
                    .typeStyle(TypeScale.title)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SegmentedSwitch(
                    "Exercises or sessions", selection: page, options: [Page.exercises, .sessions],
                    title: { $0 == .exercises ? "Exercises" : "Sessions" },
                    track: page == .exercises ? .switchTrack : .switchTrackOnSky,
                    onSelect: { picked in withAnimation(Motion.crossfade) { page = picked } }
                )
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : Sizes.trainSwitch)
            }
            if let problem = store.problem {
                Text(problem)
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(page == .exercises ? .warn : .ink)
            }
        }
        .padding(.horizontal, Space.inset)
        .padding(.vertical, Space.m)
    }

    private var background: some View {
        ZStack {
            Color.page
            SkyView(sky: .morning, parts: [.gradient])
                .opacity(page == .sessions ? 1 : 0)
        }
        .ignoresSafeArea()
    }

    // MARK: The lists

    /// Both stay in place, so each one is where you left it when you switch back.
    @ViewBuilder
    private var lists: some View {
        if let program = plans.program {
            ZStack {
                if let groups = store.groups {
                    ExerciseTiles(
                        groups: groups, program: program, phase: today.phase(in: program),
                        dropped: store.sessions?.droppedExercises ?? [], words: words,
                        open: { opened = .history($0) }
                    )
                    .shown(page == .exercises)
                }
                if let sessions = store.sessions {
                    SessionTrail(
                        train: sessions, words: words,
                        open: { opened = .session(PastSessionLink(id: $0)) },
                        openDeleted: { opened = .recentlyDeleted }
                    )
                    .shown(page == .sessions)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.l) {
                    EmptyStateArt(icon: .train)
                    NoPlanCard()
                }
                .padding(.horizontal, Space.inset)
                .padding(.vertical, Space.s)
            }
        }
    }
}

private extension View {
    /// Takes a view out of sight and reach but leaves it as it is.
    func shown(_ isShown: Bool) -> some View {
        opacity(isShown ? 1 : 0)
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
    }
}
