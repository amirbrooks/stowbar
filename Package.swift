// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Stowbar",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "StowbarCore",
            targets: ["StowbarCore"]
        ),
        .executable(
            name: "Stowbar",
            targets: ["StowbarApp"]
        ),
        .executable(
            name: "stowbarctl",
            targets: ["stowbarctl"]
        ),
        .executable(
            name: "stowbarcapture",
            targets: ["stowbarcapture"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0"),
    ],
    targets: [
        .target(
            name: "StowbarCore",
            linkerSettings: [
                .linkedLibrary("sqlite3"),
            ]
        ),
        .executableTarget(
            name: "StowbarApp",
            dependencies: [
                "StowbarCore",
                .product(name: "Sparkle", package: "Sparkle"),
            ]
        ),
        .executableTarget(
            name: "stowbarctl",
            dependencies: [
                "StowbarCore",
            ]
        ),
        .executableTarget(
            name: "stowbarcapture"
        ),
        .testTarget(
            name: "StowbarCoreTests",
            dependencies: [
                "StowbarCore",
            ]
        ),
        .testTarget(
            name: "stowbarctlTests",
            dependencies: [
                "StowbarCore",
                "stowbarctl",
            ]
        ),
        .testTarget(
            name: "StowbarAppTests",
            dependencies: [
                "StowbarApp",
            ]
        ),
    ]
)
