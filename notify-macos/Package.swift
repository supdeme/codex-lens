// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CodexLensNotify",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "CodexLensNotify", targets: ["CodexLensNotify"])
    ],
    dependencies: [
        .package(path: "..")
    ],
    targets: [
        .executableTarget(
            name: "CodexLensNotify",
            dependencies: [
                .product(name: "CodexLensCore", package: "codex-lens")
            ],
            path: "Sources/CodexLensNotify"
        ),
        .testTarget(
            name: "CodexLensNotifyTests",
            dependencies: ["CodexLensNotify"],
            path: "Tests/CodexLensNotifyTests"
        )
    ]
)
