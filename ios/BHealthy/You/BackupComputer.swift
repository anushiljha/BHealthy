import CryptoKit
import Foundation

/// Your computer, where `tools/receive_backups.py` waits for copies of the log.
/// It takes these three requests and no other, so nothing the app does can
/// remove or replace a copy.
nonisolated struct BackupComputer: Sendable {
    /// Where the copies go, ending in a slash.
    let address: URL

    /// Why a request came to nothing.
    nonisolated enum Problem: String, Error, Codable {
        /// The computer is off or out of reach, or took too long.
        case noAnswer
        /// It takes copies, but not from this login.
        case turnedAway
        case noRoom
        /// The copy failed a check, here or there, or something else went wrong.
        case notSaved
        /// Something answered, but not the program that keeps the copies.
        case noCopies

        var sentence: String {
            switch self {
            case .noAnswer: "Your computer didn't answer"
            case .turnedAway: "Your computer turned the copy away"
            case .noRoom: "Your computer is out of room"
            case .notSaved: "The copy didn't save"
            case .noCopies: "There's no place for copies at that address"
            }
        }

        /// What to look at, where that's known.
        var hint: String? {
            switch self {
            case .noAnswer: "Check that it's on, and that this phone is on the same private network."
            case .turnedAway: "It only takes copies from the login it was started with."
            case .noRoom, .notSaved: nil
            case .noCopies: "It usually ends in /backups/."
            }
        }
    }

    /// What it answers when asked for the copies it has.
    nonisolated private struct Listing: Decodable {
        nonisolated struct Copy: Decodable {
            let name: String
        }

        let copies: [Copy]
    }

    /// What it answers once a copy is saved.
    nonisolated private struct Saved: Decodable {
        let sha256: String
    }

    /// A request gives up after this many seconds.
    private static let patience = 30.0

    /// `address` with the slash that names are added after. Nil when it can't
    /// be read as an address.
    init?(address: URL) {
        guard var parts = URLComponents(url: address, resolvingAgainstBaseURL: true) else { return nil }
        if !parts.path.hasSuffix("/") { parts.path += "/" }
        parts.query = nil
        parts.fragment = nil
        guard let url = parts.url else { return nil }
        self.address = url
    }

    /// The names of the copies already there.
    @concurrent
    func copies() async throws(Problem) -> [String] {
        let session = PrivateAddress.session(patience: Self.patience)
        defer { session.invalidateAndCancel() }
        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(from: address, delegate: SameHostOnly())
        } catch {
            throw .noAnswer
        }
        switch Self.status(of: response) {
        case 200: break
        case 403: throw .turnedAway
        // The private network answers for a computer whose program isn't running.
        case 502: throw .noAnswer
        default: throw .noCopies
        }
        guard let listing = try? JSONDecoder().decode(Listing.self, from: data) else { throw .noCopies }
        return listing.copies.map(\.name)
    }

    /// Sends the copy in `file`. It counts only once the computer has saved it
    /// and read back the same bytes.
    @concurrent
    func send(_ file: URL, as name: String) async throws(Problem) {
        var request = URLRequest(url: address.appending(path: name))
        request.httpMethod = "PUT"
        request.setValue("application/vnd.sqlite3", forHTTPHeaderField: "Content-Type")

        let session = PrivateAddress.session(patience: Self.patience)
        defer { session.invalidateAndCancel() }
        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.upload(for: request, fromFile: file, delegate: SameHostOnly())
        } catch {
            throw .noAnswer
        }
        switch Self.status(of: response) {
        case 200, 201: break
        case 403: throw .turnedAway
        case 502: throw .noAnswer
        case 507: throw .noRoom
        default: throw .notSaved
        }
        guard let saved = try? JSONDecoder().decode(Saved.self, from: data),
              let sent = try? Data(contentsOf: file),
              saved.sha256 == SHA256.hash(data: sent).map({ String(format: "%02x", $0) }).joined()
        else { throw .notSaved }
    }

    /// Reads the copy called `name` into `file`.
    @concurrent
    func read(_ name: String, into file: URL) async throws(Problem) {
        let session = PrivateAddress.session(patience: Self.patience)
        defer { session.invalidateAndCancel() }
        let download: URL, response: URLResponse
        do {
            (download, response) = try await session.download(from: address.appending(path: name), delegate: SameHostOnly())
        } catch {
            throw .noAnswer
        }
        defer { try? FileManager.default.removeItem(at: download) }
        guard Self.status(of: response) == 200,
              (try? FileManager.default.moveItem(at: download, to: file)) != nil
        else { throw .noCopies }
    }

    private static func status(of response: URLResponse) -> Int {
        (response as? HTTPURLResponse)?.statusCode ?? 0
    }
}
