import Foundation
import Observation

@Observable
final class Probe {
    let install: String
    /// Read from the files in the folder, whoever wrote them.
    private(set) var inFolder: [Visit] = []
    /// This install's own record, which also holds the tries that failed.
    private(set) var own: [Visit]
    /// Folders that were only looked at.
    private(set) var looks: [Place]
    private(set) var unreadable = 0
    private(set) var message: String?

    private let defaults = UserDefaults.standard
    private var hasOpened = false
    private static let folderName = "Folder Check files"
    private static let filePrefix = "folder-check-"

    init() {
        let defaults = UserDefaults.standard
        let install = defaults.string(forKey: "install") ?? String(UUID().uuidString.prefix(4))
        defaults.set(install, forKey: "install")
        self.install = install
        own = Self.read([Visit].self, "own") ?? []
        looks = Self.read([Place].self, "looks") ?? []
    }

    var known: [Visit] {
        let ids = Set(inFolder.map(\.id))
        return (inFolder + own.filter { !ids.contains($0.id) }).sorted { $0.at < $1.at }
    }

    func outcome(of check: Check) -> Check.Outcome {
        check.outcome(known: known, inFolder: inFolder, install: install)
    }

    // MARK: Reaching the folder

    /// Runs once each time the app starts.
    func openWithSavedAccess() {
        guard !hasOpened else { return }
        hasOpened = true
        let saved = [("full", "bookmark.full"), ("minimal", "bookmark.minimal")]
            .compactMap { name, key in defaults.data(forKey: key).map { (name, $0) } }
        guard !saved.isEmpty else { return }

        // Both kinds are tried, so the real build can use the one that lasts.
        var notes: [String] = []
        var reached: URL?
        for (name, data) in saved {
            do {
                var isStale = false
                let url = try URL(resolvingBookmarkData: data, options: [], relativeTo: nil,
                                  bookmarkDataIsStale: &isStale)
                let granted = url.startAccessingSecurityScopedResource()
                defer { if granted { url.stopAccessingSecurityScopedResource() } }
                _ = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
                notes.append("\(name): reached\(isStale ? ", stale" : "")\(granted ? "" : ", not granted")")
                if reached == nil { reached = url }
            } catch {
                notes.append("\(name): \(error.localizedDescription)")
            }
        }

        guard let reached else {
            record(visit(.savedAccess, place: nil, notes: notes, problem: "The folder couldn't be reached"))
            message = "The folder couldn't be reached. " + notes.joined(separator: "; ")
            return
        }
        let granted = reached.startAccessingSecurityScopedResource()
        defer { if granted { reached.stopAccessingSecurityScopedResource() } }
        leaveFile(visit(.savedAccess, place: Place(reached), notes: notes), in: reached)
    }

    func pick(_ url: URL) {
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        let place = Place(url)
        guard place.kind != .iCloud else {
            remember(place)
            message = "That folder is in iCloud, so nothing was written. Pick one under On My iPhone."
            return
        }
        var notes: [String] = []
        for (name, key, options) in [
            ("full", "bookmark.full", URL.BookmarkCreationOptions()),
            ("minimal", "bookmark.minimal", .minimalBookmark),
        ] {
            do {
                let data = try url.bookmarkData(options: options, includingResourceValuesForKeys: nil, relativeTo: nil)
                defaults.set(data, forKey: key)
                notes.append("\(name): saved, \(data.count) bytes")
            } catch {
                defaults.removeObject(forKey: key)
                notes.append("\(name): \(error.localizedDescription)")
            }
        }
        leaveFile(visit(.picked, place: place, notes: notes), in: url)
    }

    /// Names a folder without writing to it or keeping access.
    func look(at url: URL) {
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }
        let place = Place(url)
        remember(place)
        message = "That is: \(place.kind.rawValue)"
    }

    func pickFailed(_ error: any Error) {
        message = "Nothing was picked: \(error.localizedDescription)"
    }

    // MARK: Files

    /// The backup's own steps: write under a temporary name, read it back,
    /// compare, then rename.
    private func leaveFile(_ visit: Visit, in folder: URL) {
        var visit = visit
        let home = folder.lastPathComponent == Self.folderName
            ? folder : folder.appendingPathComponent(Self.folderName, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
            let data = try Self.encoder.encode(visit)
            let file = home.appendingPathComponent("\(Self.filePrefix)\(visit.id).json")
            try Self.coordinated(writing: file) { file in
                let draft = file.appendingPathExtension("part")
                try data.write(to: draft)
                guard try Data(contentsOf: draft) == data else { throw CocoaError(.fileReadCorruptFile) }
                try FileManager.default.moveItem(at: draft, to: file)
            }
            message = "Saved a file in \(home.lastPathComponent)"
        } catch {
            visit.problem = error.localizedDescription
            message = "The file didn't save: \(error.localizedDescription)"
        }
        record(visit)
        readFiles(in: home)
    }

    private func readFiles(in home: URL) {
        let files = (try? FileManager.default.contentsOfDirectory(at: home, includingPropertiesForKeys: nil)) ?? []
        let ours = files.filter { $0.lastPathComponent.hasPrefix(Self.filePrefix) && $0.pathExtension == "json" }
        inFolder = ours.compactMap { file in
            (try? Data(contentsOf: file)).flatMap { try? Self.decoder.decode(Visit.self, from: $0) }
        }
        unreadable = ours.count - inFolder.count
    }

    private static func coordinated(writing file: URL, _ body: (URL) throws -> Void) throws {
        var refused: NSError?
        var result: Result<Void, any Error> = .success(())
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forReplacing, error: &refused) { url in
            result = Result { try body(url) }
        }
        if let refused { throw refused }
        try result.get()
    }

    // MARK: This install's record

    private func visit(_ way: Visit.Way, place: Place?, notes: [String], problem: String? = nil) -> Visit {
        Visit(install: install, number: (own.last?.number ?? 0) + 1, at: .now, way: way,
              bootedAt: Visit.bootTime(), build: Visit.buildMark(), place: place,
              notes: notes, problem: problem)
    }

    private func record(_ visit: Visit) {
        own.append(visit)
        defaults.set(try? Self.encoder.encode(own), forKey: "own")
    }

    private func remember(_ place: Place) {
        looks.append(place)
        defaults.set(try? Self.encoder.encode(looks), forKey: "looks")
    }

    private static func read<Value: Decodable>(_ type: Value.Type, _ key: String) -> Value? {
        UserDefaults.standard.data(forKey: key).flatMap { try? decoder.decode(type, from: $0) }
    }

    private static let encoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    // MARK: Report

    var report: String {
        var lines = ["Folder Check, install \(install)", ProcessInfo.processInfo.operatingSystemVersionString, ""]
        for check in Check.allCases {
            switch outcome(of: check) {
            case .waiting: lines.append("[ ] \(check.rawValue)")
            case .passed(let detail): lines.append("[x] \(check.rawValue): \(detail)")
            case .failed(let detail): lines.append("[!] \(check.rawValue): \(detail)")
            }
        }
        lines.append("")
        for visit in known {
            let boot = visit.bootedAt?.formatted(.iso8601) ?? "unknown"
            lines.append("\(visit.id) \(visit.way.rawValue) \(visit.at.formatted(.iso8601)), started \(boot), build \(visit.build)")
            if let place = visit.place { lines.append("  \(place.kind.rawValue); \(place.facts.joined(separator: "; "))") }
            lines += visit.notes.map { "  \($0)" }
            if let problem = visit.problem { lines.append("  failed: \(problem)") }
        }
        if unreadable > 0 { lines.append("Files that couldn't be read: \(unreadable)") }
        if !looks.isEmpty {
            lines += ["", "Folders named:"]
            lines += looks.map { "\($0.kind.rawValue); \($0.facts.joined(separator: "; "))" }
        }
        return lines.joined(separator: "\n")
    }
}
