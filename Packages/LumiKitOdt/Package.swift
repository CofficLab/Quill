// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LumiKitOdt",
    platforms: [.macOS("14.0")],
    products: [
        .library(name: "KitOdt", targets: ["KitOdt"]),
    ],
    dependencies: [
        .package(path: "../LumiKitDocx"),
    ],
    targets: [
        .target(
            name: "KitOdt",
            dependencies: [
                .product(name: "KitDocx", package: "LumiKitDocx"),
            ]
        ),
        .testTarget(
            name: "KitOdtTests",
            dependencies: ["KitOdt"]
        ),
    ]
)