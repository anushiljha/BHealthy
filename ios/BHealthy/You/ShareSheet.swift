import SwiftUI
import UIKit

extension View {
    /// Opens the system share sheet for `url` while it's set. `done` says
    /// whether the file went somewhere (Files, AirDrop, Drive) or the sheet
    /// was cancelled, which SwiftUI's ShareLink can't tell.
    func shareSheet(for url: URL?, done: @escaping (_ sent: Bool) -> Void) -> some View {
        background(SharePresenter(url: url, done: done))
    }
}

/// An empty view controller behind the page that presents the share sheet.
private struct SharePresenter: UIViewControllerRepresentable {
    let url: URL?
    let done: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ host: UIViewController, context: Context) {
        guard let url, host.presentedViewController == nil else { return }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, completed, _, _ in
            done(completed)
        }
        host.present(sheet, animated: true)
    }
}
