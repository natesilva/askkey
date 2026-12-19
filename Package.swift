// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "askkey",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.8.2"),
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0"),
    ],
    targets: [
        .target(name: "AskKeyCore"),
        .executableTarget(
            name: "askkey",
            dependencies: [
                "AskKeyCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "Sparkle", package: "Sparkle"),
            ]
        ),
        .testTarget(name: "AskKeyCoreTests", dependencies: ["AskKeyCore", "askkey"]),
    ]
)
