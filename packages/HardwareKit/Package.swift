// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "HardwareKit",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .library(
            name: "HardwareKit",
            targets: ["HardwareKit"]
        ),
    ],
    dependencies: [
        .package(path: "../CoreKit"),
        .package(path: "../SupportKit"),
    ],
    targets: [
        .target(
            name: "AppleSMCBridgeC",
            path: "Sources/AppleSMCBridge",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation"),
            ]
        ),
        .target(
            name: "HardwareKit",
            dependencies: [
                "AppleSMCBridgeC",
                .product(name: "CoreKit", package: "CoreKit"),
                .product(name: "SupportKit", package: "SupportKit"),
            ]
        ),
        .testTarget(
            name: "HardwareKitTests",
            dependencies: ["HardwareKit"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
