// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OpenClawApp",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "OpenClawApp",
            path: "Sources/OpenClawApp"
        )
    ]
)
