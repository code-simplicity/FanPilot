// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "IPCBridge",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .library(
            name: "IPCBridge",
            targets: ["IPCBridge"]
        ),
    ],
    dependencies: [
        .package(path: "../CoreKit"),
    ],
    targets: [
        .target(
            name: "IPCBridge",
            dependencies: [
                .product(name: "CoreKit", package: "CoreKit"),
            ]
        ),
        .testTarget(
            name: "IPCBridgeTests",
            dependencies: ["IPCBridge"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
