// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ADHDKiller",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ADHDKiller",
            path: "Sources/ADHDKiller",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ADHDKillerTests",
            dependencies: ["ADHDKiller"],
            path: "Tests/ADHDKillerTests"
        ),
    ]
)
