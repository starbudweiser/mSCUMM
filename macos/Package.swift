// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "mSCUMM",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "mSCUMMCore", targets: ["mSCUMMCore"]),
        .executable(name: "mSCUMM", targets: ["mSCUMM"]),
    ],
    targets: [
        .target(
            name: "mSCUMMCore",
            path: "Sources/mSCUMMCore",
            resources: [
                .copy("Resources/Locales"),
                .copy("Resources/Logos"),
                .copy("Resources/Database"),
            ]
        ),
        .executableTarget(
            name: "mSCUMM",
            dependencies: ["mSCUMMCore"],
            path: "Sources/mSCUMM"
        ),
        .testTarget(
            name: "mSCUMMCoreTests",
            dependencies: ["mSCUMMCore"],
            path: "Tests/mSCUMMCoreTests"
        ),
    ]
)
