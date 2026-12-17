// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "CoreEngine",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "CoreEngine", targets: ["CoreEngine"]),
    ],
    targets: [
        .target(name: "CoreEngine"),
        .testTarget(name: "CoreEngineTests", dependencies: ["CoreEngine"]),
    ],
    swiftLanguageModes: [.v6]
)
