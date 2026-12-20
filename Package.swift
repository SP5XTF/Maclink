// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Maclink",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Maclink",
            path: "Sources/Maclink"
        ),
        .testTarget(
            name: "MaclinkTests",
            dependencies: ["Maclink"],
            path: "Tests/MaclinkTests"
        ),
    ]
)
