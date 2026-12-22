import CoreEngine
import CryptoKit
import Foundation

/// Reads the plan file at an address, treating it like one from a stranger.
/// It sends a plain request: no account, no cookies, nothing kept on disk.
nonisolated enum PlanDownload {
    /// What was there, checked, with the digest that tells one file from another.
    nonisolated struct File: Sendable {
        let digest: String
        let result: Result<CheckedPlan, PlanRejection>
    }

    nonisolated enum Problem: Error {
        /// The computer is off, asleep or out of reach, or took too long.
        case noAnswer
        /// Something answered, but not with a file.
        case noFile(status: Int)

        var sentence: String {
            switch self {
            case .noAnswer:
                "Nothing answered at that address. Check that the computer is on and that this phone is on the same private network."
            case .noFile(let status):
                "The address answered, but there's no plan there (\(status))."
            }
        }
    }

    /// The whole check gives up after this many seconds.
    private static let patience = 10.0

    @concurrent
    static func read(_ url: URL) async throws(Problem) -> File {
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = patience
        settings.timeoutIntervalForResource = patience
        settings.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        settings.urlCache = nil
        settings.httpCookieStorage = nil
        settings.urlCredentialStorage = nil
        let session = URLSession(configuration: settings)
        defer { session.invalidateAndCancel() }

        var data = Data()
        do {
            let (bytes, response) = try await session.bytes(from: url, delegate: SameHostOnly())
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else { throw Problem.noFile(status: status) }
            // The limit holds while it downloads, whatever size was promised.
            for try await byte in bytes {
                data.append(byte)
                if let refusal = PlanCheck.refusal(forSize: data.count) {
                    return File(digest: digest(of: data), result: .failure(refusal))
                }
            }
        } catch let problem as Problem {
            throw problem
        } catch {
            throw .noAnswer
        }

        let result: Result<CheckedPlan, PlanRejection>
        do {
            result = .success(try PlanCheck.check(data))
        } catch {
            result = .failure(error)
        }
        return File(digest: digest(of: data), result: result)
    }

    private static func digest(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Follows a redirect only within the same host, over `https`. Any other one
/// ends the request, with the redirect itself as the answer.
nonisolated private final class SameHostOnly: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        let isSameHost = request.url?.scheme == "https" && request.url?.host() == task.originalRequest?.url?.host()
        completionHandler(isSameHost ? request : nil)
    }
}
