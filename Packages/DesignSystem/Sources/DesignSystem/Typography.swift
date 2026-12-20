#if canImport(UIKit)
import CoreText
import DesignTokens
import Foundation
import SwiftUI

/// Registers the bundled Funnel fonts with the system.
public enum FontRegistry {
    /// Call once at launch, before any text is drawn. Calling again does
    /// nothing.
    public static func registerFonts() {
        _ = registered
    }

    /// The fonts' license, the SIL Open Font License, for the About page.
    public static var license: String {
        guard let url = Bundle.module.url(forResource: "OFL", withExtension: "txt", subdirectory: "Fonts"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return "" }
        return text
    }

    private static let registered: Void = {
        for name in TypeScale.fontNames {
            guard let url = Bundle.module.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts") else {
                assertionFailure("Missing font file \(name).ttf")
                continue
            }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()
}

extension Font {
    /// A type token's font, scaling with Dynamic Type.
    public static func token(_ token: TypeToken) -> Font {
        .custom(token.fontName, size: token.size, relativeTo: token.scalesWith.textStyle)
    }
}

extension View {
    /// Sets a type token: its face, size, weight, line height and tracking,
    /// with digits of one width so numbers don't shift as they change.
    public func typeStyle(_ token: TypeToken) -> some View {
        font(.token(token))
            .lineSpacing(token.extraLineSpacing)
            .tracking(token.size * token.tracking)
            .monospacedDigit()
    }
}

extension TextStyleName {
    var textStyle: Font.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption
        case .caption2: .caption2
        }
    }
}
#endif
