// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "DesignSystem",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "DesignTokens", targets: ["DesignTokens"]),
    ],
    targets: [
        // Plain values, with nothing Apple-only, so they build and test anywhere.
        .target(
            name: "DesignTokens",
            swiftSettings: [.treatAllWarnings(as: .error)]
        ),
        // The SwiftUI side: colors, fonts, motion, haptics, icons and buttons.
        .target(
            name: "DesignSystem",
            dependencies: ["DesignTokens"],
            resources: [.copy("Fonts")],
            swiftSettings: [.treatAllWarnings(as: .error)]
        ),
        .testTarget(
            name: "DesignTokensTests",
            dependencies: ["DesignTokens"],
            swiftSettings: [.treatAllWarnings(as: .error)]
        ),
    ],
    swiftLanguageModes: [.v6]
)
