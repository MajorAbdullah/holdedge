// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HoldEdge",
    platforms: [.macOS(.v14)],
    targets: [
        // Zones, sliders and shape matching. No UI and no system calls, so it can be tested alone.
        .target(name: "HoldEdgeCore"),
        // The menu bar app.
        .executableTarget(name: "HoldEdge", dependencies: ["HoldEdgeCore"]),
        .testTarget(name: "HoldEdgeCoreTests", dependencies: ["HoldEdgeCore"]),
        .testTarget(name: "HoldEdgeTests", dependencies: ["HoldEdge"]),
    ]
)
