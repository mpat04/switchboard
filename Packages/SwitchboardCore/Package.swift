// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SwitchboardCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "SwitchboardCore", targets: ["SwitchboardCore"]),
    ],
    targets: [
        .target(name: "SwitchboardCore"),
        .testTarget(name: "SwitchboardCoreTests", dependencies: ["SwitchboardCore"]),
    ]
)
