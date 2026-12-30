// swift-tools-version: 5.9
import PackageDescription

// Same sources and fixtures as the app, without UIKit, MapLibre or signing.
let package = Package(
    name: "OnonLogic",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "Onon", path: "Onon/Domain", exclude: ["Models.swift"]),
        .testTarget(name: "OnonLogicTests", dependencies: ["Onon"], path: "OnonTests/Logic")
    ]
)
