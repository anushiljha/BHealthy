import Foundation

/// One time the app reached for the folder, or tried to. Visits that worked are
/// also files in the folder, so they can outlive the app that wrote them.
nonisolated struct Visit: Codable, Identifiable {
    enum Way: String, Codable {
        /// The folder was picked by hand.
        case picked
        /// The app opened and used the access it had saved.
        case savedAccess
    }

    /// Made once per install, so a file from an earlier install stands out.
    let install: String
    let number: Int
    let at: Date
    let way: Way
    /// When the iPhone last started. Changes only with a restart.
    let bootedAt: Date?
    /// Changes when a build is installed, even over the same app.
    let build: String
    let place: Place?
    /// What each kind of saved access did, in words.
    var notes: [String] = []
    /// Why it failed; nil when the file was written and read back.
    var problem: String?

    var id: String { "\(install)-\(number)" }

    static func bootTime() -> Date? {
        var time = timeval()
        var size = MemoryLayout<timeval>.stride
        guard sysctlbyname("kern.boottime", &time, &size, nil, 0) == 0, time.tv_sec > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(time.tv_sec))
    }

    static func buildMark() -> String {
        // iOS gives every install a new container, and every build a new date.
        let container = Bundle.main.bundleURL.deletingLastPathComponent().lastPathComponent.prefix(4)
        let made = try? Bundle.main.executableURL?
            .resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        return "\(container)-\(Int(made?.timeIntervalSince1970 ?? 0))"
    }
}

/// What kind of folder was picked, and the facts behind the answer.
nonisolated struct Place: Codable {
    enum Kind: String, Codable {
        case onMyIPhoneItself = "On My iPhone itself"
        case insideOnMyIPhone = "A folder inside On My iPhone"
        case iCloud = "iCloud Drive"
        case anotherApp = "Another app's folder"
        case somewhereElse = "Somewhere else"
    }

    let kind: Kind
    let facts: [String]

    init(_ url: URL) {
        let parts = url.standardizedFileURL.pathComponents.filter { $0 != "/" }
        let path = "/" + parts.joined(separator: "/")
        let flag = (try? url.resourceValues(forKeys: [.isUbiquitousItemKey]))?.isUbiquitousItem
        let managerSays = FileManager.default.isUbiquitousItem(at: url)
        let inMobileDocuments = parts.contains("Mobile Documents")

        if inMobileDocuments || flag == true || managerSays {
            kind = .iCloud
        } else if parts.last == "File Provider Storage" {
            kind = .onMyIPhoneItself
        } else if parts.contains("File Provider Storage") {
            kind = .insideOnMyIPhone
        } else if path.contains("/Containers/Data/Application/") {
            kind = .anotherApp
        } else {
            kind = .somewhereElse
        }
        facts = [
            "iCloud flag: \(flag.map(String.init) ?? "none")",
            "file manager says iCloud: \(managerSays)",
            "iCloud path: \(inMobileDocuments)",
            "path: \(path)",
        ]
    }
}
