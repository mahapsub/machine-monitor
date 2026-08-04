// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MenuBarManager",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "MachineMonitor",
            targets: ["MachineMonitor"]
        ),
        .executable(
            name: "MenuBarManager",
            targets: ["MenuBarManager"]
        )
    ],
    targets: [
        .target(
            name: "MenuBarManagerCore"
        ),
        .executableTarget(
            name: "MachineMonitor",
            dependencies: ["MenuBarManagerCore"],
            path: "Sources/MenuBarManager"
        ),
        .executableTarget(
            name: "MenuBarManager",
            path: "Sources/MenuBarManagerUtility"
        ),
        .testTarget(
            name: "MenuBarManagerCoreTests",
            dependencies: ["MenuBarManagerCore"]
        )
    ]
)
