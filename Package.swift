// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Dial",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "DialCore", path: "Sources/DialCore"),
        .executableTarget(name: "dial", dependencies: ["DialCore"], path: "Sources/dial"),
        .executableTarget(name: "DialApp", dependencies: ["DialCore"], path: "Sources/DialApp"),
    ],
    swiftLanguageModes: [.v5]
)
