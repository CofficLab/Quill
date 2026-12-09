// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LumiKitDocx",
    platforms: [.macOS("14.0")],
    products: [
        .library(name: "KitDocx", targets: ["KitDocx"]),
    ],
    targets: [
        .target(name: "KitDocx"),
        .testTarget(name: "KitDocxTests", dependencies: ["KitDocx"]),
    ]
)