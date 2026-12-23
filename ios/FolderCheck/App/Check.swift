import Foundation

/// The questions from docs/specs/automatic-backups.md, in the order they're tried.
nonisolated enum Check: String, CaseIterable, Identifiable {
    case saved = "A file is saved"
    case relaunch = "Access after closing the app"
    case restart = "Access after a restart"
    case newBuild = "Access after a new build"
    case outlived = "Files outlive the app"

    enum Outcome: Equatable {
        case waiting
        case passed(String)
        case failed(String)
    }

    var id: String { rawValue }

    var step: String {
        switch self {
        case .saved: "Tap Pick a folder, then Browse, then On My iPhone, then Open."
        case .relaunch: "Swipe this app away, then open it."
        case .restart: "Restart the iPhone, then open this app."
        case .newBuild: "On the Mac: Product, Clean Build Folder, then Run."
        case .outlived: "Delete Folder Check, Run it again from the Mac, then pick the same folder."
        }
    }

    /// `known` is every visit on record; `inFolder` only those read from files.
    func outcome(known: [Visit], inFolder: [Visit], install: String) -> Outcome {
        switch self {
        case .saved:
            return Self.judge(known.filter { $0.way == .picked })
        case .relaunch:
            return Self.judge(known.filter { $0.way == .savedAccess })
        case .restart:
            return Self.judge(known.filter { visit in
                guard visit.way == .savedAccess, let now = visit.bootedAt,
                      let then = Self.pick(before: visit, in: known)?.bootedAt else { return false }
                // Setting the clock moves the start time by a few seconds.
                return abs(now.timeIntervalSince(then)) > 60
            })
        case .newBuild:
            return Self.judge(known.filter { visit in
                guard visit.way == .savedAccess,
                      let then = Self.pick(before: visit, in: known) else { return false }
                return visit.build != then.build
            })
        case .outlived:
            let earlier = inFolder.filter { $0.install != install }
            guard !earlier.isEmpty else { return .waiting }
            return .passed("\(earlier.count) from an earlier install, read back whole")
        }
    }

    /// The latest try counts.
    private static func judge(_ visits: [Visit]) -> Outcome {
        guard let last = visits.max(by: { $0.at < $1.at }) else { return .waiting }
        if let problem = last.problem { return .failed(problem) }
        return .passed(last.at.formatted(date: .abbreviated, time: .shortened))
    }

    private static func pick(before visit: Visit, in known: [Visit]) -> Visit? {
        known
            .filter { $0.install == visit.install && $0.way == .picked && $0.number < visit.number }
            .max { $0.number < $1.number }
    }
}
