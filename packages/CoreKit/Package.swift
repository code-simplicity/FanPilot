// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "CoreKit",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .library(
            name: "CoreKit",
            targets: ["CoreKit"]
        ),
    ],
    targets: [
        .target(
            name: "CoreKit"
        ),
        .testTarget(
            name: "CoreKitTests",
            dependencies: ["CoreKit"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
