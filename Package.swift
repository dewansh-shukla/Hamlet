// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Hamlet",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Hamlet",
            path: "Sources/Hamlet",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "HamletTests",
            dependencies: ["Hamlet"],
            path: "Tests/HamletTests"
        ),
    ]
)
