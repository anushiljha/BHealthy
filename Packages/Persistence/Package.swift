// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Persistence",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "Persistence", targets: ["Persistence"]),
    ],
    dependencies: [
        .package(path: "../CoreEngine"),
        // Pinned to one version and updated by hand (decision record 2).
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.12.1"),
    ],
    targets: [
        .target(
            name: "Persistence",
            dependencies: ["CoreEngine", .product(name: "GRDB", package: "GRDB.swift")]
        ),
        .testTarget(
            name: "PersistenceTests",
            dependencies: ["Persistence", "CoreEngine", .product(name: "GRDB", package: "GRDB.swift")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
