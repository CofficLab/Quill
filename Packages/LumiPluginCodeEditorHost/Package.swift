// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LumiPluginCodeEditorHost",
    defaultLocalization: "en",
    platforms: [.macOS("14.0"), .iOS(.v17)],
    products: [.library(name: "PluginCodeEditorHost", targets: ["PluginCodeEditorHost"])],
    dependencies: [
        .package(url: "https://github.com/lumi-softworks/LumiLogging.git", from: "1.0.2"),
        .package(url: "https://github.com/lumi-softworks/LumiKernel.git", from: "1.1.1"),
        .package(url: "https://github.com/lumi-softworks/LumiProviders.git", from: "1.23.0"),
        .package(path: "../LumiProviderEditor"),
        .package(path: "../LumiKitEditorKernel"),
        .package(path: "../LumiKitEditorSource"),
        .package(path: "../LumiKitEditorTextView"),
        .package(path: "../LumiKitEditorLanguageRuntime"),
        .package(path: "../LumiKitShell"),
        .package(url: "https://github.com/lumi-softworks/LumiLocalization.git", from: "1.0.2"),
        .package(url: "https://github.com/lumi-softworks/LumiUI.git", from: "1.17.1"),
        .package(url: "https://github.com/nookery/MagicAlert.git", from: "1.0.1"),
        .package(url: "https://github.com/ChimeHQ/SwiftTreeSitter.git", from: "0.25.0"),
        .package(url: "https://github.com/ChimeHQ/LanguageClient", .upToNextMajor(from: "0.8.2")),
        .package(url: "https://github.com/ChimeHQ/JSONRPC", from: "0.9.2"),
        .package(url: "https://github.com/ChimeHQ/LanguageServerProtocol", from: "0.14.2"),
    ],
    targets: [
        .target(
            name: "EditorService",
            dependencies: [
                .product(name: "ProviderEditor", package: "LumiProviderEditor"),
                .product(name: "LumiUI", package: "LumiUI"),
                .product(name: "LumiLocalizationKit", package: "LumiLocalization"),
                .product(name: "EditorKernel", package: "LumiKitEditorKernel"),
                .product(name: "EditorSource", package: "LumiKitEditorSource"),
                .product(name: "EditorTextView", package: "LumiKitEditorTextView"),
                .product(name: "EditorLanguageRuntime", package: "LumiKitEditorLanguageRuntime"),
                .product(name: "JSONRPC", package: "JSONRPC"),
                .product(name: "LanguageClient", package: "LanguageClient"),
                .product(name: "LanguageServerProtocol", package: "LanguageServerProtocol"),
                .product(name: "KitShell", package: "LumiKitShell"),
                .product(name: "LumiLoggingKit", package: "LumiLogging"),
                .product(name: "MagicAlert", package: "MagicAlert"),
                .product(name: "SwiftTreeSitter", package: "SwiftTreeSitter"),
            ],
            path: "Sources/EditorService",
            resources: [.process("Resources")]
        ),
        .target(
            name: "PluginCodeEditorHost",
            dependencies: [
                .product(name: "LumiLoggingKit", package: "LumiLogging"),
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderEditor", package: "LumiProviderEditor"),
                .product(name: "ProviderStorage", package: "LumiProviders"),
                "EditorService",
                .product(name: "EditorSource", package: "LumiKitEditorSource"),
                .product(name: "EditorLanguageRuntime", package: "LumiKitEditorLanguageRuntime"),
                .product(name: "LumiLocalizationKit", package: "LumiLocalization"),
                .product(name: "LumiUI", package: "LumiUI"),
            ],
            resources: [.process("../../Resources")]
        ),
        .testTarget(
            name: "EditorServiceTests",
            dependencies: [
                "EditorService",
                .product(name: "ProviderEditor", package: "LumiProviderEditor"),
                .product(name: "EditorKernel", package: "LumiKitEditorKernel"),
                .product(name: "EditorSource", package: "LumiKitEditorSource"),
                .product(name: "EditorLanguageRuntime", package: "LumiKitEditorLanguageRuntime"),
                .product(name: "EditorTextView", package: "LumiKitEditorTextView"),
                .product(name: "LanguageServerProtocol", package: "LanguageServerProtocol"),
                .product(name: "SwiftTreeSitter", package: "SwiftTreeSitter"),
            ],
            path: "Tests/EditorServiceTests"
        ),
        .testTarget(
            name: "PluginCodeEditorHostTests",
            dependencies: [
                "PluginCodeEditorHost",
                .product(name: "KernelCore", package: "LumiKernel"),
                .product(name: "ProviderEditor", package: "LumiProviderEditor"),
                .product(name: "EditorSource", package: "LumiKitEditorSource"),
                .product(name: "EditorTextView", package: "LumiKitEditorTextView"),
                "EditorService",
            ]
        ),
    ]
)
