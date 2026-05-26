// swift-tools-version: 5.7

import PackageDescription

let package = Package(
    name: "SmartHomePanel",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "SmartHomePanel",
            dependencies: [],
            path: "Sources/SmartHomePanel",
            exclude: ["Resources/Info.plist"]
        ),
    ]
)
