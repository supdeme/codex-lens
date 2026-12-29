// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "CodexLensNotify", platforms: [.macOS(.v13)], products: [.executable(name: "CodexLensNotify", targets: ["CodexLensNotify"])], targets: [.executableTarget(name: "CodexLensNotify", path: "Sources/CodexLensNotify")])
