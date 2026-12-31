#if canImport(UIKit)
import SwiftUI
import UIKit

/// Every icon the app uses, named by what it means. All are Phosphor icons
/// (MIT license), kept in the app's asset catalog as template images; views
/// reach them only through this type.
public enum Icon: String, Sendable, CaseIterable {
    case logSet = "check"
    case next = "arrow-right"
    case back = "caret-left"
    case more = "caret-right"
    case menu = "dots-three"
    case deleteDigit = "backspace"
    case switchTarget = "arrows-down-up"
    case keepSwap = "repeat"
    case add = "plus"
    case remove = "minus"
    case close = "x"
    case rest = "timer"
    case restart = "arrow-counter-clockwise"
    case lighterWeek = "feather"
    case bodyWeight = "scales"
    case exportBackup = "export"
    case restoreBackup = "download-simple"
    case delete = "trash"
    case importPlan = "file-arrow-down"
    case run = "person-simple-run"
    case walk = "person-simple-walk"
    case pause
    case resume = "play"
    case train = "barbell"
    case home = "house"
    case today = "calendar-check"
    case you = "user-circle"
    case about = "info"

    /// Phosphor's weights: regular for buttons, rows and headers; fill for
    /// the selected tab and a toggle that's on; duotone for empty states.
    public enum Weight: String, Sendable {
        case regular
        case fill
        case duotone
    }

    /// The weights bundled for this icon. Regular is always there.
    public var weights: [Weight] {
        switch self {
        case .train: [.regular, .fill, .duotone]
        case .home, .today, .you, .lighterWeek: [.regular, .fill]
        case .importPlan: [.regular, .duotone]
        default: [.regular]
        }
    }

    /// The icon as a template image, to color with a token. A weight that
    /// isn't bundled falls back to regular.
    public func image(_ weight: Weight = .regular) -> Image {
        Image(assetName(weight), bundle: .main).renderingMode(.template)
    }

    /// The icon drawn at `size` points, for places that show an image at its
    /// own size and ignore frames, such as the tab bar. The files are vectors
    /// with no size of their own, so they would come in at 256 points.
    @MainActor
    public func image(_ weight: Weight = .regular, drawnAt size: CGFloat) -> Image {
        guard let source = UIImage(named: assetName(weight), in: .main, with: nil) else {
            return image(weight)
        }
        let box = CGSize(width: size, height: size)
        let drawn = UIGraphicsImageRenderer(size: box).image { _ in
            source.draw(in: CGRect(origin: .zero, size: box))
        }
        return Image(uiImage: drawn.withRenderingMode(.alwaysTemplate))
    }

    private func assetName(_ weight: Weight) -> String {
        weight == .regular || !weights.contains(weight) ? rawValue : "\(rawValue)-\(weight.rawValue)"
    }
}
#endif
