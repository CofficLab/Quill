// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OdtKit",
    platforms: [.macOS("14.0")],
    products: [
        .library(name: "OdtKit", targets: ["OdtKit"]),
    ],
    dependencies: [
        .package(path: "../DocxKit"),
    ],
    targets: [
        .target(
            name: "OdtKit",
            dependencies: [
                .product(name: "DocxKit", package: "DocxKit"),
            ]
        ),
        .testTarget(
            name: "OdtKitTests",
            dependencies: ["OdtKit"]
        ),
    ]
)
