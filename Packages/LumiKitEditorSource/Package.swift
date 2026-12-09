// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "LumiKitEditorSource",
    platforms: [.macOS("14.0"), .iOS(.v17)],
    products: [
        .library(
            name: "EditorSource",
            targets: ["EditorSource"]
        )
    ],
    dependencies: [
        .package(
            path: "../LumiKitEditorTextView"
        ),
        .package(path: "../LumiKitEditorLanguageRuntime"),
        .package(
            url: "https://github.com/ChimeHQ/TextFormation",
            from: "0.9.0"
        )
    ],
    targets: [
        .target(
            name: "EditorSource",
            dependencies: [
                .product(name: "EditorTextView", package: "LumiKitEditorTextView"),
                .product(name: "EditorLanguageRuntime", package: "LumiKitEditorLanguageRuntime"),
                "TextFormation",
            ],
            path: "Sources/KitEditorSource",
            resources: [
                .process("EditorSource/Symbols.xcassets")
            ]
        ),
        .testTarget(
            name: "EditorSourceTests",
            dependencies: ["EditorSource"],
            path: "Tests"
        ),
    ]
)
