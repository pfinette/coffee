// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Coffee",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "CoffeeCore", path: "Sources/CoffeeCore"),
        .executableTarget(name: "coffee", dependencies: ["CoffeeCore"], path: "Sources/coffee"),
        .executableTarget(name: "CoffeeApp", dependencies: ["CoffeeCore"], path: "Sources/CoffeeApp"),
    ],
    swiftLanguageModes: [.v5]
)
