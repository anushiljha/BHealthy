#if canImport(UIKit)
import SwiftUI

/// Every icon the app uses, named by what it means. All are Phosphor icons
/// (MIT license), kept in the app's asset catalog as template images; views
/// reach them only through this type.
public enum Icon: String, Sendable, CaseIterable {
    case logSet = "check"
    case next = "arrow-right"
    case back = "caret-left"
    case add = "plus"
    case remove = "minus"
    case close = "x"
    case rest = "timer"
    case skip = "skip-forward"
    case restart = "arrow-counter-clockwise"
    case lighterWeek = "feather"
    case bodyWeight = "scales"
    case exportBackup = "export"
    case restoreBackup = "download-simple"
    case delete = "trash"
    case importPlan = "file-arrow-down"
    case train = "barbell"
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
        case .today, .you, .lighterWeek: [.regular, .fill]
        case .importPlan: [.regular, .duotone]
        default: [.regular]
        }
    }

    /// The icon as a template image, to color with a token. A weight that
    /// isn't bundled falls back to regular.
    public func image(_ weight: Weight = .regular) -> Image {
        let name = weight == .regular || !weights.contains(weight) ? rawValue : "\(rawValue)-\(weight.rawValue)"
        return Image(name, bundle: .main).renderingMode(.template)
    }
}
#endif
