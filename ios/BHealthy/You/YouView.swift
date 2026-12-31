import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI
import UniformTypeIdentifiers

/// The plan and its phase, your name, goal and body-weight unit, light or dark, backup and restore, and the app.
struct YouView: View {
    @Environment(PlanStore.self) private var plans
    @Environment(TodayStore.self) private var today
    @Environment(BackupStore.self) private var backup
    @Environment(PlanUpdateStore.self) private var updates
    @Environment(AutomaticBackupStore.self) private var copies
    @State private var isPickingPhase = false

    var body: some View {
        @Bindable var backup = backup
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    Text("You")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    if let plan = plans.stored, let program = plans.program {
                        planCard(plan.name, imported: plan.importedAt, program: program)
                    } else {
                        NoPlanCard()
                    }
                    ProfileCard()
                    AppearanceCard()
                    backupCard
                    aboutCard
                }
                .pageInsets()
            }
            .scrollDismissesKeyboard(.interactively)
            // Without a plan she's already on the page, waving.
            .catBehindPage(isThere: plans.program != nil)
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $isPickingPhase) {
            if let program = plans.program {
                PhaseSheet(program: program, current: today.phase(in: program)) { phase in
                    isPickingPhase = false
                    Task { await today.setPhase(phase) }
                }
            }
        }
        .sheet(item: $backup.review) { review in
            RestoreReviewSheet(review: review) {
                Task {
                    if await backup.restore(review) {
                        // Everything changed underneath: read it all again.
                        await plans.load()
                        await today.refresh()
                    }
                }
            }
        }
        .sheet(item: $backup.refusal) { refusal in
            RestoreRefusalSheet(refusal: refusal)
        }
    }

    // MARK: Plan

    private func planCard(_ name: String, imported: Date, program: Program) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                CardTag("Plan")
                Text(name)
                    .typeStyle(TypeScale.headline)
                Text("Imported \(imported.formatted(.dateTime.month(.wide).day().year()))")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            VStack(alignment: .leading, spacing: Space.s) {
                phaseRow(program)
                updatesRow
            }
            Button("Import a new version") {
                plans.isPickingFile = true
            }
            .medallion(.secondary, .icon(.importPlan))
        }
        .card()
    }

    /// The phase you're in. With more than one, tapping opens the switch.
    @ViewBuilder
    private func phaseRow(_ program: Program) -> some View {
        let phase = today.phase(in: program)
        let label = HStack(spacing: Space.s) {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text("Phase")
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
                Text(phase.name)
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.ink)
            }
            Spacer(minLength: Space.s)
            if program.phases.count > 1 {
                Text("Change")
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.accentText)
            }
        }
        .frame(minHeight: Sizes.touch)
        .contentShape(Rectangle())

        if program.phases.count > 1 {
            Button { isPickingPhase = true } label: { label }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the phases in your plan")
        } else {
            label
                .accessibilityElement(children: .combine)
        }
    }

    /// Whether the plan updates by itself, and when it last looked.
    private var updatesRow: some View {
        addressRow("Automatic updates", state: updates.source?.checkedLine) {
            updates.isSettingUp = true
        }
        .accessibilityHint("Opens where your plan updates come from")
    }

    /// Something that runs by itself once it has an address. `state` is how it's
    /// going; nil means off.
    private func addressRow(_ title: String, state: String?, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            HStack(spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(title)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.inkSoft)
                    Text(state ?? "Off")
                        .typeStyle(TypeScale.body)
                        .foregroundStyle(.ink)
                }
                Spacer(minLength: Space.s)
                Text(state == nil ? "Set up" : "Change")
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.accentText)
            }
            .frame(minHeight: Sizes.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Backup

    private var backupCard: some View {
        @Bindable var backup = backup
        return VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                CardTag("Backup")
                Text(lastBackupLine)
                    .typeStyle(TypeScale.headline)
                Text("Every session and weigh-in in one file, to keep in Files or Drive or send by AirDrop.")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            addressRow("Automatic backups", state: copies.setup?.last.line) {
                copies.isSettingUp = true
            }
            .accessibilityHint("Opens where copies of your log go")
            VStack(spacing: Space.s) {
                Button("Export backup") {
                    Task { await backup.exportBackup() }
                }
                .medallion(.secondary, .icon(.exportBackup))
                Button("Restore from backup") {
                    backup.isPickingFile = true
                }
                .medallion(.secondary, .icon(.restoreBackup))
            }
            .disabled(backup.isBusy)
            if let problem = backup.problem {
                Text(problem)
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.warn)
            }
        }
        .card()
        // Any file can be picked: the check, not the file's name, decides.
        .fileImporter(isPresented: $backup.isPickingFile, allowedContentTypes: [.data]) { result in
            if case .success(let url) = result {
                Task { await backup.check(fileAt: url) }
            }
        }
    }

    /// "Last backup today", "Last backup Dec 8", or "No backup yet".
    private var lastBackupLine: String {
        guard let date = backup.lastBackupAt else { return "No backup yet" }
        return "Last backup \(Day.on(date).spoken(from: today.today))"
    }

    // MARK: About

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            CardTag("About")
            Text("BHealthy \(Self.version)")
                .typeStyle(TypeScale.body)
            NavigationLink {
                LicensesView()
            } label: {
                linkRow("Licenses", icon: .about)
            }
            #if DEBUG
            NavigationLink {
                DesignGalleryView()
            } label: {
                linkRow("Design system", icon: .about)
            }
            NavigationLink {
                TodayStatesGallery()
            } label: {
                linkRow("Today's states", icon: .today)
            }
            NavigationLink {
                HistoryGallery()
            } label: {
                linkRow("Exercise history", icon: .train)
            }
            NavigationLink {
                TrainGallery()
            } label: {
                linkRow("Train tab", icon: .train)
            }
            NavigationLink {
                HomeMomentsGallery()
            } label: {
                linkRow("Home's moments", icon: .home)
            }
            NavigationLink {
                SessionGallery()
            } label: {
                linkRow("Live session", icon: .rest)
            }
            NavigationLink {
                RunGallery()
            } label: {
                linkRow("Walk-run", icon: .run)
            }
            NavigationLink {
                RoutineGallery()
            } label: {
                linkRow("Home routine", icon: .home)
            }
            NavigationLink {
                LaunchGallery()
            } label: {
                linkRow("Launch", icon: .home)
            }
            #endif
        }
        .card()
    }

    /// A row in About that opens a page.
    private func linkRow(_ title: String, icon: Icon) -> some View {
        HStack(spacing: Space.s) {
            icon.image()
                .resizable()
                .frame(width: Sizes.icon, height: Sizes.icon)
            Text(title)
                .typeStyle(TypeScale.body)
        }
        .frame(minHeight: Sizes.touch)
        .foregroundStyle(.accentText)
    }

    /// "0.1 (1)", from the app's own Info.plist.
    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}
