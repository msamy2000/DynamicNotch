// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DynamicNotch",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "DynamicNotch", targets: ["DynamicNotch"])
    ],
    targets: [
        .executableTarget(
            name: "DynamicNotch",
            path: "Sources/DynamicNotch",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "DynamicNotchTests",
            dependencies: ["DynamicNotch"],
            path: "Tests/DynamicNotchTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
