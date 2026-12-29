// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CodexLens",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "CodexLens", targets: ["CodexLens"])
    ],
    targets: [
        .executableTarget(
            name: "CodexLens",
            path: "Sources/CodexLens"
        ),
        .testTarget(
            name: "CodexLensTests",
            dependencies: ["CodexLens"],
            path: "Tests/CodexLensTests"
        )
    ]
)
