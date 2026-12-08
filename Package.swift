// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "askkey",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.8.2"),
    ],
    targets: [
        .target(name: "AskKeyCore"),
        .executableTarget(
            name: "askkey",
            dependencies: [
                "AskKeyCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(name: "AskKeyCoreTests", dependencies: ["AskKeyCore", "askkey"]),
    ]
)
