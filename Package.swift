// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CodexLens",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "CodexLens", targets: ["CodexLens"]),
        .library(name: "CodexLensCore", targets: ["CodexLensCore"])
    ],
    targets: [
        .target(
            name: "CodexLensCore",
            path: "Sources/CodexLensCore"
        ),
        .executableTarget(
            name: "CodexLens",
            dependencies: ["CodexLensCore"],
            path: "Sources/CodexLens"
        ),
        .testTarget(
            name: "CodexLensTests",
            dependencies: ["CodexLens", "CodexLensCore"],
            path: "Tests/CodexLensTests"
        )
    ]
)
