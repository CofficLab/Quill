// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DocxKit",
    platforms: [.macOS("14.0")],
    products: [
        .library(name: "DocxKit", targets: ["DocxKit"]),
    ],
    targets: [
        .target(name: "DocxKit"),
        .testTarget(name: "DocxKitTests", dependencies: ["DocxKit"]),
    ]
)
