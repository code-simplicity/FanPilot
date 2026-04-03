// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "SupportKit",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .library(
            name: "SupportKit",
            targets: ["SupportKit"]
        ),
    ],
    dependencies: [
        .package(path: "../CoreKit"),
    ],
    targets: [
        .target(
            name: "SupportKit",
            dependencies: [
                .product(name: "CoreKit", package: "CoreKit"),
            ],
            resources: [
                .process("Resources"),
            ]
        ),
        .testTarget(
            name: "SupportKitTests",
            dependencies: ["SupportKit"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
