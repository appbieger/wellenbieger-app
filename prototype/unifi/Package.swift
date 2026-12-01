// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "UniFiTrafficMonitor",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "UniFiTrafficMonitor",
            path: "Sources/UniFiTrafficMonitor"
        )
    ]
)
