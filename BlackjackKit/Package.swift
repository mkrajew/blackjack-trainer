// swift-tools-version: 6.2

import PackageDescription

// Platform-neutral logic of Blackjack Trainer. Foundation only: no SwiftUI, UIKit or SwiftData,
// so everything here builds and tests with plain `swift test` on macOS and Linux.
// The iOS app and DesignSystem are Xcode targets defined in ../project.yml.
let package = Package(
    name: "BlackjackKit",
    platforms: [
        .iOS(.v26),
        // Only so `swift test` on a Mac uses current Foundation APIs; the app is iPhone only.
        .macOS(.v26),
    ],
    products: [
        .library(name: "BlackjackCore", targets: ["BlackjackCore"]),
        .library(name: "TrainingKit", targets: ["TrainingKit"]),
    ],
    targets: [
        // Counting systems, strategy charts and deviations as JSON, loaded through Bundle.module. Each folder is copied
        // to the top of the resource bundle on its own: a top-level folder named "Resources" makes an iOS bundle fail
        // code signing ("bundle format unrecognized"). Add a line here for a new folder.
        .target(
            name: "BlackjackCore",
            resources: [
                .copy("Resources/CountingSystems"),
                .copy("Resources/Deviations"),
                .copy("Resources/Strategy"),
            ],
            swiftSettings: swiftSettings
        ),
        // Chapters, lessons and the glossary as JSON, copied the same way as BlackjackCore's folders.
        .target(
            name: "TrainingKit",
            dependencies: ["BlackjackCore"],
            resources: [
                .copy("Resources/Chapters"),
                .copy("Resources/Glossary"),
                .copy("Resources/Intro"),
                .copy("Resources/Lessons"),
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "BlackjackCoreTests",
            dependencies: ["BlackjackCore"],
            resources: [.copy("Vectors")],
            swiftSettings: swiftSettings
        ),
        .testTarget(name: "TrainingKitTests", dependencies: ["TrainingKit"], swiftSettings: swiftSettings),
    ]
)

// Swift 6 language mode is the default for tools 6.2. These match the app's "approachable concurrency"
// settings in project.yml, except default MainActor isolation: logic stays nonisolated.
var swiftSettings: [SwiftSetting] {
    [
        .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        .enableUpcomingFeature("InferIsolatedConformances"),
        .enableUpcomingFeature("MemberImportVisibility"),
    ]
}
