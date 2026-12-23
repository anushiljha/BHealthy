import Foundation

/// What the app's two addresses share: the plan it reads and the copies it
/// sends. Both are on your own computer, but each request is made as if to a
/// stranger: no account, no cookies, nothing kept on disk.
nonisolated enum PrivateAddress {
    /// The address as typed or pasted, with `https` added when it's left out.
    /// Nil for anything that isn't a plain `https` address.
    static func url(from typed: String) -> URL? {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: text.contains("://") ? text : "https://\(text)"),
              url.scheme?.lowercased() == "https", url.host()?.isEmpty == false, url.user() == nil
        else { return nil }
        return url
    }

    /// `path` on the computer `address` is on, so one address suggests the other.
    static func suggestion(from address: URL, path: String) -> String? {
        guard var parts = URLComponents(url: address, resolvingAgainstBaseURL: true) else { return nil }
        parts.path = path
        parts.query = nil
        parts.fragment = nil
        return parts.string
    }

    /// A session for one request, which gives up after `patience` seconds.
    static func session(patience: Double) -> URLSession {
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = patience
        settings.timeoutIntervalForResource = patience
        settings.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        settings.urlCache = nil
        settings.httpCookieStorage = nil
        settings.urlCredentialStorage = nil
        return URLSession(configuration: settings)
    }
}

/// Follows a redirect only within the same host, over `https`. Any other one
/// ends the request, with the redirect itself as the answer.
nonisolated final class SameHostOnly: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        let isSameHost = request.url?.scheme == "https" && request.url?.host() == task.originalRequest?.url?.host()
        completionHandler(isSameHost ? request : nil)
    }
}
