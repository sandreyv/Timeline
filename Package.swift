// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Timeline",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Timeline", targets: ["Timeline"]),
        .executable(name: "TimelineCoreChecks", targets: ["TimelineCoreChecks"]),
        .library(name: "TimelineCore", targets: ["TimelineCore"])
    ],
    targets: [
        .target(
            name: "TimelineCore",
            path: "Sources/TimelineCore"
        ),
        .executableTarget(
            name: "Timeline",
            dependencies: ["TimelineCore"],
            path: "Sources/Timeline"
        ),
        .executableTarget(
            name: "TimelineCoreChecks",
            dependencies: ["TimelineCore"],
            path: "Sources/TimelineCoreChecks"
        ),
        .testTarget(
            name: "TimelineCoreTests",
            dependencies: [
                "TimelineCore"
            ],
            path: "Tests/TimelineCoreTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
